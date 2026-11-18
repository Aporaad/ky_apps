import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_document_key.dart';
import '../widgets/finance_list_panel.dart';
import 'journal_entries_screen.dart';

class TempEntriesScreen extends StatelessWidget {
  final ValueChanged<EntryKey> onOpen;
  final ValueChanged<EntryKey> onEdit;
  final ValueChanged<VoucherKey> onOpenVoucher;
  final ValueChanged<EntryFormMode> onCreate;
  final FinanceListOutput onOutput;
  const TempEntriesScreen({
    super.key,
    required this.onOpen,
    required this.onEdit,
    required this.onOpenVoucher,
    required this.onCreate,
    required this.onOutput,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('القيود المؤقتة')),
    body: EntryListBody(
      status: EntryStatus.temp,
      onOpen: onOpen,
      onEdit: onEdit,
      onOpenVoucher: onOpenVoucher,
      onCreate: onCreate,
      onOutput: onOutput,
    ),
  );
}
