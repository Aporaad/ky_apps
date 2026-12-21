import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/production_line/data/models/production_models.dart';
import 'package:ky_apps/features/production_line/domain/production_sections.dart';

/// نماذج خط الإنتاج وسجل الأقسام — لا تلمس الشبكة ولا القاعدة
/// Production models and the section registry — no network, no database.
void main() {
  group('ProductionSummary', () {
    test('reads string counts from Oracle', () {
      final summary = ProductionSummary.fromJson({
        'approval': {'pieces': '6', 'invoices': '6'},
        'to_cut': {'pieces': 513, 'invoices': 95},
        'cut_transfer': {'pieces': '120', 'invoices': '39'},
      });

      expect(summary.of('approval').pieces, 6);
      expect(summary.of('approval').invoices, 6);
      expect(summary.of('to_cut').pieces, 513);
      expect(summary.of('cut_transfer').pieces, 120);
      expect(summary.of('cut_transfer').invoices, 39);
      expect(summary.of('from_cut').pieces, 0);
    });
  });

  group('ProductionInvoice', () {
    test('reads lowercase and uppercase keys, and repairs Arabic', () {
      final invoice = ProductionInvoice.fromJson({
        'ohid': '262115408',
        'bill_no': '22140',
        'year': '2026',
        'manual_bill_no': '15408',
        'cust_name': 'محمد محمد دغفل',
        'pieces': '1',
        'bills_kinds': '1',
      });

      expect(invoice.ohid, 262115408);
      expect(invoice.billNo, 22140);
      expect(invoice.manualBillNo, 15408);
      expect(invoice.custName, 'محمد محمد دغفل');
      expect(invoice.pieces, 1);
      expect(invoice.isBlocked, isFalse);
      expect(invoice.displayBillNo, '#15408 / 22140');
    });

    test('reads uppercase keys and flags stopped bills', () {
      final invoice = ProductionInvoice.fromJson({
        'OHID': 7,
        'BILL_NO': 9,
        'YEAR': 2026,
        'CUST_NAME': 'عميل',
        'BILLS_KINDS': 2,
      });

      expect(invoice.ohid, 7);
      expect(invoice.billNo, 9);
      expect(invoice.isBlocked, isTrue);
      expect(invoice.kindLabel, 'موقفة');
    });

    test('reads the approval money, classification and pending pieces', () {
      final invoice = ProductionInvoice.fromJson({
        'ohid': '262115408',
        'bill_no': '22140',
        'year': '2026',
        'manual_bill_no': '15408',
        'cust_name': 'محمد محمد دغفل',
        'pieces': '1',
        'pending_pieces': '1',
        'total': '14000',
        'net': '14000',
        'amount_paid': '2000',
        'bill_type': '2',
        'bills_kinds': '1',
        'ordsid': '0',
      });

      expect(invoice.total, 14000);
      expect(invoice.amountPaid, 2000);
      expect(invoice.pendingPieces, 1);
      expect(invoice.billType, 2);
      expect(invoice.classificationLabel, 'طلبات');
      expect(invoice.approvalStatusLabel, 'غير معتمدة');
    });
  });

  group('ProductionPiece', () {
    test('parses measurements, colour and the two approval flags', () {
      final piece = ProductionPiece.fromJson({
        'ohdid': '2621154081',
        'ohid': '262115408',
        'bill_no': '22140',
        'year': '2026',
        'qty': '1',
        'l1': '50',
        'l5': '16',
        'cloths_color': '1',
        'gabzor_hand': '1',
        'gabzor_hand_amt': '0',
        'tatryz_in': '0',
      });

      expect(piece.ohdid, 2621154081);
      expect(piece.qty, 1);
      expect(piece.measurements, 'طول 50 · عرض 16');
      expect(piece.colorLabel, 'لون 1');
      expect(piece.gabzorHand, isTrue);
      expect(piece.tatryzIn, isFalse);
    });
  });

  group('ProductionWorker', () {
    test('maps the legacy status and reads counts', () {
      final worker = ProductionWorker.fromJson({
        'cutter_no': '6',
        'cutter_name': 'اصيل مجيب الشميري',
        'cutter_status': '1',
        'pieces': '182',
        'invoices': '25',
      });

      expect(worker.no, 6);
      expect(worker.name, 'اصيل مجيب الشميري');
      expect(worker.isActive, isTrue);
      expect(worker.statusLabel, 'نشط');
      expect(worker.pieces, 182);
      expect(worker.invoices, 25);
    });
  });

  group('Cut-delivery report models', () {
    test('ProductionInvoice reads the print and audit fields in both cases', () {
      final invoice = ProductionInvoice.fromJson({
        'ohid': '262115408',
        'bill_no': '22140',
        'year': '2026',
        'PRINTED_AT': '2026-11-20 10:30',
        'PRINT_USER': 'أرشناء',
        'CREATED_BY_NAME': 'المدير',
        'CREATED_ON': '2026-11-18 09:00',
        'LAST_UPDATED_BY_NAME': 'أرشناء',
        'LAST_UPDATED_ON': '2026-11-20 10:30',
      });

      expect(invoice.isPrinted, isTrue);
      expect(invoice.printedAt, '2026-11-20 10:30');
      expect(invoice.printedBy, 'أرشناء');
      expect(invoice.auditLabel, contains('الإنشاء في 2026-11-18 09:00 بواسطة المدير'));
      expect(invoice.auditLabel, contains('التعديل في 2026-11-20 10:30 بواسطة أرشناء'));
    });

    test('an unprinted invoice reports so and keeps an empty audit line', () {
      final invoice = ProductionInvoice.fromJson({'ohid': '1', 'bill_no': '1'});

      expect(invoice.isPrinted, isFalse);
      expect(invoice.auditLabel, '');
    });

    test('ProductionCutReportRow reads the DET/UN row shape', () {
      final row = ProductionCutReportRow.fromJson({
        'OHDID': '2621107201',
        'OHID': '262110720',
        'CUTTER_NO1': '4',
        'CUTTER_NAME': 'حزام محمد عبدالوهاب',
        'DDATE': '03/11/2026',
        'DAT': '05/06/2026',
        'STYLE_NAME': 'قطر',
        'QTY': '1',
        'MANUAL_BILL_NO': '10720',
        'POST': '1',
        'ORDSTAT_NAME': 'تسليم للقص',
      });

      expect(row.ohdid, 2621107201);
      expect(row.cutterName, 'حزام محمد عبدالوهاب');
      expect(row.qty, 1);
      expect(row.isUnposted, isFalse);
      expect(row.statusName, 'تسليم للقص');
    });

    test('ProductionCutQtyRow reads the aggregated quantity', () {
      final row = ProductionCutQtyRow.fromJson({
        'CUTTER_NO': '6',
        'CUTTER_NAME': 'اصيل مجيب الشميري',
        'DDATE': '01/11/2026',
        'STYLE_NAME': 'قطر',
        'SQTY': '4',
      });

      expect(row.cutterNo, 6);
      expect(row.qty, 4);
      expect(row.date, '01/11/2026');
    });

    test('ProductionDistributedFabric reads the cancel state', () {
      final active = ProductionDistributedFabric.fromJson({
        'OHDID': '2621107201',
        'OHID': '262110720',
        'BILL_NO': '22140',
        'YEAR': '2026',
        'STYLE_NAME': 'قطر',
        'HINSH': '106',
        'YARDS': '2.94',
        'QTY': '1',
        'MANUAL_BILL_NO': '10720',
        'CUST_NAME': 'صاحب محمد عبدالله',
        'BENEFICIARY_NAME': 'المستفيد الأول',
        'CLOTHS_COLOR': 'أبيض',
        'L1': '50',
        'L5': '16',
        'CANCEL': '0',
        'CANCEL_NOTE': null,
        'GROUP_NO': '17',
        'CUSTOMER_GROUP_ID': '6',
      });

      expect(active.cancelled, isFalse);
      expect(active.cancelLabel, '');
      expect(active.billNo, 22140);
      expect(active.year, 2026);
      expect(active.groupNo, 17);
      expect(active.customerGroupId, 6);
      expect(active.hinsh, 106);
      expect(active.yards, 2.94);
      expect(active.manualBillNo, 10720);
      expect(active.custName, 'صاحب محمد عبدالله');
      expect(active.beneficiaryName, 'المستفيد الأول');
      expect(active.color, 'أبيض');
      expect(active.l1, 50);
      expect(active.l5, 16);

      final cancelled = ProductionDistributedFabric.fromJson({
        'OHDID': '1',
        'OHID': '2',
        'CANCEL': '1',
        'CANCEL_NOTE': 'خطأ في التسليم',
        'CANCEL_DATE_TXT': '25/11/2026',
      });

      expect(cancelled.cancelled, isTrue);
      expect(cancelled.cancelLabel, 'خطأ في التسليم (25/11/2026)');
    });
  });

  group('The permission mirror', () {
    test('has unique codes and a label for every module', () {
      expect(allPermissionCodes.toSet().length, allPermissionCodes.length);
      expect(permModuleOrder.toSet().length, permModuleLabels.length);

      for (final module in permModuleOrder) {
        expect(permModuleLabels, contains(module));
      }
    });
  });

  group('The production section registry', () {
    test('holds eight unique stations, seven implemented', () {
      expect(productionSections, hasLength(8));
      expect(
        productionSections.map((section) => section.id).toSet(),
        hasLength(8),
      );
      expect(
        productionSections.where((section) => section.available).length,
        7,
      );
    });

    test('every station carries real catalog codes', () {
      final known = allPermissionCodes.toSet();

      for (final section in productionSections) {
        expect(known, contains(section.viewCode), reason: section.id);
        expect(known, contains(section.actionCode), reason: section.id);
      }
    });

    test('registers cutter transfer as an available dedicated station', () {
      final transfer = productionSectionById('cut_transfer')!;

      expect(transfer.kind, ProductionSectionKind.transfer);
      expect(transfer.available, isTrue);
      expect(transfer.viewCode, Perm.prodCutTransferView);
      expect(transfer.actionCode, Perm.prodCutTransferTransfer);
    });

    test('the eight view codes are unique and complete', () {
      expect(Perm.productionViewCodes, hasLength(8));
      expect(Perm.productionViewCodes.toSet(), hasLength(8));

      for (final code in Perm.productionViewCodes) {
        expect(allPermissionCodes, contains(code));
      }
    });

    test('only delivery and receipt need a worker; only receipt filters by it', () {
      final approval = productionSectionById('approval')!;
      final delivery = productionSectionById('to_cut')!;
      final receipt = productionSectionById('from_cut')!;

      expect(approval.needsWorker, isFalse);
      expect(delivery.needsWorker, isTrue);
      expect(delivery.filtersByWorker, isFalse);
      expect(receipt.needsWorker, isTrue);
      expect(receipt.filtersByWorker, isTrue);
      expect(receipt.needsDate, isTrue);
    });
  });
}
