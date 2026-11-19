import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// حارس الخروج: لا يُغلق التطبيق فورًا، بل يسأل أولًا
/// Exit guard: the app never closes straight away — it asks first.
///
/// يعترض طريقين لأن الخروج يأتي من طريقين:
/// - زر الرجوع في أندرويد، عبر [PopScope] (`canPop: false`).
/// - زر إغلاق النافذة على سطح المكتب، عبر [AppLifecycleListener.onExitRequested]
///   الذي يُرجع `cancel` حتى يؤكّد المستخدم.
///
/// It intercepts two paths because exit arrives from two:
/// - Android's back button, through [PopScope] (`canPop: false`).
/// - The desktop window-close button, through [AppLifecycleListener.onExitRequested],
///   which returns `cancel` until the user confirms.
///
/// لماذا `PopScope` ولا مراقب `didPopRoute`؟ لأن الإطار يبلّغ أندرويد عبر
/// `SystemNavigator.setFrameworkHandlesBack` أن «الراجوع لا يخصّني» حين لا يوجد
/// `PopScope` قابل للإلغاء على المسار الجذري، فيُنهي النظام النشاط بنفسه ولا يصل
/// أي طلب إلى التطبيق أصلًا. وجود `PopScope(canPop: false)` هو ما يجعل الرجوع
/// يمرّ عبر الإطار ويصل إلى `onPopInvokedWithResult`.
/// Why `PopScope` and not a `didPopRoute` observer? Because the framework tells Android
/// through `SystemNavigator.setFrameworkHandlesBack` that "back is not mine" when no
/// cancelable `PopScope` exists on a root route, so the system finishes the activity itself
/// and no request ever reaches the app. `PopScope(canPop: false)` is what routes back
/// through the framework and into `onPopInvokedWithResult`.
///
/// [onBackPressed] يُستدعى قبل التأكيد: بوابة الموظف تستخدمه لإغلاق القائمة الجانبية،
/// فيُغلق الدرج بالرجوع كما كان قبل الحارس بدل أن يظهر تأكيد الخروج فوقه.
/// [onBackPressed] runs before the prompt: the employee portal uses it to close the side
/// drawer, so back still closes the drawer — instead of showing an exit prompt over it.
class AppExitGuard extends StatefulWidget {
  const AppExitGuard({super.key, required this.child, this.onBackPressed});

  /// المحتوى المحميّ — المسار الجذري وحده (`/login` أو بوابة الموظف)
  /// The protected content — a root route only (`/login` or the employee portal).
  final Widget child;

  /// يفعل شيئًا قبل التأكيد؛ إرجاع `true` يعني أن الطلب استُهلك ولا حوار خروج
  /// Does something before prompting; returning `true` means the request was consumed, so
  /// no exit dialog is shown.
  final Future<bool> Function()? onBackPressed;

  @override
  State<AppExitGuard> createState() => _AppExitGuardState();
}

class _AppExitGuardState extends State<AppExitGuard> {
  /// يمنع نافذتين متتاليتين حين يصل الطلب مرتين قبل أن يجيب المستخدم
  /// Prevents a second dialog when the request arrives twice before the user answers.
  bool _asking = false;

  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    // نقطة واحدة لطلب إغلاق النافذة على سطح المكتب — لا حزمة إضافية ولا قناة أصلية
    // One hook for the desktop window-close request — no extra package and no native channel.
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: _onExitRequested,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  /// طلب إغلاق من نظام التشغيل: يُلغى حتى يُؤكّد المستخدم
  /// A system exit request: cancelled until the user confirms.
  Future<AppExitResponse> _onExitRequested() async {
    final confirmed = await _confirmExit();

    return confirmed ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  /// رجوع أندرويد: `didPop` صحيحة حين يغادر المسار، وهي الحالة التي لا تُسأل
  /// Android back: `didPop` is true when the route leaves, which must not prompt.
  Future<void> _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) return;

    // ما قبل التأكيد: إغلاق درج أو أي شيء يستحقّ الرجوع أولًا
    // Before the prompt: close a drawer or anything that deserves the back first.
    if (widget.onBackPressed != null && await widget.onBackPressed!()) {
      return;
    }

    final confirmed = await _confirmExit();
    if (confirmed && mounted) {
      // الخروج الفعلي بعد التأكيد — وإلا بقي المسار الجذري ولا شيء يحدث
      // The actual exit after confirmation — otherwise the root route stays and nothing happens.
      await SystemNavigator.pop();
    }
  }

  Future<bool> _confirmExit() async {
    if (_asking || !mounted) return false;
    _asking = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('الخروج من التطبيق'),
            content: const Text('هل تريد الخروج من التطبيق؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                child: const Text('خروج'),
              ),
            ],
          ),
    );

    _asking = false;

    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // false دائمًا: الرجوع لا يُغادر، بل يفتح التأكيد عبر `_onPopInvoked`
      // Always false: back does not leave; it opens the confirmation via `_onPopInvoked`.
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: widget.child,
    );
  }
}
