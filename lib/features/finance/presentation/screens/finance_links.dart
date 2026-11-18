import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/utils/report_letterhead_info.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../data/models/finance_form_models.dart';
import '../../data/models/finance_list_query.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/journal_entry_model.dart';
import '../../data/models/voucher_model.dart';
import '../../data/repositories/finance_repository.dart';
import '../providers/finance_doc_prefs_provider.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_excel_builder.dart';
import '../utils/finance_export.dart';
import '../utils/finance_list_pdf_builder.dart';
import '../widgets/finance_list_panel.dart';
import 'entry_form_screen.dart';
import 'entry_view_screen.dart';
import 'finance_search_dialog.dart';
import 'journal_entries_screen.dart';
import 'temp_entries_screen.dart';
import 'voucher_form_screen.dart';
import 'voucher_view_screen.dart';
import 'vouchers_screen.dart';
import 'wages_dialog.dart';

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
        onOutput:
            (query, output) => FinanceListOutputRunner.entries(
              context: context,
              ref: ref,
              status: EntryStatus.temp,
              query: query,
              output: output,
            ),
      );
    }

    return JournalEntriesScreen(
      initialStatus: initialStatus,
      onOpen: openEntry,
      onEdit: edit,
      onOpenVoucher: openVoucher,
      onCreate: create,
      onOutput:
          (status, query, output) => FinanceListOutputRunner.entries(
            context: context,
            ref: ref,
            status: status,
            query: query,
            output: output,
          ),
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
      onOutput:
          (key, query, output) => FinanceListOutputRunner.vouchers(
            context: context,
            ref: ref,
            direction: key.direction,
            query: query,
            output: output,
          ),
    );
  }
}

/// تنفيذ طباعة/تصدير قائمة كاملة: كل الصفحات، بنفس معايير الشاشة المجمّدة
/// Runs a whole-list print/export: every page, under the screen's frozen criteria.
///
/// ── التصدير لا يقرأ البطاقات الظاهرة: يعيد جلب كل الصفحات بنفس الاستعلام، فالكشف لا يعتمد
///    على ما مرّ عليه المستخدم في التمرير.
/// ── The export never reads the visible cards: it re-fetches every page with the same query, so
///    the register does not depend on how far the user scrolled.
class FinanceListOutputRunner {
  FinanceListOutputRunner._();

  /// يمنع ضغطتين متتاليتين من تجهيز مستندين وتحميل القائمة مرتين
  /// Stops a double tap from preparing two documents and loading the list twice.
  static bool _busy = false;

  static Future<void> entries({
    required BuildContext context,
    required WidgetRef ref,
    required EntryStatus status,
    required FinanceListQuery query,
    required FinanceOutput output,
  }) => _run<JournalEntrySummary>(
    context: context,
    ref: ref,
    module: status.module,
    title: status == EntryStatus.temp ? 'القيود المؤقتة' : 'القيود العامة',
    query: query,
    output: output,
    load:
        () => ref
            .read(financeRepositoryProvider)
            .fetchAll<JournalEntrySummary>(
              (page) => ref
                  .read(financeRepositoryProvider)
                  .fetchEntries(
                    status,
                    query: query,
                    page: page,
                    limit: 100,
                  ),
            ),
    pdf:
        (items, letterhead, prefs, caption) => buildFinanceEntriesListPdf(
          letterhead: letterhead,
          entries: items,
          title: status == EntryStatus.temp ? 'القيود المؤقتة' : 'القيود العامة',
          caption: caption,
          prefs: prefs,
        ),
    excel:
        (items) => buildFinanceEntriesExcel(
          entries: items,
          title: status == EntryStatus.temp ? 'القيود المؤقتة' : 'القيود العامة',
        ),
  );

  static Future<void> vouchers({
    required BuildContext context,
    required WidgetRef ref,
    required VoucherDirection direction,
    required FinanceListQuery query,
    required FinanceOutput output,
  }) => _run<VoucherSummary>(
    context: context,
    ref: ref,
    module: direction.module,
    title: direction.pluralLabel,
    query: query,
    output: output,
    load:
        () => ref
            .read(financeRepositoryProvider)
            .fetchAll<VoucherSummary>(
              (page) => ref
                  .read(financeRepositoryProvider)
                  .fetchVouchers(
                    (direction: direction, kind: VoucherKind.all),
                    query: query,
                    page: page,
                    limit: 100,
                  ),
            ),
    pdf:
        (items, letterhead, prefs, caption) => buildFinanceVouchersListPdf(
          letterhead: letterhead,
          vouchers: items,
          title: direction.pluralLabel,
          caption: caption,
          prefs: prefs,
        ),
    excel:
        (items) => buildFinanceVouchersExcel(
          vouchers: items,
          title: direction.pluralLabel,
        ),
  );

