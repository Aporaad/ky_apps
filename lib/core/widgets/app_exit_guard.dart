import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// حارس الخروج: لا يُغلق التطبيق فورًا، بل يسأل أولًا
/// Exit guard: the app never closes straight away — it asks first.
///
/// يعترض طريقين لأن الخروج يأتي من طريقين:
/// - زر الرجوع في أندرويد، عبر [WidgetsBindingObserver.didPopRoute].
/// - زر إغلاق النافذة على سطح المكتب، عبر [AppLifecycleListener.onExitRequested]
///   الذي يُرجع `cancel` حتى يؤكّد المستخدم.
///
/// It intercepts two paths because exit arrives from two:
/// - Android's back button, through [WidgetsBindingObserver.didPopRoute].
/// - The desktop window-close button, through [AppLifecycleListener.onExitRequested],
///   which returns `cancel` until the user confirms.
///
/// لماذا مراقب الرجوع لا `PopScope`؟ لأن `PopScope(canPop: false)` يوقف المسار قبل أن
/// يرى الموجّه الدرجَ أو الحوار، فيصير الرجوع بالسؤال عن الخروج والقائمة الجانبية مفتوحة.
/// المراقب يُنادى بعد أن يستنفد الموجّه محاولاته: يُغلق الشاشة المدفوعة أو الدرج أولًا،
/// ثم يصل الطلب إلى هنا فقط حين لا يبقى شيء يُغلق.
/// Why the back observer and not `PopScope`? Because `PopScope(canPop: false)` stops the route
/// before the router sees the drawer or a dialog, so back would ask about exiting while the
/// drawer is open. The observer is called after the router exhausts its own pops: it closes the
/// pushed screen or the drawer first, and the request reaches this widget only when nothing is
/// left to close.
///
/// لا يُغلَّف به إلا مسار جذري (`/login`، `/employee`): الشاشات المدفوعة تُغلق بالرجوع
/// العادي، وحارسٌ عليها كان سيسأل عن «الخروج» عند كل عودة.
/// Only a root route is wrapped (`/login`, `/employee`): pushed screens pop normally, and a guard
/// on them would ask about "exit" on every back.
class AppExitGuard extends StatefulWidget {
  const AppExitGuard({super.key, required this.child});

  final Widget child;

  @override
  State<AppExitGuard> createState() => _AppExitGuardState();
}

class _AppExitGuardState extends State<AppExitGuard>
    with WidgetsBindingObserver {
  /// يمنع نافذتين متتاليتين حين يصل الطلب مرتين قبل أن يجيب المستخدم
  /// Prevents a second dialog when the request arrives twice before the user answers.
  bool _asking = false;

  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    // مراقب زر الرجوع يُسجّل بعد مراقب الموجّه، فيصل الطلب بعد أن يجرّب الموجّه
    // إغلاق شاشة مدفوعة أو الدرج — وليس قبلها كما كان مع `PopScope`
    // The back observer registers after the router's, so the request arrives after the router
    // has tried a pushed screen or the drawer — not before them as with `PopScope`.
    WidgetsBinding.instance.addObserver(this);
    // نقطة واحدة لطلب إغلاق النافذة على سطح المكتب — لا حزمة إضافية ولا قناة أصلية
    // One hook for the desktop window-close request — no extra package and no native channel.
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: _onExitRequested,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycleListener.dispose();
    super.dispose();
  }

  /// طلب إغلاق من نظام التشغيل: يُلغى حتى يُؤكّد المستخدم
  /// A system exit request: cancelled until the user confirms.
  Future<AppExitResponse> _onExitRequested() async {
    final confirmed = await _confirmExit();

    return confirmed ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  /// رجوع أندرويد: يُنادى بعد أن يجرّب الموجّه كل ما يمكن إغلاقه، فلا يبقى إلا الخروج
  /// Android back: called after the router has tried everything closable, so only exit remains.
  @override
  Future<bool> didPopRoute() async {
    // انتقال بين مسارين يُبقي القديم mounted لحظة: لا نسأل من مسار ليس في المقدمة
    // A route transition keeps the old page mounted for a moment: never prompt from a route
    // that is not in front.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;

    final confirmed = await _confirmExit();
    if (confirmed && mounted) {
      // الخروج الفعلي بعد التأكيد — وإلا عاد النظام إلى إغلاق التطبيق من تلقاء نفسه
      // The actual exit after confirmation — otherwise the system falls back to closing it.
      await SystemNavigator.pop();
    }

    return true;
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
  Widget build(BuildContext context) => widget.child;
}
