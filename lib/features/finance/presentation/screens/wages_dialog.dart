import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../workers/data/models/worker_model.dart';
import '../../../workers/data/models/worker_work_report_model.dart'
    show WorkReportType;
import '../../../workers/presentation/screens/worker_group_work_report_screen.dart';

/// طلب فتح كشف أجور: المجموعة ونوع الكشف والفترة
/// A wage-report request: the group, the report kind and the period.
typedef WagesRequest = ({
  WorkerType group,
  WorkReportType type,
  DateTime from,
  DateTime to,
});

/// نافذة احتساب الأجور: فترة ومجموعة، ثم أحد الكشوف الثلاثة (المرحَّل/الغير مرحَّل/الغير منجز)
/// The wages dialog: a period and a group, then one of the three reports
/// (posted / unposted / not-done).
///
/// ── الفترة الافتراضية اليوم: احتساب الأجور يبدأ من يوم العمل لا من أسبوع ماضٍ.
/// ── The default period is today: wage calculation starts from the working day, not a past week.
///
/// ── الزر «احتساب الأجور» يبقى بمظهره العادي وتعامله فارغ بطلب المستخدم: لا تلميح ولا شارة
///    ولا رسالة. الكشفان هما ما يفتح فعلاً.
/// ── The «احتساب الأجور» button keeps its normal look with an empty handler, as the user asked:
///    no tooltip, no badge, no message. The two report buttons are what actually open.
Future<void> showWagesDialog(BuildContext context) async {
  final request = await showDialog<WagesRequest>(
    context: context,
    builder: (_) => const _WagesDialog(),
  );
  if (request == null || !context.mounted) return;

  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder:
          (_) => WorkerGroupWorkReportScreen(
            initialGroup: request.group,
            initialType: request.type,
            initialFrom: request.from,
            initialTo: request.to,
          ),
    ),
  );
}

class _WagesDialog extends StatefulWidget {
  const _WagesDialog();

  @override
  State<_WagesDialog> createState() => _WagesDialogState();
}

class _WagesDialogState extends State<_WagesDialog> {
  WorkerType _group = WorkerType.cutter;
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, now.day);
    _to = _from;
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2000),
      lastDate: DateTime(2040),
      helpText: isFrom ? 'بداية الفترة' : 'نهاية الفترة',
      cancelText: 'إلغاء',
      confirmText: 'تحديد',
    );
    if (picked != null && mounted) {
      setState(() => isFrom ? _from = picked : _to = picked);
    }
  }

  String _fmt(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  void _open(WorkReportType type) {
    if (_from.isAfter(_to)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بداية الفترة تتجاوز نهايتها')),
      );
      return;
    }
    Navigator.pop<WagesRequest>(context, (
      group: _group,
      type: type,
      from: _from,
      to: _to,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('احتساب الأجور'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'المجموعة',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        SegmentedButton<WorkerType>(
          segments: const [
            ButtonSegment(value: WorkerType.cutter, label: Text('القصاصون')),
            ButtonSegment(value: WorkerType.tailor, label: Text('الخياطون')),
          ],
          selected: {_group},
          onSelectionChanged: (value) => setState(() => _group = value.first),
        ),
        const SizedBox(height: 14),
        Text(
          'الفترة',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickDate(true),
              icon: const Icon(Icons.event_outlined, size: 18),
              label: Text('من: ${_fmt(_from)}'),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickDate(false),
              icon: const Icon(Icons.event_outlined, size: 18),
              label: Text('إلى: ${_fmt(_to)}'),
            ),
          ],
        ),
      ],
    ),
    actions: [
      // المظهر عادي والتعلّم فارغ كما طلب المستخدم تماماً — لا تلميح ولا رسالة
      // Normal look with an empty handler exactly as the user asked — no tooltip, no message.
      FilledButton(
        onPressed: () {},
        child: const Text('احتساب الأجور'),
      ),
      OutlinedButton(
        onPressed: () => _open(WorkReportType.posted),
        child: const Text('عرض المرحل'),
      ),
      OutlinedButton(
        onPressed: () => _open(WorkReportType.unposted),
        child: const Text('عرض الغير مرحل'),
      ),
      OutlinedButton(
        onPressed: () => _open(WorkReportType.undone),
        child: const Text('عرض الغير منجز'),
      ),
    ],
  );
}
