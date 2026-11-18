# -*- coding: utf-8 -*-
"""Renames the colliding `key` field on the two finance view screens (scratch patch tool)."""
import io


def patch(path, pairs):
    with io.open(path, 'r', encoding='utf-8', newline='') as handle:
        text = handle.read()
    for old, new in pairs:
        if old not in text:
            raise SystemExit('%s: missing %r' % (path, old))
        text = text.replace(old, new)
    with io.open(path, 'w', encoding='utf-8', newline='') as handle:
        handle.write(text)
    print('patched', path)


patch(
    'lib/features/finance/presentation/screens/entry_view_screen.dart',
    [
        ('  final EntryKey key;\n  const EntryViewScreen({super.key, required this.key});',
         '  final EntryKey entryKey;\n  const EntryViewScreen({super.key, required this.entryKey});'),
        ('widget.key', 'widget.entryKey'),
    ],
)

patch(
    'lib/features/finance/presentation/screens/voucher_view_screen.dart',
    [
        ('  final VoucherKey key;\n  final FinanceDocumentTemplate initialTemplate;\n  const VoucherViewScreen({\n    super.key,\n    required this.key,',
         '  final VoucherKey voucherKey;\n  final FinanceDocumentTemplate initialTemplate;\n  const VoucherViewScreen({\n    super.key,\n    required this.voucherKey,'),
        ('widget.key', 'widget.voucherKey'),
    ],
)

patch(
    'lib/features/finance/presentation/screens/finance_links.dart',
    [
        ('EntryViewScreen(key: key)', 'EntryViewScreen(entryKey: key)'),
        ('VoucherViewScreen(key: key)', 'VoucherViewScreen(voucherKey: key)'),
    ],
)

patch(
    'lib/features/finance/presentation/screens/finance_search_dialog.dart',
    [
        ('EntryViewScreen(key: result.entryKey)', 'EntryViewScreen(entryKey: result.entryKey)'),
        ('VoucherViewScreen(key: voucher)', 'VoucherViewScreen(voucherKey: voucher)'),
    ],
)

print('done')
