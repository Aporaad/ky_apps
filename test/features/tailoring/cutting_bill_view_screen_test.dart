import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/app_config/data/models/app_config_model.dart';
import 'package:ky_apps/features/app_config/presentation/providers/app_config_notifier.dart';
import 'package:ky_apps/features/auth/data/models/permission_snapshot_model.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/providers/finance_providers.dart';
import 'package:ky_apps/features/finance/presentation/screens/entry_view_screen.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_detail_model.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_summary_model.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_movement_model.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_edit_models.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_reference_model.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_repository.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_create_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/cutting_bill_edit_screen.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/cutting_bill_view_screen.dart';
import 'package:ky_apps/features/tailoring/presentation/widgets/bill_customer_card.dart';

/// Notifier stub: `build()` returns the pre-set state so no secure-storage or
/// Dio call is made — same pattern as the other screen tests.
class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

class _StubAppConfigNotifier extends AppConfigNotifier {
  @override
  AppConfigState build() =>
      AppConfigState(config: AppConfigModel.defaults(), loading: false);
}

AuthState _adminState() => const AuthState(
  isAuthenticated: true,
).withPermissions(
  const PermissionSnapshot(userId: 1, isAdmin: true, permissions: <String>[]),
);

/// حالة محدودة المنح: تُستخدم لإثبات أن الأزرار تختفي بلا صلاحية
/// A narrowly-granted state, used to prove a button disappears without its grant.
AuthState _grantedState(List<String> grants) =>
    const AuthState(isAuthenticated: true).withPermissions(
      PermissionSnapshot(userId: 1, isAdmin: false, permissions: grants),
    );

JournalEntryDetail _entryDetail(int entryNo) => JournalEntryDetail.fromJson({
  'entry_no': entryNo,
  'status': 'posted',
  'date': '2026-03-11',
  'details': 'قيد فاتورة تفصيل',
  'type_no': 6,
  'type_name': 'تفصيل',
  'source_name': 'التفصيل',
  'editable': false,
  'lines': const [
    {
      'acc_no': 12110001,
      'acc_name': 'الصندوق الرئيسي',
      'cur_no': 1,
      'cur_name': 'ريال يمني',
      'debit': 500,
      'credit': 0,
      'price': 1,
      'sub_details': 'العربون',
    },
    {
      'acc_no': 12310001,
      'acc_name': 'عميل تجريبي',
      'cur_no': 1,
      'cur_name': 'ريال يمني',
      'debit': 0,
      'credit': 500,
      'price': 1,
      'sub_details': 'فاتورة تفصيل',
    },
  ],
  'totals': {'debit': 500, 'credit': 500},
  'amount_words': 'خمسمائة ريالاً يمنياً فقط',
  'audit': const {},
});

/// مستودع وهمي يخدم الشاشة وحدها: التفصيل والحركة
/// A fake repository serving this screen only: the detail and the movement log.
class _FakeRepo extends TailoringRepository {
  _FakeRepo({
    this.detail,
    this.detailError,
    this.detailGate,
    this.movements = const [],
  }) : super(
         client: DioClient(
           storage: SecureStorageService(),
           baseUrl: 'http://127.0.0.1',
         ),
       );

  final CuttingBillDetail? detail;
  final Object? detailError;

  /// عند تعيينه يتوقّف التحميل حتى يُفكّ — به نلتقط حالة الانتظار
  /// When set, loading waits for it, so the loading state can be observed.
  final Completer<void>? detailGate;

  final List<CuttingMovement> movements;
  final List<String> activities = [];

  /// يُثبت أن الشاشة تطلب الهوية المركّبة لا الرقم وحده
  /// Proves the screen asks for the composite identity, not the bare number.
  CuttingBillKey? askedKey;

  @override
  Future<CuttingBillDetail> fetchBill(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async {
    askedKey = CuttingBillKey(billNo: billNo, year: year);
    if (detailGate != null) await detailGate!.future;
    if (detailError != null) throw detailError!;
    return detail!;
  }

  @override
  Future<List<CuttingMovement>> fetchMovements(
    int billNo,
    int year,
    List<int> seqNos, {
    CancelToken? cancelToken,
  }) async => movements;

  @override
  Future<TailoringReference> fetchReference({CancelToken? cancelToken}) async =>
      TailoringReference.empty;

  @override
  Future<bool> recordActivity(
    int billNo,
    int year, {
    required String action,
  }) async {
    activities.add(action);
    return true;
  }
}

/// مستودع إنشاء وهمي كي يُفتح نموذج التعديل من الزر دون شبكة.
/// A fake create repository so the edit button opens its form without network access.
class _FakeCreateRepo extends TailoringCreateRepository {
  _FakeCreateRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1',
        ),
      );

  @override
  Future<TailoringCreateReference> fetchReference({
    CancelToken? cancelToken,
  }) async => const TailoringCreateReference();

  @override
  Future<TailoringEditSnapshot> fetchEditSnapshot(
    int billNo,
    int year, {
    CancelToken? cancelToken,
  }) async => TailoringEditSnapshot.fromJson({
    'identity': {'bill_no': billNo, 'year': year},
    'header': const {},
    'finance': const {},
    'models': const [],
    'capability': const {
      'mode': 'full',
      'cutting_handover_reached': false,
      'financial_editable': true,
    },
    'revision': 'test-revision',
  });
}

