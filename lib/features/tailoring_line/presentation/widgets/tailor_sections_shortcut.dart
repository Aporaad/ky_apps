import 'package:flutter/material.dart';

/// زر يفتح منتقي أقسام خط الخياطين فوق الشاشة الحالية.
class TailorSectionsShortcut extends StatelessWidget {
  final VoidCallback onPressed;

  const TailorSectionsShortcut({
    super.key,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('tailor-sections-shortcut'),
      tooltip: 'أقسام خط الخياطين',
      onPressed: onPressed,
      icon: const Icon(Icons.grid_view_rounded, size: 20),
    );
  }
}

/// يعترض الرجوع في أقسام الإنتاج ويعرض نافذة الأقسام دون دفع شاشة جديدة.
class TailorSectionsBackGuard extends StatelessWidget {
  final Widget child;
  final VoidCallback onBack;
  final bool canPop;

  const TailorSectionsBackGuard({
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
mixin TailorSectionExitMixin<T extends StatefulWidget> on State<T> {
  bool _canExitTailor = false;

  bool get canExitTailor => _canExitTailor;

  void exitTailorSection() {
    setState(() => _canExitTailor = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }
}
