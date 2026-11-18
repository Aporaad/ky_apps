import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/finance_doc_prefs_provider.dart';

Future<void> showFinanceDocCustomize(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.surface,
  builder: (_) => const DocCustomizeSheet(),
);

/// Edits apply immediately to both the preview and the next document output.
class DocCustomizeSheet extends ConsumerWidget {
  const DocCustomizeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(financeDocPrefsProvider);
    final notifier = ref.read(financeDocPrefsProvider.notifier);
    return SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('تخصيص المستند', style: Theme.of(context).textTheme.titleLarge),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('الترويسة'), value: prefs.showLetterhead,
          onChanged: (value) => notifier.update(prefs.copyWith(showLetterhead: value))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('التوقيعات'), value: prefs.showSignatures,
          onChanged: (value) => notifier.update(prefs.copyWith(showSignatures: value))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('عمود البيان الفرعي'), value: prefs.showSubDetails,
          onChanged: (value) => notifier.update(prefs.copyWith(showSubDetails: value))),
        Text('حجم الخط: ${prefs.fontSize.round()}'),
        Slider(value: prefs.fontSize, min: 8, max: 18, divisions: 10,
          label: prefs.fontSize.round().toString(),
          onChanged: (value) => notifier.update(prefs.copyWith(fontSize: value))),
        const Text('مقاس الورق'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final size in FinancePaperSize.values)
            ChoiceChip(label: Text(size.name.toUpperCase()), selected: prefs.paperSize == size,
              onSelected: (_) => notifier.update(prefs.copyWith(paperSize: size))),
        ]),
        const SizedBox(height: 12),
        TextButton(onPressed: notifier.reset, child: const Text('استعادة الإعدادات الافتراضية')),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تم')),
      ]),
    ));
  }
}
