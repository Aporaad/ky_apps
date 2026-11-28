# -*- coding: utf-8 -*-
"""Fixes RTL alignment: TextAlign.end resolves to the LEFT under RTL."""
import io

PATH = 'lib/features/finance/presentation/widgets/finance_document_view_parts.dart'
text = io.open(PATH, encoding='utf-8').read()

pairs = [
    # identity strip
    ('        textAlign: TextAlign.end,\n        softWrap: true,',
     '        textAlign: TextAlign.right,\n        softWrap: true,'),
    # field value
    ('      textAlign: TextAlign.end,\n      textDirection: TextDirection.rtl,',
     '      textAlign: TextAlign.right,\n      textDirection: TextDirection.rtl,'),
    # field caption
    ("        Text(field.label, style: _labelStyle, textAlign: TextAlign.end),",
     "        Text(field.label, style: _labelStyle, textAlign: TextAlign.right),"),
    # audit line
    ('        softWrap: true,\n        textAlign: TextAlign.end,\n        textDirection: TextDirection.rtl,',
     '        softWrap: true,\n        textAlign: TextAlign.right,\n        textDirection: TextDirection.rtl,'),
    # full-line value: alignment of the scaled box must be the START (right in RTL)
    ('              alignment: AlignmentDirectional.centerEnd,\n              child: text,',
     '              alignment: AlignmentDirectional.centerStart,\n              child: text,'),
    # summary amount group
    ('            alignment: AlignmentDirectional.centerEnd,\n            child: Row(\n              mainAxisSize: MainAxisSize.min,',
     '            alignment: AlignmentDirectional.centerStart,\n            child: Row(\n              mainAxisSize: MainAxisSize.min,'),
    # summary words
    ('            alignment: AlignmentDirectional.centerEnd,\n            child: Text(\n              summary.words',
     '            alignment: AlignmentDirectional.centerStart,\n            child: Text(\n              summary.words'),
]

for old, new in pairs:
    if old not in text:
        raise SystemExit('missing anchor: %r' % old[:60])
    text = text.replace(old, new, 1)

io.open(PATH, 'w', encoding='utf-8').write(text)
print('rtl alignment fixed in view parts')
