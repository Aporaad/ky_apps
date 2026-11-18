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

final _detail = JournalEntryDetail.fromJson({
  'entry_no': 4260000123,
  'status': 'posted',
  'date': '2026-11-18',
  'details': 'قيد اختبار الشاشة',
  'type_no': 1,
  'type_name': 'قيد يومية',
  'source_name': 'الحسابات',
  'editable': true,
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
  }) async => _detail;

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

      expect(find.text('القيود المرحلة'), findsOneWidget);
      expect(find.text('سندات القبض'), findsNothing);
      expect(find.text('احتساب الأجور'), findsNothing);
      expect(find.text('قيد مؤقت جديد'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a user with no finance grant is told plainly', (tester) async {
      await _pump(tester, const FinanceDashboardScreen());

      expect(find.text('لا تملك أي صلاحية في قسم القيود والسندات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the create buttons follow their write grants', (tester) async {
      await _pump(
        tester,
        const FinanceDashboardScreen(),
        codes: {
          Perm.journalTempView,
          Perm.journalTempCreate,
          Perm.receiptsCreate,
        },
      );

      expect(find.text('قيد مؤقت جديد'), findsOneWidget);
      expect(find.text('سند قبض'), findsOneWidget);
      expect(find.text('سند صرف'), findsNothing);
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

      expect(find.text('قيد يومية'), findsWidgets);
      expect(find.textContaining('مئتان وخمسون'), findsOneWidget);
      expect(find.textContaining('متوازن'), findsOneWidget);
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

      expect(find.text('استلمنا من السيد / السادة'), findsOneWidget);
      expect(find.text('خمسمائة ريال يمني فقط'), findsOneWidget);

      await tester.tap(find.text('قالب القيد'));
      await tester.pumpAndSettle();

      expect(find.text('استلمنا من السيد / السادة'), findsNothing);
      expect(find.textContaining('إجمالي المدين'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
