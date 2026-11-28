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
import 'package:ky_apps/features/production_line/presentation/screens/approval/approval_list_screen.dart';

class _FakeApprovalRepo extends ProductionLineRepository {
  _FakeApprovalRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1:9/api',
        ),
      );

  @override
  Future<ProductionSummary> fetchSummary({CancelToken? cancelToken}) async {
    return const ProductionSummary(
      sections: {'approval': ProductionCount(pieces: 1, invoices: 1)},
    );
  }

  @override
  Future<ProductionPage<ProductionInvoice>> fetchInvoices(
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
    return const ProductionPage<ProductionInvoice>(
      items: [
        ProductionInvoice(
          ohid: 262115408,
          billNo: 22140,
          year: 2026,
          manualBillNo: 15408,
          dateTxt: '18/11/2026',
          custName: 'محمد محمد دغفل',
          pieces: 1,
          pendingPieces: 1,
          total: 14000,
          net: 14000,
          amountPaid: 2000,
          billType: 2,
          billsKinds: 1,
          ordsid: 0,
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      pages: 1,
    );
  }
}

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isAuthenticated: true, isAdmin: true);
}

Widget _app() {
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(_FakeAuthNotifier.new),
      productionLineRepositoryProvider.overrideWithValue(_FakeApprovalRepo()),
    ],
    child: const MaterialApp(home: ApprovalListScreen()),
  );
}

void main() {
  testWidgets('approval list shows the compact card and the one-row filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('اعتماد الفواتير'), findsOneWidget);
    expect(find.text('غير معتمدة'), findsWidgets);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('تصاعدي'), findsOneWidget);
    expect(find.text('طلب 262115408'), findsOneWidget);
    expect(find.text('محمد محمد دغفل'), findsOneWidget);
    expect(find.text('مراجعة'), findsOneWidget);
    expect(find.textContaining('المدفوع'), findsOneWidget);
    expect(find.textContaining('المبلغ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('approval list survives a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('طلب 262115408'), findsOneWidget);
    expect(find.text('مراجعة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