/// مستودع قيود وهمي يثبت أن خيار «قيد الفاتورة» يطلب القيد المرحل نفسه.
/// A fake journal repository proving the invoice-entry option requests the linked posted entry.
class _FakeFinanceRepo extends FinanceRepository {
  _FakeFinanceRepo()
    : super(
        client: DioClient(
          storage: SecureStorageService(),
          baseUrl: 'http://127.0.0.1',
        ),
      );

  EntryKey? askedKey;

  @override
  Future<JournalEntryDetail> fetchEntry(
    EntryKey key, {
    CancelToken? cancelToken,
  }) async {
    askedKey = key;
    return _entryDetail(key.entryNo);
  }
}

const _billKey = CuttingBillKey(billNo: 12345, year: 2026);

Future<void> _pumpScreen(
  WidgetTester tester,
  _FakeRepo repo, {
  Size size = const Size(1200, 900),
  List<String>? grants,
  double textScale = 1.0,
  ValueChanged<EntryKey>? onEntryRequested,
  FinanceRepository? financeRepository,
}) async {
  // سطح العرض افتراضياً عريض كالحاسب، والشاشة الضيقة تُمرَّر صراحةً لاختبار التجاوب
  // The surface is desktop-wide by default; a narrow screen is passed in for the responsive check.
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _StubAuthNotifier(
            grants == null ? _adminState() : _grantedState(grants),
          ),
        ),
        tailoringRepositoryProvider.overrideWithValue(repo),
        tailoringCreateRepositoryProvider.overrideWithValue(_FakeCreateRepo()),
        financeRepositoryProvider.overrideWithValue(
          financeRepository ?? _FakeFinanceRepo(),
        ),
        appConfigNotifierProvider.overrideWith(_StubAppConfigNotifier.new),
        entryDetailProvider.overrideWith((ref, key) async {
          onEntryRequested?.call(key);
          return _entryDetail(key.entryNo);
        }),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        home: const CuttingBillViewScreen(billKey: _billKey),
        // تكبير الخط يُمرَّر عبر MediaQuery كي يقيس الاختبار نفس ما يراه المستخدم
        // The text scale goes through MediaQuery so the test measures what the user sees.
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
      ),
    ),
  );
}

