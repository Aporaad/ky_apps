import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/tailoring_line/data/models/tailor_models.dart';
import 'package:ky_apps/features/tailoring_line/data/repositories/tailor_line_repository.dart';
import 'package:ky_apps/features/tailoring_line/presentation/providers/tailor_line_providers.dart';
import 'package:ky_apps/features/tailoring_line/presentation/screens/tailor_receipt_screen.dart';

/// مستودع وهمي لشاشة الاستلام من الخياط — بلا شبكة
/// A fake repository for the receipt screen — no network.
class _FakeReceiptRepo extends TailorLineRepository {
  _FakeReceiptRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1:9/api',
        ),
      );

  int receivedCalls = 0;

  @override
  Future<TailorPage<TailorInvoice>> fetchInvoices(
    String section, {
    String search = '',
    int? workerNo,
    String kind = 'active',
    String status = 'unapproved',
    String classification = 'all',
    String sort = 'asc',
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    return const TailorPage<TailorInvoice>(
      items: [
        TailorInvoice(
          ohid: 262115408,
          billNo: 22140,
          year: 2026,
          manualBillNo: 15408,
          dateTxt: '18/11/2026',
          custName: 'محمد محمد دغفل',
          pieces: 2,
          gabzorCount: 1,
          billsKinds: 1,
          ordsid: 1,
          createdByName: 'المدير',
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      pages: 1,
    );
  }

  @override
  Future<List<TailorWorker>> fetchWorkers(
    String section, {
    CancelToken? cancelToken,
  }) async {
    return const [
      TailorWorker(no: 4, name: 'حزام محمد عبدالوهاب'),
      TailorWorker(no: 9, name: 'خياط الديرمان'),
    ];
  }

  @override
  Future<List<TailorDistributedFabric>> fetchReceivedFabrics(
    int tailorNo, {
    CancelToken? cancelToken,
  }) async {
    if (tailorNo != 4) return const [];
    return const [
      TailorDistributedFabric(
        ohdid: 2621107201,
        ohid: 262110720,
        billNo: 10720,
        year: 2026,
        seqNo1: 1,
        styleName: 'قطر',
        clothName: 'زيرو ابيض ياباني ع58',
        qty: 1,
        manualBillNo: 10720,
        custName: 'صاحب محمد عبدالله',
        dateTxt: '05/06/2026',
        deliveredTxt: '03/11/2026',
      ),
    ];
  }

  @override
  Future<List<TailorPiece>> fetchPieces(
    String section,
    int ohid, {
    int? workerNo,
    CancelToken? cancelToken,
  }) async {
    return const [
      TailorPiece(
        ohdid: 2621107201,
        ohid: 262115408,
        billNo: 22140,
        year: 2026,
        seqNo1: 1,
        styleName: 'قطر',
        clothName: 'زيرو ابيض ياباني ع58',
        qty: 1,
        l1: 40,
        l5: 60,
      ),
    ];
  }
}

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isAuthenticated: true, isAdmin: true);
}

Widget _app(_FakeReceiptRepo repository) {
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(_FakeAuthNotifier.new),
      tailorLineRepositoryProvider.overrideWithValue(repository),
    ],
    child: const MaterialApp(home: TailorReceiptScreen()),
  );
}

void main() {
  testWidgets('the receipt screen auto-selects the first tailor and renders', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_FakeReceiptRepo()));
    await tester.pumpAndSettle();

    expect(find.text('قائمة الخياطين'), findsOneWidget);
    expect(find.text('خلاصه استلام كلي'), findsOneWidget);
    expect(find.text('كشف استلام كلي'), findsOneWidget);
    expect(find.text('خلاصه استلام'), findsAtLeast(1));
    expect(find.text('الغير منجَز'), findsAtLeast(1));
    expect(find.textContaining('الفواتير'), findsAtLeast(1));
    expect(find.textContaining('الخياط المحدد: حزام محمد عبدالوهاب'), findsOneWidget);
    expect(find.text('محمد محمد دغفل'), findsOneWidget);
    expect(find.text('15408'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting the second tailor reloads its received fabrics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_FakeReceiptRepo()));
    await tester.pumpAndSettle();

    expect(find.text('صاحب محمد عبدالله'), findsOneWidget);

    await tester.tap(find.text('خياط الديرمان'));
    await tester.pumpAndSettle();

    expect(find.textContaining('الخياط المحدد: خياط الديرمان'), findsOneWidget);
    expect(find.text('صاحب محمد عبدالله'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the receipt screen survives a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_FakeReceiptRepo()));
    await tester.pumpAndSettle();

    expect(find.text('قائمة الخياطين'), findsOneWidget);
    expect(find.text('حزام محمد عبدالوهاب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
