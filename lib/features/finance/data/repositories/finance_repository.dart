import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/finance_form_models.dart';
import '../models/finance_list_query.dart';
import '../models/finance_parse.dart';
import '../models/finance_reference_model.dart';
import '../models/finance_search_result_model.dart';
import '../models/journal_entry_model.dart';
import '../models/voucher_model.dart';
import '../models/worker_account_model.dart';

class FinanceException implements Exception {
  final String message;
  final Map<String, dynamic> errors;
  final int? statusCode;
  const FinanceException(
    this.message, {
    this.errors = const {},
    this.statusCode,
  });
  String get displayMessage {
    final details =
        errors.values
            .expand((value) => value is List ? value : [value])
            .whereType<String>()
            .where((text) => text.isNotEmpty)
            .toSet();
    return details.isEmpty ? message : '$message\n${details.join('\n')}';
  }

  @override
  String toString() => displayMessage;
}

/// Cancellation is not an empty success and must never complete a write workflow.
class FinanceCancelled implements Exception {
  const FinanceCancelled();
}

enum FinanceActivity { print, export }

enum FinanceDocumentTemplate { voucher, entry }

/// The only finance layer that sends HTTP requests through the shared client.
class FinanceRepository {
  final DioClient client;
  FinanceRepository({required this.client});

  String entryPath(EntryKey key) =>
      '/finance/${key.status.path}/${key.entryNo}';
  String voucherPath(VoucherKey key) =>
      '/finance/${key.direction.module}/${key.source.name}/${key.no}/${key.year}';

