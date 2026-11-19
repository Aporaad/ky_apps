import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_document_key.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_list_actions.dart';
import 'journal_entries_screen.dart';

/// شاشة القيود المؤقتة وحدها — نفس جسم القائمة الذي يستخدمه تبويب «المؤقتة»
/// The standalone temporary-entries screen: the very body the "المؤقتة" tab uses.
class TempEntriesScreen extends ConsumerWidget {
  final ValueChanged<EntryKey> onOpen;
  final ValueChanged<EntryKey> onEdit;
  final ValueChanged<VoucherKey> onOpenVoucher;
  final ValueChanged<EntryFormMode> onCreate;
  const TempEntriesScreen({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const status = EntryStatus.temp;
    final provider = journalEntriesProvider(status);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('القيود المؤقتة'),
        actions: [
          FinanceListActions(
            state: ref.watch(provider),
            notifier: ref.read(provider.notifier),
            status: status,
          ),
        ],
      ),
      body: EntryListBody(
        status: status,
        onOpen: onOpen,
        onEdit: onEdit,
        onOpenVoucher: onOpenVoucher,
        onCreate: onCreate,
      ),
    );
  }
}
