import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/core/theme/app_colors.dart';
import 'package:ky_apps/features/accounts/data/models/account_model.dart';
import 'package:ky_apps/features/accounts/data/repositories/account_repository.dart';
import 'package:ky_apps/features/accounts/presentation/providers/accounts_provider.dart';
import 'package:ky_apps/features/accounts/presentation/screens/account_tree_screen.dart';
import 'package:ky_apps/features/accounts/presentation/utils/account_tree_flatten.dart';
import 'package:ky_apps/features/accounts/presentation/utils/tree_row_layout.dart';
import 'package:ky_apps/features/accounts/presentation/widgets/account_details_sheet.dart';
import 'package:ky_apps/features/accounts/presentation/widgets/account_tree_row_tile.dart';
import 'package:ky_apps/features/accounts/presentation/widgets/tree_export_menu.dart';
import 'package:ky_apps/features/auth/data/models/permission_snapshot_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';

/// اختبار شاشة الشجرة المعاد بناؤها: قائمة مسطّحة واحدة، توسيع كسول يجلب صفحة
/// أبناء، زر الكشف حسب الصلاحية، وقائمة التصدير حسب الصلاحية.
/// Rebuilt tree screen: one flat ListView, expansion that pulls a page of leaves,
/// the per-row reveal button gated by permission, and the export menu gated too.
/// Dio is stubbed at the repository seam.

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

AuthState _stateWith(List<String> codes, {bool isAdmin = false}) =>
    AuthState(isAuthenticated: true, isAdmin: isAdmin).withPermissions(
      PermissionSnapshot(
        userId: isAdmin ? 1 : 2,
        isAdmin: isAdmin,
        permissions: codes,
      ),
    );

AccountTreeNode _group() => const AccountTreeNode(
  id: 'group_3',
  name: 'موظفون',
  level: 'group',
  groupId: 3,
  accPart: 1291,
  accountCount: 108,
  hasChildren: true,
  debit: 900,
  credit: 100,
  balance: 800,
  movements: 12,
);

AccountTreeNode _root() => AccountTreeNode(
  id: 'acc_1',
  name: 'قسم الأمانة',
  level: 'account',
  accNo: 1,
  balance: 800,
  hasChildren: true,
  children: [_group()],
);

/// Stub repository: skeleton, one page of leaves, and search — all canned.
class _FakeTreeRepo extends AccountRepository {
  _FakeTreeRepo({this.tree = const [], this.treeFailure})
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1',
        ),
      );

  final List<AccountTreeNode> tree;
  final String? treeFailure;

  int childrenCalls = 0;
  String? lastChildrenLevel;

  @override
  Future<List<AccountTreeNode>> fetchAccountTree({
    String? fromDate,
    String? toDate,
    CancelToken? cancelToken,
  }) async {
    await Future<void>.delayed(Duration.zero);
    if (treeFailure != null) throw Exception(treeFailure);
    return tree;
  }

  @override
  Future<TreeChildrenResult> fetchTreeChildren({
    required String level,
    int? groupId,
    int? accPart,
    String search = '',
    String sort = 'acc_no',
    String dir = 'asc',
    int page = 1,
    int limit = 50,
    String? fromDate,
    String? toDate,
    CancelToken? cancelToken,
  }) async {
    childrenCalls++;
    lastChildrenLevel = level;
    await Future<void>.delayed(Duration.zero);
    return TreeChildrenResult(
      leaves: const [
        AccountLeafModel(accNo: 12910001, accName: 'موظف تجريبي', net: 800),
      ],
      total: 108,
      page: page,
      limit: limit,
      totalPages: 3,
      hasMore: page < 3,
    );
  }

  @override
  Future<List<AccountTreeNode>> searchAccounts(
    String query, {
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    await Future<void>.delayed(Duration.zero);
    return const [
      AccountTreeNode(
        id: 'chart_11010001',
        name: 'نقدية بالصندوق',
        level: 'chart',
        accNo: 11010001,
        parentPath: 'الأصول / النقدية',
        balance: 42,
      ),
    ];
  }
}

