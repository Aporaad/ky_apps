# -*- coding: utf-8 -*-
"""Tightens the design widths so the ten-column table stays legible on a phone (scratch tool)."""
import io

PATH = 'lib/features/finance/presentation/utils/finance_document_tables.dart'
text = io.open(PATH, encoding='utf-8').read()

pairs = [
    ("'رقم الحساب', width: 72", "'رقم الحساب', width: 64"),
    ("'اسم الحساب', width: 150", "'اسم الحساب', width: 132"),
    ("'العملة', width: 58", "'العملة', width: 50"),
    ("'مدين', width: 78", "'مدين', width: 70"),
    ("'دائن', width: 78", "'دائن', width: 70"),
    ("'سعر الصرف', width: 60", "'سعر الصرف', width: 52"),
    ("'مدين محلي', width: 78", "'مدين محلي', width: 70"),
    ("'دائن محلي', width: 78", "'دائن محلي', width: 70"),
    ("'البيان الفرعي', width: 125", "'البيان الفرعي', width: 104"),
    ("'العميل', width: 85", "'العميل', width: 74"),
    ("'المبلغ', width: 90", "'المبلغ', width: 80"),
]

for old, new in pairs:
    if old not in text:
        raise SystemExit('missing %r' % old)
    text = text.replace(old, new)

io.open(PATH, 'w', encoding='utf-8').write(text)
print('widths tightened')
