import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_invoice_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_meta_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_return_models.dart';
import 'package:ky_apps/features/purchases/data/models/purchase_supplier_models.dart';
import 'package:ky_apps/features/purchases/presentation/providers/purchases_providers.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_excel_builder.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_invoice_pdf_builder.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_report_pdf_builder.dart';
import 'package:ky_apps/features/purchases/presentation/utils/purchase_return_pdf_builder.dart';
import 'package:ky_apps/features/purchases/presentation/utils/supplier_statement_pdf_builder.dart';
import 'package:ky_apps/features/purchases/presentation/widgets/purchase_document_sheet.dart';

/// اختبارات مخرجات المشتريات: PDF وXLSX تُبنى فعلاً ولا تعود فارغة
/// Purchases output tests: the PDF and XLSX really build and never come back empty.
///
/// ── الفحص هنا بنيوي: بايتات PDF تبدأ بـ`%PDF`، وملف Excel يبدأ بـ`PK` (حاوية ZIP).
///    أي كسر في المولّد (خط مفقود، جدول بلا أعمدة، NaN في تحويل) يُسقط البناء هنا قبل الإصدار.
/// ── The check is structural: PDF bytes start with %PDF and an XLSX is a ZIP (`PK`). Any break in
///    a builder (missing font, columnless table, a NaN transform) fails here before release.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const letterhead = ReportLetterheadInfo(
    companyName: 'الكبودي للخياطة الرجالية',
    address: 'الجرحف - شارع بيت الشايف',
    phone: '780154000',
    website: 'alkabodi.com',
    companyNameEn: "ALKABODI FOR MEN's TAILORING",
  );

  PurchaseInvoiceLine line({double qty = 2, double price = 10}) => PurchaseInvoiceLine(
    seq: 849,
    sanfNo: 2074,
    sanfName: 'ليبل رقبة',
    sanfDno: 10203000201,
    subName: 'ليبل رقبة-11',
    barcode: '10203000201',
    unitName: 'حبة',
    qty: qty,
    cap: 1,
    pcs: qty,
    price: price,
    total: qty * price,
    discountRate: 0,
    discount: 0,
    stkCost: price * 140,
    stkTot: qty * price * 140,
    category: '0',
    styleNo: 10203,
    colorNo: 0,
  );

  PurchaseInvoiceDetail invoice() => PurchaseInvoiceDetail(
    billNo: 199,
    year: 2026,
    billType: 2,
    date: DateTime(2026, 10, 10),
    manualBillNo: 303,
    provBill: '303',
    provNo: null,
    provName: 'شركة ليوتكس للتجارة',
    storeNo: 1,
    storeName: 'المحل الرئيسي',
    storeIsStock: true,
    accNo: 12410001,
    accName: 'مخزون البضاعة',
    accNo1: 25130011,
    accName1: 'شركة ليوتكس للتجارة',
    curNo1: 3,
    curPrice1: 140,
    total: 20,
    discount: 0,
    net: 20,
    netBase: 2800,
    entryNo: 4260017170,
    posted: true,
    details: 'فاتورة مشتريات آجل رقم 199',
    createdByName: 'علي الشرفي',
    updatedByName: null,
    lines: [line()],
    returns: const [],
  );

  test('invoice PDF builds and starts with the PDF signature', () async {
    final bytes = await buildPurchaseInvoicePdf(
      letterhead: letterhead,
      detail: invoice(),
      printedBy: 'المحاسب',
    );

    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('return PDF builds with its source invoice reference', () async {
    final bytes = await buildPurchaseReturnPdf(
      letterhead: letterhead,
      detail: PurchaseReturnDetail(
        returnNo: 45,
        year: 2026,
        billNo: 181,
        billYear: 2026,
        billType: 2,
        date: DateTime(2026, 10, 20),
        provName: 'شركة ليوتكس للتجارة',
        storeNo: 1,
        accNo: 25130011,
        accNo1: 12410001,
        curNo: 3,
        curPrice: 140,
        total: 20,
        discount: 0,
        net: 20,
        netBase: 2800,
        entryNo: 5260006393,
        posted: true,
        details: 'مردود مشتريات آجلة رقم 45',
        createdByName: 'علي الشرفي',
        lines: const [
          PurchaseReturnLine(
            seq: 1,
            sanfNo: 2074,
            sanfName: 'ليبل رقبة',
            sanfDno: 10203000201,
            subName: 'ليبل رقبة-11',
            cap: 1,
            qty: 2,
            pcs: 2,
            price: 10,
            total: 20,
            discountRate: 0,
            discount: 0,
            stkCost: 1400,
            seqSales: 849,
          ),
        ],
      ),
    );

    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('supplier statement PDF builds even with a shared account', () async {
    final bytes = await buildSupplierStatementPdf(
      letterhead: letterhead,
      statement: SupplierStatement(
        supplier: const SupplierModel(
          provNo: 25,
          name: 'شركة ليوتكس للتجارة',
          accNo: 25130011,
          curNo: 3,
          address: null,
          phone1: null,
          phone2: null,
          postbox: null,
          email: null,
          fax: null,
          balance: -1500,
          balanceType: 'credit',
          billCount: 8,
          billNet: 94213.89,
          returnCount: 0,
          lastBuy: null,
          sharedCount: 1,
          stats: null,
          recentDocuments: [],
        ),
        accNo: 25130011,
        curNo: 3,
        sharedAccount: true,
        openingBalance: 0,
        totalDebit: 500,
        totalCredit: 2000,
        closingBalance: -1500,
        rows: const [
          SupplierStatementRow(
            entryNo: 4260017170,
            date: '10/10/2026',
            typeName: 'توريد مخزني',
            details: 'فاتورة مشتريات آجل رقم 199',
            debit: 0,
            credit: 2000,
            balance: -2000,
          ),
        ],
      ),
    );

    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('report PDF and XLSX build from the same payload', () async {
    final report = PurchaseReport(
      summary: const PurchaseReportSummary(
        invoiceCount: 206,
        invoiceTotal: 111283974.12,
        invoiceNet: 111281784.81,
        invoiceNetBase: 307346636.74,
        returnCount: 39,
        returnNet: 38438779.04,
        returnNetBase: 51209449.14,
        net: 72843005.77,
        netBase: 256137187.60,
        averageInvoice: 1491973.96,
      ),
      monthly: const [
        PurchaseMonthlyPoint(
          month: '2026-01',
          invoiceCount: 22,
          invoiceBase: 42912055.9,
          returnCount: 8,
          returnBase: 13616176.2,
          netBase: 29295879.7,
        ),
      ],
      suppliers: const [
        PurchaseSupplierSlice(
          accNo: 25130011,
          name: 'شركة ليوتكس للتجارة',
          invoiceCount: 8,
          invoiceBase: 94213.89,
          returnCount: 1,
          returnBase: 56000,
          netBase: 38213.89,
        ),
      ],
      types: const [
        PurchaseTypeSlice(
          billType: 2,
          invoiceCount: 200,
          invoiceBase: 300000000,
          returnCount: 39,
          returnBase: 50000000,
        ),
      ],
      currencies: const [
        PurchaseCurrencySlice(
          curNo: 3,
          invoiceCount: 150,
          invoiceAmount: 2000000,
          invoiceBase: 280000000,
          returnCount: 30,
          returnAmount: 400000,
          returnBase: 56000000,
        ),
      ],
      topItems: const [
        PurchaseTopItem(
          sanfNo: 2074,
          name: 'ليبل رقبة',
          purchasedQty: 1989.4,
          purchasedBase: 334219.2,
          returnedQty: 0,
          returnedBase: 0,
          netQty: 1989.4,
          netBase: 334219.2,
        ),
      ],
      documents: const [
        PurchaseReportDocument(
          kind: 'invoice',
          docNo: 199,
          docYear: 2026,
          billType: 2,
          date: '2026-10-10',
          provName: 'شركة ليوتكس للتجارة',
          curNo: 3,
          curPrice: 140,
          total: 2387.28,
          discount: 0,
          net: 2387.28,
          netBase: 334219.2,
          entryNo: 4260017170,
          manualNo: 303,
          linkNo: null,
          linkYear: null,
          details: null,
        ),
      ],
    );

    final pdf = await buildPurchaseReportPdf(
      letterhead: letterhead,
      report: report,
      params: const PurchaseReportParams(),
    );

    expect(String.fromCharCodes(pdf.take(4)), '%PDF');

    final xlsx = buildPurchaseReportExcel(
      report: report,
      params: const PurchaseReportParams(),
    );

    expect(xlsx.length, greaterThan(1000));
    // حاوية ZIP التي تحمل أوراق XLSX / the ZIP container carrying the XLSX sheets.
    expect(xlsx[0], 0x50);
    expect(xlsx[1], 0x4B);
  });

  testWidgets('the document sheet fits 360 px with all seven columns', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PurchaseDocumentSheet(
              letterhead: letterhead,
              title: 'فاتورة مشتريات رقم 199 / 2026',
              compact: true,
              metaChips: const ['التاريخ: 10/10/2026', 'النوع: آجل'],
              children: [
                const PurchaseInfoGrid(
                  compact: true,
                  items: [
                    PurchaseInfoItem('رقم الفاتورة', '199 / 2026', emphasize: true),
                    PurchaseInfoItem('الرقم اليدوي', '303'),
                    PurchaseInfoItem('فاتورة المورد', '303'),
                    PurchaseInfoItem('المورد', 'شركة ليوتكس للتجارة', emphasize: true),
                    PurchaseInfoItem('المخزن', 'المحل الرئيسي'),
                    PurchaseInfoItem('نوع السداد', 'آجل'),
                  ],
                ),
                const SizedBox(height: 8),
                const PurchaseFixedTable(
                  compact: true,
                  columns: [
                    PurchaseSheetColumn('الصنف', 30),
                    PurchaseSheetColumn('الصنف الفرعي', 26),
                    PurchaseSheetColumn('الكمية', 11, numeric: true),
                    PurchaseSheetColumn('السعر', 12, numeric: true),
                    PurchaseSheetColumn('الخصم', 10, numeric: true),
                    PurchaseSheetColumn('الإجمالي', 15, numeric: true),
                    PurchaseSheetColumn('المعادل', 15, numeric: true),
                  ],
                  rows: [
                    ['ليبل رقبة', 'ليبل رقبة-11', '1989.4', '1.2', '0', '2387.28', '334219.2'],
                  ],
                ),
                const SizedBox(height: 8),
                const PurchaseTotalsBar(
                  compact: true,
                  items: [
                    ('الإجمالي', '2,387.28', false),
                    ('الصافي', '2,387.28', true),
                    ('معادل الريال', '334,219.20', true),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // لا استثناء تخطيط: الجدول بأعمدةه السبعة يدخل عرض 360 بلا تمرير جانبي
    // No layout exception: all seven columns fit 360 px without horizontal scrolling.
    expect(tester.takeException(), isNull);
  });
}