Future<_Harness> _pumpTree(
  WidgetTester tester, {
  required AccountRepository repo,
  required List<String> codes,
  bool isAdmin = false,
  Size surface = const Size(1200, 900),
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _StubAuthNotifier(_stateWith(codes, isAdmin: isAdmin)),
        ),
        accountRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(locale: Locale('ar'), home: AccountTreeScreen()),
    ),
  );
  await tester.pumpAndSettle();

  return _Harness(tester, repo);
}

class _Harness {
  _Harness(this.tester, this.repo);
  final WidgetTester tester;
  final AccountRepository repo;

  /// فتح سطر هيكلي بالنقر على اسمه.
  /// Tapping a row: the row also carries a double-tap-to-reveal gesture, so Flutter
  /// holds the single tap until the double-tap window (300ms) expires. Pumping past it
  /// is what a real user waits through — `pumpAndSettle()` alone returns too early.
  Future<void> expand(String label) async {
    await tester.tap(find.text(label).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }
}

void main() {
  test(
    'foreign currency lookup prefers the account currency among buckets',
    () {
      final row = AccountTreeRow.leaf(
        leaf: const AccountLeafModel(
          accNo: 12922001,
          accName: 'حساب متعدد العملات',
          currencies: [
            AccountCurrencyBucket(curNo: 3, debit: 90, net: 90),
            AccountCurrencyBucket(curNo: 2, debit: 12, net: 12),
          ],
        ),
        depth: 0,
        hostId: 'group_3',
      );

      expect(row.foreignCurrency?.curNo, 2);
      expect(row.foreignCurrency?.net, 12);
    },
  );

  testWidgets(
    'account details show original and local counterpart separately',
    (tester) async {
      final row = AccountTreeRow.structural(
        depth: 0,
        node: const AccountTreeNode(
          id: 'chart_12922001',
          level: 'chart',
          accNo: 12922001,
          name: 'حساب بالدولار',
          curNo: 2,
          currency: AccountCurrencyInfo(curNo: 2, name: 'دولار', code: 'USD'),
          balance: 45678.90,
          currencies: [
            AccountCurrencyBucket(
              curNo: 2,
              currency: AccountCurrencyInfo(
                curNo: 2,
                name: 'دولار',
                code: 'USD',
              ),
              localCurrency: AccountCurrencyInfo(
                curNo: 1,
                name: 'ريال يمني',
                code: 'ر.ي',
              ),
              net: 123.45,
              localNet: 45678.90,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: AccountDetailsSheet(row: row, onReveal: (_, __) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الرصيد الأصلي (USD)'), findsOneWidget);
      expect(find.text('123.45'), findsOneWidget);
      expect(find.text('المقابل المحلي (ر.ي)'), findsOneWidget);
      expect(find.text('45,678.90 ر.ي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('AccountTreeScreen', () {
    testWidgets('renders one flat ListView of compact structural rows', (
      tester,
    ) async {
      await _pumpTree(
        tester,
        repo: _FakeTreeRepo(tree: [_root()]),
        codes: const ['accounts.view'],
      );

      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('الشجرة المحاسبية'), findsOneWidget);
      expect(find.text('قسم الأمانة'), findsOneWidget);
      // لم يُفتح الأب بعد: عقدة الابن غير موجودة في القائمة المسطّحة
      expect(find.text('موظفون'), findsNothing);
      expect(find.byType(AccountTreeRowTile), findsOneWidget);
    });

    testWidgets('expanding a group lazily fetches its leaves', (tester) async {
      final repo = _FakeTreeRepo(tree: [_root()]);
      final h = await _pumpTree(
        tester,
        repo: repo,
        codes: const ['accounts.view'],
      );

      await h.expand('قسم الأمانة');
      expect(find.text('موظفون'), findsOneWidget);
      expect(repo.childrenCalls, 0); // المجموعة لم تُفتح بعد

      await h.expand('موظفون');
      expect(repo.childrenCalls, 1);
      expect(repo.lastChildrenLevel, 'group');
      expect(find.text('موظف تجريبي'), findsOneWidget);
    });

    testWidgets('group grant reveals structural rows only', (tester) async {
      // صلاحية كشف المجموعات: عين لكل سطر هيكلي، ولا عين للورقة المالية
      final repo = _FakeTreeRepo(tree: [_root()]);
      final h = await _pumpTree(
        tester,
        repo: repo,
        codes: const ['accounts.view', 'accounts.statement_group'],
      );

      // مغلق: سطر القسم وحده ⇒ عين واحدة
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsOneWidget);

      await h.expand('قسم الأمانة');
      // القسم والمجموعة سطران هيكليان ⇒ عينان، والورقة لم تُحمَّل بعد
      expect(find.text('موظفون'), findsOneWidget);
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsNWidgets(2));
      expect(repo.childrenCalls, 0);

      await h.expand('موظفون');
      // الورقة تحتاج accounts.statement_financial ⇒ سطر بلا عين
      expect(find.text('موظف تجريبي'), findsOneWidget);
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsNWidgets(2));
    });

    testWidgets('financial grant reveals leaves only, not structure', (
      tester,
    ) async {
      final repo = _FakeTreeRepo(tree: [_root()]);
      final h = await _pumpTree(
        tester,
        repo: repo,
        codes: const ['accounts.view', 'accounts.statement_financial'],
      );

      await h.expand('قسم الأمانة');
      // الأسطر الهيكلية لا تملك كشف المجموعات ⇒ لا أزرار كشف إطلاقاً
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsNothing);

      await h.expand('موظفون');
      expect(find.text('موظف تجريبي'), findsOneWidget);
      // الورقة المالية وحدها لها زر الكشف
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsOneWidget);
      // بلا accounts.export / accounts.print لا قائمة تصدير إطلاقاً
      expect(find.byType(TreeExportMenu), findsNothing);
      expect(find.byIcon(Icons.ios_share_rounded), findsNothing);
    });

    testWidgets('export menu renders with the export grant', (tester) async {
      await _pumpTree(
        tester,
        repo: _FakeTreeRepo(tree: [_root()]),
        codes: const ['accounts.view', 'accounts.export'],
      );

      expect(find.byType(TreeExportMenu), findsOneWidget);
      expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    });

    testWidgets('foreign and local balances render in separate columns', (
      tester,
    ) async {
      final row = AccountTreeRow.leaf(
        leaf: const AccountLeafModel(
          accNo: 12922001,
          accName: 'حساب بالدولار',
          net: 45678.90,
          currencies: [
            AccountCurrencyBucket(
              curNo: 2,
              currency: AccountCurrencyInfo(
                curNo: 2,
                name: 'دولار',
                code: 'USD',
              ),
              localCurrency: AccountCurrencyInfo(
                curNo: 1,
                name: 'ريال يمني',
                code: 'ر.ي',
              ),
              net: 123.45,
              localNet: 0,
            ),
          ],
        ),
        depth: 0,
        hostId: 'group_3',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AccountTreeColumnsHeader(
                  metrics: TreeRowMetrics.resolve(
                    width: 420,
                    density: TreeDensity.compact,
                  ),
                ),
                AccountTreeRowTile.preview(row: row),
              ],
            ),
          ),
        ),
      );

      expect(find.text('123.45 USD'), findsOneWidget);
      expect(find.text('45,678.90 ر.ي'), findsOneWidget);
      expect(find.text('الرصيد الأصلي'), findsOneWidget);
      expect(find.text('المقابل المحلي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'foreign original and local balances render for tree and search rows',
      (tester) async {
        const currencyBucket = AccountCurrencyBucket(
          curNo: 2,
          currency: AccountCurrencyInfo(curNo: 2, name: 'دولار', code: 'USD'),
          localCurrency: AccountCurrencyInfo(
            curNo: 1,
            name: 'ريال يمني',
            code: 'ر.ي',
          ),
          net: 123.45,
          localNet: 45678.90,
        );
        final treeLeaf = AccountTreeRow.leaf(
          leaf: const AccountLeafModel(
            accNo: 12922001,
            accName: 'حساب الشجرة',
            net: 45678.90,
            currencies: [currencyBucket],
          ),
          depth: 0,
          hostId: 'group_3',
        );
        final searchResult = AccountTreeRow.structural(
          depth: 0,
          node: const AccountTreeNode(
            id: 'chart_12922001',
            level: 'chart',
            accNo: 12922001,
            name: 'نتيجة البحث',
            curNo: 2,
            currencies: [currencyBucket],
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AccountTreeRowTile.preview(row: treeLeaf),
                  AccountTreeRowTile.preview(row: searchResult),
                ],
              ),
            ),
          ),
        );

        expect(find.text('123.45 USD'), findsNWidgets(2));
        expect(find.text('45,678.90 ر.ي'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'the fourth account-number digit is highlighted only on financial rows',
      (tester) async {
        final financialRow = AccountTreeRow.structural(
          depth: 0,
          node: const AccountTreeNode(
            id: 'chart_12922001',
            level: 'chart',
            accNo: 12922001,
            name: 'حساب مالي',
          ),
        );
        final structuralRow = AccountTreeRow.structural(
          depth: 0,
          node: const AccountTreeNode(
            id: 'account_1292',
            level: 'account',
            accNo: 1292,
            name: 'حساب هيكلي',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AccountTreeRowTile.preview(row: financialRow),
                  AccountTreeRowTile.preview(row: structuralRow),
                ],
              ),
            ),
          ),
        );

        final highlightedCode = find.byWidgetPredicate(
          (widget) =>
              widget is RichText && widget.text.toPlainText() == '12922001',
        );
        expect(highlightedCode, findsOneWidget);
        final richText = tester.widget<RichText>(highlightedCode);
        final spans = (richText.text as TextSpan).children!;
        expect((spans[1] as TextSpan).text, '2');
        expect((spans[1] as TextSpan).style?.color, AppColors.info);
        expect(
          find.byTooltip('الخانة الملوّنة تحدد عملة الحساب'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('local balance leaves the original-currency column empty', (
      tester,
    ) async {
      final row = AccountTreeRow.leaf(
        leaf: const AccountLeafModel(
          accNo: 12911001,
          accName: 'حساب محلي',
          net: 850,
          curNo: 1,
          currency: AccountCurrencyInfo(
            curNo: 1,
            name: 'ريال يمني',
            code: 'ر.ي',
          ),
        ),
        depth: 0,
        hostId: 'group_3',
      );

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AccountTreeRowTile.preview(row: row))),
      );

      expect(find.text('850.00 ر.ي'), findsOneWidget);
      expect(find.text('850.00'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('admin bypass reveals every row type', (tester) async {
      final repo = _FakeTreeRepo(tree: [_root()]);
      final h = await _pumpTree(
        tester,
        repo: repo,
        codes: const [],
        isAdmin: true,
      );

      // الإدارة ترى قائمة التصدير بلا صلاحية صريحة، ثم لكل سطر زر كشف
      expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);

      await h.expand('قسم الأمانة');
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsNWidgets(2));

      await h.expand('موظفون');
      // القسم + المجموعة + الورقة المالية — الجميع قابل للكشف للإدارة
      expect(find.text('موظف تجريبي'), findsOneWidget);
      expect(find.byIcon(Icons.remove_red_eye_rounded), findsNWidgets(3));
    });

    testWidgets('empty skeleton and error states are distinct', (tester) async {
      await _pumpTree(
        tester,
        repo: _FakeTreeRepo(),
        codes: const ['accounts.view'],
      );
      expect(find.text('لا توجد حسابات في الهيكل'), findsOneWidget);

      final failing = _FakeTreeRepo(treeFailure: 'تعذّر الوصول للخادم');
      await _pumpTree(tester, repo: failing, codes: const ['accounts.view']);
      expect(find.text('إعادة المحاولة'), findsWidgets);
    });

    testWidgets('server search replaces the tree with flat results', (
      tester,
    ) async {
      final repo = _FakeTreeRepo(tree: [_root()]);
      await _pumpTree(tester, repo: repo, codes: const ['accounts.view']);

      await tester.enterText(find.byType(TextField).first, 'نقدية');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('نقدية بالصندوق'), findsOneWidget);
      expect(find.text('قسم الأمانة'), findsNothing);
    });
  });
}
