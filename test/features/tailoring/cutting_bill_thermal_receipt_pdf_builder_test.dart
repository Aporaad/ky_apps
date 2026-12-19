import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_detail_model.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_thermal_receipt_pdf_builder.dart';

const _letterhead = ReportLetterheadInfo(
  companyName: 'الكبودي للخياطة الرجالية',
  address: 'صنعاء',
  phone: '780154000',
  website: '',
);

CuttingBillDetail _detail({bool withPayment = true}) {
  return CuttingBillDetail.fromJson({
    'header': {
      'bill_no': 12345,
      'year': 2026,
      'manual_bill_no': 777,
      'date': '2026-12-18 10:30:00',
      'raw_date': '2026-12-18T10:30:00',
      'cust_name': 'عميل تجريبي',
      'bill_kind': 1,
    },
    if (withPayment)
      'payment': {'total': 24000, 'net': 24000, 'paid': 5000},
    'models': [
      {
        'seq_no': 1,
        'type_name': 'ثوب قطري',
        'beneficiary': 'أحمد',
        'pieces': [
          {'seq_no1': 1, 'price': 10000},
          {'seq_no1': 2, 'price': 5000},
        ],
      },
      {
        'seq_no': 2,
        'type_name': 'حجازي',
        'shape_name': 'ثوب',
        'beneficiary': 'سالم',
        'pieces': [
          {'seq_no1': 3, 'price': 9000},
        ],
      },
    ],
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThermalReceiptData.fromDetail', () {
    test('builds one line per model with its pieces total and count', () {
      final data = ThermalReceiptData.fromDetail(
        detail: _detail(),
        letterhead: _letterhead,
        employeeName: 'موظف تجريبي',
        printedAt: DateTime(2026, 12, 18, 11, 45),
      );

      expect(data.invoiceLabel, '777');
      expect(data.billKindName, 'عادية');
      expect(data.customerName, 'عميل تجريبي');
      expect(data.lines.length, 2);
      expect(data.lines[0].modelName, 'قطري');
      expect(data.lines[0].modelName, isNot(contains('ثوب')));
      expect(data.lines[0].beneficiary, 'أحمد');
      expect(data.lines[0].qty, 2);
      expect(data.lines[0].total, 15000);
      expect(data.lines[1].modelName, 'حجازي');
      expect(data.lines[1].qty, 1);
      expect(data.lines[1].total, 9000);
      expect(data.finalTotal, 24000);
      expect(data.employeeName, 'موظف تجريبي');
      expect(formatThermalDateTime(data.billTime), '2026-12-18 10:30');
      expect(formatThermalDateTime(data.printedAt), '2026-12-18 11:45');
    });

    test('falls back to the sum of models when payment is withheld', () {
      final data = ThermalReceiptData.fromDetail(
        detail: _detail(withPayment: false),
        letterhead: _letterhead,
      );
      expect(data.finalTotal, 24000);
      expect(data.employeeName, '—');
    });
  });

  group('ThermalReceiptData.fromDraft', () {
    test('uses the draft models and the given total', () {
      final model = TailoringModelDraft(family: 4)
        ..beneficiary = 'خالد';
      final data = ThermalReceiptData.fromDraft(
        letterhead: _letterhead,
        billNo: 99,
        year: 2026,
        manualBillNo: 55,
        billKind: 1,
        customerName: 'عميل',
        models: [model],
        modelLabel: (m) => 'موديل ${m.family}',
        total: 12000,
        employeeName: 'موظف',
      );
      expect(data.invoiceLabel, '55');
      expect(data.lines.single.modelName, 'موديل 4');
      expect(data.lines.single.beneficiary, 'خالد');
      expect(data.finalTotal, 12000);
      expect(data.billKindName, 'عادية');
    });

    test('removes the standalone word ثوب from the model label', () {
      final model = TailoringModelDraft(family: 4);
      final data = ThermalReceiptData.fromDraft(
        letterhead: _letterhead,
        billNo: 1,
        year: 2026,
        billKind: 1,
        customerName: 'عميل',
        models: [model],
        modelLabel: (m) => 'قطري ثوب',
        total: 1000,
      );
      expect(data.lines.single.modelName, 'قطري');
    });
  });

  group('buildCuttingBillThermalReceiptPdf', () {
    test('produces a non-empty PDF for 80mm and 58mm', () async {
      final data = ThermalReceiptData.fromDetail(
        detail: _detail(),
        letterhead: _letterhead,
        employeeName: 'موظف تجريبي',
      );
      final bytes80 = await buildCuttingBillThermalReceiptPdf(data: data);
      final bytes58 = await buildCuttingBillThermalReceiptPdf(
        data: data,
        size: ThermalPaperSize.mm58,
      );
      expect(kThermalReceiptDefaultSize, ThermalPaperSize.mm80);
      expect(bytes80.length, greaterThan(1000));
      expect(bytes58.length, greaterThan(1000));
      // رأس PDF المعروف / the known PDF header
      expect(String.fromCharCodes(bytes80.take(4)), '%PDF');
      expect(String.fromCharCodes(bytes58.take(4)), '%PDF');
    });

    test('builds without payment figures', () async {
      final data = ThermalReceiptData.fromDetail(
        detail: _detail(withPayment: false),
        letterhead: _letterhead,
      );
      final bytes = await buildCuttingBillThermalReceiptPdf(data: data);
      expect(bytes.length, greaterThan(1000));
    });
  });
}
