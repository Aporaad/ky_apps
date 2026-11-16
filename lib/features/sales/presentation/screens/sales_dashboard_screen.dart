import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import 'sales_invoice_form_screen.dart';
import 'sales_invoices_list_screen.dart';
import 'sales_reports_screen.dart';
import 'sales_return_form_screen.dart';
import 'sales_returns_list_screen.dart';
import '../widgets/sales_action_card.dart';

/// لوحة قسم المبيعات — بطاقات القراءة (فواتير، مردودات، تقارير) واختصارات الإدخال
/// (فاتورة جديدة، مردود جديد)، كلٌّ خلف صلاحيته.
/// The sales dashboard — read cards (invoices, returns, reports) plus entry shortcuts
/// (new invoice, new return), each behind its own grant.
class SalesDashboardScreen extends ConsumerWidget {
  const SalesDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = Responsive.isMobile(context);
    final padding = isMobile ? 16.0 : 24.0;
    final auth = ref.watch(authNotifierProvider);
    final actions = _buildActions(context, auth);

    return SingleChildScrollView(
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(isMobile),
          SizedBox(height: isMobile ? 18 : 24),
          if (actions.isEmpty)
            _buildNoAccess()
          else
            LayoutBuilder(
              builder: (ctx, constraints) {
                final crossAxisCount = constraints.maxWidth < 480
                    ? 1
                    : constraints.maxWidth < 820
                    ? 2
                    : 3;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: actions.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio:
                        crossAxisCount == 1 ? 3.6 : (crossAxisCount == 2 ? 2.7 : 2.4),
                  ),
                  itemBuilder: (_, i) => actions[i],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.point_of_sale_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'قسم المبيعات',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'فواتير المبيعات، مردوداتها، وتقاريرها',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoAccess() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Icon(Icons.lock_outline_rounded, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(
            'لا تملك صلاحية على قسم المبيعات',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'راجع مدير النظام لمنحك صلاحيات قسم المبيعات',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context, AuthState auth) {
    return [
      if (auth.can(Perm.salesView))
        SalesActionCard(
          title: 'فواتير المبيعات',
          subtitle: 'قائمة الفواتير مع البحث والفلترة والاستعراض',
          icon: Icons.receipt_long_rounded,
          badge: 'فواتير',
          accent: AppColors.primary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesInvoicesListScreen()),
          ),
        ),
      if (auth.can(Perm.salesReturnsView))
        SalesActionCard(
          title: 'مردودات المبيعات',
          subtitle: 'قائمة المردودات مع البحث والفلترة والاستعراض',
          icon: Icons.assignment_return_rounded,
          badge: 'مردودات',
          accent: AppColors.error,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesReturnsListScreen()),
          ),
        ),
      if (auth.can(Perm.salesCreate))
        SalesActionCard(
          title: 'فاتورة جديدة',
          subtitle: 'إدخال فاتورة بيع نقدية أو آجلة مع ترحيل القيد',
          icon: Icons.post_add_rounded,
          badge: 'إدخال',
          accent: AppColors.success,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesInvoiceFormScreen()),
          ),
        ),
      if (auth.can(Perm.salesReturnsCreate))
        SalesActionCard(
          title: 'مردود جديد',
          subtitle: 'إرجاع أصناف من فاتورة أو مردود نقدي مباشر',
          icon: Icons.keyboard_return_rounded,
          badge: 'إدخال',
          accent: AppColors.warning,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesReturnFormScreen()),
          ),
        ),
      if (auth.can(Perm.salesReportsView))
        SalesActionCard(
          title: 'تقارير المبيعات',
          subtitle: 'إحصاءات ولوحات وتوزيعات قابلة للطباعة والتصدير',
          icon: Icons.insights_rounded,
          badge: 'تقارير',
          accent: AppColors.info,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesReportsScreen()),
          ),
        ),
    ];
  }
}
