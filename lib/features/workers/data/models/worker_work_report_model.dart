import '../../../../core/utils/arabic_encoding_utils.dart';

// ================================================================
// نوع التقرير: المرحَّل (من جداول *_FROM_CALC)، أو الغير مرحَّل، أو الغير منجز (من *_FROM_UNCALC)
// Report type: posted (from *_FROM_CALC), or unposted / not-done (from *_FROM_UNCALC).
// المرحَّل هو الوضع الحالي والافتراضي، وعمود UN في جدول UNCALC يقسم النوعين الآخرين:
//   UN = 0   → غير مرحَّل: كمية أُنجزت ولم تُرحَّل — التاريخ على تاريخ العمل.
//   UN <> 0  → غير منجز: كمية متبقية لم تُنجز — التاريخ على DDATE.
// Posted is the current default; the UN column splits the UNCALC rows:
//   UN = 0  → unposted: finished but not posted — dated by the work date.
//   UN <> 0 → not done: remaining quantity — dated by DDATE.
// ================================================================
enum WorkReportType {
  posted('calc', 'المرحل', 'تاريخ العمل (الخياطة/القص)'),
  unposted('uncalc', 'الغير مرحل', 'تاريخ العمل (الخياطة/القص)'),
  undone('undone', 'الغير منجز', 'تاريخ المستند DDATE');

  const WorkReportType(this.apiValue, this.label, this.dateBasisLabel);

  /// القيمة المرسلة للخادم في بارامتر report_type (قائمة بيضاء على الخادم)
  /// Value sent to the API as the report_type query parameter (whitelisted server-side).
  final String apiValue;

  /// التسمية العربية المعروضة في الفلتر وشريط البيانات والـ PDF
  /// Arabic label shown in the filter, meta bar and PDF.
  final String label;

  /// عمود التاريخ الذي تُفلتر به الفترة ويُعرض في عمود «التاريخ»:
  /// تاريخ العمل للمرحَّل وغير المرحَّل، وتاريخ المستند DDATE للغير منجز
  /// (سطوره لا تحمل تاريخ عمل إطلاقاً).
  /// The date column driving the period filter and the date cell: the work date for
  /// posted/unposted, DDATE for not-done (its rows carry no work date at all).
  final String dateBasisLabel;

  /// هل الكمية المعروضة هي المتبقي (UN) وليست المنجز (POST)؟
  /// Whether the shown quantity is the remaining UN rather than the finished POST.
  bool get showsRemainingQuantity => this == WorkReportType.undone;

  /// سطر توضيحي تحت أزرار النوع يبيّن أساس الفلترة — مصدره هذا السجل وحده.
  /// The hint under the type chips stating the filter basis — declared here only.
  String get filterHint => showsRemainingQuantity
      ? 'الفلترة على $dateBasisLabel — والعدد هو الكمية المتبقية (UN)'
      : 'الفلترة على $dateBasisLabel';

  /// التحليل من قيمة الخادم (summary.report_type) مع الافتراضي المرحَّل
  /// Parses the server value (summary.report_type); anything unknown → posted.
  static WorkReportType fromApi(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'uncalc':
        return WorkReportType.unposted;
      case 'undone':
        return WorkReportType.undone;
      default:
        return WorkReportType.posted;
    }
  }
}

/// سطر واحد في كشف العمل (تاريخ | موديل | عدد | سعر | إجمالي)
/// One row of the work report — the same five columns the legacy Oracle work table prints.
class WorkerWorkRow {
  final String date;
  final String styleName;
  final double count;
  final double unitPrice;
  final double total;

  const WorkerWorkRow({
    required this.date,
    required this.styleName,
    required this.count,
    required this.unitPrice,
    required this.total,
  });

  factory WorkerWorkRow.fromJson(Map<String, dynamic> json) {
    return WorkerWorkRow(
      // قراءة مزدوجة للمفاتيح (snake_case من الـ API أو UPPERCASE من أوراكل الخام)
      date: _parseString(json['date'] ?? json['DATE'] ?? json['WORK_DATE'] ?? json['work_date']),
      // الموديل نص عربي → إصلاح الترميز إلزامي (يصل أحياناً بايتات CP1256)
      styleName: ArabicEncodingUtils.fix(
        json['style_name'] ?? json['STYLE_NAME'] ?? json['Style_Name'] ?? '',
      ),
      count: _parseDouble(json['count'] ?? json['COUNT'] ?? json['QTY'] ?? json['qty']),
      unitPrice: _parseDouble(
        json['unit_price'] ?? json['UNIT_PRICE'] ?? json['price'] ?? json['PRICE'],
      ),
      total: _parseDouble(json['total'] ?? json['TOTAL'] ?? json['amount'] ?? json['AMOUNT']),
    );
  }

  static double _parseDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static String _parseString(dynamic v) {
    if (v == null) return '';
    return v.toString().trim();
  }
}

/// كشف العمل الكامل للعامل (القصاص/الخياط) مع الترويسة والإجماليات
/// The whole work report for a worker (cutter/tailor): header identity, rows and totals.
class WorkerWorkReport {
  final int? workerId;
  final String workerName;
  final String accNo;
  final String? typeLabel; // نوع العمل (خياط/القصاص) — يوفّره endpoint الكشوفات الشخصية فقط
  // نوع الكشف: المرحَّل (الافتراضي) أو الغير مرحَّل أو الغير منجز — يعكس مصدر الخادم
  // Report type: posted (default), unposted, or not-done — mirrors the server source.
  final WorkReportType reportType;
  final String currency;
  final String fromDate;
  final String toDate;
  final List<WorkerWorkRow> rows;
  final double totalCount;
  final double totalAmount;

  const WorkerWorkReport({
    this.workerId,
    required this.workerName,
    required this.accNo,
    this.typeLabel,
    this.reportType = WorkReportType.posted,
    required this.currency,
    required this.fromDate,
    required this.toDate,
    required this.rows,
    required this.totalCount,
    required this.totalAmount,
  });

  /// يبني التقرير من استجابة الـ API الموحّدة (worker + data + summary)
  /// Builds from the unified API envelope: `worker`, `data` (rows) and `summary`.
  factory WorkerWorkReport.fromJson(Map<String, dynamic> json) {
    final worker = (json['worker'] as Map?)?.cast<String, dynamic>() ?? const {};
    final summary = (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final data = (json['data'] as List?) ?? const [];

    return WorkerWorkReport(
      workerId: _parseInt(worker['id'] ?? worker['ID']),
      workerName: ArabicEncodingUtils.fix(worker['name'] ?? ''),
      accNo: (worker['acc_no'] ?? worker['ACC_NO'] ?? '').toString(),
      typeLabel: worker['type_label'] != null
          ? ArabicEncodingUtils.fix(worker['type_label'])
          : null,
      reportType: WorkReportType.fromApi(
        (summary['report_type'] ?? summary['REPORT_TYPE'])?.toString(),
      ),
      currency: ArabicEncodingUtils.fix(
        summary['currency'] ?? 'يمني YR',
      ),
      fromDate: (summary['from_date'] ?? summary['FROM_DATE'] ?? '').toString(),
      toDate: (summary['to_date'] ?? summary['TO_DATE'] ?? '').toString(),
      rows: data
          .map((e) => WorkerWorkRow.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      totalCount: _parseDouble(summary['total_count'] ?? summary['TOTAL_COUNT']),
      totalAmount: _parseDouble(summary['total_amount'] ?? summary['TOTAL_AMOUNT']),
    );
  }

  static double _parseDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }
}
