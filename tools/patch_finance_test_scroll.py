# -*- coding: utf-8 -*-
"""The form is a lazy ListView: scroll the save button into existence before tapping (scratch)."""
import io

PATH = 'test/features/finance/finance_screens_test.dart'
text = io.open(PATH, encoding='utf-8').read()

old_one = """      await tester.tap(find.text('حفظ القيد'));
      await tester.pumpAndSettle();

      expect(find.textContaining('القيد غير متوازن'), findsOneWidget);"""
new_one = """      await tester.scrollUntilVisible(
        find.text('حفظ القيد'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('حفظ القيد'));
      await tester.pumpAndSettle();

      expect(find.textContaining('القيد غير متوازن'), findsOneWidget);"""

old_two = """      await tester.pumpAndSettle();
      expect(find.textContaining('متوازن'), findsOneWidget);

      await tester.tap(find.text('حفظ القيد'));"""
new_two = """      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('متوازن'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('متوازن'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('حفظ القيد'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('حفظ القيد'));"""

for old, new, label in ((old_one, new_one, 'unbalanced'), (old_two, new_two, 'balanced')):
    if old not in text:
        raise SystemExit('missing ' + label)
    text = text.replace(old, new, 1)

io.open(PATH, 'w', encoding='utf-8', newline='').write(text)
print('patched')
