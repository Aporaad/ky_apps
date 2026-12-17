import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/core/theme/app_colors.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/production_line/data/models/production_models.dart';
import 'package:ky_apps/features/production_line/data/repositories/production_line_repository.dart';
import 'package:ky_apps/features/production_line/presentation/providers/production_line_providers.dart';
import 'package:ky_apps/features/production_line/presentation/screens/cutting_transfer_screen.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/cutting_bill_view_screen.dart';

class _FakeTransferRepo extends ProductionLineRepository {
  _FakeTransferRepo()
      : super(
          client: DioClient(
            storage: SecureStorageService(),
            baseUrl: 'http://127.0.0.1:9/api',
          ),
        );

  bool transferred = false;
  bool cancelNextTransfer = false;
  int? transferredOhdid;
  int? transferredCutterNo;
  String? transferredReason;

  @override
  Future<List<ProductionWorker>> fetchWorkers(
    String section, {
    CancelToken? cancelToken,
  }) async => const [
        ProductionWorker(no: 4, name: 'حزام محمد عبدالوهاب', pieces: 2),
        ProductionWorker(no: 9, name: 'قصاص الديرمان', pieces: 5),
      ];

  @override
  Future<List<ProductionDistributedFabric>> fetchDistributedFabrics(
    int cutterNo, {
    CancelToken? cancelToken,
  }) async {
    if (cutterNo != 4 || transferred) return const [];
    return const [
      ProductionDistributedFabric(
        ohdid: 2621107201,
        ohid: 262110720,
        billNo: 22140,
        year: 2026,
        manualBillNo: 10720,
        custName: 'صاحب محمد عبدالله',
        beneficiaryName: 'المستفيد الأول',
        dateTxt: '05/06/2026',
        styleName: 'قطر',
        clothName: 'قماش يمني',
        color: 'أبيض',
        l1: 50,
        l5: 16,
        billsKinds: 1,
        groupNo: 99,
        customerGroupId: 5,
      ),
      ProductionDistributedFabric(
        ohdid: 2621107202,
        ohid: 262110721,
        billNo: 22141,
        year: 2026,
        manualBillNo: 10721,
        custName: 'عميل جاهز',
        dateTxt: '06/06/2026',
        styleName: 'موديل جاهز',
        color: 'أزرق',
        billsKinds: 1,
        groupNo: 5,
        customerGroupId: 6,
      ),
      ProductionDistributedFabric(
        ohdid: 2621107203,
        ohid: 262110722,
        billNo: 22142,
        year: 2026,
        manualBillNo: 10722,
        custName: 'عميل بلا مجموعة',
        dateTxt: '07/06/2026',
        styleName: 'موديل تفصيل افتراضي',
        billsKinds: 1,
        groupNo: 6,
      ),
      ProductionDistributedFabric(
        ohdid: 2621107204,
        ohid: 262110723,
        billNo: 22143,
        year: 2026,
        manualBillNo: 10723,
        custName: 'عميل مستعجل',
        dateTxt: '08/06/2026',
        styleName: 'موديل مستعجل',
        billsKinds: 1,
        customerGroupId: 6,
        urgent: true,
      ),
    ];
  }

  @override
  Future<ProductionActionResult> transferFabric({
    required int ohdid,
    required int newCutterNo,
    required String reason,
    CancelToken? cancelToken,
  }) async {
    if (cancelNextTransfer) {
      cancelNextTransfer = false;
      throw DioException(
        requestOptions: RequestOptions(path: '/production/cut-transfer/transfer'),
        type: DioExceptionType.cancel,
      );
    }
    transferred = true;
    transferredOhdid = ohdid;
    transferredCutterNo = newCutterNo;
    transferredReason = reason;
    return const ProductionActionResult(documentNo: 555, pieces: 1);
  }
}

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isAuthenticated: true, isAdmin: true);
}

