import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_supplier_models.dart';
import '../providers/suppliers_providers.dart';
import '../utils/supplier_statement_pdf_builder.dart';
import '../widgets/purchase_ui.dart';

/// بطاقة المورد: بياناته وأرصدته وآخر مستنداته، ومنها كشف الحساب
/// The supplier card: its data, balances and latest documents, leading to the statement.
class SupplierViewScreen extends ConsumerWidget {
  const SupplierViewScreen({super.key, required this.provNo});

  final int provNo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(supplierDetailProvider(provNo));
    final auth = ref.watch(authNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('بطاقة المورد'),
        actions: [
          if (auth.can(Perm.purchasesSuppliersStatement))
            IconButton(
              tooltip: 'كشف الحساب',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SupplierStatementScreen(provNo: provNo),
                ),
              ),
            ),
        ],
      ),
      body: detail.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(supplierDetailProvider(provNo)),
        ),
        data: (supplier) {
          final stats = supplier.stats;

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Container(
                padding: PurchaseUi.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supplier.name,
                      softWrap: true,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [
                        PurchaseUi.chip('رقم ${supplier.provNo}'),
                        PurchaseUi.chip('حساب ${supplier.accNo ?? "—"}'),
                        PurchaseUi.chip('عملة ${supplier.curNo}'),
                        if (supplier.isShared)
                          PurchaseUi.chip('حساب مشترك مع مورد آخر', color: AppColors.warning),
                      ],
                    ),
                    const Divider(height: 18),
                    PurchaseUi.fieldRow('الهاتف 1', supplier.phone1),
                    PurchaseUi.fieldRow('الهاتف 2', supplier.phone2),
                    PurchaseUi.fieldRow('العنوان', supplier.address),
                    PurchaseUi.fieldRow('البريد', supplier.email),
                    PurchaseUi.fieldRow('ص.ب / فاكس', purchaseJoin([supplier.postbox, supplier.fax])),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: PurchaseUi.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    PurchaseUi.totalPill(
                      supplier.balance < 0 ? 'دائن (له)' : 'مدين (عليه)',
                      purchaseNumber(supplier.displayBalance),
                      color: supplier.balance < 0 ? AppColors.warning : AppColors.success,
                    ),
                    PurchaseUi.totalPill('فواتير', '${stats?.billCount ?? supplier.billCount}'),
                    PurchaseUi.totalPill('مشتريات', purchaseNumber(stats?.billNet ?? supplier.billNet)),
                    PurchaseUi.totalPill('مردودات', '${stats?.returnCount ?? supplier.returnCount}'),
                    if (stats?.lastBuy != null)
                      PurchaseUi.totalPill('آخر شراء', purchaseFormatDate(stats!.lastBuy)),
                  ],
                ),
              ),
              if (supplier.recentDocuments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: PurchaseUi.cardPadding,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('آخر المستندات', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final doc in supplier.recentDocuments)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'فاتورة ${doc.billNo} / ${doc.year} · ${purchaseFormatDate(doc.date)}',
                                  softWrap: true,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              PurchaseUi.totalPill('الصافي', purchaseNumber(doc.net)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }
}

/// كشف حساب المورد — سند ونوع وتاريخ وبيان ومدين ودائن ورصيد
/// The supplier statement — voucher, type, date, description, debit, credit and balance.
class SupplierStatementScreen extends ConsumerStatefulWidget {
  const SupplierStatementScreen({super.key, required this.provNo});

  final int provNo;

  @override
  ConsumerState<SupplierStatementScreen> createState() =>
      _SupplierStatementScreenState();
}

