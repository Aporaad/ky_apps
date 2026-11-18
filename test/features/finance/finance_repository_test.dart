import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/finance/data/models/finance_form_models.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/finance_parse.dart';
import 'package:ky_apps/features/finance/data/models/finance_search_result_model.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';

import 'finance_models_test.dart'
    show cash, counter, entryFixture, voucherFixture;

class _Adapter implements HttpClientAdapter {
  final Object body;
  final int status;
  final List<RequestOptions> requests = [];
  _Adapter(this.body, {this.status = 200});
  RequestOptions get last => requests.last;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

FinanceRepository _repository(_Adapter adapter) {
  final client = DioClient(
    storage: SecureStorageService(),
    baseUrl: 'http://localhost/api',
  );
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;
  return FinanceRepository(client: client);
}

void main() {
  test(
    'entries use separate posted/temp routes and encode array filters for Laravel',
    () async {
      final adapter = _Adapter({
        'success': true,
        'data': [entryFixture()],
        'meta': {'total': '41', 'page': '2', 'pages': '3', 'limit': '20'},
      });
      final page = await _repository(adapter).fetchEntries(
        EntryStatus.posted,
        query: FinanceListQuery(
          search: 'خالد',
          filters: FinanceFilters(
            fromDate: DateTime(2026),
            types: {1, 100},
            mine: true,
          ),
          sort: FinanceSortField.amount,
          descending: false,
        ),
        page: 2,
      );
      expect(adapter.last.path, '/finance/entries');
      expect(adapter.last.queryParameters['from_date'], '2026-01-01');
      expect(adapter.last.uri.queryParametersAll['types[]'], ['1', '100']);
      expect(adapter.last.queryParameters['sort'], 'amount');
      expect(page.total, 41);
      expect(page.hasMore, isTrue);
      expect(page.items.single.entryNo, 4260000042);
      await _repository(adapter).fetchEntries(EntryStatus.temp);
      expect(adapter.last.path, '/finance/temp-entries');
    },
  );

  test('voucher list and detail always carry direction/source/year', () async {
    final adapter = _Adapter({'success': true, 'data': voucherFixture()});
    const key = (
      direction: VoucherDirection.payment,
      source: VoucherSource.cash,
      no: 3655,
      year: 2025,
    );
    final detail = await _repository(adapter).fetchVoucher(key);
    expect(adapter.last.path, '/finance/payments/cash/3655/2025');
    expect(detail.summary.key, key);
    final list = _Adapter({'success': true, 'data': [], 'meta': {}});
    await _repository(list).fetchVouchers((
      direction: VoucherDirection.receipt,
      kind: VoucherKind.multi,
    ));
    expect(list.last.path, '/finance/receipts');
    expect(list.last.queryParameters['kind'], 'multi');
  });

  test('entry create/update and posting preserve identity', () async {
    final adapter = _Adapter({
      'success': true,
      'data': {'entry_no': 4260000042},
    });
    final repo = _repository(adapter);
    final form = EntryFormData(
      mode: EntryFormMode.temp,
      date: DateTime(2026),
      details: 'تسوية',
      lines: const [
        EntryLineDraft(account: cash, debit: 100),
        EntryLineDraft(account: counter, credit: 100),
      ],
    );
    final key = await repo.saveEntry(form);
    expect(key, (status: EntryStatus.temp, entryNo: 4260000042));
    expect(adapter.last.method, 'POST');
    expect(adapter.last.path, '/finance/temp-entries');
    expect(adapter.last.data['lines'][0]['acc_no'], cash.accNo);
    await repo.saveEntry(form, existing: key);
    expect(adapter.last.method, 'PUT');
    expect(adapter.last.path, '/finance/temp-entries/4260000042');
    final posted = await repo.postEntry(key.entryNo);
    expect(posted.status, EntryStatus.posted);
    expect(posted.entryNo, key.entryNo);
    expect(adapter.last.path, '/finance/temp-entries/4260000042/post');
    await repo.deleteEntry(posted);
    expect(adapter.last.path, '/finance/entries/4260000042');
    expect(adapter.last.method, 'DELETE');
  });

  test('invalid entry never reaches HTTP', () async {
    final adapter = _Adapter({'success': true});
    await expectLater(
      _repository(adapter).saveEntry(
        EntryFormData(
          mode: EntryFormMode.posted,
          date: DateTime(2026),
          details: 'x',
          lines: const [],
        ),
      ),
      throwsA(isA<FinanceException>()),
    );
    expect(adapter.requests, isEmpty);
  });

  test(
    'voucher create/update uses same compound identity and API currency amounts',
    () async {
      final adapter = _Adapter({
        'success': true,
        'data': {'no': '42', 'year': '2026', 'entry_no': 2260000042},
      });
      final repo = _repository(adapter);
      final form = VoucherFormData(
        direction: VoucherDirection.payment,
        source: VoucherSource.cash,
        date: DateTime(2026),
        details: 'صرف',
        box: cash,
        lines: const [VoucherLineDraft(account: counter, amount: 100)],
      );
      final key = await repo.saveVoucher(form);
      expect(key, (
        direction: VoucherDirection.payment,
        source: VoucherSource.cash,
        no: 42,
        year: 2026,
      ));
      expect(adapter.last.path, '/finance/payments');
      expect(adapter.last.data['lines'][0]['amount'], 100);
      await repo.saveVoucher(form, existing: key);
      expect(adapter.last.path, '/finance/payments/cash/42/2026');
      expect(adapter.last.method, 'PUT');
      await repo.deleteVoucher(key);
      expect(adapter.last.method, 'DELETE');
    },
  );

  test(
    'search applies selected scopes and rejects unbounded text locally',
    () async {
      final adapter = _Adapter({'success': true, 'data': []});
      final repo = _repository(adapter);
      await expectLater(
        repo.search(FinanceSearchQuery(query: 'خالد')),
        throwsA(isA<FinanceException>()),
      );
      expect(adapter.requests, isEmpty);
      await repo.search(
        FinanceSearchQuery(
          query: '123',
          field: FinanceSearchField.no,
          scopes: {FinanceSearchScope.entries, FinanceSearchScope.payments},
        ),
      );
      expect(adapter.last.path, '/finance/search');
      expect(adapter.last.uri.queryParametersAll['scopes[]'], [
        'entries',
        'payments',
      ]);
    },
  );

  test(
    'both real and synthetic cancellation are distinct from success',
    () async {
      final adapter = _Adapter({
        'success': false,
        'cancelled': true,
        'data': [],
      });
      await expectLater(
        _repository(adapter).fetchEntries(EntryStatus.temp),
        throwsA(isA<FinanceCancelled>()),
      );
      final untouched = _Adapter({'success': true});
      final token = CancelToken()..cancel();
      await expectLater(
        _repository(untouched).deleteEntry((
          status: EntryStatus.temp,
          entryNo: 1,
        ), cancelToken: token),
        throwsA(isA<FinanceCancelled>()),
      );
      expect(untouched.requests, isEmpty);
    },
  );

  test(
    '422 keeps field errors and 403 never turns into an empty list',
    () async {
      final adapter = _Adapter({
        'success': false,
        'message': 'غير متوازن',
        'errors': {'balance': '100'},
      }, status: 422);
      await expectLater(
        _repository(adapter).fetchEntries(EntryStatus.posted),
        throwsA(
          isA<FinanceException>()
              .having((e) => e.statusCode, 'status', 422)
              .having((e) => e.errors['balance'], 'field error', '100'),
        ),
      );
      final denied = _Adapter({
        'success': false,
        'message': 'غير مصرح',
      }, status: 403);
      await expectLater(
        _repository(denied).fetchEntries(EntryStatus.posted),
        throwsA(isA<FinanceException>()),
      );
    },
  );

  test(
    'every document/list print or export sends the corresponding activity',
    () async {
      final adapter = _Adapter({'success': true});
      final repo = _repository(adapter);
      await repo.logEntryActivity((
        status: EntryStatus.temp,
        entryNo: 42,
      ), FinanceActivity.print);
      expect(adapter.last.path, '/finance/temp-entries/42/activity');
      expect(adapter.last.data, {'action': 'print'});
      await repo.logVoucherActivity(
        (
          direction: VoucherDirection.receipt,
          source: VoucherSource.bank,
          no: 3,
          year: 2026,
        ),
        FinanceActivity.export,
        FinanceDocumentTemplate.entry,
      );
      expect(adapter.last.path, '/finance/receipts/bank/3/2026/activity');
      expect(adapter.last.data, {'action': 'export', 'template': 'entry'});
      await repo.logListActivity('journal', FinanceActivity.export, 42);
      expect(adapter.last.data, {
        'module': 'journal',
        'action': 'export',
        'count': 42,
      });
    },
  );

  test(
    'full-list export traverses all pages and respects cancellation',
    () async {
      final repo = _repository(_Adapter({'success': true}));
      final visited = <int>[];
      final values = await repo.fetchAll<int>((page) async {
        visited.add(page);
        return FinancePage(
          items: [page],
          total: 3,
          page: page,
          pages: 3,
          limit: 1,
        );
      });
      expect(visited, [1, 2, 3]);
      expect(values, [1, 2, 3]);
      await expectLater(
        repo.fetchAll<int>(
          (_) async => throw StateError('must not fetch'),
          cancelToken: CancelToken()..cancel(),
        ),
        throwsA(isA<FinanceCancelled>()),
      );
    },
  );
}
