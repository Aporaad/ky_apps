import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models/purchase_meta_models.dart';
import '../../data/models/purchase_parse.dart';
import '../providers/purchases_providers.dart';

/// أدوات تصدير المشتريات: بناء XLSX ثم مشاركته من مجلد مستندات التطبيق
/// Purchases export helpers: build an XLSX then share it from the app documents directory.
class PurchaseExporter {
  PurchaseExporter._();

  /// ختم زمني آمن لاسم الملف / a file-name-safe timestamp.
  static String stamp() {
    final now = DateTime.now();
    return '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  /// مشاركة XLSX — الحزمة تبني البايتات فقط فتُكتب ثم تُشارك.
  /// Share an XLSX: the package only builds bytes, so write the file then share it.
  static Future<void> shareXlsx({
    required List<int> bytes,
    required String fileName,
    required String subject,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }
}

/// يبني ملف Excel لتقرير المشتريات: الملخص والتوزيعات والمستندات في أوراق مستقلة.
/// Builds the purchases-report workbook: summary, distributions and documents as separate sheets.
///
/// ── الأرقام تُكتب كأرقام لا كنصوص: ورقة تُقرأ بعينها لا تُجمع، والغرض من الملف أن يُجمع.
/// ── Figures are written as numbers, never text: a sheet meant for arithmetic must arrive
///    arithmetic-ready.
List<int> buildPurchaseReportExcel({
  required PurchaseReport report,
  required PurchaseReportParams params,
}) {
  final excel = Excel.createExcel();

  // ورقة الملخص / the summary sheet
  final summary = excel['الملخص'];
  summary.appendRow([TextCellValue('تقرير المشتريات'), TextCellValue('القيمة')]);
  summary.appendRow([TextCellValue('من تاريخ'), TextCellValue(_date(params.fromDate))]);
  summary.appendRow([TextCellValue('إلى تاريخ'), TextCellValue(_date(params.toDate))]);
  summary.appendRow([TextCellValue('عدد الفواتير'), IntCellValue(report.summary.invoiceCount)]);
  summary.appendRow([TextCellValue('صافي الفواتير'), DoubleCellValue(report.summary.invoiceNet)]);
  summary.appendRow([TextCellValue('عدد المردودات'), IntCellValue(report.summary.returnCount)]);
  summary.appendRow([TextCellValue('صافي المردودات'), DoubleCellValue(report.summary.returnNet)]);
  summary.appendRow([TextCellValue('الصافي'), DoubleCellValue(report.summary.net)]);
  summary.appendRow([TextCellValue('معادل الريال (صافي)'), DoubleCellValue(report.summary.netBase)]);
  summary.appendRow([TextCellValue('متوسط الفاتورة'), DoubleCellValue(report.summary.averageInvoice)]);

  // التوزيع الشهري / the monthly series
  final monthly = excel['الشهري'];
  monthly.appendRow([
    TextCellValue('الشهر'),
    TextCellValue('عدد الفواتير'),
    TextCellValue('قيمة الفواتير'),
    TextCellValue('عدد المردودات'),
    TextCellValue('قيمة المردودات'),
    TextCellValue('الصافي'),
  ]);
  for (final point in report.monthly) {
    monthly.appendRow([
      TextCellValue(point.month),
      IntCellValue(point.invoiceCount),
      DoubleCellValue(point.invoiceBase),
      IntCellValue(point.returnCount),
      DoubleCellValue(point.returnBase),
      DoubleCellValue(point.netBase),
    ]);
  }

  // الموردون / suppliers
  final suppliers = excel['الموردون'];
  suppliers.appendRow([
    TextCellValue('الحساب'),
    TextCellValue('المورد'),
    TextCellValue('عدد الفواتير'),
    TextCellValue('قيمة الفواتير'),
    TextCellValue('عدد المردودات'),
    TextCellValue('قيمة المردودات'),
    TextCellValue('الصافي'),
  ]);
  for (final supplier in report.suppliers) {
    suppliers.appendRow([
      IntCellValue(supplier.accNo),
      TextCellValue(supplier.name),
      IntCellValue(supplier.invoiceCount),
      DoubleCellValue(supplier.invoiceBase),
      IntCellValue(supplier.returnCount),
      DoubleCellValue(supplier.returnBase),
      DoubleCellValue(supplier.netBase),
    ]);
  }

  // الأنواع والعملات / types and currencies
  final types = excel['الأنواع والعملات'];
  types.appendRow([
    TextCellValue('البند'),
    TextCellValue('عدد الفواتير'),
    TextCellValue('قيمة الفواتير'),
    TextCellValue('عدد المردودات'),
    TextCellValue('قيمة المردودات'),
  ]);
  for (final type in report.types) {
    types.appendRow([
      TextCellValue('نوع السداد: ${type.label}'),
      IntCellValue(type.invoiceCount),
      DoubleCellValue(type.invoiceBase),
      IntCellValue(type.returnCount),
      DoubleCellValue(type.returnBase),
    ]);
  }
  for (final currency in report.currencies) {
    types.appendRow([
      TextCellValue('عملة ${currency.curNo}'),
      IntCellValue(currency.invoiceCount),
      DoubleCellValue(currency.invoiceBase),
      IntCellValue(currency.returnCount),
      DoubleCellValue(currency.returnBase),
    ]);
  }

  // الأصناف / top items
  final items = excel['الأصناف'];
  items.appendRow([
    TextCellValue('الصنف'),
    TextCellValue('المشترى'),
    TextCellValue('المردود'),
    TextCellValue('صافي الكمية'),
    TextCellValue('صافي القيمة'),
  ]);
  for (final item in report.topItems) {
    items.appendRow([
      TextCellValue(item.name),
      DoubleCellValue(item.purchasedQty),
      DoubleCellValue(item.returnedQty),
      DoubleCellValue(item.netQty),
      DoubleCellValue(item.netBase),
    ]);
  }

  // المستندات / documents
  final documents = excel['المستندات'];
  documents.appendRow([
    TextCellValue('النوع'),
    TextCellValue('الرقم'),
    TextCellValue('السنة'),
    TextCellValue('التاريخ'),
    TextCellValue('المورد'),
    TextCellValue('الصافي'),
    TextCellValue('المعادل'),
    TextCellValue('القيد'),
    TextCellValue('الفاتورة الأصلية'),
  ]);
  for (final document in report.documents) {
    documents.appendRow([
      TextCellValue(document.kindLabel),
      IntCellValue(document.docNo),
      IntCellValue(document.docYear),
      TextCellValue(document.date ?? ''),
      TextCellValue(document.provName ?? ''),
      DoubleCellValue(document.net),
      DoubleCellValue(document.netBase),
      TextCellValue(document.entryNo?.toString() ?? ''),
      TextCellValue(
        document.isReturn && document.linkNo != null
            ? '${document.linkNo}/${document.linkYear ?? ''}'
            : '',
      ),
    ]);
  }

  // ورقة افتراضية فارغة تُنشئها الحزمة — تُحذف كي يفتح الملف على الملخص
  // The package seeds an empty default sheet; drop it so the file opens on the summary.
  if (excel.sheets.containsKey('Sheet1')) {
    excel.delete('Sheet1');
  }

  return excel.encode() ?? <int>[];
}

String _date(DateTime? value) => value == null ? '' : purchaseIsoDate(value);
