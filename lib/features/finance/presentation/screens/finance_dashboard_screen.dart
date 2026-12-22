import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
// import '../../data/models/finance_document_key.dart';
// import '../../data/models/finance_form_models.dart';
import 'finance_links.dart';

/// لوحة قسم «القيود والسندات»: ست بطاقات قراءة واختصارات الإدخال، كلٌّ خلف صلاحيته
/// The entries & vouchers dashboard: six read cards and the entry shortcuts, each behind its own
/// grant.
///
/// ── البطاقة لا تُبنى بلا صلاحية: ظهورها بلا منح يعني زراً يُرفض عند أول ضغطة، وهو أسوأ من
///    غيابه (نفس قاعدة بقية الأقسام).
/// ── A card is not built without its grant: showing it would offer a button the server refuses
///    on first press, which is worse than absence — the same rule as every other section.
class FinanceDashboardScreen extends ConsumerWidget {
  const FinanceDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);

    final cards = <Widget>[
      if (auth.can(Perm.journalView))
        _SectionCard(
          title: 'القيود العامة',
          subtitle:
              'ادارة القيودالعامة',
          icon: Icons.menu_book_rounded,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => buildPostedEntriesScreen()),
              ),
        ),
      if (auth.can(Perm.journalTempView))
        _SectionCard(
          title: 'القيود المؤقتة',
          subtitle: 'ادارة القيود التي  لم تُرحَّل بعد ',
          icon: Icons.edit_note_rounded,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => buildTempEntriesScreen()),
              ),
        ),
      if (auth.can(Perm.receiptsView))
        _SectionCard(
          title: 'سندات القبض',
          subtitle: 'ادارة سندات القبض',
          icon: Icons.call_received_rounded,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => buildReceiptsScreen()),
              ),
        ),
      if (auth.can(Perm.paymentsView))
        _SectionCard(
          title: 'سندات الصرف',
          subtitle: 'ادارة سندات الصرف',
          icon: Icons.call_made_rounded,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => buildPaymentsScreen()),
              ),
        ),
      if (auth.can(Perm.paymentsView))
        _SectionCard(
          title: 'مسحوبات العاملين',
          subtitle: 'سندات صرف نقدية للعاملين',
          icon: Icons.payments_rounded,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => buildWorkerWithdrawalsScreen()),
          ),
        ),
      if (auth.can(Perm.finSearchView))
        _SectionCard(
          title: 'البحث عن عملية مالية',
          subtitle:
              'رقم أو حساب أو عميل أو هاتف أو بيان أو مبلغ — عبر كل المستندات',
          icon: Icons.search_rounded,
          onTap: () => openFinanceSearch(context),
        ),
      if (auth.can(Perm.wagesView))
        _SectionCard(
          title: 'احتساب الأجور',
          subtitle: 'كشف عمل القصاصين والخياطين — المرحل والغير مرحل',
          icon: Icons.payments_rounded,
          onTap: () => openWagesDialog(context),
        ),
    ];

    final columns = _columnsFor(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: .15),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'القيود والسندات',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'ادارة القيود والسندات، '
                        'واحتساب الأجور ',
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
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
              child: Center(
                child: Text(
                  'لا تملك أي صلاحية في قسم القيود والسندات',
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else ...[
            if (cards.isNotEmpty)
              LayoutBuilder(
                builder: (context, constraints) {
                  final width =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;

                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final card in cards)
                        SizedBox(width: width, child: card),
                    ],
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  /// واحد أو اثنان أو ثلاثة أعمدة حسب العرض — نفس عرف بطاقات المشتريات
  /// One, two or three columns by width — the purchases cards' own convention.
  static int _columnsFor(BuildContext context) {
    if (Responsive.isMobile(context)) return 1;

    return MediaQuery.sizeOf(context).width < 1180 ? 2 : 3;
  }
}

/// بطاقة قسم قابلة للنقر
/// A tappable section card.
class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: .6)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    softWrap: true,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    ),
  );
}
