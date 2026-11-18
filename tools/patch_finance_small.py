# -*- coding: utf-8 -*-
"""Small final fixes: async value access and a redundant interpolation (scratch patch tool)."""
import io

for path in (
    'lib/features/finance/presentation/screens/entry_view_screen.dart',
    'lib/features/finance/presentation/screens/voucher_view_screen.dart',
):
    text = io.open(path, encoding='utf-8').read()
    text = text.replace('detail.valueOrNull', 'detail.asData?.value')
    io.open(path, 'w', encoding='utf-8', newline='').write(text)

path = 'lib/features/finance/presentation/utils/finance_list_pdf_builder.dart'
text = io.open(path, encoding='utf-8').read()
old = "('عدد السجلات', '${totals.count}')"
new = "('عدد السجلات', totals.count)"
count = text.count(old)
text = text.replace(old, new)
io.open(path, 'w', encoding='utf-8', newline='').write(text)
print('replaced', count)
