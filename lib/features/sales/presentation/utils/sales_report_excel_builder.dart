import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models/sales_parse.dart';
import '../../data/models/sales_report_model.dart';
import '../providers/sales_providers.dart';

/// أدوات تصدير المبيعات: ملف XLSX + مشاركة بايتاته عبر مساحة التطبيق.
/// Sales export helpers: build an XLSX and share its bytes via the app documents directory.
class SalesExporter {
  SalesExporter._();

  /// اسم ملف آمن من التاريخ / a file-name-safe date stamp.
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

/// يبني ملف Excel لتقرير المبيعات: ورقة «الفواتير» بالسطور التفصيلية + ورقة «الملخّص».
/// Builds the sales-report Excel: a "invoices" sheet with the detail rows and a "summary" sheet.
List<int> buildSalesReportExcel({
  required SalesReport report,
  required SalesReportParams params,
}) {
  final excel = Excel.createExcel();

  final detail = excel['الفواتير'];
  detail.appendRow([
    TextCellValue('رقم الفاتورة'),
    TextCellValue('السنة'),
    TextCellValue('التاريخ'),
    TextCellValue('العميل'),
    TextCellValue('الإجمالي'),
    TextCellValue('الخصم'),
    TextCellValue('الصافي'),
    TextCellValue('المدفوع'),
    TextCellValue('المتبقي'),
    TextCellValue('حالة السداد'),
  ]);

  for (final row in report.rows) {
    detail.appendRow([
      TextCellValue('${row.billNo}'),
      TextCellValue('${row.year}'),
      TextCellValue(row.date ?? ''),
      TextCellValue(row.custName),
      DoubleCellValue(row.total ?? 0),
      DoubleCellValue(row.discount ?? 0),
      DoubleCellValue(row.net ?? 0),
      DoubleCellValue(row.amountPaid ?? 0),
      DoubleCellValue(row.remaining ?? 0),
      TextCellValue(row.paymentStatus?.label ?? ''),
    ]);
  }

  if (report.returnRows.isNotEmpty) {
    final returnsSheet = excel['مردود المبيعات'];
    returnsSheet.appendRow([
      TextCellValue('رقم المردود'),
      TextCellValue('السنة'),
      TextCellValue('التاريخ'),
      TextCellValue('العميل'),
      TextCellValue('الإجمالي'),
      TextCellValue('الخصم'),
      TextCellValue('الصافي'),
      TextCellValue('النوع'),
    ]);
    for (final row in report.returnRows) {
      returnsSheet.appendRow([
        TextCellValue('${row.returnNo}'),
        TextCellValue('${row.year}'),
        TextCellValue(row.date ?? ''),
        TextCellValue(row.custName),
        DoubleCellValue(row.total ?? 0),
        DoubleCellValue(row.discount ?? 0),
        DoubleCellValue(row.net ?? 0),
        TextCellValue(row.billTypeLabel),
      ]);
    }
  }

  final summary = excel['الملخّص'];
  void line(String label, String value) =>
      summary.appendRow([TextCellValue(label), TextCellValue(value)]);

  final s = report.summary;
  line('عدد الفواتير', '${s.billsCount}');
  line('عدد المردودات', '${s.returnsCount}');
  line('الإجمالي', salesNumber(s.total));
  line('الخصم', salesNumber(s.discount));
  line('الصافي', salesNumber(s.net));
  line('المدفوع', salesNumber(s.paid));
  line('المتبقي', salesNumber(s.remaining));
  line('إجمالي المردودات', salesNumber(s.returnsTotal));
  line('الصافي بعد المردودات', salesNumber(s.netAfterReturns));

  if (params.fromDate != null || params.toDate != null) {
    summary.appendRow([]);
    line(
      'الفترة',
      salesJoin(
        [
          if (params.fromDate != null) 'من ${params.fromDate}',
          if (params.toDate != null) 'إلى ${params.toDate}',
        ],
        separator: ' ',
      ),
    );
  }

  // الورقة الافتراضية «Sheet1» تبقى فارغة؛ حذفها يعتمد إصدار الحزمة، فنتركها لتفادي
  // كسر الـ API. الملف يبقى صالحاً للقراءة والأوراق العربية هي المقصودة.
  // The default "Sheet1" is left in place — removing it depends on the package version, so we
  // keep it to avoid breaking on a version-specific API. The Arabic sheets are what matter.
  return excel.save() ?? <int>[];
}
