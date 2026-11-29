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
import 'package:ky_apps/features/production_line/presentation/screens/cutting_delivery_screen.dart';

/// مستودع وهمي للشاشة الجديدة — يمدد المستودع الحقيقي ويعيد بيانات ثابتة بلا شبكة
/// A fake repository for the new screen — extends the real one, no network at all.
class _FakeDeliveryRepo extends ProductionLineRepository {
  _FakeDeliveryRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1:9/api',
        ),
      );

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
          pieces: 2,
          gabzorCount: 1,
          billsKinds: 1,
          ordsid: 1,
          printedAt: '2026-11-20 10:30',
          printedBy: 'أرشناء',
          createdByName: 'المدير',
          createdOn: '2026-11-18 09:00',
          updatedByName: 'أرشناء',
          updatedOn: '2026-11-20 10:30',
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      pages: 1,
    );
  }

  @override
  Future<List<ProductionWorker>> fetchWorkers(
    String section, {
    CancelToken? cancelToken,
  }) async {
    return const [
      ProductionWorker(no: 4, name: 'حزام محمد عبدالوهاب'),
      ProductionWorker(no: 9, name: 'قصاص الديرمان'),
    ];
  }

  @override
  Future<List<ProductionDistributedFabric>> fetchDistributedFabrics(
    int cutterNo, {
    CancelToken? cancelToken,
  }) async {
    if (cutterNo != 4) return const [];

    return const [
      ProductionDistributedFabric(
        ohdid: 2621107201,
        ohid: 262110720,
        billNo: 10720,
        year: 2026,
        seqNo1: 1,
        styleName: 'قطر',
        clothName: 'زيرو ابيض ياباني ع58',
        hinsh: 106,
        yards: 2.94,
        qty: 1,
        manualBillNo: 10720,
        custName: 'صاحب محمد عبدالله',
        dateTxt: '05/06/2026',
        deliveredTxt: '03/11/2026',
      ),
    ];
  }

  @override
  Future<List<ProductionPiece>> fetchPieces(
    String section,
    int ohid, {
    int? workerNo,
    CancelToken? cancelToken,
  }) async {
    return [
      ProductionPiece(
        ohdid: 2621107201,
        ohid: ohid,
        billNo: 10720,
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

Widget _app() {
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(_FakeAuthNotifier.new),
      productionLineRepositoryProvider.overrideWithValue(_FakeDeliveryRepo()),
    ],
    child: const MaterialApp(home: CuttingDeliveryScreen()),
  );
}

void main() {
  testWidgets('the delivery screen renders the four tables and the filter bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    // الشريط العلوي
    // The top bar.
    expect(find.text('الحالة'), findsOneWidget);
    expect(find.text('التصنيف'), findsOneWidget);
    expect(find.text('الترتيب'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget); // الحالة الافتراضية معتمدة، والكل للتصنيف فقط

    // لوحات الجداول الأربعة
    // The four table panels.
    expect(find.text('قائمة القصاصين'), findsOneWidget);
    expect(find.text('خلاصة للكل'), findsOneWidget);
    expect(find.text('كشف كلي'), findsOneWidget);
    expect(find.text('خلاصه'), findsAtLeast(1));
    expect(find.text('الغير منجَز'), findsAtLeast(1));
    expect(find.text('حزام محمد عبدالوهاب'), findsOneWidget);
    expect(find.textContaining('الفواتير'), findsAtLeast(1));
    expect(find.text('محمد محمد دغفل'), findsOneWidget);
    expect(find.text('15408'), findsOneWidget);
    expect(find.textContaining('الأقمشة الموزعة'), findsAtLeast(1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting a cutter loads its distributed fabrics', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('حزام محمد عبدالوهاب'));
    await tester.pumpAndSettle();

    // الجدول الرابع يعرض بيانات القصاص المحدد
    // The fourth table shows the selected cutter's rows.
    expect(find.text('صاحب محمد عبدالله'), findsOneWidget);
    // عمود الإلغاء أصبح خانة اختيار — يظهر مربع اختيار لكل قماش موزَّع
    // The cancel column is now a checkbox — one per distributed fabric.
    expect(find.byType(Checkbox), findsAtLeast(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the delivery screen survives a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('قائمة القصاصين'), findsOneWidget);
    expect(find.text('حزام محمد عبدالوهاب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
