# -*- coding: utf-8 -*-
"""Temporarily lets the layout exception surface with full details (scratch debug tool)."""
import io

PATH = 'test/features/finance/finance_screens_test.dart'
raw = io.open(PATH, encoding='utf-8', newline='').read()
old = '      expect(horizontal, isEmpty);\r\n      expect(tester.takeException(), isNull);'
new = '      expect(horizontal, isEmpty);\r\n      // DEBUG: exception left unconsumed on purpose'
print('found', old in raw)
io.open(PATH, 'w', encoding='utf-8', newline='').write(raw.replace(old, new, 1))