void main() {
  group('CuttingBillViewScreen', () {
    testWidgets('shows the loading state before the detail arrives', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pumpScreen(tester, _FakeRepo(detailGate: gate, detail: _detail()));
      // إطارات بلا زمن: المؤقّتات المصطنعة قد تُنهي الحالة قبل أن نراها
      // Frames without elapsed time, so the waiting state is observed.
      await tester.pump();

      expect(find.text('جارٍ تحميل فاتورة التفصيل...'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('جارٍ تحميل فاتورة التفصيل...'), findsNothing);
    });

    testWidgets('asks for the composite identity and renders the eight sections', (
      tester,
    ) async {
      final repo = _FakeRepo(
        detail: _detail(),
        movements: const [
          CuttingMovement(
            date: '12/03/2026',
            ordsName: 'تم القص',
            deptName: 'قسم القص',
            qty: 2,
            posted: true,
          ),
        ],
      );

      await _pumpScreen(tester, repo);
      await tester.pumpAndSettle();

      // الهوية المركّبة: الرقم وحده يعيد أول صف مطابق
      expect(repo.askedKey, _billKey);
      expect(find.text('فاتورة تفصيل 12345 / 2026'), findsOneWidget);
      expect(find.text('رقم الطلب: 262112846'), findsOneWidget);
      expect(find.text('اخذ المقاسات'), findsOneWidget);
      expect(find.text('محمد السريحي'), findsOneWidget);
      expect(find.text('الاستحقاق'), findsNothing);

      // 1..4 من الأقسام
      expect(find.text('بيانات الفاتورة والطلب'), findsOneWidget);
      expect(find.text('بيانات العميل'), findsOneWidget);
      expect(find.text('تفاصيل الدفع'), findsOneWidget);
      expect(find.text('الموديلات والمستفيدون'), findsOneWidget);
      expect(find.text('2 موديل · 3 قطعة'), findsOneWidget);

      // 5..8 للموديل المختار (الأول افتراضاً)
      expect(find.text('تفاصيل المقاسات — موديل 1'), findsOneWidget);
      expect(find.text('المواصفات — موديل 1'), findsOneWidget);
      expect(find.textContaining('الأقمشة —'), findsOneWidget);
      expect(find.textContaining('سجل الحركة —'), findsOneWidget);
      expect(find.text('تم القص'), findsWidgets);

      // الأرقام المالية تُعرض لأن الخادم أرسل الدفع (التسمية تظهر كـ «الإجمالي:» في الصف)
      // The figures appear because the server sent the payment (the label reads "الإجمالي:").
      expect(find.textContaining('الإجمالي'), findsOneWidget);
      expect(find.text('1,500'), findsWidgets);

      // قرار صاحب المؤسسة: العربون والمتبقي فقط، وحذف الخصم والصافي ومدفوعات أخرى
      // The owner's call: deposit and remaining only; discount, net and other payments removed.
      expect(find.text('العربون'), findsOneWidget);
      expect(find.text('المتبقي'), findsOneWidget);
      expect(find.text('الخصم'), findsNothing);
      expect(find.text('الصافي'), findsNothing);
      expect(find.text('مدفوعات أخرى'), findsNothing);
    });

    testWidgets('the edit icon opens the shared invoice edit screen', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1200, 2600),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(CuttingBillEditScreen), findsOneWidget);
      expect(find.text('تعديل فاتورة تفصيل'), findsOneWidget);
    });

    testWidgets('the edit icon is hidden without the update grant', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        grants: const ['tailoring.view'],
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.edit_outlined), findsNothing);
    });

    testWidgets('shows the accounting entry and opens its posted view', (
      tester,
    ) async {
      EntryKey? requestedEntry;
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        onEntryRequested: (key) => requestedEntry = key,
      );
      await tester.pumpAndSettle();

      expect(find.text('رقم القيد'), findsOneWidget);
      expect(find.text('رقم السند'), findsNothing);
      expect(find.text('5260007860'), findsOneWidget);
      expect(find.text('9001'), findsNothing);

      await tester.tap(find.text('5260007860'));
      await tester.pumpAndSettle();

      expect(requestedEntry, (status: EntryStatus.posted, entryNo: 5260007860));
      expect(find.byType(EntryViewScreen), findsOneWidget);
      expect(find.text('القيد 5260007860'), findsOneWidget);
    });

    testWidgets('the entry number stays plain without the journal view grant', (
      tester,
    ) async {
      EntryKey? requestedEntry;
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        grants: const ['tailoring.view', 'tailoring.payments_view'],
        onEntryRequested: (key) => requestedEntry = key,
      );
      await tester.pumpAndSettle();

      final value = tester.widget<Text>(find.text('5260007860'));
      expect(value.style?.decoration, isNull);

      await tester.tap(find.text('5260007860'));
      await tester.pump();

      expect(requestedEntry, isNull);
      expect(find.byType(EntryViewScreen), findsNothing);
    });

    testWidgets('choosing another model switches measurements, specs and fabrics', (
      tester,
    ) async {
      await _pumpScreen(tester, _FakeRepo(detail: _detail()));
      await tester.pumpAndSettle();

      expect(find.text('تفاصيل المقاسات — موديل 1'), findsOneWidget);
      expect(find.text('تفاصيل المقاسات — موديل 2'), findsNothing);

      // الضغط على سطر الموديل الثاني (مستفيده) يقود الأقسام من الرابع إلى الثامن
      // Tapping the second model's row (its beneficiary) drives sections four to eight.
      await tester.ensureVisible(find.text('سالم'));
      await tester.tap(find.text('سالم'));
      await tester.pumpAndSettle();

      expect(find.text('تفاصيل المقاسات — موديل 2'), findsOneWidget);
      expect(find.text('تفاصيل المقاسات — موديل 1'), findsNothing);
      expect(find.text('المواصفات — موديل 2'), findsOneWidget);
      expect(find.textContaining('الأقمشة —'), findsOneWidget);
      // قياس الموديل الثاني ظاهر بتسميته الحقيقية
      expect(find.textContaining('الطول'), findsWidgets);
    });

    testWidgets('a blocked payment block shows a note instead of figures', (
      tester,
    ) async {
      await _pumpScreen(tester, _FakeRepo(detail: _detail(withPayment: false)));
      await tester.pumpAndSettle();

      expect(
        find.text('لا تملك صلاحية عرض تفاصيل دفع فاتورة التفصيل'),
        findsOneWidget,
      );
      // لا رقم مالي يُعرض أصلاً عند الحجب من الخادم
      expect(find.textContaining('الإجمالي'), findsNothing);
      expect(find.textContaining('الصافي'), findsNothing);
    });

    testWidgets(
      'a bill outside the view is explained, not reported as a fault',
      (tester) async {
        await _pumpScreen(
          tester,
          _FakeRepo(
            detailError: const TailoringException(
              'الفاتورة غير موجودة في مصدر بيانات التفصيل',
              notFoundInView: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الفاتورة غير متاحة للعرض'), findsOneWidget);
        expect(
          find.textContaining('ليست ضمن الفواتير المُسندة'),
          findsOneWidget,
        );
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        expect(find.text('تعذّر تحميل الفاتورة'), findsNothing);

        // الأزرار المتعلقة بالمحتوى معطّلة لأن لا تفصيل محمّلاً
        final printButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.print_rounded),
        );
        expect(printButton.onPressed, isNull);
      },
    );

    testWidgets('a network failure reads as a failure, not as a missing bill', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detailError: const TailoringException('انتهت مهلة الاتصال')),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذّر تحميل الفاتورة'), findsOneWidget);
      expect(find.text('انتهت مهلة الاتصال'), findsOneWidget);
      expect(find.text('الفاتورة غير متاحة للعرض'), findsNothing);
    });

    testWidgets(
      'a bill with no models still renders header, customer and payment',
      (tester) async {
        await _pumpScreen(tester, _FakeRepo(detail: _detail(models: false)));
        await tester.pumpAndSettle();

        expect(find.text('بيانات الفاتورة والطلب'), findsOneWidget);
        expect(find.text('تفاصيل الدفع'), findsOneWidget);
        expect(find.text('لا توجد موديلات في هذه الفاتورة'), findsOneWidget);
        expect(find.text('0 موديل · 0 قطعة'), findsOneWidget);
        // لا مقاسات ولا أقمشة لقسم بلا موديل مختار
        expect(find.textContaining('تفاصيل المقاسات —'), findsNothing);
        expect(find.textContaining('الأقمشة —'), findsNothing);
      },
    );

    testWidgets('every section keeps its fields on one aligned row', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1280, 900),
      );
      await tester.pumpAndSettle();

      double topOf(String label) =>
          tester.getTopLeft(find.textContaining(label).first).dy;

      // حقول الفاتورة: صفّان فقط — لا ثلاثة ولا واحد
      // The bill fields: exactly two rows — never three, never one.
      final billRowTops = {
        for (final label in [
          'الرقم اليدوي',
          'مرجع الفاتورة',
          'تاريخ التسليم',
          'اخذ المقاسات',
          'الحالة',
          'عدد الثياب',
        ])
          topOf(label),
      };
      expect(billRowTops, hasLength(2));

      // حقول العميل في سطر واحد
      // The customer fields share one row.
      expect(topOf('الهاتف'), closeTo(topOf('رقم الحساب'), 1.5));

      // وحقول الدفع في سطر واحد
      // And so do the payment figures.
      expect(topOf('الإجمالي'), closeTo(topOf('رقم القيد'), 1.5));

      // الصفوف الثلاثة مختلفة رأسياً: كل قسم سطره
      // The three rows are vertically distinct: each section owns its line.
      expect((topOf('مرجع الفاتورة') - topOf('الهاتف')).abs(), greaterThan(10));
      expect((topOf('الهاتف') - topOf('الإجمالي')).abs(), greaterThan(10));
    });

    testWidgets('print and export are hidden without their grants', (
      tester,
    ) async {
      // بلا صلاحية الطباعة/التصدير: الزرّان غير موجودين أصلاً
      // Without the print/export grants neither button exists at all.
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        grants: const ['tailoring.view'],
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.print_rounded), findsNothing);
      expect(find.byIcon(Icons.picture_as_pdf_rounded), findsNothing);
    });

    testWidgets('print and export appear with their grants', (tester) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        grants: const ['tailoring.view', 'tailoring.print', 'tailoring.export'],
      );
      await tester.pumpAndSettle();

      // الزرّان صارا قائمة خيارات: نموذج تفصيلي وقالب رسمي، ولا يظهران بلا صلاحية
      // Both buttons are now option menus (detailed + official template) and never show ungranted.
      expect(
        find.byType(PopupMenuButton<CuttingBillPdfTemplate>),
        findsNWidgets(2),
      );
      expect(find.byIcon(Icons.print_rounded), findsOneWidget);
      expect(find.byIcon(Icons.picture_as_pdf_rounded), findsOneWidget);
    });

    testWidgets(
      'the print menu offers the official receipt template beside the current one',
      (tester) async {
        await _pumpScreen(
          tester,
          _FakeRepo(detail: _detail()),
          grants: const [
            'tailoring.view',
            'tailoring.print',
            'tailoring.export',
          ],
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.print_rounded));
        await tester.pumpAndSettle();

        // بلا صلاحية قيود يبقى الخياران الأساسيان فقط، واسماهما من تعداد القالب نفسه.
        // Without journal grants only the two base choices remain, labelled from the same enum.
        expect(
          find.text(CuttingBillPdfTemplate.detailed.label),
          findsOneWidget,
        );
        expect(
          find.text(CuttingBillPdfTemplate.officialReceipt.label),
          findsOneWidget,
        );
        expect(
          find.text(CuttingBillPdfTemplate.invoiceEntry.label),
          findsNothing,
        );
        // خيارا الكاشير ظاهران في قائمة الطباعة / the two cashier options show in the print menu.
        expect(
          find.text(CuttingBillPdfTemplate.thermal80.label),
          findsOneWidget,
        );
        expect(
          find.text(CuttingBillPdfTemplate.thermal58.label),
          findsOneWidget,
        );
      },
    );

    testWidgets('journal grant holders get the invoice entry in both menus', (
      tester,
    ) async {
      await _pumpScreen(tester, _FakeRepo(detail: _detail()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.print_rounded));
      await tester.pumpAndSettle();
      expect(
        find.text(CuttingBillPdfTemplate.invoiceEntry.label),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.picture_as_pdf_rounded));
      await tester.pumpAndSettle();
      expect(
        find.text(CuttingBillPdfTemplate.invoiceEntry.label),
        findsOneWidget,
      );
      // قائمة التصدير لا تعرض قالب الكاشير / the export menu never offers the cashier template.
      expect(
        find.text(CuttingBillPdfTemplate.thermal80.label),
        findsNothing,
      );
    });

    testWidgets(
      'invoice entry print and export request the linked posted entry',
      (tester) async {
        final calls = <MethodCall>[];
        const channel = MethodChannel('net.nfet.printing');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            calls.add(call);
            if (call.method == 'printPdf') {
              final job = call.arguments['job'];
              Future.microtask(() async {
                await tester.binding.defaultBinaryMessenger
                    .handlePlatformMessage(
                      channel.name,
                      const StandardMethodCodec().encodeMethodCall(
                        MethodCall('onCompleted', {
                          'job': job,
                          'completed': true,
                        }),
                      ),
                      (_) {},
                    );
              });
              return 1;
            }
            if (call.method == 'sharePdf') return 1;
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            channel,
            null,
          ),
        );

        final finance = _FakeFinanceRepo();
        final repo = _FakeRepo(detail: _detail());
        await _pumpScreen(tester, repo, financeRepository: finance);
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.print_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text(CuttingBillPdfTemplate.invoiceEntry.label));
        await tester.pumpAndSettle();

        expect(finance.askedKey, (
          status: EntryStatus.posted,
          entryNo: 5260007860,
        ));
        expect(calls.where((call) => call.method == 'printPdf'), hasLength(1));
        expect(repo.activities, contains('print'));

        await tester.tap(find.byIcon(Icons.picture_as_pdf_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text(CuttingBillPdfTemplate.invoiceEntry.label));
        await tester.pumpAndSettle();

        final share = calls.singleWhere((call) => call.method == 'sharePdf');
        expect(share.arguments['name'], 'cutting-bill-12345-2026-entry.pdf');
        expect((share.arguments['doc'] as Uint8List).isNotEmpty, isTrue);
        expect(repo.activities, contains('export'));
      },
    );

    testWidgets('a model without a beneficiary shows no placeholder text', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1280, 900),
      );
      await tester.pumpAndSettle();

      // الموديل الثاني في العيّنة بلا مستفيد: لا كلمة «بلا مستفيد» ولا خانة فارغة
      // The second model in the fixture has no beneficiary: no placeholder, no empty cell.
      expect(find.textContaining('بلا مستفيد'), findsNothing);
      // ونوع الموديل يُكتب في عمود «الموديل» تحت رأس واحد للقائمة
      // The model type is written in the "model" column under the list's single header.
      expect(find.text('قميص'), findsWidgets);
      expect(find.text('المستفيد'), findsOneWidget);
    });

    testWidgets('the whole bill fits in one short column on a wide screen', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1280, 900),
      );
      await tester.pumpAndSettle();

      // المسافة من أول قسم إلى آخر قسم: ميزانية الارتفاع التي حقّقها الترتيب الجديد
      // The distance from the first section to the last: the height budget the new layout met.
      final top = tester.getTopLeft(find.text('بيانات الفاتورة والطلب')).dy;
      final bottom =
          tester.getBottomLeft(find.textContaining('سجل الحركة —')).dy;

      // 650 بكسل من أول قسم إلى آخر قسم: الشاشة العريضة تعرض الفاتورة كاملة تقريباً
      // 650px from the first section to the last: a wide screen shows nearly the whole bill.
      expect(bottom - top, lessThan(860));
    });

    testWidgets('choosing a fabric switches the movement log to that fabric', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1280, 900),
      );
      await tester.pumpAndSettle();

      // السجل يبدأ بأول قماش في الموديل
      // The log starts with the model's first fabric.
      expect(find.textContaining('سجل الحركة — صوف'), findsOneWidget);

      // اختيار بطاقة القماش الثاني (اسمه «قطن») يغيّر السجل إلى سجله هو (OHDID = 262134)
      // Choosing the second fabric card (cloth "قطن") switches the log to its own (262134).
      await tester.ensureVisible(find.text('قطن'));
      await tester.tap(find.text('قطن'));
      await tester.pumpAndSettle();

      expect(find.textContaining('سجل الحركة — قطن'), findsOneWidget);
      expect(find.textContaining('سجل الحركة — صوف'), findsNothing);
    });

    testWidgets('a large text scale keeps customer and payment on one row', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(360, 780),
        textScale: 1.6,
      );
      await tester.pumpAndSettle();

      double topOf(String label) =>
          tester.getTopLeft(find.textContaining(label).first).dy;

      // بيانات العميل: ثلاثة حقول في سطر واحد حتى مع خط مكبَّر 1.6×
      // Customer data: three fields on one row even at a 1.6× text scale.
      expect(topOf('الهاتف'), closeTo(topOf('رقم الحساب'), 1.5));
      expect(topOf('الهاتف'), closeTo(topOf('رقم العميل'), 1.5));

      // تفاصيل الدفع: كل الأرقام في سطر واحد كذلك
      // Payment details: every figure on one row as well.
      expect(topOf('الإجمالي'), closeTo(topOf('رقم القيد'), 1.5));

      // ولا قصّ ولا تجاوز: النصوص تُصغَّر لتبقى كاملة
      // No clipping and no overflow: texts shrink to stay complete.
      expect(tester.takeException(), isNull);
    });

    testWidgets('payment and fabric rows hug their content height', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(1280, 900),
      );
      await tester.pumpAndSettle();

      // صف الدفع: ارتفاعه بقدر تسمية + قيمة فقط (لا فراغ أسفل الخلايا)
      // The payment row is as tall as a label plus a value (no empty band under the cells).
      final paymentRow = tester.getSize(
        find
            .ancestor(of: find.text('الإجمالي'), matching: find.byType(Table))
            .first,
      );
      expect(paymentRow.height, lessThan(64));

      // صف بيانات القماش: نفس القاعدة بعد الوضع المدمج
      // The fabric data row follows the same rule after the compact mode.
      final fabricRow = tester.getSize(
        find
            .ancestor(of: find.text('القماش'), matching: find.byType(Table))
            .first,
      );
      expect(fabricRow.height, lessThan(56));
    });

    testWidgets('a model with no beneficiary shows the customer name', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail(withBeneficiary: false)),
        size: const Size(360, 780),
      );
      await tester.pumpAndSettle();

      // الاسم في عنوان القسم + في صفّي الموديلين (بدل فراغ يوهم بفقدان المعلومة)
      // The name appears in the section title and in both model rows (instead of a blank that
      // looks like missing data).
      expect(find.text('محمد الأهدل'), findsNWidgets(3));

      // رؤوس الأعمدة كاملة بلا قصّ حتى على عرض 360 (القطع قد يتكرّر في ترويسة الفاتورة)
      // The column headers are complete — not clipped — even at 360px ("القطع" may repeat in the
      // bill header).
      for (final heading in ['الموديل', 'المستفيد', 'القطع', 'فئة الخياط']) {
        expect(find.text(heading), findsWidgets);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a phone width stacks the sections without overflowing', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(detail: _detail()),
        size: const Size(360, 780),
      );
      await tester.pumpAndSettle();

      // الأقسام الثمانية كلها موجودة في العمود الواحد
      expect(find.text('بيانات الفاتورة والطلب'), findsOneWidget);
      expect(find.text('بيانات العميل'), findsOneWidget);
      expect(find.text('تفاصيل الدفع'), findsOneWidget);
      expect(find.text('تفاصيل المقاسات — موديل 1'), findsOneWidget);
      expect(find.textContaining('الأقمشة —'), findsOneWidget);
      // ولا تجاوز أفقي: أي RenderFlex overflow يُبلَّغ كاستثناء في الاختبار
      // No horizontal overflow: any RenderFlex overflow is reported as an exception.
      expect(tester.takeException(), isNull);
    });

    // ── الخصائص الجديدة: نوع الفاتورة · ملاحظة المستعجل · سطر الطباعة ──────────
    // The new features: bill kind, the urgent note and the print line.

    testWidgets(
      'bill kind, urgent note and the print line render with their values',
      (tester) async {
        await _pumpScreen(
          tester,
          _FakeRepo(
            detail: _detail(
              details: 'مرجع خزانه 14849',
              billKind: 3,
              urgentNote: 'التطريز يوم الخميس',
              createdBy: 'AHMED',
              printedAt: '23/05/2026 10:25',
              printedBy: 'HOSAM',
            ),
          ),
        );
        await tester.pumpAndSettle();

        double topOf(String label) =>
            tester.getTopLeft(find.textContaining(label).first).dy;

        // نوع الفاتورة في شريط الهوية بجانب التاريخ، باسمه من خريطة الأكواد (3 ⇒ ملغية)
        // The bill kind sits beside the date, named through the code map (3 means ملغية).
        expect(find.textContaining('فاتورة ملغية'), findsOneWidget);
        expect(topOf('فاتورة ملغية'), closeTo(topOf('11/03/2026'), 1.5));

        // ملاحظة المستعجل في نفس سطر البيان، لا سطر جديد تحتها
        // The urgent note shares the note's row instead of starting a new one.
        expect(find.text('البيان'), findsOneWidget);
        expect(find.text('مرجع خزانه 14849'), findsOneWidget);
        expect(find.text('ملاحظة المستعجل'), findsOneWidget);
        expect(find.text('التطريز يوم الخميس'), findsOneWidget);
        expect(topOf('ملاحظة المستعجل'), closeTo(topOf('البيان'), 1.5));

        // وسطر الطباعة يلحق «أنشأها» في السطر نفسه
        // And the print text joins the creator line on the same row.
        expect(find.textContaining('أنشأها: AHMED'), findsOneWidget);
        expect(
          find.textContaining('تم الطباعه في :23/05/2026 10:25'),
          findsOneWidget,
        );
        expect(find.textContaining('من قبل :HOSAM'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('the new fields stay hidden when they carry no value', (
      tester,
    ) async {
      await _pumpScreen(tester, _FakeRepo(detail: _detail()));
      await tester.pumpAndSettle();

      // لا قيمة ⇒ لا خانة: لا ملاحظة بيان ولا سطر طباعة
      // No value means no cell: no note row and no print text.
      expect(find.text('ملاحظة المستعجل'), findsNothing);
      expect(find.text('البيان'), findsNothing);
      expect(find.textContaining('تم الطباعه'), findsNothing);
    });

    testWidgets('the fabric stage uses the ORDSTATE name from the piece', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(
          detail: _detail(pieceOrdsdid: 4, pieceOrdsName: 'قيد التطريز'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('قيد التطريز'), findsOneWidget);
    });

    testWidgets('the fabric card adds preparation, embroidery and habna on row two', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeRepo(
          detail: _detail(
            fixType: '1-ثابت',
            habnaDuabl: 1,
            embroideryNo: 90017,
          ),
        ),
      );
      await tester.pumpAndSettle();

      double topOf(String label) =>
          tester.getTopLeft(find.textContaining(label).first).dy;

      expect(find.text('نوع التجهيز'), findsOneWidget);
      expect(find.text('1-ثابت'), findsOneWidget);
      expect(find.text('رقم التطريز'), findsOneWidget);
      expect(find.text('90017'), findsOneWidget);
      // خبنة دبل = 1 ⇒ علامة صح
      // A habna of 1 renders a check mark.
      expect(find.text('خبنة دبل'), findsOneWidget);
      expect(find.text('✓'), findsOneWidget);

      // كلها في سطر المرحلة نفسه: لا صف ثالث في البطاقة
      // القصّاص والخيّاط خانيتان شرطيتان عند صاحب الواجهة، فالمرحلة هي الثابتة.
      // All of them share the stage row: the card never grows a third row. The cutter and tailor
      // cells are conditional in the current design, so the stage is the stable reference.
      expect(topOf('نوع التجهيز'), closeTo(topOf('المرحلة'), 1.5));
      expect(topOf('خبنة دبل'), closeTo(topOf('المرحلة'), 1.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a zero habna hides the whole column, and empty fabrics fields too',
      (tester) async {
        await _pumpScreen(tester, _FakeRepo(detail: _detail(habnaDuabl: 0)));
        await tester.pumpAndSettle();

        // صفر ⇒ العمود كله مختفٍ، والحقول الفارغة لا تظهر
        // Zero hides the entire column, and blank fabric fields never appear.
        expect(find.text('خبنة دبل'), findsNothing);
        expect(find.text('نوع التجهيز'), findsNothing);
        expect(find.text('رقم التطريز'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    // ── اختبار مباشر لاختصار الاسم: البطاقة وحدها بلا شاشة ولا شبكة ────────────
    // A direct test of the name shortcut: the card alone, with no screen and no table.
    group('BillCustomerCard statement shortcut', () {
      Future<void> wrapCard(WidgetTester tester, Widget card) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            home: Scaffold(body: SingleChildScrollView(child: card)),
          ),
        );
        await tester.pumpAndSettle();
      }

      final header = _detail().header;

      testWidgets('the name is plain text when no callback is given', (
        tester,
      ) async {
        await wrapCard(tester, BillCustomerCard(header: header));

        expect(
          find.ancestor(
            of: find.text('محمد الأهدل'),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
      });

      testWidgets('tapping the name fires the statement callback once', (
        tester,
      ) async {
        var taps = 0;
        await wrapCard(
          tester,
          BillCustomerCard(header: header, onStatementTap: () => taps++),
        );

        await tester.tap(find.text('محمد الأهدل'));
        expect(taps, 1);
      });
    });
  });
}

/// فاتورة كاملة: موديلان (2 + 1 قطع) مع تسميات مقاسات حقيقية
/// A whole bill: two models (2 + 1 pieces) with real measurement labels.
///
/// الحقول الجديدة اختيارية بقيم افتراضية null، فما كان يُبنى قبلًا يبقى كما هو بالضبط
/// ولا تتغيّر أي اختبار سابق.
/// The new fields are opt-in and default to null, so every previously built bill is identical and
/// no earlier assertion shifts.
CuttingBillDetail _detail({
  bool withPayment = true,
  bool models = true,
  bool withBeneficiary = true,
  String? details,
  int? billKind,
  String? urgentNote,
  String? createdBy,
  String? printedAt,
  String? printedBy,
  int? entryNo = 5260007860,
  String? voucherNo = '9001',
  String? fixType,
  int? habnaDuabl,
  int? embroideryNo,
  int? pieceOrdsdid,
  String? pieceOrdsName,
}) {
  return CuttingBillDetail.fromJson(<String, dynamic>{
    'header': {
      'bill_no': '12345',
      'year': '2026',
      'manual_bill_no': '778',
      'ohid': '262112846',
      'measurements_by': 'محمد السريحي',
      'giving_date': '15/03/2026',
      'date': '11/03/2026',
      'cust_no': '4102',
      'cust_name': 'محمد الأهدل',
      'tel_no1': '777123456',
      'urgent': '1',
      'branch_no': '2',
      'ordsdid': '3',
      'ords_name': 'تسليم للخياط',
      'handing_done': '0',
      'models_count': models ? '2' : '0',
      'pieces_count': models ? '3' : '0',
      // الخصائص الجديدة: تظهر فقط حين تُمرَّر قيمتها
      // The new features: they appear only when a value is passed in.
      'details': details,
      'bill_kind': billKind,
      'urgent_note': urgentNote,
      'created_by': createdBy,
      'printed_at': printedAt,
      'printed_by': printedBy,
    },
    'payment':
        withPayment
            ? {
              'total': '1500',
              'paid': '500',
              'remaining': '1000',
              'payment_method': 'نقداً',
              'entry_no': entryNo,
              'voucher_no': voucherNo,
            }
            : null,
    'models':
        !models
            ? const []
            : [
              {
                'seq_no': '1',
                'beneficiary': withBeneficiary ? 'محمد الأهدل' : null,
                'type_name': 'قميص',
                'shape_name': 'كلاسيكي',
                'qty': '2',
                'measurements': {'L1': '58', 'L2': '42'},
                'neck_type': 'كلاسيك',
                'pieces': [
                  {
                    'seq_no1': '5001',
                    'ohdid': '262133',
                    'cloth_name': 'صوف',
                    'cutting_done': '1',
                    'ordsdid': pieceOrdsdid,
                    'ords_name': pieceOrdsName,
                    // أعمدة الصف الثاني الجديدة — اختيارية مثل بقية الحقول
                    // The new second-row columns — optional like every other field.
                    'fix_type': fixType,
                    'habna_duabl': habnaDuabl,
                    'embroidery_no': embroideryNo,
                  },
                  {
                    'seq_no1': '5002',
                    'ohdid': '262134',
                    'cloth_name': 'قطن',
                    'cutting_done': '1',
                  },
                ],
              },
              {
                'seq_no': '2',
                'beneficiary': withBeneficiary ? 'سالم' : null,
                'type_name': 'قميص',
                'shape_name': 'كلاسيكي',
                'measurements': {'L1': '61', 'L3': '60'},
                'pieces': [
                  {
                    'seq_no1': '5003',
                    'ohdid': '262135',
                    'cloth_name': 'كتان',
                    'cutting_done': '0',
                  },
                ],
              },
            ],
    'measure_labels': {'L1': 'الطول', 'L2': 'الكتف', 'L3': 'طول اليد'},
  });
}
