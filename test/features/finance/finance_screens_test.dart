import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/app_config/data/models/app_config_model.dart';
import 'package:ky_apps/features/app_config/presentation/providers/app_config_notifier.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/finance/data/models/finance_form_models.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/finance_parse.dart';
import 'package:ky_apps/features/finance/data/models/finance_reference_model.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/providers/finance_providers.dart';
import 'package:ky_apps/features/finance/presentation/screens/entry_form_screen.dart';
import 'package:ky_apps/features/finance/presentation/screens/entry_view_screen.dart';
import 'package:ky_apps/features/finance/presentation/screens/finance_dashboard_screen.dart';
import 'package:ky_apps/features/finance/presentation/screens/voucher_view_screen.dart';

class _Auth extends AuthNotifier {
  final Set<String> codes;
  _Auth(this.codes);
  @override
  AuthState build() => AuthState(isAuthenticated: true, permissions: codes);
}

class _StubConfig extends AppConfigNotifier {
  @override
  AppConfigState build() =>
      AppConfigState(config: AppConfigModel.defaults(), loading: false);
}

/// الحساب الوحيد في القاعدة الوهمية: صندوق نقدي محلي
/// The fake database's only account: a local cash box.
const _cashBox = FinanceAccount(
  accNo: 12110001,
  accName: 'الصندوق الرئيسي',
  curNo: 1,
  curName: 'ريال يمني',
  boxKind: 'cash',
);

/// قيد الشاشة الوهمي؛ `editable: false` يحاكي قيداً جاء من النظام الآخر
/// The fake screen entry; `editable: false` stands in for an entry from the other system.
JournalEntryDetail _detail({bool editable = true}) =>
    JournalEntryDetail.fromJson({
  'entry_no': 4260000123,
  'status': 'posted',
  'date': '2026-11-18',
  'details': 'قيد اختبار الشاشة',
  'type_no': 1,
  'type_name': 'قيد يومية',
  'source_name': 'الحسابات',
  'editable': editable,
  'lines': [
    {
      'acc_no': 12110001,
      'acc_name': 'الصندوق الرئيسي',
      'cur_no': 1,
      'cur_name': 'ريال يمني',
      'debit': 250,
      'credit': 0,
      'price': 1,
      'sub_details': 'قبض',
    },
    {
      'acc_no': 12310001,
      'acc_name': 'عميل تجريبي',
      'cur_no': 1,
      'cur_name': 'ريال يمني',
      'debit': 0,
      'credit': 250,
      'price': 1,
      'sub_details': 'سداد',
    },
  ],
  'totals': {'debit': 250, 'credit': 250},
  'amount_words': 'مئتان وخمسون ريالاً يمنياً فقط',
  'audit': {'created_by_name': 'مدير النظام', 'created_on': '2026-11-18 10:30'},
});

final _voucher = VoucherDetail.fromJson({
  'direction': 'receipt',
  'source': 'cash',
  'no': 4321,
  'year': 2026,
  'date': '2026-11-18',
  'acc_no': 12310001,
  'acc_name': 'عميل تجريبي',
  'amount': 500,
  'cur_no': 1,
  'cur_name': 'ريال يمني',
  'details': 'قبض دفعة',
  'entry_no': 1260000432,
  'cust_no': 15,
  'box_acc_no': 12110001,
  'lines_count': 2,
  'editable': true,
  'amount_words': 'خمسمائة ريال يمني فقط',
  'cur_price': 1,
  'box': {
    'acc_no': 12110001,
    'acc_name': 'الصندوق الرئيسي',
    'cur_no': 1,
    'cur_name': 'ريال يمني',
  },
  'voucher_lines': [
    {'acc_no': 12310001, 'acc_name': 'عميل تجريبي', 'amount': 500},
  ],
  'audit': {'created_by_name': 'موظف', 'created_on': '2026-11-18 09:00'},
  'entry': {
    'entry_no': 1260000432,
    'lines': [
      {
        'acc_no': 12110001,
        'acc_name': 'الصندوق الرئيسي',
        'debit': 500,
        'credit': 0,
        'price': 1,
      },
      {
        'acc_no': 12310001,
        'acc_name': 'عميل تجريبي',
        'debit': 0,
        'credit': 500,
        'price': 1,
      },
    ],
    'totals': {'debit': 500, 'credit': 500},
  },
});

