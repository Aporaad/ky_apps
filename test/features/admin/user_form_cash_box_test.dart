import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/admin/data/models/app_user_model.dart';
import 'package:ky_apps/features/admin/data/models/cash_box_model.dart';
import 'package:ky_apps/features/admin/presentation/providers/cash_boxes_provider.dart';
import 'package:ky_apps/features/admin/presentation/providers/security_settings_provider.dart';
import 'package:ky_apps/features/admin/presentation/widgets/user_form_widget.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';

/// بديل ثابت للمصادقة: `build()` يعيد حالة جاهزة فلا تشغيل للتخزين الآمن أو الشبكة.
/// A fixed auth stub: `build()` returns a ready state, so no secure-storage or Dio runs.
class _StubAuth extends AuthNotifier {
  _StubAuth(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

/// بديل لإعدادات الأمان: حدّ كلمة المرور الافتراضي بلا جلب من الخادم.
/// A security-settings stub: the default password floor with no server fetch.
class _StubSecurity extends SecuritySettingsNotifier {
  @override
  SecuritySettingsState build() =>
      const SecuritySettingsState(settings: [], isLoading: false);
}

const _boxes = <CashBoxModel>[
  CashBoxModel(accNo: 12110001, accName: 'الصندوق الرئيسي ريال يمني'),
  CashBoxModel(accNo: 12110005, accName: 'صندوق محمد السريحي'),
];

/// يرسم النموذج داخل Scaffold بارتفاع محدود: النموذج نفسه يملك التمرير وشريط الحفظ المثبّت.
/// Pumps the form inside a Scaffold with a bounded height: the form owns the scrolling and the
/// pinned save bar.
Future<void> _pumpForm(
  WidgetTester tester, {
  required AuthState auth,
  AppUserModel? existing,
  List<CashBoxModel> boxes = _boxes,
  Size size = const Size(900, 2000),
  Future<void> Function(Map<String, dynamic> payload)? onSubmit,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(() => _StubAuth(auth)),
        securitySettingsProvider.overrideWith(() => _StubSecurity()),
        cashBoxesProvider.overrideWith((ref) async => boxes),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        home: Scaffold(
          body: UserFormWidget(
            existing: existing,
            onSubmit: onSubmit ?? (_) async {},
            onValidationError: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const admin = AuthState(isAuthenticated: true, isAdmin: true);

  group('UserFormWidget — default cash box (CASH_ACC_NO)', () {
    testWidgets('an existing box is shown by name from the server list', (
      tester,
    ) async {
      await _pumpForm(
        tester,
        auth: admin,
        existing: const AppUserModel(
          userId: 5,
          userNameEn: 'khaled',
          cashAccNo: 12110005,
        ),
      );

      // الاسم من مسار الصناديق لا رقم مجرّد: المدير يرى الصندوق لا معرّفه
      // The name comes from the cash-box route, not a bare number.
      expect(find.text('صندوق محمد السريحي (12110005)'), findsOneWidget);
    });

    testWidgets('tapping the field opens a sheet of the system cash boxes', (
      tester,
    ) async {
      await _pumpForm(
        tester,
        auth: admin,
        existing: const AppUserModel(userId: 5, userNameEn: 'khaled'),
      );

      expect(find.text('لم يُحدَّد صندوق'), findsOneWidget);

      await tester.tap(find.text('لم يُحدَّد صندوق'));
      await tester.pumpAndSettle();

      // الفاتحة تعرض الصناديق وحدها، ومعها خيار إلغاء الربط
      // The sheet lists the boxes only, along with the unlink option.
      expect(find.text('اختر الصندوق النقدي'), findsOneWidget);
      expect(find.text('صندوق محمد السريحي'), findsOneWidget);
      expect(find.text('رقم: 12110001'), findsOneWidget);
      expect(find.text('بدون صندوق افتراضي'), findsOneWidget);

      await tester.tap(find.text('صندوق محمد السريحي'));
      await tester.pumpAndSettle();

      // بعد الاختيار: الفاتحة تُغلق والحقل يحمل الاسم والرقم
      // After the pick: the sheet closes and the field carries the name and number.
      expect(find.text('اختر الصندوق النقدي'), findsNothing);
      expect(find.text('صندوق محمد السريحي (12110005)'), findsOneWidget);
    });

    testWidgets('saving sends the newly picked box only', (tester) async {
      Map<String, dynamic>? captured;
      await _pumpForm(
        tester,
        auth: admin,
        existing: const AppUserModel(
          userId: 5,
          userNameEn: 'khaled',
          cashAccNo: 12110001,
        ),
        onSubmit: (payload) async => captured = payload,
      );

      await tester.tap(find.text('الصندوق الرئيسي ريال يمني (12110001)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('صندوق محمد السريحي'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('حفظ التعديلات'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!['cash_acc_no'], 12110005);
    });

    testWidgets('unlinking the box sends an explicit null so the server clears it', (
      tester,
    ) async {
      Map<String, dynamic>? captured;
      await _pumpForm(
        tester,
        auth: admin,
        existing: const AppUserModel(
          userId: 5,
          userNameEn: 'khaled',
          cashAccNo: 12110001,
        ),
        onSubmit: (payload) async => captured = payload,
      );

      await tester.tap(find.byIcon(Icons.link_off));
      await tester.pumpAndSettle();
      expect(find.text('لم يُحدَّد صندوق'), findsOneWidget);

      await tester.tap(find.text('حفظ التعديلات'));
      await tester.pumpAndSettle();

      // `null` لا حذف المفتاح: الخادم يفرّق بين «لم يُرسل» و«أُرسل فارغاً»
      // A null, not a missing key: the server tells "not sent" from "sent empty".
      expect(captured, isNotNull);
      expect(captured!.containsKey('cash_acc_no'), isTrue);
      expect(captured!['cash_acc_no'], isNull);
    });

    testWidgets('a legacy number outside the box list is flagged, not hidden', (
      tester,
    ) async {
      await _pumpForm(
        tester,
        auth: admin,
        existing: const AppUserModel(
          userId: 1,
          userNameEn: 'arslan',
          cashAccNo: 12910217,
        ),
      );

      // القيمة الموروثة تُعرض كما هي مع تحذير — لا يُمسح رقم المستخدم تلقائياً
      // The legacy value is shown as-is with a warning — a stored number is never wiped silently.
      expect(find.text('حساب رقم 12910217'), findsOneWidget);
      expect(
        find.textContaining('ليس ضمن صناديق النظام المعروضة'),
        findsOneWidget,
      );
    });
  });

  group('UserFormWidget — pinned save bar', () {
    testWidgets('the save button stays inside a 360×640 viewport', (
      tester,
    ) async {
      await _pumpForm(
        tester,
        auth: admin,
        size: const Size(360, 640),
      );

      // النصّ داخل الزرّ: `FilledButton.icon` يُنشئ نوعاً فرعياً لا يطابقه `find.byType` بالضبط
      // The label inside the button: `FilledButton.icon` builds a subtype that `find.byType` misses.
      final label = find.text('إنشاء المستخدم');
      expect(label, findsOneWidget);

      final rect = tester.getRect(label);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));

      // يبقى في مكانه بعد تمرير الحقول — هذا هو معنى «ثابت»
      // It stays put after scrolling the fields — that is what "pinned" means.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -420),
      );
      await tester.pumpAndSettle();

      final afterScroll = tester.getRect(label);
      expect(afterScroll.bottom, lessThanOrEqualTo(640));
      expect(find.text('إنشاء المستخدم'), findsOneWidget);
    });
  });
}
