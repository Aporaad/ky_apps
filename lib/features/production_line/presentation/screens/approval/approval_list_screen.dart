import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../../tailoring/data/models/cutting_bill_summary_model.dart';
import '../../../../tailoring/data/models/tailoring_edit_models.dart';
import '../../../../tailoring/data/models/tailoring_parse.dart';
import '../../../../tailoring/presentation/screens/create_invoice_screen.dart';
import '../../../data/models/production_models.dart';
import '../../providers/production_line_providers.dart';

/// قائمة اعتماد الفواتير — شريط واحد للبحث والفلاتر والترتيب، وبطاقات مضغوطة
/// The approval list — one search/filter/sort bar over compact invoice cards.
///
/// كل بطاقة تفتح «مراجعة» على نموذج تعديل الفاتورة نفسه، ثم يعتمد المستخدم القطع
/// من نافذة التحديد. لا تصميم موازٍ ولا حقول مخترعة.
/// Each card opens the very edit form for review, then the user picks the pieces to
/// approve in a dialog. No parallel design, no invented fields.
class ApprovalListScreen extends ConsumerStatefulWidget {
  const ApprovalListScreen({super.key});

  @override
  ConsumerState<ApprovalListScreen> createState() => _ApprovalListScreenState();
}

class _ApprovalListScreenState extends ConsumerState<ApprovalListScreen> {
  static const _statusOptions = <String, String>{
    'unapproved': 'غير معتمدة',
    'approved': 'معتمدة',
    'stopped': 'موقفة',
    'cancelled': 'ملغية',
    'pending': 'معلقة',
  };

  static const _classificationOptions = <String, String>{
    'all': 'الكل',
    'orders': 'الطلبات',
    'ready': 'الجاهز',
  };

  static const _sortOptions = <String, String>{
    'asc': 'تصاعدي',
    'desc': 'تنازلي',
  };

