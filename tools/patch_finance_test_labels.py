# -*- coding: utf-8 -*-
"""Fix label assertions: FinanceTotalsStrip renders «label:» so match by substring (scratch)."""
import io

PATH = 'test/features/finance/finance_screens_test.dart'
text = io.open(PATH, encoding='utf-8').read()
text = text.replace("find.text('متوازن')", "find.textContaining('متوازن')")
text = text.replace("find.text('إجمالي المدين')", "find.textContaining('إجمالي المدين')")
io.open(PATH, 'w', encoding='utf-8', newline='').write(text)
print('patched')