class _Repository implements FinanceRepository {
  final saved = <EntryFormData>[];
  final bool readOnly;
  _Repository({this.readOnly = false});

  @override
  Future<FinanceReference> fetchReference({CancelToken? cancelToken}) async =>
      FinanceReference(
        entryTypes: const [
          FinanceEntryType(no: 1, name: 'قيد يومية', source: 'الحسابات'),
        ],
        boxes: const [_cashBox],
        currencies: const [
          FinanceCurrency(curNo: 1, curName: 'ريال يمني', price: 1),
        ],
        chequeTypes: const [
          FinanceChequeType(value: 1, label: 'حوالة / إشعار'),
        ],
        defaultCash: 12110001,
        today: DateTime(2026, 11, 18),
      );

  @override
  Future<List<FinanceAccount>> fetchAccounts(
    String query, {
    CancelToken? cancelToken,
  }) async => const [_cashBox];

  @override
  Future<JournalEntryDetail> fetchEntry(
    EntryKey key, {
    CancelToken? cancelToken,
  }) async => _detail(editable: !readOnly);

  @override
  Future<VoucherDetail> fetchVoucher(
    VoucherKey key, {
    CancelToken? cancelToken,
  }) async => _voucher;

  @override
  Future<EntryKey> saveEntry(
    EntryFormData form, {
    EntryKey? existing,
    CancelToken? cancelToken,
  }) async {
    saved.add(form);

    return (status: form.mode.status, entryNo: 4260009999);
  }

