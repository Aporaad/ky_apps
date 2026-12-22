import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../domain/production_sections.dart';
import '../widgets/section_picker_dialog.dart';
import 'approval/approval_workspace_screen.dart';
import 'production_section_screen.dart';

/// شاشة إطلاق خط الإنتاج — تفتح نافذة الاختيار مرة واحدة عند دخولها.
/// The production-line launcher opens the section picker once on entry.
class ProductionLineLauncherScreen extends ConsumerStatefulWidget {
  const ProductionLineLauncherScreen({super.key});

  @override
  ConsumerState<ProductionLineLauncherScreen> createState() =>
      _ProductionLineLauncherScreenState();
}

class _ProductionLineLauncherScreenState
    extends ConsumerState<ProductionLineLauncherScreen> {
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPicker());
  }

  Future<void> _openPicker() async {
    if (_opening || !mounted) return;
    _opening = true;

    try {
      final result = await showProductionSectionPicker(context);
      if (!mounted || result == null) return;
      if (result.exitToTailoring) {
        Navigator.of(context).pop();
        return;
      }
      final section = result.section!;

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => section.id == 'approval'
              ? const ApprovalWorkspaceScreen()
              : ProductionSectionScreen(section: section),
        ),
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    final visible = productionSections
        .where((section) => auth.can(section.viewCode))
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('خط الإنتاج'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.accent],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.alt_route_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'خط الإنتاج',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ثمانية أقسام: من اعتماد الطلب إلى التجهيز النهائي',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 18),
                if (visible.isEmpty)
                  Text(
                    'لا تملك صلاحية على أي قسم في خط الإنتاج.\nراجع مدير النظام لمنحك صلاحية العرض.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  )
                else
                  FilledButton.icon(
                    onPressed: _openPicker,
                    icon: const Icon(Icons.grid_view_rounded, size: 18),
                    label: Text(
                      'اختيار القسم (${visible.length})',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
