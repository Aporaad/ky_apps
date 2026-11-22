import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/auth/data/models/permission_snapshot_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_filter_options_model.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_summary_model.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_reference_model.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_repository.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/cutting_bills_list_screen.dart';

/// بديل الحالة المصادقة: `build()` يعيد الحالة الجاهزة بلا تخزين آمن ولا شبكة
/// Auth stub: `build()` returns the ready state, without secure storage or network.
class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

AuthState _adminState() =>
    const AuthState(isAuthenticated: true).withPermissions(
      const PermissionSnapshot(userId: 1, isAdmin: true, permissions: <String>[]),
    );

/// مستودع وهمي لقائمة الفواتير: يخدم الصفحة أو الخطأ، ويحفظ آخر ما طُلب منه
/// A fake list repository: serves the page or the error, and records the last request.
class _FakeListRepo extends TailoringRepository {
  _FakeListRepo({this.page, this.error}) : super(
          client: DioClient(
            storage: SecureStorageService(),
            baseUrl: 'http://127.0.0.1',
          ),
        );

  final CuttingBillPage? page;
  final Object? error;

  /// آخر استعلام وصل للبحث — يُثبت أن الكتابة تُرسل بعد التأجيل لا مع كل حرف
  /// The last search that reached the repository — proves the debounce is in effect.
  String? lastSearch;
  int calls = 0;

  // آخر فلاتر وفرز وصل للمستودع — تُثبت أن اللوحات تُرسل خياراتها فعلاً
  // The last filters and sort that reached the repository — prove the sheets send their choices.
  int? lastBillKind;
  String? lastPayment;
  bool? lastUrgent;
  CuttingBillSortField? lastSort;
  bool? lastSortDesc;

