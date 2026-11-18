import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_parse.dart';
import '../../data/models/finance_search_result_model.dart';
import '../providers/finance_providers.dart';
import 'entry_view_screen.dart';
import 'voucher_view_screen.dart';

/// نافذة البحث عن عملية مالية: رقم أو حساب أو عميل أو هاتف أو بيان أو مبلغ
/// The financial-transaction search: number, account, customer, phone, details or amount.
///
/// ── البحث النصي يشترط فترة، والرقم يُطابق مطابقة تامة — نفس شرط الخادم، فالنافذة لا تسمح
///    بإرسال طلب سيرفضه.
/// ── Free text needs a period and a number matches exactly — the server's own rule, so the
///    dialog never sends a request it knows will be refused.
///
/// ── النتيجة تفتح المستند المناسب: قيداً أو سنداً، مع اتجاهه ومصدره وسنته.
/// ── A result opens its own document: an entry or a voucher with its direction, source and year.
class FinanceSearchPanel extends ConsumerStatefulWidget {
  const FinanceSearchPanel({super.key});

  @override
  ConsumerState<FinanceSearchPanel> createState() => _FinanceSearchPanelState();
}

class _FinanceSearchPanelState extends ConsumerState<FinanceSearchPanel> {
  final _query = TextEditingController();
  FinanceSearchField _field = FinanceSearchField.all;
  final Set<FinanceSearchScope> _scopes = {...FinanceSearchScope.values};
  DateTime? _from;
  DateTime? _to;
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  FinanceSearchQuery get _request => FinanceSearchQuery(
    query: _query.text,
    field: _field,
    fromDate: _from,
    toDate: _to,
    scopes: _scopes,
  );

  Future<void> _search() async {
    final error = _request.validationError;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _error = null);
    await ref.read(financeSearchProvider.notifier).search(_request);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeSearchProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _query,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  labelText: 'قيمة البحث (رقم، اسم، بيان، مبلغ)',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'بحث',
                    onPressed: _search,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final field in FinanceSearchField.values)
                    ChoiceChip(
                      label: Text(field.label),
                      selected: _field == field,
                      onSelected: (_) => setState(() => _field = field),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.date_range, size: 18),
                    label: Text(
                      _from == null || _to == null
                          ? 'الفترة (مطلوبة للنص)'
                          : '${financeDisplayDate(_from)} — ${financeDisplayDate(_to)}',
                    ),
                  ),
                  if (_from != null || _to != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _from = null;
                        _to = null;
                      }),
                      child: const Text('مسح الفترة'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final scope in FinanceSearchScope.values)
                    FilterChip(
                      label: Text(scope.label),
                      selected: _scopes.contains(scope),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _scopes.add(scope);
                          } else if (_scopes.length > 1) {
                            _scopes.remove(scope);
                          }
                        });
                      },
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  softWrap: true,
                  style: TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _results(state)),
      ],
    );
  }

  Widget _results(FinanceSearchState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            state.error!,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(color: AppColors.error),
          ),
        ),
      );
    }
    if (!state.hasSearched) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'أدخل قيمة البحث — النص الحر يحتاج فترة زمنية، والرقم يُطابق تماماً',
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    if (state.items.isEmpty) {
      return const Center(child: Text('لا توجد نتائج مطابقة'));
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: state.items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final result = state.items[index];

        return ListTile(
          leading: Icon(
            result.isVoucher
                ? Icons.receipt_long_outlined
                : Icons.menu_book_outlined,
            color: AppColors.primary,
          ),
          title: Text(
            '${result.title.isEmpty ? result.kind : result.title} — ${result.no}'
            '${result.year == null ? '' : '/${result.year}'}',
            softWrap: true,
          ),
          subtitle: Text(
            [
              financeDisplayDate(result.date),
              if (result.details.isNotEmpty) result.details,
              financeNumber(result.amount),
            ].join(' · '),
            softWrap: true,
          ),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => _open(result),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2199, 12, 31),
      initialDateRange:
          _from != null && _to != null
              ? DateTimeRange(start: _from!, end: _to!)
              : null,
    );
    if (range != null && mounted) {
      setState(() {
        _from = range.start;
        _to = range.end;
      });
    }
  }

  void _open(FinanceSearchResult result) {
    final voucher = result.voucherKey;
    if (voucher != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VoucherViewScreen(voucherKey: voucher)),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EntryViewScreen(entryKey: result.entryKey)),
    );
  }
}

/// النافذة المنبثقة من لوحة القسم
/// The dialog opened from the section dashboard.
Future<void> showFinanceSearchDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder:
      (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
          child: SizedBox(
            height: MediaQuery.sizeOf(dialogContext).height * .8,
            child: const FinanceSearchPanel(),
          ),
        ),
      ),
);

/// شاشة البحث الكاملة — واجهة الاختصار من الرئيسية، بنفس اللوحة
/// The full search screen — the home shortcut's destination, hosting the same panel.
class FinanceSearchScreen extends StatelessWidget {
  const FinanceSearchScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('البحث عن عملية مالية')),
    body: const FinanceSearchPanel(),
  );
}
