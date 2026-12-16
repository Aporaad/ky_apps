import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/finance_form_models.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../providers/finance_providers.dart';
import 'entry_form_screen.dart';
import 'entry_view_screen.dart';
import 'finance_search_dialog.dart';
import 'journal_entries_screen.dart';
import 'temp_entries_screen.dart';
import 'voucher_form_screen.dart';
import 'voucher_view_screen.dart';
import 'vouchers_screen.dart';
import 'wages_dialog.dart';
import 'worker_withdrawal_form_screen.dart';
import 'worker_withdrawal_host_screen.dart';
import 'worker_withdrawal_view_screen.dart';
import 'worker_withdrawals_list_body.dart';

/// روابط قسم القيود والسندات: تنقّل واحد تستخدمه اللوحة والاختصارات وشاشات القوائم
/// The entries & vouchers links: one navigation layer used by the dashboard, the shortcuts and
/// the list screens.
///
/// ── الشاشات نفسها لا تعرف من فتحها: `JournalEntriesScreen` و`VouchersScreen` تأخذ ردود نداء،
///    وهذا الملف هو من يوصلها بالمستندات — فلا يُكتب `Navigator.push` داخل بطاقة أو قائمة.
/// ── The screens do not know who opened them: `JournalEntriesScreen` and `VouchersScreen` take
///    callbacks and this file wires them to the documents — no `Navigator.push` inside a card or
///    a list.
///
/// ── طباعة القوائم وتصديرها خرجت من واجهات القوائم: المستند يُطبع من شاشة استعراضه وحدها.
/// ── Whole-list print/export is gone from the list screens: a document prints from its own view.
///
/// ── الدوال العليا هنا هي جسر الكتالوج: `ScreenTarget` يطلب مرجع دالة بلا معاملات، والكتالوج
///    يبقى `const`.
/// ── The top-level functions are the catalog's bridge: `ScreenTarget` wants a zero-argument
///    function reference, and the catalog stays `const`.
Future<bool?> openEntryView(BuildContext context, EntryKey key) =>
    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EntryViewScreen(entryKey: key)),
    );

Future<bool?> openVoucherView(BuildContext context, VoucherKey key) =>
    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VoucherViewScreen(voucherKey: key)),
    );

Future<bool?> openEntryForm(
  BuildContext context,
  EntryFormMode mode, {
  EntryKey? existing,
}) => Navigator.push<bool>(
  context,
  MaterialPageRoute(
    builder: (_) => EntryFormScreen(mode: mode, existing: existing),
  ),
);

Future<bool?> openVoucherForm(
  BuildContext context,
  VoucherDirection direction, {
  VoucherSource? source,
  VoucherKey? existing,
}) => Navigator.push<bool>(
  context,
  MaterialPageRoute(
    builder:
        (_) => VoucherFormScreen(
          direction: direction,
          source: source,
          existing: existing,
        ),
  ),
);

Future<void> openFinanceSearch(BuildContext context) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const FinanceSearchScreen()),
    );

Future<void> openWagesDialog(BuildContext context) => showWagesDialog(context);

// ── أهداف الكتالوج بلا معاملات / zero-argument catalog targets ────────────────

/// القيود المرحلة — تبويبان إذا ملك المستخدم صلاحية المؤقتة أيضاً
/// Posted entries — two tabs when the user also holds the temporary grant.
Widget buildPostedEntriesScreen() =>
    const _EntriesRoute(initialStatus: EntryStatus.posted);

/// القيود المؤقتة وحدها
/// Temporary entries only.
Widget buildTempEntriesScreen() =>
    const _EntriesRoute(initialStatus: EntryStatus.temp, tempOnly: true);

/// سندات القبض
/// Receipt vouchers.
Widget buildReceiptsScreen() =>
    const _VouchersRoute(direction: VoucherDirection.receipt);

/// سندات الصرف
/// Payment vouchers.
Widget buildPaymentsScreen() =>
    const _VouchersRoute(direction: VoucherDirection.payment);

Widget buildWorkerWithdrawalsScreen() => const _WorkerWithdrawalsRoute();

Future<bool?> openWorkerWithdrawalForm(BuildContext context) => Navigator.push<bool>(
  context,
  MaterialPageRoute(builder: (_) => const WorkerWithdrawalHostScreen()),
);

// ── الشاشات المتكيّفة مع الكتالوج / catalog-facing route widgets ──────────────

class _EntriesRoute extends ConsumerWidget {
  final EntryStatus initialStatus;
  final bool tempOnly;
  const _EntriesRoute({required this.initialStatus, this.tempOnly = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> create(EntryFormMode mode) async {
      final saved = await openEntryForm(context, mode);
      if (saved == true) ref.invalidate(journalEntriesProvider);
    }

    Future<void> edit(EntryKey key) async {
      final saved = await openEntryForm(
        context,
        key.status == EntryStatus.temp
            ? EntryFormMode.temp
            : EntryFormMode.posted,
        existing: key,
      );
      if (saved == true) ref.invalidate(journalEntriesProvider);
    }

    void openEntry(EntryKey key) => openEntryView(context, key);
    void openVoucher(VoucherKey key) => openVoucherView(context, key);

    if (tempOnly) {
      return TempEntriesScreen(
        onOpen: openEntry,
        onEdit: edit,
        onOpenVoucher: openVoucher,
        onCreate: create,
      );
    }

    return JournalEntriesScreen(
      initialStatus: initialStatus,
      onOpen: openEntry,
      onEdit: edit,
      onOpenVoucher: openVoucher,
      onCreate: create,
    );
  }
}

class _VouchersRoute extends ConsumerWidget {
  final VoucherDirection direction;
  const _VouchersRoute({required this.direction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> create() async {
      final saved = await openVoucherForm(context, direction);
      if (saved == true) ref.invalidate(vouchersProvider);
    }

    Future<void> edit(VoucherKey key) async {
      final saved = await openVoucherForm(context, key.direction, existing: key);
      if (saved == true) ref.invalidate(vouchersProvider);
    }

    return VouchersScreen(
      direction: direction,
      onOpen: (key) => openVoucherView(context, key),
      onEdit: edit,
      onCreate: create,
    );
  }
}

class _WorkerWithdrawalsRoute extends ConsumerWidget {
  const _WorkerWithdrawalsRoute();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> create() async {
      final saved = await openWorkerWithdrawalForm(context);
      if (saved == true) ref.invalidate(workerWithdrawalsProvider);
    }

    Future<void> edit(VoucherKey key) async {
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => WorkerWithdrawalFormScreen(existing: key)),
      );
      if (saved == true) ref.invalidate(workerWithdrawalsProvider);
    }

    void openWithdrawal(VoucherKey key) => Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => WorkerWithdrawalViewScreen(no: key.no, year: key.year),
      ),
    );

    return WorkerWithdrawalsScreen(
      onOpen: openWithdrawal,
      onEdit: edit,
      onCreate: create,
    );
  }
}