  @override
  Future<CuttingBillPage> fetchBills({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int? billKind,
    String? delivery,
    int? stage,
    String? payment,
    bool? urgent,
    int? branch,
    int? year,
    CuttingBillSortField sort = CuttingBillSortField.date,
    bool sortDesc = true,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    calls++;
    lastSearch = search;
    lastBillKind = billKind;
    lastPayment = payment;
    lastUrgent = urgent;
    lastSort = sort;
    lastSortDesc = sortDesc;
    if (error != null) throw error!;
    return this.page!;
  }

  @override
  Future<CuttingBillFilterOptions> fetchBillFilterOptions({
    CancelToken? cancelToken,
  }) async =>
      const CuttingBillFilterOptions(
        billKinds: [1, 2],
        years: [2026, 2025],
        branches: [1],
      );

  @override
  Future<TailoringReference> fetchReference({CancelToken? cancelToken}) async =>
      TailoringReference.empty;
}

CuttingBillSummary _summary({
  int billNo = 12345,
  int year = 2026,
  String custName = 'محمد الأهدل',
  int? manual = 778,
  double? net = 1500,
  int models = 2,
  int pieces = 3,
}) {
  return CuttingBillSummary.fromJson({
    'bill_no': '$billNo',
    'year': '$year',
    'manual_bill_no': manual?.toString(),
    'date': '11/03/2026',
    'cust_name': custName,
    'tel_no1': '777123456',
    'models_count': '$models',
    'pieces_count': '$pieces',
    'net': net?.toString(),
    'handing_done': '0',
    'ordsdid': '4',
  });
}

Future<void> _pumpList(WidgetTester tester, _FakeListRepo repo) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(() => _StubAuthNotifier(_adminState())),
        tailoringRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        home: CuttingBillsListScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('CuttingBillsListScreen', () {
    testWidgets('lists the bills by their composite identity', (tester) async {
      await _pumpList(
        tester,
        _FakeListRepo(
          page: CuttingBillPage(
            items: [
              _summary(),
              _summary(billNo: 12000, custName: 'سالم', manual: null, net: 500),
            ],
            total: 2,
            page: 1,
            pages: 1,
            limit: 20,
          ),
        ),
      );

      // البلاطة تعرض الرقم اليدوي (رقم الدفتر) وما خلاه يرجع لرقم الفاتورة المركّب
      // The tile shows the manual (book) number; rows without one fall back to the bill
      // number — the composite identity stays (number, year) underneath.
      expect(find.text('778'), findsOneWidget);
      expect(find.text('12000'), findsOneWidget);

      // الصف المدمج: العميل · التاريخ · الصافي · حالة التسليم (بلا عدّادات نصّية)
      // The dense row: customer · date · net · delivery state (no textual counters).
      expect(find.text('محمد الأهدل'), findsOneWidget);
      expect(find.text('11/03/2026'), findsWidgets);
      expect(find.text('1,500'), findsOneWidget);
      expect(find.textContaining('قيد التنفيذ'), findsWidgets);
      expect(find.text('2 موديل'), findsNWidgets(2));
      expect(find.text('3 قطعة'), findsNWidgets(2));
    });

    testWidgets('the search is debounced, not fired per keystroke',
        (tester) async {
      final repo = _FakeListRepo(
        page: CuttingBillPage(items: [_summary()], total: 1, page: 1, pages: 1),
      );
      await _pumpList(tester, repo);

      final before = repo.calls;

      await tester.enterText(find.byType(TextField).first, 'محمد');
      // قبل انقضاء مدة التأجيل لا طلب جديد
      // Before the debounce elapses there is no new request.
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.calls, before);

      // بعد 300 مللي ثانية يصل البحث
      // After 300ms the search reaches the repository.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(repo.calls, greaterThan(before));
      expect(repo.lastSearch, 'محمد');
    });

    testWidgets('the date ranges are offered as quick filters', (tester) async {
      await _pumpList(
        tester,
        _FakeListRepo(
          page: CuttingBillPage(items: [_summary()], total: 1, page: 1, pages: 1),
        ),
      );

      // لوحة الفلترة الموسّعة تُفتح من زرها، وتحمل النطاقات الجاهزة الخمسة
      // The extended filter sheet opens from its button and carries the five quick ranges.
      expect(find.text('فلترة'), findsOneWidget);
      await tester.tap(find.text('فلترة'));
      await tester.pumpAndSettle();

      for (final label in ['اليوم', 'الأسبوع', 'الشهر', 'السنة', 'الكل']) {
        expect(find.text(label), findsWidgets, reason: 'نطاق $label غائب');
      }
    });

    testWidgets('the filter sheet applies its choices and shows active chips',
        (tester) async {
      final repo = _FakeListRepo(
        page: CuttingBillPage(items: [_summary()], total: 1, page: 1, pages: 1),
      );
      await _pumpList(tester, repo);

      await tester.tap(find.text('فلترة'));
      await tester.pumpAndSettle();

      // حالة الدفع معروضة لأن الحساب مدير (يملك كل الصلاحيات)
      // The payment state is offered because the stub account is an admin.
      expect(find.text('حالة الدفع'), findsOneWidget);
      await tester.tap(find.text('غير مدفوعة'));
      await tester.pump();
      await tester.tap(find.text('تطبيق الفلاتر'));
      await tester.pumpAndSettle();

      // الخيار وصل للمستودع، وشارة الفلتر النشط ظاهرة فوق القائمة
      // The choice reached the repository, and the active chip shows above the list.
      expect(repo.lastPayment, 'unpaid');
      expect(find.text('غير مدفوعة'), findsOneWidget);
      expect(find.text('فلترة (1)'), findsOneWidget);

      // إزالة الشريحة وحدها تعيد القائمة بلا فلتر
      // Deleting the chip alone restores the unfiltered list.
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      expect(repo.lastPayment, isNull);
      expect(find.text('فلترة'), findsOneWidget);
    });

    testWidgets('the bill kind filter speaks the legacy names, not codes',
        (tester) async {
      final repo = _FakeListRepo(
        page: CuttingBillPage(items: [_summary()], total: 1, page: 1, pages: 1),
      );
      await _pumpList(tester, repo);

      await tester.tap(find.text('فلترة'));
      await tester.pumpAndSettle();

      // قائمة الأنواع تعرض الأسماء لا الأكواد: «موقفة» هي الكود 2
      // The kind dropdown lists names, not codes: "موقفة" is code 2.
      await tester.tap(find.text('كل الأنواع'));
      await tester.pumpAndSettle();
      expect(find.text('عادية'), findsOneWidget);
      expect(find.text('نوع 1'), findsNothing);

      await tester.tap(find.text('موقفة').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تطبيق الفلاتر'));
      await tester.pumpAndSettle();

      // الكود يصل للخادم، والاسم يظهر في الشريحة النشطة
      // The code reaches the server while the name shows on the active chip.
      expect(repo.lastBillKind, 2);
      expect(find.text('موقفة'), findsOneWidget);
    });

    testWidgets('the sort sheet changes the field and the direction',
        (tester) async {
      final repo = _FakeListRepo(
        page: CuttingBillPage(items: [_summary()], total: 1, page: 1, pages: 1),
      );
      await _pumpList(tester, repo);

      // الزر يعرض الحقل الافتراضي: التاريخ تنازلياً
      // The button shows the default field: date, descending.
      expect(find.text('ترتيب: التاريخ'), findsOneWidget);
      await tester.tap(find.text('ترتيب: التاريخ'));
      await tester.pumpAndSettle();

      // اختيار «الصافي» ثم «تصاعدي» ثم التطبيق
      // Pick "net", then "ascending", then apply.
      await tester.tap(find.text('الصافي'));
      await tester.pump();
      await tester.tap(find.text('تصاعدي'));
      await tester.pump();
      await tester.tap(find.text('تطبيق الترتيب'));
      await tester.pumpAndSettle();

      expect(repo.lastSort, CuttingBillSortField.net);
      expect(repo.lastSortDesc, false);
      expect(find.text('ترتيب: الصافي'), findsOneWidget);
    });

    testWidgets('the card carries the urgency and payment badges',
        (tester) async {
      final bill = CuttingBillSummary.fromJson({
        'bill_no': '555',
        'year': '2026',
        'date': '11/03/2026',
        'cust_name': 'سالم',
        'models_count': '1',
        'pieces_count': '1',
        'handing_done': '0',
        'ordsdid': '4',
        'urgent': '1',
        'payment_status': 'partial',
      });
      await _pumpList(
        tester,
        _FakeListRepo(
          page: CuttingBillPage(items: [bill], total: 1, page: 1, pages: 1),
        ),
      );

      // الشارتان الجديدتان في سطر البيانات ولا تزاحمان الأعمدة الثابتة
      // Both badges live in the data line and never squeeze the fixed columns.
      expect(find.text('مستعجل'), findsOneWidget);
      expect(find.text('جزئية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty page explains the view scope, not a blank screen',
        (tester) async {
      await _pumpList(
        tester,
        _FakeListRepo(
          page: const CuttingBillPage(items: [], total: 0, page: 1, pages: 0),
        ),
      );

      expect(find.text('لا توجد فواتير تفصيل'), findsOneWidget);
      // الحدّ في مصدر البيانات يُقال صراحةً ولا يُخفى
      // The data-source limit is stated, never hidden.
      expect(find.textContaining('قصّاص وخيّاط'), findsWidgets);
    });

    testWidgets('a narrow phone width shows the full name without overflowing',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const longName = 'عبدالرحمن محمد الأهدل الشميري';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider
                .overrideWith(() => _StubAuthNotifier(_adminState())),
            tailoringRepositoryProvider.overrideWithValue(
              _FakeListRepo(
                page: CuttingBillPage(
                  items: [
                    _summary(custName: longName),
                    _summary(billNo: 12000, custName: 'سالم'),
                  ],
                  total: 2,
                  page: 1,
                  pages: 1,
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            home: CuttingBillsListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // الاسم كامل على أي عرض (يصغر الخط بدل القصّ)
      // The full name at any width (the font shrinks instead of the text being cut).
      expect(find.text(longName), findsOneWidget);
      // ولا تجاوز أفقي في البطاقة
      // And no horizontal overflow inside the card.
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failure shows the message and a retry', (tester) async {
      await _pumpList(
        tester,
        _FakeListRepo(
          error: const TailoringException('انتهت مهلة الاتصال'),
        ),
      );

      expect(find.text('انتهت مهلة الاتصال'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });
  });
}
