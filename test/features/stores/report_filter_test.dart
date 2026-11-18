import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/stores/data/models/report_model.dart';
import 'package:ky_apps/features/stores/data/models/store_reference.dart';
import 'package:ky_apps/features/stores/data/repositories/store_reports_repository.dart';
import 'package:ky_apps/features/stores/presentation/providers/reports_providers.dart';
import 'package:ky_apps/features/stores/presentation/widgets/report_filter_sheet.dart';

/// اختبارات معطيات تقرير المخازن — نافذة التحديد قبل أي استعلام
/// Store report parameter tests — the filter sheet in front of any query.
///
/// ── القاعدة التي يحرسها هذا الملف: «نوع الحركة» يخصّ «عرض حركة» وحده. الخلاصة تجمع كل
///    أنواع الحركة بطبيعتها، فتمرير الفلتر فيها يعيد وارداً/صادراً ناقصاً يخالف الرصيد الذي
///    تعرضه بقية الشاشات.
/// ── The rule this file guards: the movement-type filter belongs to the movement view only.
///    A summary aggregates every type by definition, so passing the filter there yields a
///    partial in/out that contradicts the balance every other screen shows.
void main() {
  final from = DateTime(2026, 10, 1);
  final to = DateTime(2026, 10, 31);

  group('movement type filter', () {
    test('is meaningful only for a movement view', () {
      final movement = StoreReportFilter(
        kind: StoreReportKind.movement,
        from: from,
        to: to,
      );

      final summary = StoreReportFilter(
        kind: StoreReportKind.summary,
        from: from,
        to: to,
      );

      expect(movement.usesMovementTypes, isTrue);
      expect(summary.usesMovementTypes, isFalse);
    });

    test('is sent as a comma list for a movement view', () {
      final filter = StoreReportFilter(
        from: from,
        to: to,
        movementTypeNos: const [12, 13, 5],
      );

      expect(filter.toQuery()['type_nos'], '12,13,5');
    });

    test('is dropped for a summary even when the user left types selected', () {
      final filter = StoreReportFilter(
        kind: StoreReportKind.summary,
        from: from,
        to: to,
        movementTypeNos: const [12, 13],
      );

      expect(filter.toQuery().containsKey('type_nos'), isFalse);
    });
  });

  group('period and scope', () {
    test('is valid only when the start is not after the end', () {
      expect(StoreReportFilter(from: from, to: to).isValid, isTrue);
      expect(StoreReportFilter(from: from, to: from).isValid, isTrue);
      expect(StoreReportFilter(from: to, to: from).isValid, isFalse);
    });

    test('serialises the period as YYYY-MM-DD', () {
      final query = StoreReportFilter(from: from, to: to).toQuery();

      expect(query['from'], '2026-10-01');
      expect(query['to'], '2026-10-31');
    });

    test('sends the stores as one comma list and omits an empty scope', () {
      expect(
        StoreReportFilter(
          from: from,
          to: to,
          storeNos: const [1, 3],
        ).toQuery()['store_nos'],
        '1,3',
      );

      // القائمة الفارغة تعني «كل المخازن» لا «لا مخازن» — و«لاشي» في الواجهة تعني هذا بالضبط
      // An empty list means "all stores", never "no stores" — which is exactly what the UI's
      // "None" choice means.
      expect(
        StoreReportFilter(
          from: from,
          to: to,
        ).toQuery().containsKey('store_nos'),
        isFalse,
      );
    });

    test('sends groups and sub groups as lists, never as a single pick', () {
      final query =
          StoreReportFilter(
            from: from,
            to: to,
            groupNos: const [2, 5],
            itemTypeNos: const [101, 102, 103],
          ).toQuery();

      expect(query['group_nos'], '2,5');
      expect(query['item_type_nos'], '101,102,103');

      // الوسيط المفرد لم يعد يُرسل: الخادم يظل يقبله للجهد القديم، لكن العميل لا يخلط المصدرين
      // The singular params are gone from the client: the server still accepts them for old
      // callers, but one client must not send two spellings of the same filter.
      expect(query.containsKey('group_no'), isFalse);
      expect(query.containsKey('type_no'), isFalse);
    });

    test('carries every dimension the sheet offers', () {
      final query =
          StoreReportFilter(
            from: from,
            to: to,
            groupNos: const [1],
            itemTypeNos: const [101],
            catNo: 4,
            sanfNo: 656,
            sanfDno: 2010602208,
          ).toQuery();

      expect(query['group_nos'], '1');
      expect(query['item_type_nos'], '101');
      expect(query['cat_no'], 4);
      expect(query['sanf_no'], 656);
      expect(query['sanf_dno'], 2010602208);
    });

    test('names the aggregation level only where a level means something', () {
      final summary = StoreReportFilter(
        kind: StoreReportKind.summary,
        from: from,
        to: to,
        groupBy: StoreReportGroupBy.mainGroup,
      );

      expect(summary.toQuery()['group_by'], 'group');
      expect(summary.usesGroupBy, isTrue);

      // «عرض حركة» لا يجمع أصلاً، فمستوى التجميع فيه ضجيج في الاستعلام
      // A movement view never aggregates, so a grouping level there is query noise.
      final movement = StoreReportFilter(from: from, to: to);

      expect(movement.toQuery().containsKey('group_by'), isFalse);
    });

    test('counts only the constraints that actually constrain', () {
      expect(StoreReportFilter(from: from, to: to).constraintCount, 0);

      expect(
        StoreReportFilter(
          from: from,
          to: to,
          storeNos: const [1, 2],
          groupNos: const [3],
          sanfNo: 656,
        ).constraintCount,
        3,
      );

      // أنواع الحركة لا تُحسب في الخلاصة: هي موجودة في النموذج لكنها لا تعمل فيه
      // Movement types are not counted for a summary: they exist on the model but do nothing.
      expect(
        StoreReportFilter(
          kind: StoreReportKind.summary,
          from: from,
          to: to,
          movementTypeNos: const [12],
        ).constraintCount,
        0,
      );
    });
  });

  group('calendar-day validation', () {
    for (final scope in StoreReportScope.values) {
      test('${scope.code} accepts the same day despite hidden times', () {
        final filter = StoreReportFilter(
          scope: scope,
          from: DateTime(2026, 11, 17, 14, 30),
          to: DateTime(2026, 11, 17),
        );

        expect(filter.fromText, filter.toText);
        expect(filter.isValid, isTrue);
      });

      testWidgets('${scope.code} submits a same-day sheet', (tester) async {
        final result = await _submitSheet(
          tester,
          StoreReportFilter(
            scope: scope,
            from: DateTime(2026, 11, 17, 14, 30),
            to: DateTime(2026, 11, 17),
          ),
        );

        expect(result, isNotNull);
        expect(result?.scope, scope);
        expect(result?.fromText, result?.toText);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('range limit counts calendar days, not elapsed hours', (
      tester,
    ) async {
      final end = DateTime(2024, 1, 1).add(const Duration(days: 732));
      final result = await _submitSheet(
        tester,
        StoreReportFilter(from: DateTime(2024, 1, 1, 23), to: end),
      );

      expect(result, isNull);
      expect(find.textContaining('731'), findsOneWidget);
    });

    testWidgets('exact maximum calendar range remains valid', (tester) async {
      final end = DateTime(2024, 1, 1).add(const Duration(days: 731));
      final result = await _submitSheet(
        tester,
        StoreReportFilter(from: DateTime(2024, 1, 1, 23), to: end),
      );

      expect(result, isNotNull);
    });
  });

  group('report request ownership', () {
    late _PendingReports repository;
    late ProviderContainer container;
    late StoreReportNotifier notifier;

    setUp(() {
      repository = _PendingReports();
      container = ProviderContainer(
        overrides: [
          storeReportsRepositoryProvider.overrideWithValue(repository),
        ],
      );
      notifier = container.read(storeReportProvider.notifier);
    });
    tearDown(() => container.dispose());

    test('late canceled response cannot replace the new scope or rows', () async {
      final first = StoreReportFilter(from: from, to: to, sanfNo: 1);
      final second = first.copyWith(
        scope: StoreReportScope.mainGroup,
        sanfNo: 2,
      );
      final oldRun = notifier.run(first);
      final newRun = notifier.run(second);
      expect(repository.tokens.first?.isCancelled, isTrue);

      repository.movements[1].complete(
        const StoreReportResult(rows: [StockMovementRow(sanfNo: 2)]),
      );
      await newRun;
      // Mirrors the synthetic empty 200 returned by the cancellation interceptor.
      repository.movements[0].complete(const StoreReportResult());
      await oldRun;

      final state = container.read(storeReportProvider);
      expect(state.filter, same(second));
      expect(state.movementRows.single.sanfNo, 2);
      expect(state.isEmpty, isFalse);
    });

    test(
      'late validation failure cannot reject a newer valid report',
      () async {
        final first = StoreReportFilter(from: from, to: to, sanfNo: 1);
        final second = first.copyWith(sanfNo: 2);
        final oldRun = notifier.run(first);
        final newRun = notifier.run(second);
        repository.movements[1].complete(
          const StoreReportResult(rows: [StockMovementRow(sanfNo: 2)]),
        );
        await newRun;
        repository.movements[0].completeError(_validationError());
        await oldRun;

        final state = container.read(storeReportProvider);
        expect(state.error, isNull);
        expect(state.filter, same(second));
        expect(state.movementRows.single.sanfNo, 2);
      },
    );

    test('reset remains empty after an outstanding report completes', () async {
      final run = notifier.run(StoreReportFilter(from: from, to: to));
      notifier.resetTransient();
      repository.movements.single.complete(const StoreReportResult());
      await run;

      expect(container.read(storeReportProvider).filter, isNull);
      expect(container.read(storeReportProvider).hasRun, isFalse);
    });

    test('invalid replacement cancels the old report as well', () async {
      final run = notifier.run(StoreReportFilter(from: from, to: to));
      final invalid = StoreReportFilter(from: to, to: from);
      await notifier.run(invalid);
      repository.movements.single.complete(const StoreReportResult());
      await run;

      expect(repository.tokens.single?.isCancelled, isTrue);
      expect(container.read(storeReportProvider).filter, same(invalid));
      expect(container.read(storeReportProvider).error, isNotNull);
    });

    test('switching summary to movement ignores the old summary', () async {
      final filter = StoreReportFilter(from: from, to: to);
      final oldRun = notifier.run(
        filter.copyWith(kind: StoreReportKind.summary),
      );
      final newRun = notifier.run(filter);
      repository.movements.single.complete(
        const StoreReportResult(rows: [StockMovementRow(sanfNo: 2)]),
      );
      await newRun;
      repository.summaries.single.complete(const StoreReportResult());
      await oldRun;

      expect(container.read(storeReportProvider).filter, same(filter));
      expect(container.read(storeReportProvider).movementRows, hasLength(1));
    });
  });

  test('422 displays the field reason instead of a generic rejection', () {
    expect(
      storeErrorMessage(_validationError()),
      'The date range is too wide.',
    );
  });

  test('permission failure keeps the server message, not the code', () {
    final options = RequestOptions(path: '/stores/reports/movement');
    final error = DioException(
      requestOptions: options,
      response: Response(
        requestOptions: options,
        statusCode: 403,
        data: {
          'message': 'Permission denied',
          'errors': {
            'permission': ['stores.reports_view'],
          },
        },
      ),
    );
    expect(storeErrorMessage(error), 'Permission denied');
  });

  group('copyWith', () {
    test('keeps the existing values when only the kind changes', () {
      final base = StoreReportFilter(
        from: from,
        to: to,
        storeNos: const [1],
        movementTypeNos: const [12],
      );

      final switched = base.copyWith(kind: StoreReportKind.summary);

      expect(switched.kind, StoreReportKind.summary);
      expect(switched.storeNos, [1]);
      expect(switched.from, from);
    });

    test('can clear an item and its branch without touching the rest', () {
      final base = StoreReportFilter(
        from: from,
        to: to,
        groupNos: const [1],
        itemTypeNos: const [101],
        sanfNo: 656,
        sanfName: 'قماش',
        sanfDno: 201,
        sanfDnoLabel: 'أزرق',
      );

      final cleared = base.copyWith(clearSanf: true, clearSanfDno: true);

      expect(cleared.groupNos, [1]);
      expect(cleared.itemTypeNos, [101]);
      expect(cleared.sanfNo, isNull);

      // اسم الصنف يسبق صاحبه: بلاهما معاً تعرض الترويسة المطبوعة رقمًا يتيمًا
      // The item name goes with the item: leaving it behind would print an orphan in the header.
      expect(cleared.sanfName, isNull);
      expect(cleared.sanfDno, isNull);
      expect(cleared.sanfDnoLabel, isNull);
    });
  });
}

Future<StoreReportFilter?> _submitSheet(
  WidgetTester tester,
  StoreReportFilter initial,
) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1300));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  StoreReportFilter? result;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        locale: const Locale('ar', 'SA'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ar', 'SA')],
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    result = await ReportFilterSheet.show(
                      context,
                      initial: initial,
                      reference: const StoreReference(),
                    );
                  },
                  child: const Text('Open'),
                ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('عرض التقرير'));
  await tester.pumpAndSettle();
  return result;
}

DioException _validationError() {
  final options = RequestOptions(path: '/stores/reports/movement');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: 422,
      data: {
        'success': false,
        'message': 'Invalid report parameters',
        'errors': {
          'to': ['The date range is too wide.'],
        },
      },
    ),
  );
}

class _PendingReports implements StoreReportsRepository {
  final movements = <Completer<StoreReportResult<StockMovementRow>>>[];
  final summaries = <Completer<StoreReportResult<StockSummaryRow>>>[];
  final tokens = <CancelToken?>[];

  @override
  Future<StoreReportResult<StockMovementRow>> fetchMovement(
    StoreReportFilter filter, {
    int limit = 2000,
    CancelToken? cancelToken,
  }) {
    tokens.add(cancelToken);
    final result = Completer<StoreReportResult<StockMovementRow>>();
    movements.add(result);
    return result.future;
  }

  @override
  Future<StoreReportResult<StockSummaryRow>> fetchSummary(
    StoreReportFilter filter, {
    int limit = 2000,
    CancelToken? cancelToken,
  }) {
    tokens.add(cancelToken);
    final result = Completer<StoreReportResult<StockSummaryRow>>();
    summaries.add(result);
    return result.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
