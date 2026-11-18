# -*- coding: utf-8 -*-
"""Adds the optional opening parameters to the group-work report screen (scratch patch tool)."""
import io

PATH = 'lib/features/workers/presentation/screens/worker_group_work_report_screen.dart'

with io.open(PATH, 'r', encoding='utf-8', newline='') as handle:
    text = handle.read()

NL = '\r\n' if '\r\n' in text else '\n'

old_ctor = '  const WorkerGroupWorkReportScreen({super.key});'
new_ctor = NL.join([
    '  const WorkerGroupWorkReportScreen({',
    '    super.key,',
    '    this.initialGroup,',
    '    this.initialType,',
    '    this.initialFrom,',
    '    this.initialTo,',
    '  });',
    '',
    '  /// مجموعة البداية ونوع الكشف وفترته — تفتح الشاشة على ما اختاره المستخدم في نافذة الأجور',
    '  /// The opening group, report kind and period — the screen lands on what the wages dialog',
    '  /// chose.',
    '  ///',
    '  /// ── كلها اختيارية: بلا معاملات يبقى السلوك القديم حرفياً (قصاصون، المرحل، آخر 7 أيام).',
    '  /// ── All optional: without arguments the previous behaviour stands exactly (cutters,',
    '  ///    posted, last seven days).',
    '  final WorkerType? initialGroup;',
    '  final WorkReportType? initialType;',
    '  final DateTime? initialFrom;',
    '  final DateTime? initialTo;',
])
if old_ctor not in text:
    raise SystemExit('constructor line not found')
text = text.replace(old_ctor, new_ctor, 1)

old_super = '    super.initState();'
new_super = NL.join([
    '    super.initState();',
    '    // ما جاء من نافذة الأجور يغلب الافتراضي، والغياب يُبقي السلوك القديم',
    '    // What the wages dialog passed overrides the default; absence keeps the old behaviour.',
    '    _selectedGroup = widget.initialGroup ?? _selectedGroup;',
    '    _reportType = widget.initialType ?? _reportType;',
])
if old_super not in text:
    raise SystemExit('initState line not found')
text = text.replace(old_super, new_super, 1)

old_dates = '    _fromDate = now.subtract(const Duration(days: 6));' + NL + '    _toDate = now;'
new_dates = NL.join([
    '    _fromDate = widget.initialFrom ?? now.subtract(const Duration(days: 6));',
    '    _toDate = widget.initialTo ?? now;',
])
if old_dates not in text:
    raise SystemExit('default period block not found')
text = text.replace(old_dates, new_dates, 1)

with io.open(PATH, 'w', encoding='utf-8', newline='') as handle:
    handle.write(text)

print('patched', PATH)