  static Future<void> _run<T>({
    required BuildContext context,
    required WidgetRef ref,
    required String module,
    required String title,
    required FinanceListQuery query,
    required FinanceOutput output,
    required Future<List<T>> Function() load,
    required Future<Uint8List> Function(
      List<T> items,
      ReportLetterheadInfo letterhead,
      FinanceDocPrefs prefs,
      String caption,
    )
    pdf,
    required List<int> Function(List<T> items) excel,
  }) async {
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('جارٍ تجهيز المستند...')),
    );
    try {
      // كل ما يقرأ من المزوّدات يُقرأ قبل أول `await`: الشاشة قد تُغلق أثناء تجهيز المستند،
      // و`ref` بعد الإغلاق غير صالح للاستخدام.
      // Everything read from providers is read before the first `await`: the screen may close
      // while the document is being prepared, and a disposed `ref` is unusable.
      final repository = ref.read(financeRepositoryProvider);
      final prefs = ref.read(financeDocPrefsProvider);
      final letterhead = ReportLetterheadInfo.fromConfig(
        ref.read(appConfigNotifierProvider).config,
      );
      final items = await load();

      if (output == FinanceOutput.excel) {
        await FinanceExporter.shareXlsx(
          bytes: excel(items),
          fileName: '${module}-${FinanceExporter.stamp()}.xlsx',
          subject: title,
        );
      } else {
        final bytes = await pdf(items, letterhead, prefs, financeQueryCaption(query));
        if (output == FinanceOutput.print) {
          await Printing.layoutPdf(onLayout: (_) async => bytes);
        } else {
          await FinanceExporter.sharePdf(
            bytes: bytes,
            fileName: '${module}-${FinanceExporter.stamp()}.pdf',
            subject: title,
          );
        }
      }

      await repository.logListActivity(
        module,
        output == FinanceOutput.print
            ? FinanceActivity.print
            : FinanceActivity.export,
        items.length,
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('تعذّر تجهيز المستند: $error')),
      );
    } finally {
      _busy = false;
    }
  }
}

/// وصف معايير القائمة كما تُطبع في ترويسة الكشف
/// The list criteria as printed in the register's header.
String financeQueryCaption(FinanceListQuery query) {
  final filters = query.filters;
  final parts = <String>[];

  if (filters.fromDate != null || filters.toDate != null) {
    parts.add(
      'الفترة: '
      '${filters.fromDate == null ? 'البداية' : financeDisplayDate(filters.fromDate)} — '
      '${filters.toDate == null ? 'النهاية' : financeDisplayDate(filters.toDate)}',
    );
  }
  if (query.search.trim().isNotEmpty) parts.add('بحث: ${query.search.trim()}');
  if (filters.types.isNotEmpty) {
    parts.add('أنواع: ${(filters.types.toList()..sort()).join(', ')}');
  }
  if (filters.source != null && filters.source!.isNotEmpty) {
    parts.add('المصدر: ${filters.source}');
  }
  if (filters.accNo != null) parts.add('الحساب: ${filters.accNo}');
  if (filters.custNo != null) parts.add('العميل: ${filters.custNo}');
  if (filters.curNo != null) parts.add('العملة: ${filters.curNo}');
  if (filters.year != null) parts.add('السنة: ${filters.year}');
  if (filters.minAmount != null || filters.maxAmount != null) {
    parts.add(
      'المبلغ: ${filters.minAmount == null ? '—' : financeNumber(filters.minAmount)}'
      ' — ${filters.maxAmount == null ? '—' : financeNumber(filters.maxAmount)}',
    );
  }
  if (filters.mine) parts.add('عمليات المستخدم الحالي');
  if (filters.editable) parts.add('القيود اليدوية فقط');
  if (filters.periodic) parts.add('القيود الدورية فقط');
  if (filters.linked != null) {
    parts.add(filters.linked! ? 'المرتبط بفاتورة' : 'غير المرتبط بفاتورة');
  }

  return parts.isEmpty ? 'كل السجلات' : parts.join('   |   ');
}
