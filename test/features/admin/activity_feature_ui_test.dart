import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/admin/data/models/paged_result.dart';
import 'package:ky_apps/features/admin/data/models/user_activity_model.dart';
import 'package:ky_apps/features/admin/data/repositories/admin_user_repository.dart';
import 'package:ky_apps/features/admin/presentation/providers/admin_users_provider.dart';
import 'package:ky_apps/features/admin/presentation/providers/cash_boxes_provider.dart';
import 'package:ky_apps/features/admin/presentation/providers/security_settings_provider.dart';
import 'package:ky_apps/features/admin/presentation/screens/activity_log_screen.dart';
import 'package:ky_apps/features/admin/presentation/widgets/user_form_widget.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';

import '../../support/quiet_network.dart';

/// تبويبا نموذج المستخدم — التفاصيل والصلاحيات
/// The two user-form tabs — details and permissions.

class _StubAuth extends AuthNotifier {
  _StubAuth(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

class _StubSecurity extends SecuritySettingsNotifier {
  @override
  SecuritySettingsState build() =>
      const SecuritySettingsState(settings: [], isLoading: false);
}

Future<void> _pumpForm(WidgetTester tester, {double textScale = 1.0}) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _StubAuth(const AuthState(isAuthenticated: true, isAdmin: true)),
        ),
        securitySettingsProvider.overrideWith(() => _StubSecurity()),
        // النموذج يقرأ صناديق النظام لحقل الصندوق الافتراضي: قائمة فارغة تُبقي الرسم بلا شبكة
        // The form reads the system cash boxes for its default-box field: an empty list keeps the
        // render off the network.
        cashBoxesProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        // تكبير الخط عند 1.25 هو أقصى ما يسمحه التطبيق؛ إن تجاوز التبويبان هنا
        // فسينفجر على الجهاز. حارس RenderFlex الصريح.
        // 1.25 is the app's max allowed scale; if the tabs overflow here they overflow on device.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          // النموذج يملك تمريره وشريطه السفلي، فيحتاج ارتفاعاً محدوداً لا ScrollView خارجياً
          // The form owns its scroll and bottom bar, so it needs a bounded height, not an outer
          // ScrollView.
          body: UserFormWidget(
            onSubmit: _noop,
            onValidationError: _ignore,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _noop(Map<String, dynamic> _) async {}
void _ignore(String _) {}

/// سجل النشاط العام بشبكة وهمية تُرجع صفاً واحداً وخيارات فلتر
/// The general trail on a fake repo returning one row and a couple of facets.
class _TrailRepo extends AdminUserRepository {
  _TrailRepo() : super(client: quietDioClient());

  @override
  Future<PagedResult<UserActivityModel>> fetchTrail({
    ActivityFilters filters = const ActivityFilters(),
    int page = 1,
    int limit = 50,
    CancelToken? cancelToken,
  }) async {
    return PagedResult(
      items: [
        UserActivityModel(
          activityId: 1,
          userId: 9,
          userNameAr: 'خالد',
          actionCode: 'users.create',
          moduleCode: 'users',
          descriptionAr: 'إنشاء مستخدم',
          status: 'success',
          createdOn: DateTime(2026, 1, 1),
        ),
      ],
      total: 1,
      page: 1,
      limit: limit,
      pages: 1,
    );
  }

  @override
  Future<ActivityFilterOptions> fetchFilterOptions({
    CancelToken? cancelToken,
  }) async {
    return const ActivityFilterOptions(
      modules: ['users'],
      entityTypes: ['app_user'],
      platforms: ['android'],
    );
  }
}

Future<void> _pumpTrail(
  WidgetTester tester,
  _TrailRepo repo, {
  Widget? screen,
}) async {
  tester.view.physicalSize = const Size(1100, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminUserRepositoryProvider.overrideWithValue(repo),
        dioClientProvider.overrideWithValue(quietDioClient()),
        authNotifierProvider.overrideWith(
          () => StubAuthNotifier(stubAdminState()),
        ),
      ],
      child: MaterialApp(home: screen ?? const ActivityLogScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('User form split into two tabs', () {
    testWidgets('the details tab is the default and shows the identity fields', (
      tester,
    ) async {
      await _pumpForm(tester);

      expect(find.text('تفاصيل المستخدم'), findsOneWidget);
      expect(find.text('الصلاحيات'), findsOneWidget);
      // حقول التفاصيل مرئية على التبويب الأول
      // اسم الإدخال صار «انجليزي» في الواجهة بدل «لاتيني» — التحقق يتبع النصّ المعروض
      // The login-name label is now «انجليزي»; the assertion follows the rendered text.
      expect(find.text('اسم المستخدم (انجليزي) *'), findsOneWidget);
    });

    testWidgets('switching to the permissions tab hides details and shows the picker', (
      tester,
    ) async {
      await _pumpForm(tester);

      await tester.tap(find.text('الصلاحيات'));
      await tester.pumpAndSettle();

      // المنتقي ظاهر، وحقول التفاصيل صارت offstage فلا يلتقطها find افتراضياً
      expect(find.textContaining('اختر أفعال كل قسم'), findsOneWidget);
      expect(find.text('اسم المستخدم (انجليزي) *'), findsNothing);
    });

    testWidgets('the tab bar does not overflow at the maximum text scale', (
      tester,
    ) async {
      // تجاوز RenderFlex بأربعة بكسل وقع سابقاً مع أيقونة+نص في Tab ثابت الارتفاع
      // A ~4px RenderFlex overflow happened before with an icon stacked in a fixed-height tab.
      await _pumpForm(tester, textScale: 1.25);

      expect(tester.takeException(), isNull);
      expect(find.text('تفاصيل المستخدم'), findsOneWidget);
      expect(find.text('الصلاحيات'), findsOneWidget);
    });
  });

  group('General activity log screen', () {
    testWidgets('renders search, filter affordance, and a trail row', (
      tester,
    ) async {
      await _pumpTrail(tester, _TrailRepo());

      expect(find.text('سجل النشاط'), findsOneWidget);
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.text('إنشاء مستخدم'), findsOneWidget);
      // السجل العام يُظهر الفاعل
      expect(find.textContaining('خالد'), findsWidgets);
    });

    testWidgets('the filter button opens the advanced sheet with every variable', (
      tester,
    ) async {
      await _pumpTrail(tester, _TrailRepo());

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();

      expect(find.text('تصفية سجل النشاط'), findsOneWidget);
      expect(find.text('الحالة'), findsWidgets);
      expect(find.text('العملية'), findsOneWidget);
      expect(find.text('الكيان (entity type)'), findsOneWidget);
      expect(find.text('المنصّة'), findsOneWidget);
      expect(find.text('عنوان IP'), findsOneWidget);
      expect(find.text('جلستي'), findsOneWidget);
      // زر إغلاق صريح في رأس الورقة
      expect(find.byTooltip('إغلاق'), findsOneWidget);
    });

    testWidgets('the close button dismisses the sheet without applying filters', (
      tester,
    ) async {
      await _pumpTrail(tester, _TrailRepo());

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('تصفية سجل النشاط'), findsOneWidget);

      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();

      // الورقة أُغلقت، ولا فلتر طُبِّق (يبقى عدّاد الفلترة على الصفر)
      expect(find.text('تصفية سجل النشاط'), findsNothing);
      expect(find.text('تطبيق'), findsNothing);
    });
  });

  group('Perm code sanity', () {
    test('the activity view code the card gates on is real', () {
      expect(Perm.usersActivityView, 'users.activity_view');
    });
  });

  group('Per-user entry from the user card', () {
    testWidgets('opens the general screen pinned to that user with a name subtitle', (
      tester,
    ) async {
      // بطاقة المستخدم تفتح الآن الشاشة العامة الجديدة بفلتر مستخدم مثبَّت
      // The user card now opens the general screen with a pinned user filter.
      await _pumpTrail(
        tester,
        _TrailRepo(),
        screen: const ActivityLogScreen(initialUserId: 9, userName: 'خالد'),
      );

      expect(find.text('سجل النشاط'), findsOneWidget);
      expect(find.text('خالد'), findsWidgets); // العنوان الفرعي + شارة الفلتر
      expect(find.textContaining('المستخدم 9'), findsOneWidget); // شريط الفلتر النشط
    });
  });
}
