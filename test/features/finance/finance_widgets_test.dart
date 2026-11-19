import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/finance/data/models/finance_form_models.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/finance_parse.dart';
import 'package:ky_apps/features/finance/data/models/finance_reference_model.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/providers/finance_providers.dart';
import 'package:ky_apps/features/finance/presentation/screens/journal_entries_screen.dart';
import 'package:ky_apps/features/finance/presentation/screens/temp_entries_screen.dart';
import 'package:ky_apps/features/finance/presentation/screens/vouchers_screen.dart';
import 'package:ky_apps/features/finance/presentation/widgets/account_picker_sheet.dart';
import 'package:ky_apps/features/finance/presentation/widgets/entry_card.dart';
import 'package:ky_apps/features/finance/presentation/widgets/finance_filter_sheet.dart';
import 'package:ky_apps/features/finance/presentation/widgets/finance_sort_sheet.dart';
import 'package:ky_apps/features/finance/presentation/widgets/voucher_card.dart';

class _Auth extends AuthNotifier {
  final Set<String> codes;
  _Auth(this.codes);
  @override
  AuthState build() => AuthState(isAuthenticated: true, permissions: codes);
}

class _Repository implements FinanceRepository {
  final entryRequests =
      <({EntryStatus status, FinanceListQuery query, int page})>[];
  final voucherRequests = <VoucherListKey>[];
  final voucherQueries = <FinanceListQuery>[];
  final accountQueries = <String>[];
  bool fail = false;
  bool empty = false;
  int pages = 1;
  int deletes = 0;
  int posts = 0;

  @override
  Future<FinancePage<JournalEntrySummary>> fetchEntries(
    EntryStatus status, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    entryRequests.add((status: status, query: query, page: page));
    if (fail) throw const FinanceException('تعذر تحميل القيود');
    return FinancePage(
      items:
          empty
              ? []
              : [
                JournalEntrySummary(
                  entryNo: page,
                  status: status,
                  typeNo: 1,
                  details: 'بيان قيد للتجربة',
                  editable: true,
                  total: 125,
                  linesCount: 2,
                ),
              ],
      total: pages,
      page: page,
      pages: pages,
      limit: limit,
    );
  }

  @override
  Future<FinancePage<VoucherSummary>> fetchVouchers(
    VoucherListKey key, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    voucherRequests.add(key);
    voucherQueries.add(query);
    return FinancePage(
      items: [
        VoucherSummary(
          key: (
            direction: key.direction,
            source: VoucherSource.cash,
            no: 9,
            year: 2026,
          ),
          editable: true,
        ),
      ],
      total: 1,
      page: 1,
      pages: 1,
      limit: 20,
    );
  }

  @override
  Future<FinanceReference> fetchReference({CancelToken? cancelToken}) async =>
      FinanceReference(
        entryTypes: [
          const FinanceEntryType(no: 1, name: 'يومية', source: 'الحسابات'),
        ],
        currencies: [const FinanceCurrency(curNo: 1, curName: 'ريال يمني')],
      );

  @override
  Future<List<FinanceAccount>> fetchAccounts(
    String query, {
    CancelToken? cancelToken,
  }) async {
    accountQueries.add(query);
    return [
      const FinanceAccount(
        accNo: 12110001,
        accName: 'الصندوق الرئيسي',
        curName: 'ريال يمني',
      ),
    ];
  }

  @override
  Future<void> deleteEntry(EntryKey key, {CancelToken? cancelToken}) async {
    deletes++;
  }