  final TextEditingController _searchCtrl = TextEditingController();
  String _status = 'unapproved';
  String _classification = 'all';
  String _sort = 'asc';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  ProductionListArgs get _args => ProductionListArgs(
    section: 'approval',
    status: _status,
    classification: _classification,
    sort: _sort,
  );

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);

    if (!auth.can(Perm.prodApprovalView)) {
      return Scaffold(
        body: Center(
          child: Text(
            'لا تملك صلاحية عرض اعتماد الفواتير',
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
      );
    }

    final args = _args;
    final state = ref.watch(productionListProvider(args));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'اعتماد الفواتير',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'مراجعة الطلب ثم اعتماد قطعه',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: _topBar(args),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Row(
              children: [
                Text(
                  '${state.total} فاتورة',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (state.isLoading && state.items.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _body(state, args)),
        ],
      ),
    );
  }

  Widget _topBar(ProductionListArgs args) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;

        final controls = <Widget>[
          wide
              ? Expanded(child: _searchField())
              : SizedBox(width: 230, child: _searchField()),
          const SizedBox(width: 8),
          _filter(
            label: 'الحالة',
            value: _status,
            options: _statusOptions,
            width: 135,
            onChanged: (value) => _setFilter(() => _status = value!),
          ),
          const SizedBox(width: 8),
          _filter(
            label: 'التصنيف',
            value: _classification,
            options: _classificationOptions,
            width: 120,
            onChanged: (value) => _setFilter(() => _classification = value!),
          ),
          const SizedBox(width: 8),
          _filter(
            label: 'الترتيب',
            value: _sort,
            options: _sortOptions,
            width: 115,
            onChanged: (value) => _setFilter(() => _sort = value!),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ];

        if (wide) {
          return Row(children: controls);
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: controls),
        );
      },
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (value) =>
          ref.read(productionListProvider(_args).notifier).search(value),
      style: TextStyle(fontSize: 12),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'رقم الطلب أو الفاتورة أو اسم العميل أو الهاتف…',
        hintStyle: TextStyle(fontSize: 11),
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchCtrl.clear();
                  ref
                      .read(productionListProvider(_args).notifier)
                      .search('');
                },
                icon: const Icon(Icons.close_rounded, size: 16),
              ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
        ),
      ),
    );
  }

  Widget _filter({
    required String label,
    required String value,
    required Map<String, String> options,
    required double width,
    required ValueChanged<String?> onChanged,
  }) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<String>(
        value: value,
        isDense: true,
        isExpanded: true,
        style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          labelStyle: TextStyle(
            fontSize: 10.5,
            color: AppColors.textMuted,
          ),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 9,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.8),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.8),
            ),
          ),
        ),
        items: [
          for (final entry in options.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(
                entry.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  void _setFilter(VoidCallback change) {
    _searchCtrl.clear();
    setState(change);
  }

  Future<void> _refresh() async {
    await ref.read(productionListProvider(_args).notifier).refresh();
    ref.invalidate(productionSummaryProvider);
  }

  Widget _body(ProductionListState state, ProductionListArgs args) {
    if (state.isLoading && state.items.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        itemCount: 6,
        itemBuilder: (context, index) => Container(
          height: 86,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }

    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 38,
                color: AppColors.error,
              ),
              const SizedBox(height: 8),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'إعادة المحاولة',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 44, color: AppColors.textMuted),
            SizedBox(height: 8),
            Text(
              'لا توجد فواتير بهذه الحالة',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: () => ref
                            .read(productionListProvider(args).notifier)
                            .loadMore(),
                        child: const Text(
                          'تحميل المزيد',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
              ),
            );
          }

          final invoice = state.items[index];

          return _ApprovalCard(
            invoice: invoice,
            onReview: () => _review(invoice, args),
          );
        },
      ),
    );
  }

  Future<void> _review(ProductionInvoice invoice, ProductionListArgs args) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateInvoiceScreen(
          mode: TailoringInvoiceMode.edit,
          billKey: CuttingBillKey(billNo: invoice.billNo, year: invoice.year),
          approvalMode: true,
          approvalOhid: invoice.ohid,
        ),
      ),
    );

    if (changed == true && mounted) {
      ref.read(productionListProvider(args).notifier).refresh();
      ref.invalidate(productionSummaryProvider);
    }
  }
}

class _ApprovalCard extends StatelessWidget {
  final ProductionInvoice invoice;
  final VoidCallback onReview;

  const _ApprovalCard({required this.invoice, required this.onReview});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'طلب ${invoice.ohid}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'فاتورة ${invoice.manualBillNo ?? invoice.billNo}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    _StatusChip(invoice: invoice),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  invoice.custName.isEmpty ? 'بدون اسم' : invoice.custName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 12,
                  runSpacing: 3,
                  children: [
                    _meta(Icons.event_outlined, invoice.dateTxt ?? '—'),
                    _meta(
                      Icons.layers_outlined,
                      'العدد ${invoice.pieces}',
                    ),
                    _meta(
                      Icons.payments_outlined,
                      'المدفوع ${tailoringNumber(invoice.amountPaid)}',
                    ),
                    _meta(
                      Icons.receipt_long_outlined,
                      'المبلغ ${tailoringNumber(invoice.total)}',
                    ),
                    _meta(Icons.sell_outlined, invoice.classificationLabel),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PermissionGate(
            code: Perm.prodApprovalView,
            child: OutlinedButton.icon(
              onPressed: onReview,
              icon: const Icon(Icons.rate_review_outlined, size: 15),
              label: const Text(
                'مراجعة',
                style: TextStyle(fontSize: 11),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: AppColors.textMuted),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(fontSize: 10.3, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final ProductionInvoice invoice;

  const _StatusChip({required this.invoice});

  @override
  Widget build(BuildContext context) {
    final label = invoice.approvalStatusLabel;
    final color = switch (invoice.billsKinds) {
      2 => AppColors.warning,
      3 => AppColors.error,
      4 => AppColors.textMuted,
      _ => invoice.ordsid == 0 ? AppColors.warning : AppColors.success,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
