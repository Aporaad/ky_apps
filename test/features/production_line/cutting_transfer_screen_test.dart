import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/production_line/data/models/production_models.dart';
import 'package:ky_apps/features/production_line/data/repositories/production_line_repository.dart';
import 'package:ky_apps/features/production_line/presentation/providers/production_line_providers.dart';
import 'package:ky_apps/features/production_line/presentation/screens/cutting_transfer_screen.dart';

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
        manualBillNo: 10720,
        custName: 'صاحب محمد عبدالله',
        beneficiaryName: 'المستفيد الأول',
        dateTxt: '05/06/2026',
        styleName: 'قطر',
        color: 'أبيض',
        l1: 50,
        l5: 16,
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
      ],
      child: const MaterialApp(home: CuttingTransferScreen()),
    );

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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
    expect(find.text('أبيض'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('المستفيد الأول'), findsOneWidget);
    expect(find.byKey(const ValueKey('transfer-2621107201')), findsOneWidget);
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
