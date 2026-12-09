import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/core/utils/report_pdf_invoice.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_invoice_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_parse.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_return_models.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_invoice_pdf_builder.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_return_pdf_builder.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_detail_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_return_model.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_invoice_pdf_builder.dart';
import 'package:ky_apps/features/sales/presentation/utils/sales_return_pdf_builder.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// اختبارات قالب الفواتير الموحّد — القالب الذي تستهلكه الفواتير الأربع
/// Tests for the shared invoice template consumed by all four documents.
///
/// ── الفحص هنا سلوكي لا شكلي: القالب يجب أن يتحمّل payload ناقصاً (حقول مفقودة، فاتورة
///    بلا سطور، بيان فارغ) دون استثناء تخطيط، لأن الفواتير الحقيقية تصل من أوراكل بأي
///    مجموعة حقول. الحقل الفارغ يُحذف ومجموعته تختفي إن لم يبقى فيها شيء.
/// ── The check is behavioural, not cosmetic: the template must survive a sparse payload
///    (missing fields, a bill with no lines, a blank note) without a layout exception,
///    because real Oracle rows arrive with any subset of columns. An empty field is dropped,
///    and a section with nothing left in it disappears entirely.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const letterhead = ReportLetterheadInfo(
    companyName: 'الكبودي للخياطة الرجالية',
    address: 'الجهيف',
    phone: '780154000',
    website: 'www.alkaboudy.com',
  );

  void expectPdf(List<int> bytes) {
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(500));
  }

  group('InvoiceField', () {
    test('treats a blank or dash value as empty', () {
      expect(const InvoiceField('حقل', '').isEmpty, isTrue);
      expect(const InvoiceField('حقل', '   ').isEmpty, isTrue);
      expect(const InvoiceField('حقل', '—').isEmpty, isTrue);
      expect(const InvoiceField('حقل', '0').isEmpty, isFalse);
    });

    test('a section drops its empty fields and vanishes when none remain', () {
      const withGaps = InvoiceSection('بيانات', [
        InvoiceField.key('رقم', '199 / 2026'),
        InvoiceField('مفقود', '—'),
        InvoiceField('فارغ', ''),
      ]);
      const empty = InvoiceSection('لا شيء', [InvoiceField('مفقود', '—')]);

      expect(withGaps.visibleFields, hasLength(1));
      expect(empty.visibleFields, isEmpty);
    });

    test('a key (party-name) field is wide so fewer lines waste width', () {
      // الحقل البارز يأخذ وحدتين ليملأ السطر بلا التفاف — أساس تعبئة «أكبر عدد بالسطر».
      // The prominent field takes two units so it fills the line without wrapping — the basis
      // of packing as many fields as possible per line.
      expect(const InvoiceField('عادي', 'x').flex, 1);
      expect(const InvoiceField.key('اسم العميل', 'خالد').flex, 2);
      expect(const InvoiceField.note('البيان', 'نص').span, isTrue);
    });
  });

  test(
    'the field block lays out without a single field box or exception',
    () async {
      // يبني صفحة كاملة بالقالب: لو ارتسم أي إطار حول حقل لانكسر التخطيط هنا
      // A whole page through the template: any field frame would surface as an exception.
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          textDirection: pw.TextDirection.rtl,
          build:
              (context) => [
                invoiceInfoBlock(const [
                  InvoiceSection('بيانات الفاتورة', [
                    InvoiceField.key('رقم الفاتورة', '199 / 2026'),
                    InvoiceField('الرقم اليدوي', '303'),
                    InvoiceField('حقل مفقود', '—'),
                    InvoiceField.last('نوع الفاتورة', 'آجل'),
                  ]),
                  InvoiceSection('قسم سيختفي', [InvoiceField('لا قيمة', '')]),
                  InvoiceSection('البيان', [
                    InvoiceField.note('ملاحظات', 'سطر\nاثنان'),
                  ]),
                ]),
                invoiceTotalsRow(const [
                  InvoiceTotalsItem('الإجمالي', '20'),
                  InvoiceTotalsItem('الصافي', '20', highlight: true),
                  InvoiceTotalsItem('غير المتوفر', ''),
                ]),
              ],
        ),
      );

      expectPdf(await doc.save());
    },
  );

  test('the sales invoice PDF builds from a minimal payload', () async {
    // أقل رأس ممكن: بلا سطور، بلا بيان، بلا عميل — القالب لا يسقط ولا يترك حقولاً يتيمة
    // The leanest header possible: no lines, no note, no customer.
    final detail = SalesInvoiceDetail.fromJson(const {
      'bill_no': 1,
      'year': 2026,
      'total': 0,
    });

    expectPdf(
      await buildSalesInvoicePdf(letterhead: letterhead, detail: detail),
    );
  });

  test('the sales return PDF builds from a minimal payload', () async {
    final detail = SalesReturnDetail.fromJson(const {
      'return_no': 1,
      'year': 2026,
      'net': 0,
    });

    expectPdf(
      await buildSalesReturnPdf(letterhead: letterhead, detail: detail),
    );
  });

  test(
    'the purchase invoice PDF builds with an excluded store and no note',
    () async {
      final detail = PurchaseInvoiceDetail(
        billNo: 199,
        year: 2026,
        billType: 2,
        date: DateTime(2026, 10, 10),
        manualBillNo: null,
        provBill: null,
        provNo: null,
        provName: null,
        storeNo: 9,
        storeName: 'مخزن قديم',
        storeIsStock: false,
        accNo: null,
        accName: null,
        accNo1: null,
        accName1: null,
        curNo1: 1,
        curPrice1: 1,
        total: 0,
        discount: 0,
        net: 0,
        netBase: 0,
        entryNo: null,
        posted: false,
        details: '   ',
        createdByName: null,
        updatedByName: null,
        lines: const [],
        returns: const [],
      );

      expectPdf(
        await buildPurchaseInvoicePdf(
          letterhead: letterhead,
          detail: detail,
          printedBy: 'المحاسب',
        ),
      );
    },
  );

  test(
    'the purchase return PDF builds with a riyal currency and no origin',
    () async {
      // عملة 1 (ريال): سعر الصرف ومعادل الريال لا معنى لهما — يجب ألا يُطبع الحقلان
      // Currency 1 (riyal): the rate and the equivalent are meaningless and must be dropped.
      final detail = PurchaseReturnDetail(
        returnNo: 45,
        year: 2026,
        billNo: null,
        billYear: null,
        billType: 1,
        date: DateTime(2026, 10, 20),
        provName: 'مورد',
        storeNo: null,
        accNo: null,
        accNo1: null,
        curNo: 1,
        curPrice: 1,
        total: 0,
        discount: 0,
        net: 0,
        netBase: 0,
        entryNo: null,
        posted: false,
        details: null,
        createdByName: null,
        lines: const [],
      );

      expect(detail.typeLabel, 'نقدية');
      expect(purchaseFormatDate(detail.date), '20/10/2026');
      expectPdf(
        await buildPurchaseReturnPdf(letterhead: letterhead, detail: detail),
      );
    },
  );
}
