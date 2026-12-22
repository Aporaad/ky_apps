import 'package:flutter/material.dart';

/// نافذة منبثقة موحدة لعرض أخطاء الشبكة والخادم برسالة عربية واضحة مع زر «إعادة المحاولة».
class NetworkErrorDialog extends StatelessWidget {
  const NetworkErrorDialog({
    super.key,
    required this.message,
    this.title = 'تعذّر الاتصال بالخادم',
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  static bool _isOpen = false;

  /// عرض النافذة المنبثقة مع حماية من التكرار إذا كانت مفتوحة بالفعل.
  static Future<void> show(
    BuildContext context, {
    required String message,
    String title = 'تعذّر الاتصال بالخادم',
    VoidCallback? onRetry,
  }) async {
    if (_isOpen || !context.mounted) return;
    _isOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => NetworkErrorDialog(
          title: title,
          message: message,
          onRetry: onRetry,
        ),
      );
    } finally {
      _isOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      icon: Icon(
        Icons.wifi_off_rounded,
        color: theme.colorScheme.error,
        size: 36,
      ),
      title: Text(
        title,
        textAlign: TextAlign.center,
      ),
      content: Text(
        message,
        textAlign: TextAlign.center,
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
        if (onRetry != null)
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onRetry!.call();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('إعادة المحاولة'),
          ),
      ],
    );
  }
}