  @override
  Future<FinancePage<JournalEntrySummary>> fetchEntries(
    EntryStatus status, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async => FinancePage(
    items: const [],
    total: 0,
    page: 1,
    pages: 0,
    limit: limit,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Set<String> codes = const {},
  _Repository? repository,
  double width = 360,
  double height = 800,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        authNotifierProvider.overrideWith(() => _Auth(codes)),
        appConfigNotifierProvider.overrideWith(_StubConfig.new),
        financeRepositoryProvider.overrideWithValue(repository ?? _Repository()),
      ],
      child: MaterialApp(
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [Locale('ar', 'SA')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.25)),
              child: child!,
            ),
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pickAccount(WidgetTester tester) async {
  await tester.tap(find.text('اختيار الحساب').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('الصندوق الرئيسي').first);
  await tester.pumpAndSettle();
}

void main() {
  group('finance dashboard', () {
    testWidgets('shows only the cards the user may open', (tester) async {
      await _pump(
        tester,
        const FinanceDashboardScreen(),
        codes: {Perm.journalView},
      );

      // اللوحة بطاقات دخول لا أزرار إنشاء: كل بطاقة خلف صلاحية العرض الخاصة بها
      // The dashboard is entry cards only: each one sits behind its own view grant.
      expect(find.text('القيود العامة'), findsOneWidget);
      expect(find.text('سندات القبض'), findsNothing);
      expect(find.text('احتساب الأجور'), findsNothing);
      expect(find.text('البحث عن عملية مالية'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a user with no finance grant is told plainly', (tester) async {
      await _pump(tester, const FinanceDashboardScreen());

      expect(find.text('لا تملك أي صلاحية في قسم القيود والسندات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a write grant without its view grant opens no card', (
      tester,
    ) async {
      await _pump(
        tester,
        const FinanceDashboardScreen(),
        codes: {
          Perm.journalTempView,
          Perm.journalTempCreate,
          Perm.receiptsCreate,
        },
      );

      // منح الإنشاء وحده لا يفتح بطاقة السند: كانت ستُرفض أول ضغطة على الخادم
      // A create grant alone does not surface the voucher card: the server would refuse it.
      expect(find.text('القيود المؤقتة'), findsOneWidget);
      expect(find.text('سندات القبض'), findsNothing);
      expect(find.text('سندات الصرف'), findsNothing);
    });
  });

  group('entry form', () {
    testWidgets('starts with two lines and refuses an unbalanced entry', (
      tester,
    ) async {
      final repo = _Repository();
      await _pump(
        tester,
        Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EntryFormScreen(
                              mode: EntryFormMode.temp,
                            ),
                          ),
                        ),
                    child: const Text('فتح النموذج'),
                  ),
                ),
              ),
        ),
        codes: {Perm.journalTempCreate},
        repository: repo,
      );
      await tester.tap(find.text('فتح النموذج'));
      await tester.pumpAndSettle();

      expect(find.text('سطور القيد (2)'), findsOneWidget);

      await _pickAccount(tester);
      await _pickAccount(tester);
      expect(find.text('12110001 — الصندوق الرئيسي'), findsNWidgets(2));

      await tester.enterText(
        find.widgetWithText(TextField, 'بيان القيد'),
        'قيد اختبار',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'مدين').at(0),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'مدين').at(1),
        '50',
      );
      await tester.scrollUntilVisible(
        find.text('حفظ القيد'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('حفظ القيد'));
      await tester.pumpAndSettle();

      expect(find.textContaining('القيد غير متوازن'), findsOneWidget);
      expect(repo.saved, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a balanced entry reaches the repository once', (tester) async {
      final repo = _Repository();
      await _pump(
        tester,
        Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EntryFormScreen(
                              mode: EntryFormMode.temp,
                            ),
                          ),
                        ),
                    child: const Text('فتح النموذج'),
                  ),
                ),
              ),
        ),
        codes: {Perm.journalTempCreate},
        repository: repo,
      );
      await tester.tap(find.text('فتح النموذج'));
      await tester.pumpAndSettle();

      await _pickAccount(tester);
      await _pickAccount(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'بيان القيد'),
        'قيد اختبار',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'مدين').at(0),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'دائن').at(1),
        '100',
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('متوازن'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('متوازن'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('حفظ القيد'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('حفظ القيد'));
      await tester.pumpAndSettle();

      expect(repo.saved, hasLength(1));
      expect(repo.saved.single.lines, hasLength(2));
      expect(repo.saved.single.totals.isBalanced, isTrue);
      expect(find.text('فتح النموذج'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('document views', () {
    testWidgets('the entry sheet renders its lines, words and audit at 320', (
      tester,
    ) async {
      await _pump(
        tester,
        EntryViewScreen(
          entryKey: (status: EntryStatus.posted, entryNo: 4260000123),
        ),
        codes: {Perm.journalView},
        width: 320,
      );

      expect(find.textContaining('قيد يومية'), findsWidgets);
      expect(find.textContaining('مئتان وخمسون'), findsOneWidget);
      expect(find.textContaining('أُنشئ بواسطة'), findsOneWidget);
      // لا عناوين أقسام ولا حقول حالة/نوع في أي مستند
      // No section headings and no state/type fields in any document.
      expect(find.text('بيانات القيد'), findsNothing);
      expect(find.text('المبلغ والتفقيط'), findsNothing);
      expect(find.text('الحالة'), findsNothing);
      expect(find.text('نوع القيد'), findsNothing);
      expect(find.text('نوع السند'), findsNothing);
      // الخلاصة سطر واحد: إجمالي القيد ونصّه كتابةً فقط
      // One summary line: the entry total and its words, nothing else.
      expect(find.textContaining('إجمالي القيد'), findsOneWidget);
      expect(find.textContaining('إجمالي المدين'), findsNothing);
      expect(find.textContaining('إجمالي الدائن'), findsNothing);
      expect(find.text('المبلغ كتابةً'), findsNothing);
      // حقول محذوفة من المستندات كلها: الفرع، عدد السطور، عدد الحسابات، متوازن
      // Fields deleted from every finance document: branch, line count, account count, balanced.
      // «الفرع» يقارن نصاً كاملاً، لأن عمود «البيان الفرعي» في الجدول يحوي الحروف نفسها.
      expect(find.textContaining('متوازن'), findsNothing);
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد السطور'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      // البيان صف واحد له وحده، وشريط التعريف يحمل التاريخ والمصدر
      // The description owns one row; the identity strip carries date and source.
      expect(find.text('البيان'), findsOneWidget);
      expect(find.textContaining('التاريخ'), findsOneWidget);
      // جدول السطور يعرض كل أعمدته في عرض الشاشة نفسه، بلا شريط تمرير جانبي
      // Every column of the lines table is on screen at 320px: no sideways scrollbar.
      for (final column in [
        'رقم الحساب',
        'اسم الحساب',
        'العملة',
        'مدين',
        'دائن',
        'البيان الفرعي',
        'العميل',
      ]) {
        expect(find.text(column), findsOneWidget);
      }
      final horizontal = tester
          .widgetList<Scrollable>(find.byType(Scrollable))
          .where((scrollable) => scrollable.axis == Axis.horizontal);
      expect(horizontal, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an entry from the other system says only that it is read-only', (
      tester,
    ) async {
      await _pump(
        tester,
        EntryViewScreen(
          entryKey: (status: EntryStatus.posted, entryNo: 4260000123),
        ),
        codes: {Perm.journalView, Perm.journalUpdate},
        repository: _Repository(readOnly: true),
        width: 320,
      );

      // لا «قيد صادر من نظام آخر — للعرض فقط» ولا زر تعديل يرفضه الخادم
      // No "came from another system" sentence, and no edit button the server would refuse.
      expect(find.textContaining('صادر من نظام'), findsNothing);
      expect(find.textContaining('لنظام آخر'), findsNothing);
      expect(find.textContaining('للعرض فقط'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      // المصدر بقي حقلاً في شبكة البيانات، لا شريط تحذير فوق الورقة
      // The source survives as one field of the grid, not as a warning strip over the paper.
      expect(find.textContaining('المصدر'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the voucher sheet merges its money section and drops the boxes', (
      tester,
    ) async {
      await _pump(
        tester,
        const VoucherViewScreen(
          voucherKey: (
            direction: VoucherDirection.receipt,
            source: VoucherSource.cash,
            no: 4321,
            year: 2026,
          ),
        ),
        codes: {Perm.receiptsView},
        width: 360,
      );

      // الطرف والمبلغ مباشرة: لا عناوين أقسام ولا مربعات
      // Party and money shown directly: no section headings, no boxes.
      expect(find.text('الطرف'), findsNothing);
      expect(find.text('المبلغ والتفقيط'), findsNothing);
      expect(find.text('نوع السند'), findsNothing);
      expect(find.text('استلمنا من'), findsOneWidget);
      expect(find.textContaining('إجمالي السند'), findsOneWidget);
      expect(find.text('المبلغ كتابةً'), findsNothing);
      expect(find.textContaining('خمسمائة ريال يمني فقط'), findsOneWidget);
      // البيان صف له وحده، والصندوق باسمه لا برقمه
      expect(find.text('البيان'), findsOneWidget);
      expect(find.text('قبض دفعة'), findsWidgets);
      expect(find.text('الصندوق'), findsOneWidget);
      expect(find.text('الصندوق الرئيسي'), findsOneWidget);
      // الحقول المحذوفة لا تظهر في قالب السند أيضاً
      expect(find.text('الفرع'), findsNothing);
      expect(find.textContaining('عدد الحسابات'), findsNothing);
      expect(find.textContaining('متوازن'), findsNothing);
      // شريط التعريف يحمل رقم القيد بدل تكراره داخل الحقول
      expect(find.textContaining('رقم القيد'), findsOneWidget);
      // سطر التدقيق في نهاية السند قبل التذييل
      expect(find.textContaining('أُنشئ بواسطة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the voucher screen switches between its two templates', (
      tester,
    ) async {
      await _pump(
        tester,
        const VoucherViewScreen(
          voucherKey: (
            direction: VoucherDirection.receipt,
            source: VoucherSource.cash,
            no: 4321,
            year: 2026,
          ),
        ),
        codes: {Perm.receiptsView},
      );

      expect(find.text('استلمنا من'), findsOneWidget);
      expect(find.text('خمسمائة ريال يمني فقط'), findsOneWidget);

      await tester.tap(find.text('قالب القيد'));
      await tester.pumpAndSettle();

      expect(find.text('استلمنا من'), findsNothing);
      expect(find.textContaining('إجمالي القيد'), findsOneWidget);
      expect(find.textContaining('إجمالي المدين'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