  @override
  Future<EntryKey> postEntry(int entryNo, {CancelToken? cancelToken}) async {
    posts++;
    return (status: EntryStatus.posted, entryNo: entryNo);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Set<String> codes = const {},
  _Repository? repository,
  double width = 320,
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
        financeRepositoryProvider.overrideWithValue(
          repository ?? _Repository(),
        ),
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

Widget _card(Widget child) => Scaffold(
  body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child),
);

const _entry = JournalEntrySummary(
  entryNo: 4260000001,
  status: EntryStatus.temp,
  details: 'قيد اختبار',
  editable: true,
  total: 125,
  linesCount: 2,
);
const _voucherKey = (
  direction: VoucherDirection.payment,
  source: VoucherSource.bank,
  no: 99999,
  year: 2026,
);

void main() {
  testWidgets('temporary card shows exactly the granted actions', (
    tester,
  ) async {
    Widget card() => _card(
      EntryCard(
        entry: _entry,
        onTap: () {},
        onEdit: () {},
        onPost: () {},
        onDelete: () {},
      ),
    );
    await _pump(tester, card());
    expect(find.byTooltip('تعديل القيد'), findsNothing);
    expect(find.byTooltip('ترحيل القيد'), findsNothing);
    expect(find.byTooltip('حذف القيد'), findsNothing);
    await _pump(
      tester,
      card(),
      codes: {Perm.journalTempUpdate, Perm.journalTempPost},
    );
    expect(find.byTooltip('تعديل القيد'), findsOneWidget);
    expect(find.byTooltip('ترحيل القيد'), findsOneWidget);
    expect(find.byTooltip('حذف القيد'), findsNothing);
  });

  testWidgets('closing edit requires the update and closing grants together', (
    tester,
  ) async {
    const entry = JournalEntrySummary(
      entryNo: 1,
      status: EntryStatus.posted,
      typeNo: 100,
      editable: true,
    );
    final card = _card(EntryCard(entry: entry, onTap: () {}, onEdit: () {}));
    await _pump(tester, card, codes: {Perm.journalUpdate});
    expect(find.byTooltip('تعديل القيد'), findsNothing);
    await _pump(
      tester,
      card,
      codes: {Perm.journalUpdate, Perm.journalClosingCreate},
    );
    expect(find.byTooltip('تعديل القيد'), findsOneWidget);
  });

  testWidgets(
    'other-system entries and invoice-linked vouchers remain read-only',
    (tester) async {
      await _pump(
        tester,
        _card(
          Column(
            children: [
              EntryCard(
                entry: const JournalEntrySummary(
                  entryNo: 1,
                  status: EntryStatus.posted,
                  typeNo: 10,
                  sourceName: 'المبيعات',
                  editable: true,
                ),
                onTap: () {},
                onEdit: () {},
                onDelete: () {},
              ),
              VoucherCard(
                voucher: const VoucherSummary(
                  key: _voucherKey,
                  billNo: 3,
                  editable: true,
                ),
                onTap: () {},
                onEdit: () {},
                onDelete: () {},
              ),
            ],
          ),
        ),
        codes: {'system.*'},
      );
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      // البطاقة لا تعرض المصدر ولا تشرح سبب المنع — ذلك شاشة الاستعراض
      expect(find.textContaining('المصدر'), findsNothing);
      expect(find.textContaining('صادر من نظام'), findsNothing);
      expect(find.text('مرتبط بفاتورة — للعرض فقط'), findsOneWidget);
    },
  );

  testWidgets(
    'cards wrap long Arabic content and fit money at 320px with large text',
    (tester) async {
      final long = List.filled(9, 'بيان عربي طويل بدون اقتصاص').join(' ');
      await _pump(
        tester,
        _card(
          Column(
            children: [
              EntryCard(
                entry: JournalEntrySummary(
                  entryNo: 4260000001,
                  status: EntryStatus.temp,
                  details: long,
                  sourceName: long,
                  createdByName: long,
                  total: 999999999999.99,
                  editable: true,
                ),
                onTap: () {},
                onEdit: () {},
                onPost: () {},
                onDelete: () {},
              ),
              VoucherCard(
                voucher: VoucherSummary(
                  key: _voucherKey,
                  details: long,
                  accName: long,
                  amount: 999999999999.99,
                  curName: 'ريال يمني',
                  bankName: long,
                  linesCount: 5,
                  editable: true,
                ),
                onTap: () {},
                onEdit: () {},
                onDelete: () {},
              ),
            ],
          ),
        ),
        codes: {'system.*'},
      );
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -1500),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('متعدد'), findsOneWidget);
      expect(find.text(long), findsWidgets);
    },
  );

  testWidgets('entry deletion and posting require explicit confirmation', (
    tester,
  ) async {
    var deleted = 0;
    var posted = 0;
    await _pump(
      tester,
      _card(
        EntryCard(
          entry: _entry,
          onTap: () {},
          onDelete: () => deleted++,
          onPost: () => posted++,
        ),
      ),
      codes: {Perm.journalTempDelete, Perm.journalTempPost},
    );
    await tester.tap(find.byTooltip('حذف القيد'));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    await tester.tap(find.byTooltip('حذف القيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'حذف'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
    await tester.tap(find.byTooltip('ترحيل القيد'));
    await tester.pumpAndSettle();
    expect(posted, 0);
    await tester.tap(find.widgetWithText(TextButton, 'ترحيل'));
    await tester.pumpAndSettle();
    expect(posted, 1);
  });

  testWidgets('voucher deletion confirmation contains source number and year', (
    tester,
  ) async {
    var deleted = false;
    await _pump(
      tester,
      _card(
        VoucherCard(
          voucher: const VoucherSummary(key: _voucherKey, editable: true),
          onTap: () {},
          onDelete: () => deleted = true,
        ),
      ),
      codes: {Perm.paymentsDelete},
    );
    await tester.tap(find.byTooltip('حذف السند'));
    await tester.pumpAndSettle();
    expect(find.textContaining('سند صرف بنكي 99999/2026'), findsOneWidget);
    expect(deleted, isFalse);
    await tester.tap(find.widgetWithText(TextButton, 'حذف'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets(
    'general list hides unauthorized tabs and uses the shared temp body',
    (tester) async {
      final repo = _Repository();
      EntryFormMode? created;
      await _pump(
        tester,
        JournalEntriesScreen(
          onOpen: (_) {},
          onEdit: (_) {},
          onOpenVoucher: (_) {},
          onCreate: (mode) => created = mode,
        ),
        repository: repo,
        codes: {Perm.journalTempView, Perm.journalTempCreate},
      );
      expect(find.widgetWithText(Tab, 'المرحلة'), findsNothing);
      expect(find.widgetWithText(Tab, 'المؤقتة'), findsOneWidget);
      expect(
        repo.entryRequests.map((r) => r.status),
        everyElement(EntryStatus.temp),
      );
      // القائمة تفتح على القيود اليدوية وحدها — والقيود المؤقتة كلها يدوية
      expect(repo.entryRequests.first.query.filters.editable, isTrue);
      // الفلترة والترتيب والتحديث أيقونات في الشريط العلوي، لا أزرار داخل القائمة
      expect(find.byTooltip('فلترة'), findsOneWidget);
      expect(find.byTooltip('ترتيب: التاريخ'), findsOneWidget);
      expect(find.byTooltip('تحديث'), findsOneWidget);
      expect(find.text('فلترة'), findsNothing);
      // طباعة القائمة وتصديرها خرجا من واجهة القائمة
      expect(find.byTooltip('طباعة القائمة'), findsNothing);
      expect(find.byTooltip('تصدير القائمة'), findsNothing);
      expect(find.byIcon(Icons.print_outlined), findsNothing);
      expect(find.byIcon(Icons.file_download_outlined), findsNothing);
      await tester.tap(find.text('قيد جديد'));
      expect(created, EntryFormMode.temp);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('posted entries open filtered to manual ones only', (
    tester,
  ) async {
    final repo = _Repository();
    await _pump(
      tester,
      JournalEntriesScreen(
        onOpen: (_) {},
        onEdit: (_) {},
        onOpenVoucher: (_) {},
        onCreate: (_) {},
      ),
      repository: repo,
      codes: {Perm.journalView, Perm.journalCreate},
    );
    expect(repo.entryRequests.first.query.filters.editable, isTrue);
    expect(repo.entryRequests.first.query.toQuery()['editable'], 1);
    expect(find.byTooltip('فلترة'), findsOneWidget);
  });

  testWidgets('receipt vouchers open filtered to the unlinked ones', (
    tester,
  ) async {
    final repo = _Repository();
    await _pump(
      tester,
      VouchersScreen(
        direction: VoucherDirection.receipt,
        onOpen: (_) {},
        onEdit: (_) {},
        onCreate: () {},
      ),
      repository: repo,
      codes: {Perm.receiptsView},
    );
    expect(repo.voucherQueries.first.filters.linked, isFalse);
    expect(repo.voucherQueries.first.toQuery()['linked'], 0);
  });

  testWidgets('payment vouchers carry no invoice-link filter', (
    tester,
  ) async {
    final repo = _Repository();
    await _pump(
      tester,
      VouchersScreen(
        direction: VoucherDirection.payment,
        onOpen: (_) {},
        onEdit: (_) {},
        onCreate: () {},
      ),
      repository: repo,
      codes: {Perm.paymentsView},
    );
    // سندات الصرف لا تحمل رقم فاتورة أصلاً، فالفِلتر الافتراضي بلا معنى هنا
    // A payment voucher never stores a bill number, so the link filter is meaningless here.
    expect(repo.voucherQueries.first.filters.linked, isNull);
  });

  testWidgets('no list grant means no HTTP request', (tester) async {
    final repo = _Repository();
    await _pump(
      tester,
      JournalEntriesScreen(
        onOpen: (_) {},
        onEdit: (_) {},
        onOpenVoucher: (_) {},
        onCreate: (_) {},
      ),
      repository: repo,
    );
    expect(repo.entryRequests, isEmpty);
  });

  testWidgets(
    'standalone temporary screen searches with debounce and retries failures',
    (tester) async {
      final repo = _Repository()..fail = true;
      await _pump(
        tester,
        TempEntriesScreen(
          onOpen: (_) {},
          onEdit: (_) {},
          onOpenVoucher: (_) {},
          onCreate: (_) {},
        ),
        repository: repo,
        codes: {Perm.journalTempView},
      );
      expect(find.text('تعذر تحميل القيود'), findsOneWidget);
      repo.fail = false;
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.byType(EntryCard), findsOneWidget);
      final before = repo.entryRequests.length;
      await tester.enterText(find.byType(TextField), 'new');
      await tester.pump(const Duration(milliseconds: 299));
      expect(repo.entryRequests.length, before);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pumpAndSettle();
      expect(repo.entryRequests.last.query.search, 'new');
      expect(repo.entryRequests.length, before + 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('both voucher directions have four isolated kinds', (
    tester,
  ) async {
    for (final direction in VoucherDirection.values) {
      final repo = _Repository();
      await _pump(
        tester,
        VouchersScreen(
          direction: direction,
          onOpen: (_) {},
          onEdit: (_) {},
          onCreate: () {},
        ),
        repository: repo,
        codes: {direction.viewCode},
      );
      expect(find.byType(Tab), findsNWidgets(4));
      await tester.ensureVisible(find.widgetWithText(Tab, 'المتعدد'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, 'المتعدد'));
      await tester.pumpAndSettle();
      expect(
        repo.voucherRequests,
        contains((direction: direction, kind: VoucherKind.multi)),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('sort sheet offers only supported fields', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: FinanceSortSheet(query: FinanceListQuery())),
    );
    expect(find.text('الاسم'), findsNothing);
    expect(find.text('المبلغ'), findsOneWidget);
    expect(find.text('الرقم'), findsOneWidget);
    expect(find.text('التاريخ'), findsOneWidget);
  });

  testWidgets('filter sheet refuses reversed dates and invalid amounts', (
    tester,
  ) async {
    await _pump(
      tester,
      Scaffold(
        body: FinanceFilterSheet(
          status: EntryStatus.temp,
          initial: FinanceFilters(
            fromDate: DateTime(2026, 2, 2),
            toDate: DateTime(2026, 2, 1),
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('تطبيق الفلاتر'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('تطبيق الفلاتر'));
    await tester.pumpAndSettle();
    expect(find.text('بداية الفترة تتجاوز نهايتها'), findsOneWidget);
    expect(find.text('نوع القيد'), findsNothing);
    expect(find.text('عمليات المستخدم الحالي فقط'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'filter rejects invalid numbers even after their field scrolls away',
    (tester) async {
      await _pump(
        tester,
        const Scaffold(
          body: FinanceFilterSheet(
            status: EntryStatus.temp,
            initial: FinanceFilters(),
          ),
        ),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'أقل مبلغ'),
        'invalid',
      );
      await tester.scrollUntilVisible(
        find.text('تطبيق الفلاتر'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('تطبيق الفلاتر'));
      await tester.pumpAndSettle();
      expect(find.text('أدخل رقماً صالحاً'), findsWidgets);
      expect(find.byType(FinanceFilterSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('account picker debounces and displays full account identity', (
    tester,
  ) async {
    final repo = _Repository();
    await _pump(
      tester,
      const Scaffold(body: AccountPickerSheet()),
      repository: repo,
    );
    expect(find.text('الصندوق الرئيسي'), findsOneWidget);
    expect(find.textContaining('12110001'), findsOneWidget);
    final before = repo.accountQueries.length;
    await tester.enterText(find.byType(TextField), 'الصندوق');
    await tester.pump(const Duration(milliseconds: 299));
    expect(repo.accountQueries.length, before);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pumpAndSettle();
    expect(repo.accountQueries.last, 'الصندوق');
    expect(tester.takeException(), isNull);
  });
}
