import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_form_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_invoice_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_meta_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_return_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_supplier_models.dart';

/// اختبارات نماذج المشتريات — القراءة الدفاعية والحساب المطابق للخادم
/// Purchases model tests — defensive reading and arithmetic that matches the server.
void main() {
  group('PurchaseInvoiceSummary', () {
    test('reads UPPER Oracle keys and repairs Arabic mojibake', () {
      final summary = PurchaseInvoiceSummary.fromJson({
        'BILL_NO': '199',
        'YEAR': 2026,
        'BILL_TYPE': '2',
        'DAT_ISO': '2026-10-10',
        'PROV_NAME': 'ÔÑßÉ áíæÊßÓ',
        'NET': '2387.28',
        'CUR_NO1': '3',
        'CUR_PRICE1': '140',
        'NET_BASE': '334219.20',
        'ENTRY_NO': '4260017170',
        'POSTED': true,
        'RETURN_COUNT': '0',
      });

      expect(summary.billNo, 199);
      expect(summary.year, 2026);
      expect(summary.billType, 2);
      expect(summary.isCash, isFalse);
      expect(summary.net, closeTo(2387.28, 0.001));
      expect(summary.curPrice1, 140);
      expect(summary.netBase, closeTo(334219.20, 0.01));
      expect(summary.posted, isTrue);
      expect(summary.entryNo, 4260017170);
      expect(summary.provName, isNotNull);
      expect(summary.provName, isNot(contains('Ô')));
    });

    test('lowercase keys and missing numbers never throw', () {
      final summary = PurchaseInvoiceSummary.fromJson({
        'bill_no': 7,
        'year': '2025',
        'bill_type': 1,
      });

      expect(summary.billNo, 7);
      expect(summary.year, 2025);
      expect(summary.isCash, isTrue);
      expect(summary.net, 0);
      expect(summary.date, isNull);
    });
  });

  group('PurchaseDraftTotals', () {
    PurchaseDraftLine line({
      double qty = 2,
      double price = 10,
      double rate = 0,
    }) => PurchaseDraftLine(
      sanfNo: 1,
      sanfName: 'صنف',
      sanfDno: 2,
      subName: 'فرعي',
      cap: 1,
      qty: qty,
      price: price,
      discountRate: rate,
    );

    test('total, discount, net and riyal equivalent match the server rules', () {
      final totals = PurchaseDraftTotals.of(
        [line(), line(qty: 3, price: 5, rate: 10)],
        extraDiscount: 2,
        rate: 140,
      );

      // 20 + 15 = 35، خصم سطري 1.5 + خصم رأسي 2 = 3.5، الصافي 31.5، المعادل 4410
      expect(totals.total, closeTo(35, 0.001));
      expect(totals.discount, closeTo(3.5, 0.001));
      expect(totals.net, closeTo(31.5, 0.001));
      expect(totals.netBase, closeTo(4410, 0.01));
    });

    test('a discount larger than the total is capped, never negative', () {
      final totals = PurchaseDraftTotals.of([line()], extraDiscount: 500);

      expect(totals.discount, totals.total);
      expect(totals.net, 0);
    });
  });

  group('PurchaseReturnableLine', () {
    test('caps at remaining and honours non-stock stores without availability', () {
      final line = PurchaseReturnableLine.fromJson({
        'sanf_no': 2074,
        'sanf_dno': 10203000201,
        'cap': '1',
        'purchased': '1989.4',
        'returned': '1000',
        'remaining': '989.4',
        'available': null,
        'seq_sales': '849',
      });

      expect(line.remaining, closeTo(989.4, 0.001));
      expect(line.available, isNull);
      // مخزن مستثنى: لا رصيد، فلا يُمنع الرد
      expect(line.canReturnAll, isTrue);
    });

    test('available below remaining blocks returning everything', () {
      final line = PurchaseReturnableLine.fromJson({
        'sanf_no': 1,
        'sanf_dno': 2,
        'cap': 1,
        'purchased': 50,
        'returned': 0,
        'remaining': 50,
        'available': 20,
      });

      expect(line.canReturnAll, isFalse);
    });
  });

  group('SupplierModel', () {
    test('credit balance displays positive for the supplier', () {
      final supplier = SupplierModel.fromJson({
        'prov_no': 25,
        'name': 'مورد',
        'balance': '-1500',
        'balance_type': 'credit',
        'shared_count': 2,
      });

      expect(supplier.displayBalance, 1500);
      expect(supplier.balanceLabel, 'دائن');
      expect(supplier.isShared, isTrue);
    });
  });

  group('purchase report', () {
    test('summary and documents parse, returns are flagged', () {
      final report = PurchaseReport.fromJson({
        'summary': {
          'invoice_count': 206,
          'invoice_net_base': '307346636.74',
          'return_count': 39,
          'net_base': '256137187.60',
        },
        'documents': [
          {
            'kind': 'return',
            'doc_no': '45',
            'doc_year': '2026',
            'bill_type': '2',
            'net': '400',
            'cur_price': '140',
            'net_base': '56000',
          },
        ],
      });

      expect(report.summary.invoiceCount, 206);
      expect(report.summary.netBase, closeTo(256137187.60, 0.01));
      expect(report.documents.single.isReturn, isTrue);
      expect(report.documents.single.netBase, closeTo(56000, 0.01));
    });
  });

  group('PurchaseReturnSummary', () {
    test('links back to its invoice', () {
      final summary = PurchaseReturnSummary.fromJson({
        'return_no': 45,
        'year': 2026,
        'bill_no': 181,
        'bill_year': 2026,
        'bill_type': 2,
        'net': 400,
      });

      expect(summary.invoiceKey?.billNo, 181);
      expect(summary.invoiceKey?.year, 2026);
      expect(summary.typeLabel, 'آجلة');
    });
  });
}