class _SupplierStatementScreenState
    extends ConsumerState<SupplierStatementScreen> {
  bool _busy = false;

  ReportLetterheadInfo _letterhead() =>
      ReportLetterheadInfo.fromConfig(ref.read(appConfigNotifierProvider).config);

  String? _printedBy() {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) return null;
    return user.nameAr ?? user.nameEn ?? user.username;
  }

  @override
  Widget build(BuildContext context) {
    final statement = ref.watch(
      supplierStatementProvider(SupplierStatementKey(provNo: widget.provNo)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('كشف حساب المورد'),
        actions: [
          PermissionGate(
            code: Perm.purchasesSuppliersPrint,
            child: IconButton(
              tooltip: 'طباعة',
              icon: const Icon(Icons.print_rounded),
              onPressed: statement.value == null || _busy
                  ? null
                  : () => _print(statement.value!),
            ),
          ),
          PermissionGate(
            code: Perm.purchasesSuppliersPrint,
            child: IconButton(
              tooltip: 'تصدير PDF',
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: statement.value == null || _busy
                  ? null
                  : () => _export(statement.value!),
            ),
          ),
        ],
      ),
      body: statement.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(
            supplierStatementProvider(SupplierStatementKey(provNo: widget.provNo)),
          ),
        ),
        data: (data) {
          const columns = [
            ('السند', 120.0),
            ('النوع', 140.0),
            ('التأريخ', 100.0),
            ('البيان', 260.0),
            ('مدين', 110.0),
            ('دائن', 110.0),
            ('الرصيد', 120.0),
          ];

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Container(
                padding: PurchaseUi.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.supplier?.name ?? 'مورد ${widget.provNo}',
                      softWrap: true,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    if (data.sharedAccount)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'تنبيه: هذا الحساب مشترك مع مورد آخر، فالحركات تخص الاثنين ولا يمكن فصلها في هذه القاعدة.',
                          softWrap: true,
                          style: TextStyle(fontSize: 11, color: AppColors.warning, height: 1.4),
                        ),
                      ),
                    const Divider(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        PurchaseUi.totalPill('الافتتاحي', purchaseNumber(data.openingBalance)),
                        PurchaseUi.totalPill('مدين', purchaseNumber(data.totalDebit)),
                        PurchaseUi.totalPill('دائن', purchaseNumber(data.totalCredit)),
                        PurchaseUi.totalPill('الختامي', purchaseNumber(data.closingBalance), color: AppColors.success),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: PurchaseUi.cardPadding,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: data.rows.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'لا حركات على حساب هذا المورد.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: columns.fold<double>(0, (sum, c) => sum + c.$2),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                color: AppColors.surfaceSubtle,
                                child: Row(
                                  children: [
                                    for (final column in columns)
                                      SizedBox(
                                        width: column.$2,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            column.$1,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              for (final row in data.rows)
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  decoration: const BoxDecoration(
                                    border: Border(bottom: BorderSide(color: AppColors.divider)),
                                  ),
                                  child: Row(
                                    children: [
                                      _cell(row.entryNo?.toString() ?? '—', columns[0].$2),
                                      _cell(row.typeName ?? '—', columns[1].$2),
                                      _cell(row.date ?? '—', columns[2].$2),
                                      _cell(row.details ?? '—', columns[3].$2),
                                      _cell(purchaseNumber(row.debit), columns[4].$2, numeric: true),
                                      _cell(purchaseNumber(row.credit), columns[5].$2, numeric: true),
                                      _cell(purchaseNumber(row.balance), columns[6].$2, numeric: true),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }

  Future<void> _print(SupplierStatement statement) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final bytes = await _buildPdf(statement);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      await ref.read(suppliersRepositoryProvider).logActivity(widget.provNo);
    } catch (_) {
      _message('تعذّرت الطباعة — تحقّق من إعدادات الطابعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(SupplierStatement statement) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final bytes = await _buildPdf(statement);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'supplier-statement-${widget.provNo}.pdf',
      );
      await ref.read(suppliersRepositoryProvider).logActivity(widget.provNo);
    } catch (_) {
      _message('تعذّر تصدير الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _buildPdf(SupplierStatement statement) =>
      buildSupplierStatementPdf(
        letterhead: _letterhead(),
        statement: statement,
        printedBy: _printedBy(),
      );

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Widget _cell(String text, double width, {bool numeric = false}) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: numeric
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(text, style: const TextStyle(fontSize: 12)),
              )
            : Text(text, softWrap: true, style: const TextStyle(fontSize: 12, height: 1.35)),
      ),
    );
  }
}
