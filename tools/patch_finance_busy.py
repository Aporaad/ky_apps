# -*- coding: utf-8 -*-
"""Holds the autoDispose mutations provider alive while a form is open (scratch patch tool)."""
import io

ENTRY = 'lib/features/finance/presentation/screens/entry_form_screen.dart'
VOUCHER = 'lib/features/finance/presentation/screens/voucher_form_screen.dart'


def patch(path, anchor, placeholder):
    text = io.open(path, encoding='utf-8').read()

    if 'final busy = _saving' in text:
        raise SystemExit('already patched: ' + path)

    # 1) the field declaration must keep its name
    text = text.replace('bool _saving = false;', placeholder, 1)

    head, tail = text.split('  Future<void> _save() async {', 1)
    head = head.replace('_saving', 'busy')
    head = head.replace(placeholder, 'bool _saving = false;', 1)

    if anchor not in head:
        raise SystemExit('missing anchor in ' + path)
    head = head.replace(
        anchor,
        anchor
        + '\n    // مزوّد الطفرات autoDispose: مراقبته هنا تُبقيه حيّاً حتى نهاية الحفظ،\n'
        + '    // وبدونها يُغلق فور القراءة فيعود الحفظ بلا نتيجة ولا رسالة.\n'
        + '    // The mutations provider is autoDispose: watching it here keeps it alive until the\n'
        + '    // save finishes; without it the provider closes right after being read and the save\n'
        + '    // returns with neither a result nor a message.\n'
        + '    final busy = _saving || ref.watch(financeMutationsProvider).isLoading;',
        1,
    )

    io.open(path, 'w', encoding='utf-8', newline='').write(head + '  Future<void> _save() async {' + tail)
    print('patched', path)


patch(ENTRY, '    final data = _data;', '@@SAVING_FIELD@@')
patch(VOUCHER, '    final bank = _source == VoucherSource.bank;', '@@SAVING_FIELD@@')
