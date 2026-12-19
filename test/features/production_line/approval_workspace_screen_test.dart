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
import 'package:ky_apps/features/production_line/presentation/screens/approval/approval_workspace_screen.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_edit_models.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_create_providers.dart';

class _FakeApprovalRepo extends ProductionLineRepository {
  _FakeApprovalRepo()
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

/// مستودع إنشاء تفصيل وهمي — يعيد لقطة تعديل بموديلين، الأول بمقاسات ومواصفات
/// وقماش، والثاني بلا فئة خياط ولا أقمشة (فئة الخياط الغائبة تبقى خانة فارغة).
/// A fake tailoring-creation repository — an edit snapshot with two models: the
/// first with measurements, specs and a fabric; the second with no tailor grade
/// and no fabrics (a missing grade stays a blank cell).
class _FakeTailoringCreateRepo extends TailoringCreateRepository {
  _FakeTailoringCreateRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1:9/api',
        ),
      );

  @override
  Future<TailoringCreateReference> fetchReference({
    CancelToken? cancelToken,
  }) async {
    return TailoringCreateReference();
  }

  @override
  Future<TailoringEditSnapshot> fetchEditSnapshot(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    return const TailoringEditSnapshot(
      identity: TailoringEditIdentity(
        billNo: 22140,
        year: 2026,
        manualBillNo: 15408,
        date: '18/11/2026',
        billKind: 1,
      ),
      header: TailoringEditHeader(
        custName: 'محمد محمد دغفل',
        telNo1: '777123456',
      ),
      finance: TailoringEditFinance(total: 14000, net: 14000, paid: 2000),
      models: [
        TailoringEditModel(
          seqNo: 1,
          styleName: 'ثوب قطري',
          beneficiary: 'أحمد علي',
          notes: 'بدون كم',
          measurements: {'L1': 40.0, 'L2': 55.0},
          specs: TailoringEditSpecs(tipperType: 'A', comCabakType: 'طويل'),
          pieces: [
            TailoringEditPiece(
              seqNo1: 1,
              seqNo: 1,
              ohdid: 9001,
              clothName: 'قماش كوري',
              clothType: 'عرضين',
              hinsh: 2.5,
              yards: 5,
              price: 3000,
              gabzorHand: true,
              habnaDuabl: false,
            ),
          ],
        ),
        TailoringEditModel(
          seqNo: 2,
          styleName: 'بدلة',
          beneficiary: 'سالم ناصر',
        ),
      ],
      capability: TailoringEditCapability(
        mode: TailoringEditMode.full,
        cuttingHandoverReached: false,
        financialEditable: true,
      ),
      revision: 'rev-1',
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
      tailoringCreateRepositoryProvider.overrideWithValue(
        _FakeTailoringCreateRepo(),
      ),
    ],
    child: const MaterialApp(home: ApprovalWorkspaceScreen()),
  );
}

void main() {
  testWidgets(
    'approval workspace shows the invoices table, the filters row and the sections',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      // الشريط العلوي: العنوان + الفلاتر الثلاثة + زر الطباعة
      // Top bar: the title + the three filters + the print action.
      expect(find.text('اعتماد الفواتير'), findsOneWidget);
      expect(find.text('غير معتمدة'), findsWidgets);
      expect(find.text('الكل'), findsOneWidget);
      expect(find.text('تصاعدي'), findsOneWidget);
      expect(find.text('طباعة المحدد'), findsOneWidget);

      // جدول الفواتير: أعمدته المطلوبة للفاتورة الوهمية
      // The invoices table: the requested columns for the fake invoice.
      expect(find.text('262115408'), findsOneWidget);
      expect(find.text('15408'), findsOneWidget);
      expect(find.text('محمد محمد دغفل'), findsOneWidget);
      expect(find.text('18/11/2026'), findsOneWidget);
      expect(find.text('14,000'), findsOneWidget); // الإجمالي
      expect(find.text('2,000'), findsOneWidget); // المدفوع
      expect(find.text('طلبات'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsWidgets);

      // أول فاتورة تُحدَّد تلقائياً عند فتح الشاشة وتُجلب لقطتها
      // The first invoice is auto-selected on open and its snapshot is fetched.
      await tester.tap(find.text('15408'));
      await tester.pumpAndSettle();

      expect(find.text('أحمد علي'), findsOneWidget);
      expect(find.text('ثوب قطري'), findsOneWidget);
      expect(
        find.text('A'),
        findsNWidgets(2),
      ); // فئة الخياط: عمود الجدول + خانة المواصفات
      // أقمشة الموديل الأول (المختار تلقائياً)
      // The first (auto-selected) model's fabrics.
      expect(find.text('قماش كوري'), findsOneWidget);
      expect(find.text('عرضين'), findsOneWidget);
      expect(find.text('9001'), findsOneWidget);
      // مواصفات الموديل الأول من لقطة التعديل نفسها
      // The first model's specs from the very edit snapshot.
      expect(find.text('نوع الكم'), findsOneWidget);
      expect(find.text('طويل'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // الموديل الثاني بلا قطع غير معتمدة لا يظهر في وضع «غير معتمدة»
      // A second model with no unapproved pieces stays hidden under «غير معتمدة».
      expect(find.text('بدلة'), findsNothing);
    },
  );

  testWidgets('model and fabric edit buttons open their own dialogs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('15408'));
    await tester.pumpAndSettle();

    final modelEdit = find.byTooltip('تعديل الموديل');
    await tester.ensureVisible(modelEdit);
    await tester.tap(modelEdit);
    await tester.pumpAndSettle();
    expect(find.text('تعديل الموديل رقم 1'), findsOneWidget);
    expect(find.text('مقاسات سابقة'), findsOneWidget);
    expect(find.text('حفظ الفاتورة'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final fabricEdit = find.byTooltip('تعديل القماش');
    await tester.ensureVisible(fabricEdit);
    await tester.tap(fabricEdit);
    await tester.pumpAndSettle();
    expect(find.text('تعديل القماش — قماش كوري'), findsOneWidget);
    expect(find.text('حفظ التعديل'), findsOneWidget);
    expect(find.text('حذف القماش'), findsOneWidget);
    expect(find.text('تغيير القماش الرئيسي'), findsOneWidget);
    expect(find.text('حفظ الفاتورة'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('approval workspace survives a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('اعتماد الفواتير'), findsOneWidget);
    expect(find.text('15408'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('15408'));
    await tester.pumpAndSettle();

    expect(find.text('قماش كوري'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final editChip = find.widgetWithText(FilterChip, 'تعديل');
    await tester.ensureVisible(editChip);
    await tester.tap(editChip);
    await tester.pumpAndSettle();

    expect(find.text('قيد التعديل'), findsOneWidget);
    expect(find.text('الملاحظة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
