import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../../core/constants/app_info.dart';
import '../../../../../../core/constants/permission_codes.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/widgets/permission_gate.dart';
import '../../../../app_config/presentation/screens/app_config_screen.dart';
import '../../../../app_config/presentation/screens/invoice_print_settings_screen.dart';
import '../../../../app_info/presentation/screens/app_info_screen.dart';

/// واجهة قسم الإعدادات — بطاقات عرضية موحّدة، كل بطاقة عنوان ووصف مختصر فقط
/// Settings section — a uniform grid of cards, each showing only a title and a short description.
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isNarrow = size.width < 600;
    final hPad = isNarrow ? 14.0 : 24.0;
    final vPad = isNarrow ? 12.0 : 20.0;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SettingsPageHeader(),
            SizedBox(height: isNarrow ? 16 : 22),
            const _SettingsCardsGrid(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// رأس الصفحة
// ─────────────────────────────────────────────
class _SettingsPageHeader extends StatelessWidget {
  const _SettingsPageHeader();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final isNarrow = size.width < 600;
    final scaledTitle = textScaler.scale(isNarrow ? 18.0 : 21.0).clamp(14.0, 26.0);
    final scaledSub = textScaler.scale(isNarrow ? 11.5 : 13.0).clamp(10.0, 16.0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.settings_rounded,
            color: AppColors.primary,
            size: isNarrow ? 20 : 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الإعدادات',
                style: TextStyle(
                  fontSize: scaledTitle,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'تخصيص النظام والاتصال والأمان والمظهر',
                style: TextStyle(
                  fontSize: scaledSub,
                  color: AppColors.textSecondary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// شبكة بطاقات الأقسام
// ─────────────────────────────────────────────
class _SettingsCardsGrid extends StatelessWidget {
  const _SettingsCardsGrid();

  @override
  Widget build(BuildContext context) {
    // البطاقات مرتّبة؛ بعضها محجوب بالصلاحيات فيلتفّ الباقي تلقائياً
    // Cards in order; some are permission-gated, so the rest wrap automatically.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 880 ? 3 : (width >= 560 ? 2 : 1);
        const spacing = 14.0;
        final cardWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            _buildApiCard(context, cardWidth),
            _buildAppConfigCard(context, cardWidth),
            _buildPrintCard(context, cardWidth),
            _buildSecurityCard(context, cardWidth),
            _buildAppInfoCard(context, cardWidth),
          ].whereType<Widget>().toList(),
        );
      },
    );
  }

  Widget _buildApiCard(BuildContext context, double width) {
    return PermissionGate(
      code: Perm.appConfigApiManage,
      child: _SettingsCard(
        width: width,
        icon: Icons.dns_rounded,
        color: AppColors.primary,
        title: 'إعدادات الاتصال بالخادم',
        description: 'تغيير عنوان خادم الـ API وفحص الاتصال',
        onTap: () => context.push('/api-settings'),
      ),
    );
  }

  Widget _buildAppConfigCard(BuildContext context, double width) {
    return PermissionGate(
      code: Perm.appConfigUpdate,
      child: _SettingsCard(
        width: width,
        icon: Icons.palette_rounded,
        color: AppColors.accent,
        title: 'تهيئة التطبيق',
        description: 'معلومات الشركة والشعار والألوان والخط',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AppConfigScreen()),
        ),
      ),
    );
  }

  Widget _buildPrintCard(BuildContext context, double width) {
    return PermissionGate(
      code: Perm.appConfigPrintSettingsView,
      child: _SettingsCard(
        width: width,
        icon: Icons.print_rounded,
        color: AppColors.primary,
        title: 'إعدادات الفواتير والطباعة',
        description: 'الطابعة الافتراضية ومقاس فاتورة الكاشير',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const InvoicePrintSettingsScreen(),
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityCard(BuildContext context, double width) {
    const color = Color(0xFF6D28D9);
    return _SettingsCard(
      width: width,
      icon: Icons.security_rounded,
      color: color,
      title: 'الأمان والمصادقة',
      description: 'بصمة الإصبع وتغيير كلمة المرور',
      onTap: () => context.push('/security-settings'),
    );
  }

  Widget _buildAppInfoCard(BuildContext context, double width) {
    return _SettingsCard(
      width: width,
      icon: Icons.info_outline_rounded,
      color: AppColors.textMuted,
      title: 'معلومات التطبيق',
      description: 'بيانات الشركة والدعم والإصدار v$kAppVersion',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AppInfoScreen()),
      ),
    );
  }
}

/// بطاقة قسم واحد: أيقونة + عنوان + وصف مختصر فقط
/// One section card: icon, title, and a short description only.
class _SettingsCard extends StatelessWidget {
  final double width;
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _SettingsCard({
    required this.width,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final scaledTitle = textScaler.scale(14.0).clamp(12.0, 18.0);
    final scaledDesc = textScaler.scale(11.5).clamp(10.0, 14.5);


    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: scaledTitle,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 13,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: TextStyle(
                  fontSize: scaledDesc,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
      ),
      ),
    );
  }
}