Widget _app(_FakeTransferRepo repository) => ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(_FakeAuthNotifier.new),
        productionLineRepositoryProvider.overrideWithValue(repository),
        cuttingBillDetailProvider.overrideWith((ref, key) async {
          throw StateError('The test only verifies bill navigation.');
        }),
      ],
      child: const MaterialApp(home: CuttingTransferScreen()),
    );

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _selectClassification(
  WidgetTester tester,
  String classification,
) async {
  await tester.tap(find.byKey(const ValueKey('classification-filter')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(classification).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the two transfer panels and keeps the fabric row fields', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    final repository = _FakeTransferRepo();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('قائمة القصاصين'), findsOneWidget);
    expect(find.text('خلاصة للكل'), findsOneWidget);
    expect(find.text('كشف كلي'), findsOneWidget);
    expect(find.text('أقمشة القصاص المحدد'), findsOneWidget);
    expect(find.textContaining('الفواتير —'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();

    expect(find.text('10720'), findsOneWidget);
    expect(find.text('2621107201'), findsOneWidget);
    expect(find.text('صاحب محمد عبدالله'), findsOneWidget);
    expect(find.text('05/06/2026'), findsOneWidget);
    expect(find.text('قطر'), findsOneWidget);
    expect(find.text('قماش يمني'), findsOneWidget);
    expect(find.text('أبيض'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('المستفيد الأول'), findsOneWidget);
    expect(find.text('لا'), findsWidgets);
    final customerCell = tester.widget<Text>(
      find.text('صاحب محمد عبدالله'),
    );
    expect(customerCell.maxLines, isNull);
    expect(customerCell.softWrap, isTrue);
    expect(find.byKey(const ValueKey('transfer-2621107201')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('classification uses customer group, not the sales group number', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    await tester.pumpWidget(_app(_FakeTransferRepo()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();

    const billKeys = [
      ValueKey('bill-detail-22140-2026'),
      ValueKey('bill-detail-22141-2026'),
      ValueKey('bill-detail-22142-2026'),
      ValueKey('bill-detail-22143-2026'),
    ];
    for (final key in billKeys) {
      expect(find.byKey(key), findsOneWidget);
    }

    await _selectClassification(tester, 'الكل');
    for (final key in billKeys) {
      expect(find.byKey(key), findsOneWidget);
    }

    await _selectClassification(tester, 'تفصيل');
    expect(find.byKey(billKeys[0]), findsOneWidget);
    expect(find.byKey(billKeys[1]), findsNothing);
    expect(find.byKey(billKeys[2]), findsOneWidget);
    expect(find.byKey(billKeys[3]), findsNothing);

    await _selectClassification(tester, 'جاهز');
    expect(find.byKey(billKeys[0]), findsNothing);
    expect(find.byKey(billKeys[1]), findsOneWidget);
    expect(find.byKey(billKeys[2]), findsNothing);
    expect(find.byKey(billKeys[3]), findsOneWidget);

    await _selectClassification(tester, 'المستعجل');
    expect(find.byKey(billKeys[0]), findsNothing);
    expect(find.byKey(billKeys[1]), findsNothing);
    expect(find.byKey(billKeys[2]), findsNothing);
    expect(find.byKey(billKeys[3]), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('urgent text is red and tapping a bill opens its composite bill view', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    await tester.pumpWidget(_app(_FakeTransferRepo()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();

    final urgentFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == 'مستعجل' &&
          widget.style?.color == AppColors.error,
    );
    expect(urgentFinder, findsOneWidget);
    final urgent = tester.widget<Text>(urgentFinder);
    expect(urgent.maxLines, isNull);
    expect(urgent.softWrap, isTrue);
    expect(urgent.style?.color, AppColors.error);

    await tester.tap(find.byKey(const ValueKey('bill-detail-22140-2026')));
    await tester.pumpAndSettle();
    final billScreen = tester.widget<CuttingBillViewScreen>(
      find.byType(CuttingBillViewScreen),
    );
    expect(billScreen.billKey.billNo, 22140);
    expect(billScreen.billKey.year, 2026);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cutter panel follows visible rows and the audit strip is separated', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    await tester.pumpWidget(_app(_FakeTransferRepo()));
    await tester.pumpAndSettle();

    final panel = find.byKey(const ValueKey('cutters-panel'));
    expect(tester.getSize(panel).height, 114);
    expect(find.byKey(const ValueKey('fabric-audit-divider')), findsOneWidget);

    await tester.tap(find.byTooltip('بحث').first);
    await tester.pumpAndSettle();
    final cutterSearch = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == 'بحث عن قصاص…',
    );
    await tester.enterText(cutterSearch, 'حزام');
    await tester.pumpAndSettle();
    expect(tester.getSize(panel).height, 103);

    final divider = tester.getRect(
      find.byKey(const ValueKey('fabric-audit-divider')),
    );
    final spacer = tester.getRect(
      find.byKey(const ValueKey('fabric-audit-spacer')),
    );
    final auditText = tester.getRect(find.textContaining('القصّاص المحدد:'));
    expect(spacer.height, 12);
    expect(spacer.top, greaterThanOrEqualTo(divider.bottom));
    expect(auditText.top, greaterThan(spacer.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the cutter picker excludes the current cutter and submits a reason', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    final repository = _FakeTransferRepo();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('transfer-2621107201')));
    await tester.pumpAndSettle();

    final pickerDialog = find.byType(Dialog).last;
    expect(
      find.descendant(
        of: pickerDialog,
        matching: find.text('حزام محمد عبدالوهاب'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: pickerDialog,
        matching: find.text('قصاص الديرمان'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: pickerDialog,
        matching: find.text('قصاص الديرمان'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('confirm-transfer')));
    await tester.pumpAndSettle();
    expect(find.text('سبب التحويل مطلوب'), findsOneWidget);
    expect(repository.transferred, isFalse);

    await tester.enterText(
      find.byKey(const ValueKey('transfer-reason')),
      'نقل بسبب ضغط العمل',
    );
    await tester.tap(find.byKey(const ValueKey('confirm-transfer')));
    await tester.pumpAndSettle();

    expect(repository.transferred, isTrue);
    expect(repository.transferredOhdid, 2621107201);
    expect(repository.transferredCutterNo, 9);
    expect(repository.transferredReason, 'نقل بسبب ضغط العمل');
    expect(find.text('تم تحويل القماش بنجاح'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders on a narrow phone without overflow', (tester) async {
    _setViewport(tester, const Size(360, 640));
    final repository = _FakeTransferRepo();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('قائمة القصاصين'), findsOneWidget);
    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();
    expect(find.text('2621107201'), findsOneWidget);
    expect(find.byKey(const ValueKey('fabric-cards')), findsNothing);
    expect(find.byKey(const ValueKey('fabric-table')), findsOneWidget);
    final table = find.byKey(const ValueKey('fabric-table'));
    final tableRect = tester.getRect(table);
    expect(tableRect.width, 360);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      ),
      findsNothing,
    );
    for (final heading in [
      'رقم الفاتورة',
      'الطلب الفرعي',
      'العميل',
      'التاريخ',
      'الموديل',
      'القماش',
      'اللون',
      'الطول',
      'العرض',
      'المستفيد',
      'مستعجل',
      'الإجراء',
    ]) {
      expect(find.text(heading), findsWidgets);
      final headingRect = tester.getRect(find.text(heading).first);
      expect(headingRect.left, greaterThanOrEqualTo(tableRect.left - 0.5));
      expect(headingRect.right, lessThanOrEqualTo(tableRect.right + 0.5));
    }
    final firstRow = find.byKey(const ValueKey('fabric-row-2621107201'));
    final firstRowRect = tester.getRect(firstRow);
    for (final value in [
      '10720',
      '2621107201',
      'صاحب محمد عبدالله',
      '05/06/2026',
      'قطر',
      'قماش يمني',
      'أبيض',
      '50',
      '16',
      'المستفيد الأول',
      'لا',
    ]) {
      final cell = find.text(value).first;
      expect(cell, findsOneWidget);
      final cellRect = tester.getRect(cell);
      expect(cellRect.left, greaterThanOrEqualTo(firstRowRect.left - 0.5));
      expect(cellRect.right, lessThanOrEqualTo(firstRowRect.right + 0.5));
      expect(cellRect.top, greaterThanOrEqualTo(firstRowRect.top - 0.5));
      expect(cellRect.bottom, lessThanOrEqualTo(firstRowRect.bottom + 0.5));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cancelled request is not presented as a successful transfer', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    final repository = _FakeTransferRepo()..cancelNextTransfer = true;
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer-2621107201')));
    await tester.pumpAndSettle();

    final pickerDialog = find.byType(Dialog).last;
    await tester.tap(
      find.descendant(
        of: pickerDialog,
        matching: find.text('قصاص الديرمان'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('transfer-reason')),
      'نقل بسبب ضغط العمل',
    );
    await tester.tap(find.byKey(const ValueKey('confirm-transfer')));
    await tester.pumpAndSettle();

    expect(
      find.text('أُلغي انتظار النتيجة؛ تحقّق من حالة القماش قبل إعادة المحاولة.'),
      findsOneWidget,
    );
    expect(find.text('تم تحويل القماش بنجاح'), findsNothing);
    expect(repository.transferred, isFalse);
    expect(tester.takeException(), isNull);
  });
}
