import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_detail_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_report_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_return_model.dart';
import 'package:ky_apps/features/sales/presentation/providers/sales_providers.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_invoice_pdf_builder.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_report_excel_builder.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_report_pdf_builder.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_return_pdf_builder.dart';

/// اختبارات توليد ملفات المبيعات — نتحقّق من الرأس المبدئي فقط، بلا تحويل الصور.
/// Sales file-generation tests — assert the PDF header / XLSX bytes, no rasterizing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const letterhead = ReportLetterheadInfo(
    companyName: 'الكبودي للخياطة الرجالية',
    address: 'الجهيف',
    phone: '780154000',
    website: 'wwww.alkaboudy.com',
  );

  final invoice = SalesInvoiceDetail.fromJson(const {
    'bill_no': 13063,
    'year': 2024,
    'manual_bill_no': 24731,
    'date': '2024-05-29',
    'cust_name': 'مبيعات نقدية',
    'payment_method': '1-تحويل داخلي',
    'cur_name': 'يمني',
    'total': 250,
    'net': 250,
    'amount_paid': 100,
    'remaining': 150,
    'payment_status': 'partial',
    'details': [
      {'seq': 1, 'sanf_name': 'قماش', 'qty': 2, 'price': 125, 'total': 250},
    ],
  });

  final returnDetail = SalesReturnDetail.fromJson(const {
    'return_no': 343,
    'year': 2026,
    'bill_no': 21382,
    'bill_year': 2026,
    'date': '2026-10-27',
    'cust_name': 'زبون',
    'net': 10000,
    'total': 11250,
    'discount': 1250,
    'details': [
      {'seq': 1, 'sanf_name': 'صنف', 'qty': 1, 'total': 10000},
    ],
  });

  final report = SalesReport.fromJson(const {
    'summary': {
      'bills_count': 2,
      'returns_count': 1,
      'net': 500,
      'remaining': 150,
    },
    'by_status': [
      {'status': 'paid', 'count': 1, 'amount': 350},
    ],
    'by_month': [
      {'month': '2024-05', 'count': 2, 'amount': 500},
    ],
    'top_items': [
      {'sanf_name': 'قماش', 'amount': 500, 'qty': 4},
    ],
    'rows': [
      {
        'bill_no': 1,
        'year': 2024,
        'cust_name': 'زبون',
        'net': 500,
        'remaining': 150,
      },
    ],
  });

  void expectPdf(List<int> bytes) {
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(500));
  }

  test('the invoice PDF builds with a valid header', () async {
    final Uint8List bytes = await buildSalesInvoicePdf(
      letterhead: letterhead,
      detail: invoice,
    );
    expectPdf(bytes);
  });

  test('the return PDF builds with a valid header', () async {
    final Uint8List bytes = await buildSalesReturnPdf(
      letterhead: letterhead,
      detail: returnDetail,
    );
    expectPdf(bytes);
  });

  test('the report PDF builds with a valid header', () async {
    final Uint8List bytes = await buildSalesReportPdf(
      letterhead: letterhead,
      report: report,
      params: const SalesReportParams(fromDate: null, toDate: null),
    );
    expectPdf(bytes);
  });

  test('the report Excel export builds non-empty bytes', () {
    final bytes = buildSalesReportExcel(
      report: report,
      params: SalesReportParams(fromDate: DateTime(2024, 1, 1)),
    );
    // XLSX is a zip container — it starts with the PK signature.
    expect(bytes.first, 0x50); // 'P'
    expect(bytes[1], 0x4B); // 'K'
    expect(bytes.length, greaterThan(100));
  });
}
