import 'package:flutter/material.dart';

/// زر يفتح منتقي أقسام خط الإنتاج فوق الشاشة الحالية.
class ProductionSectionsShortcut extends StatelessWidget {
  final VoidCallback onPressed;

  const ProductionSectionsShortcut({
    super.key,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('production-sections-shortcut'),
      tooltip: 'أقسام خط الإنتاج',
      onPressed: onPressed,
      icon: const Icon(Icons.grid_view_rounded, size: 20),
    );
  }
}

/// يعترض الرجوع في أقسام الإنتاج ويعرض نافذة الأقسام دون دفع شاشة جديدة.
class ProductionSectionsBackGuard extends StatelessWidget {
  final Widget child;
  final VoidCallback onBack;
  final bool canPop;

  const ProductionSectionsBackGuard({
    super.key,
    required this.child,
    required this.onBack,
    this.canPop = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) onBack();
      },
      child: child,
    );
  }
}

/// يتيح الخروج الصريح إلى التفصيل، مع إبقاء زر الرجوع العادي داخل الأقسام.
mixin ProductionSectionExitMixin<T extends StatefulWidget> on State<T> {
  bool _canExitProduction = false;

  bool get canExitProduction => _canExitProduction;

  void exitProductionSection() {
    setState(() => _canExitProduction = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }
}