  Future<FinancePage<JournalEntrySummary>> fetchEntries(
    EntryStatus status, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async => FinancePage.fromJson(
    await _request(
      '/finance/${status.path}',
      query: query.toQuery(page: page, limit: limit),
      cancelToken: cancelToken,
    ),
    JournalEntrySummary.fromJson,
  );

  Future<FinancePage<VoucherSummary>> fetchVouchers(
    VoucherListKey key, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async => FinancePage.fromJson(
    await _request(
      '/finance/${key.direction.module}',
      query: {
        ...query.toQuery(page: page, limit: limit),
        'kind': key.kind.name,
      },
      cancelToken: cancelToken,
    ),
    VoucherSummary.fromJson,
  );

  Future<FinancePage<VoucherSummary>> fetchWorkerWithdrawals({
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async => FinancePage.fromJson(
    await _request(
      '/finance/worker-withdrawals',
      query: {...query.toQuery(page: page, limit: limit), 'kind': 'cash'},
      cancelToken: cancelToken,
    ),
    VoucherSummary.fromJson,
  );

  Future<JournalEntryDetail> fetchEntry(
    EntryKey key, {
    CancelToken? cancelToken,
  }) async => JournalEntryDetail.fromJson(
    await _data(entryPath(key), cancelToken: cancelToken),
  );
  Future<VoucherDetail> fetchVoucher(
    VoucherKey key, {
    CancelToken? cancelToken,
  }) async => VoucherDetail.fromJson(
    await _data(voucherPath(key), cancelToken: cancelToken),
  );

  Future<VoucherDetail> fetchWorkerWithdrawal(
    int no,
    int year, {
    CancelToken? cancelToken,
  }) async => VoucherDetail.fromJson(
    await _data(
      '/finance/worker-withdrawals/$no/$year',
      cancelToken: cancelToken,
    ),
  );

  Future<void> deleteWorkerWithdrawal(int no, int year) async =>
      _request(
        '/finance/worker-withdrawals/$no/$year',
        method: 'DELETE',
      );

  Future<void> logWorkerWithdrawalActivity(
    int no,
    int year,
    FinanceActivity action,
  ) async => _request(
    '/finance/worker-withdrawals/$no/$year/activity',
    method: 'POST',
    data: {'action': action.name},
  );
  Future<FinanceReference> fetchReference({CancelToken? cancelToken}) async =>
      FinanceReference.fromJson(
        await _data('/finance/reference', cancelToken: cancelToken),
      );

  Future<List<FinanceAccount>> fetchAccounts(
    String query, {
    CancelToken? cancelToken,
  }) async => financeMaps(
    financeField(
      await _request(
        '/finance/accounts',
        query: {'q': query.trim()},
        cancelToken: cancelToken,
      ),
      'data',
    ),
  ).map(FinanceAccount.fromJson).toList(growable: false);

  Future<List<WorkerAccount>> fetchWorkerAccounts({
    CancelToken? cancelToken,
  }) async => financeMaps(
    financeField(
      await _request('/finance/worker-accounts', cancelToken: cancelToken),
      'data',
    ),
  ).map(WorkerAccount.fromJson).toList(growable: false);

  Future<List<FinanceCustomer>> fetchCustomers(
    String query, {
    CancelToken? cancelToken,
  }) async => financeMaps(
    financeField(
      await _request(
        '/finance/customers',
        query: {'q': query.trim()},
        cancelToken: cancelToken,
      ),
      'data',
    ),
  ).map(FinanceCustomer.fromJson).toList(growable: false);

  Future<List<FinanceSearchResult>> search(
    FinanceSearchQuery query, {
    CancelToken? cancelToken,
  }) async {
    final error = query.validationError;
    if (error != null) throw FinanceException(error);
    return financeMaps(
      financeField(
        await _request(
          '/finance/search',
          query: query.toQuery(),
          cancelToken: cancelToken,
        ),
        'data',
      ),
    ).map(FinanceSearchResult.fromJson).toList(growable: false);
  }

  Future<EntryKey> saveEntry(
    EntryFormData form, {
    EntryKey? existing,
    CancelToken? cancelToken,
  }) async {
    final error = form.validationError;
    if (error != null) throw FinanceException(error);
    if (existing != null && existing.status != form.mode.status) {
      throw const FinanceException('لا يمكن تغيير حالة القيد من نموذج التعديل');
    }
    final data = await _data(
      existing == null
          ? '/finance/${form.mode.status.path}'
          : entryPath(existing),
      method: existing == null ? 'POST' : 'PUT',
      data: form.toJsonForApi(),
      cancelToken: cancelToken,
    );
    final no = financeInt(data, 'entry_no');
    if (no == null || no <= 0) {
      throw const FinanceException('لم يُرجع الخادم رقم القيد');
    }
    return (status: form.mode.status, entryNo: no);
  }

  Future<EntryKey> postEntry(int entryNo, {CancelToken? cancelToken}) async {
    final data = await _data(
      '/finance/temp-entries/$entryNo/post',
      method: 'POST',
      cancelToken: cancelToken,
    );
    return (
      status: EntryStatus.posted,
      entryNo: financeInt(data, 'entry_no') ?? entryNo,
    );
  }

  Future<void> deleteEntry(EntryKey key, {CancelToken? cancelToken}) async {
    await _request(entryPath(key), method: 'DELETE', cancelToken: cancelToken);
  }

  Future<VoucherKey> saveVoucher(
    VoucherFormData form, {
    VoucherKey? existing,
    CancelToken? cancelToken,
  }) async {
    final error = form.validationError;
    if (error != null) throw FinanceException(error);
    if (existing != null &&
        (existing.direction != form.direction ||
            existing.source != form.source)) {
      throw const FinanceException('لا يمكن تغيير نوع السند من نموذج التعديل');
    }
    final data = await _data(
      existing == null
          ? '/finance/${form.direction.module}'
          : voucherPath(existing),
      method: existing == null ? 'POST' : 'PUT',
      data: form.toJsonForApi(),
      cancelToken: cancelToken,
    );
    final no = financeInt(data, 'no');
    final year = financeInt(data, 'year');
    if (no == null || no <= 0 || year == null) {
      throw const FinanceException('لم يُرجع الخادم رقم السند وسنته');
    }
    return (direction: form.direction, source: form.source, no: no, year: year);
  }

  Future<void> deleteVoucher(VoucherKey key, {CancelToken? cancelToken}) async {
    await _request(
      voucherPath(key),
      method: 'DELETE',
      cancelToken: cancelToken,
    );
  }

  Future<VoucherKey> saveWorkerWithdrawal({
    required int boxAccNo,
    required int workerAccNo,
    required double amount,
    required String details,
    VoucherKey? existing,
    CancelToken? cancelToken,
  }) async {
    if (workerAccNo <= 0 || amount <= 0 || details.trim().isEmpty) {
      throw const FinanceException('أدخل حساب العامل والمبلغ والبيان');
    }
    final data = await _data(
      existing == null
          ? '/finance/worker-withdrawals'
          : '/finance/worker-withdrawals/${existing.no}/${existing.year}',
      method: existing == null ? 'POST' : 'PUT',
      data: {
        'source': 'cash',
        'date': financeIsoDate(DateTime.now()),
        'details': details.trim(),
        'box_acc_no': boxAccNo,
        'lines': [
          {'acc_no': workerAccNo, 'amount': financeRound(amount), 'sub_details': details.trim()},
        ],
      },
      cancelToken: cancelToken,
    );
    final no = financeInt(data, 'no');
    final year = financeInt(data, 'year');
    if (no == null || year == null) {
      throw const FinanceException('لم يُرجع الخادم رقم المسحوبة');
    }
    return (direction: VoucherDirection.payment, source: VoucherSource.cash, no: no, year: year);
  }

  Future<void> logEntryActivity(
    EntryKey key,
    FinanceActivity action, {
    CancelToken? cancelToken,
  }) async {
    await _request(
      '${entryPath(key)}/activity',
      method: 'POST',
      data: {'action': action.name},
      cancelToken: cancelToken,
    );
  }

  Future<void> logVoucherActivity(
    VoucherKey key,
    FinanceActivity action,
    FinanceDocumentTemplate template, {
    CancelToken? cancelToken,
  }) async {
    await _request(
      '${voucherPath(key)}/activity',
      method: 'POST',
      data: {'action': action.name, 'template': template.name},
      cancelToken: cancelToken,
    );
  }

  Future<void> logListActivity(
    String module,
    FinanceActivity action,
    int count, {
    CancelToken? cancelToken,
  }) async {
    await _request(
      '/finance/activity',
      method: 'POST',
      data: {'module': module, 'action': action.name, 'count': count},
      cancelToken: cancelToken,
    );
  }

  /// Exports fetch every page with the same frozen criteria, not only visible cards.
  Future<List<T>> fetchAll<T>(
    Future<FinancePage<T>> Function(int page) fetchPage, {
    CancelToken? cancelToken,
  }) async {
    final items = <T>[];
    var page = 1;
    while (true) {
      if (cancelToken?.isCancelled ?? false) throw const FinanceCancelled();
      final result = await fetchPage(page);
      items.addAll(result.items);
      if (!result.hasMore || result.items.isEmpty) return items;
      page++;
    }
  }

  Future<Map<String, dynamic>> _data(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? data,
    CancelToken? cancelToken,
  }) async => financeMap(
    financeField(
      await _request(
        path,
        method: method,
        data: data,
        cancelToken: cancelToken,
      ),
      'data',
    ),
  );

  Future<Map<String, dynamic>> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    CancelToken? cancelToken,
  }) async {
    try {
      if (cancelToken?.isCancelled ?? false) throw const FinanceCancelled();
      final response = await client.dio.request(
        path,
        queryParameters: query,
        data: data,
        options: Options(method: method, listFormat: ListFormat.multi),
        cancelToken: cancelToken,
      );
      final body = financeMap(response.data);
      // The global interceptor resolves cancellations into a synthetic HTTP 200.
      if ((cancelToken?.isCancelled ?? false) ||
          financeBool(body, 'cancelled')) {
        throw const FinanceCancelled();
      }
      if (!financeBool(body, 'success')) {
        throw _exception(body, response.statusCode);
      }
      return body;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) throw const FinanceCancelled();
      throw _exception(
        financeMap(error.response?.data),
        error.response?.statusCode,
      );
    }
  }

  FinanceException _exception(Map<String, dynamic> body, int? status) =>
      FinanceException(
        financeText(body, 'message') ??
            'تعذّر إتمام العملية، تحقق من الاتصال وحاول مجدداً',
        errors: financeMap(financeField(body, 'errors')),
        statusCode: status,
      );
}
