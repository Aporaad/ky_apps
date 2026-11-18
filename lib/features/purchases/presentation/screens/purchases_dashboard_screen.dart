import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../widgets/purchase_ui.dart';
import 'purchase_invoices_list_screen.dart';
import 'purchase_reports_screen.dart';
import 'purchase_returns_list_screen.dart';
import 'suppliers_list_screen.dart';

/// لوحة قسم المشتريات — أربع بطاقات قراءة واختصارات الإدخال، كلٌّ خلف صلاحيته
/// The purchases dashboard — four read cards and entry shortcuts, each behind its own grant.
class PurchasesDashboardScreen extends ConsumerWidget {
  const PurchasesDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final cards = <Widget>[];

    if (auth.can(Perm.purchasesView)) {
      cards.add(
        PurchaseUi.actionCard(
          context: context,
          title: 'فواتير المشتريات',
          subtitle: 'عرض الفواتير وفلترتها والبحث فيها',
          icon: Icons.receipt_long_rounded,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PurchaseInvoicesListScreen()),
          ),
        ),
      );
    }

    if (auth.can(Perm.purchasesReturnsView)) {
      cards.add(
        PurchaseUi.actionCard(
          context: context,
          title: 'مردودات المشتريات',
          subtitle: 'مردودات مرتبطة بفواتيرها مع المتبقي لكل سطر',
          icon: Icons.assignment_return_rounded,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PurchaseReturnsListScreen()),
          ),
        ),
      );
    }

    if (auth.can(Perm.purchasesReportsView)) {
      cards.add(
        PurchaseUi.actionCard(
          context: context,
          title: 'تقارير المشتريات',
          subtitle: 'ملخص وتوزيعات وجدول مستندات بمعادل الريال',
          icon: Icons.insights_rounded,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PurchaseReportsScreen()),
          ),
        ),
      );
    }

    if (auth.can(Perm.purchasesSuppliersView)) {
      cards.add(
        PurchaseUi.actionCard(
          context: context,
          title: 'الموردون',
          subtitle: 'السجل والأرصدة وكشوف الحساب',
          icon: Icons.local_shipping_rounded,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SuppliersListScreen()),
          ),
        ),
      );
    }

    final columns = PurchaseUi.columnsFor(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
            ),
            child: Row(
              children: [
                Icon(Icons.shopping_cart_rounded, color: AppColors.primary, size: 26),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'المشتريات',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'فواتير ومردودات الموردين،',
                        softWrap: true,
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (cards.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: PurchaseUi.empty('لا تملك أي صلاحية في قسم المشتريات'),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final card in cards) SizedBox(width: width, child: card),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

