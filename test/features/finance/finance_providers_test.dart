import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/finance/data/models/finance_form_models.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/finance_parse.dart';
import 'package:ky_apps/features/finance/data/models/finance_search_result_model.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/providers/finance_doc_prefs_provider.dart';
import 'package:ky_apps/features/finance/presentation/providers/finance_providers.dart';

class _Pending {
  final EntryStatus status;
  final FinanceListQuery query;
  final int page;
  final CancelToken? token;
  final completer = Completer<FinancePage<JournalEntrySummary>>();
  _Pending(this.status, this.query, this.page, this.token);
  void complete(List<int> numbers, {int pages = 1}) => completer.complete(
    FinancePage(
      items:
          numbers
              .map((no) => JournalEntrySummary(entryNo: no, status: status))
              .toList(),
      total: numbers.length,
      page: page,
      pages: pages,
      limit: 20,
    ),
  );
}

class _Repository implements FinanceRepository {
  final requests = <_Pending>[];
  final voucherRequests = <VoucherListKey>[];
  final voucherQueries = <FinanceListQuery>[];
  final searches =
      <
        ({CancelToken? token, Completer<List<FinanceSearchResult>> completer})
      >[];
  final save = Completer<EntryKey>();
  int saves = 0;
  @override
  Future<FinancePage<JournalEntrySummary>> fetchEntries(
    EntryStatus status, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    final pending = _Pending(status, query, page, cancelToken);
    requests.add(pending);
    return pending.completer.future;
  }

  @override
  Future<FinancePage<VoucherSummary>> fetchVouchers(
    VoucherListKey key, {
    FinanceListQuery query = const FinanceListQuery(),
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    voucherRequests.add(key);
    voucherQueries.add(query);
    return FinancePage(items: [], total: 0, page: 1, pages: 0, limit: 20);
  }

  @override
  Future<List<FinanceSearchResult>> search(
    FinanceSearchQuery query, {
    CancelToken? cancelToken,
  }) {
    final request = (
      token: cancelToken,
      completer: Completer<List<FinanceSearchResult>>(),
    );
    searches.add(request);
    return request.completer.future;
  }

  @override
  Future<EntryKey> saveEntry(
    EntryFormData form, {
    EntryKey? existing,
    CancelToken? cancelToken,
  }) {
    saves++;
    return save.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isAuthenticated: true, isAdmin: true);
  void signOut() => state = const AuthState();
}

Future<void> flush() => Future<void>.delayed(Duration.zero);

ProviderContainer _containerFor(_Repository repo) {
  final container = ProviderContainer(
    overrides: [financeRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test(
    'initial load is deferred and posted/temporary state is isolated',
    () async {
      final repo = _Repository();
      final container = _containerFor(repo);
      container.listen(journalEntriesProvider(EntryStatus.posted), (_, _) {});
      container.listen(journalEntriesProvider(EntryStatus.temp), (_, _) {});
      expect(repo.requests, isEmpty);
      await flush();
      expect(repo.requests.map((e) => e.status), [
        EntryStatus.posted,
        EntryStatus.temp,
      ]);
      repo.requests[0].complete([1]);
      repo.requests[1].complete([2]);
      await flush();
      expect(
        container
            .read(journalEntriesProvider(EntryStatus.posted))
            .items
            .single
            .entryNo,
        1,
      );
      expect(
        container
            .read(journalEntriesProvider(EntryStatus.temp))
            .items
            .single
            .entryNo,
        2,
      );
    },
  );

  test(
    'search cancels immediately and a stale response cannot flash during debounce',
    () async {
      final repo = _Repository();
      final container = _containerFor(repo);
      final provider = journalEntriesProvider(EntryStatus.posted);
      container.listen(provider, (_, _) {});
      await flush();
      final notifier = container.read(provider.notifier);
      notifier.search('old');
      notifier.search('new');
      expect(repo.requests.first.token?.isCancelled, isTrue);
      repo.requests.first.complete([999]);
      await flush();
      expect(container.read(provider).items, isEmpty);
      expect(container.read(provider).isLoading, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 340));
      expect(repo.requests, hasLength(2));
      expect(repo.requests.last.query.search, 'new');
      repo.requests.last.complete([42]);
      await flush();
      expect(container.read(provider).items.single.entryNo, 42);
      expect(container.read(provider).isLoading, isFalse);
    },
  );

  test('paging deduplicates identities and retry preserves filters', () async {
    final repo = _Repository();
    final container = _containerFor(repo);
    final provider = journalEntriesProvider(EntryStatus.temp);
    container.listen(provider, (_, _) {});
    await flush();
    repo.requests.last.complete([1, 2], pages: 2);
    await flush();
    final notifier = container.read(provider.notifier);
    final more = notifier.loadMore();
    expect(repo.requests.last.page, 2);
    repo.requests.last.complete([2, 3], pages: 2);
    await more;
    expect(container.read(provider).items.map((e) => e.entryNo), [1, 2, 3]);
    expect(container.read(provider).hasMore, isFalse);
    final filter = notifier.applyFilters(const FinanceFilters(periodic: true));
    repo.requests.last.completer.completeError(
      const FinanceException('try again'),
    );
    await filter;
    expect(container.read(provider).error, contains('try again'));
    final retry = notifier.load();
    expect(repo.requests.last.query.filters.periodic, isTrue);
    repo.requests.last.complete([]);
    await retry;
    expect(container.read(provider).isEmpty, isTrue);
    expect(container.read(provider).error, isNull);
  });

  test('each list opens on its own default filter and clears back to it', () async {
    final repo = _Repository();
    final container = _containerFor(repo);
    final entries = journalEntriesProvider(EntryStatus.posted);
    const receipts = (
      direction: VoucherDirection.receipt,
      kind: VoucherKind.all,
    );
    container.listen(entries, (_, _) {});
    container.listen(vouchersProvider(receipts), (_, _) {});
    await flush();

    // القائمة لا تبدأ بعرض كل شيء: القيود يدوية والسندات غير مرتبطة بفاتورة
    // Neither list opens on "everything": manual entries, unlinked receipts.
    expect(repo.requests.single.query.filters.editable, isTrue);
    expect(repo.voucherQueries.single.filters.linked, isFalse);

    final notifier = container.read(entries.notifier);
    final applied = notifier.applyFilters(const FinanceFilters(mine: true));
    repo.requests.last.complete([1]);
    await applied;
    expect(repo.requests.last.query.filters.editable, isFalse);

    // «مسح الفلاتر» يرجع إلى بداية القائمة، لا إلى كل قيود النظام الآخر
    // "Clear filters" returns the list to its own starting point, not to every entry.
    final cleared = notifier.clearFilters();
    repo.requests.last.complete([1]);
    await cleared;
    expect(repo.requests.last.query.filters.editable, isTrue);

    // الافتراضي لا يُحسب انحرافاً عن نفسه، وخلافه يُحسب
    // A default filter is not a deviation from itself; anything else is.
    expect(
      FinanceFilters.manualEntries.differsFrom(FinanceFilters.manualEntries),
      isFalse,
    );
    expect(
      const FinanceFilters(types: {1, 2}).differsFrom(FinanceFilters.manualEntries),
      isTrue,
    );
    expect(
      FinanceFilters.manualEntries.differsFrom(const FinanceFilters()),
      isTrue,
    );
  });

  test('disposing or rebuilding a list cancels in-flight work', () async {
    final first = _Repository();
    final second = _Repository();
    final container = ProviderContainer(
      overrides: [financeRepositoryProvider.overrideWithValue(first)],
    );
    final provider = journalEntriesProvider(EntryStatus.posted);
    container.listen(provider, (_, _) {});
    await flush();
    container.updateOverrides([
      financeRepositoryProvider.overrideWithValue(second),
    ]);
    await flush();
    expect(first.requests.single.token?.isCancelled, isTrue);
    first.requests.single.complete([111]);
    await flush();
    expect(container.read(provider).items, isEmpty);
    container.dispose();
    expect(second.requests.single.token?.isCancelled, isTrue);
    second.requests.single.complete([222]);
    await flush();
  });

  test(
    'voucher families distinguish all eight direction/kind combinations',
    () async {
      final repo = _Repository();
      final container = _containerFor(repo);
      for (final direction in VoucherDirection.values) {
        for (final kind in VoucherKind.values) {
          container.listen(
            vouchersProvider((direction: direction, kind: kind)),
            (_, _) {},
          );
        }
      }
      await flush();
      expect(repo.voucherRequests.toSet(), hasLength(8));
    },
  );

  test(
    'financial search replaces old requests and refuses an invalid query',
    () async {
      final repo = _Repository();
      final container = _containerFor(repo);
      container.listen(financeSearchProvider, (_, _) {});
      final notifier = container.read(financeSearchProvider.notifier);
      await notifier.search(FinanceSearchQuery(query: 'خالد'));
      expect(repo.searches, isEmpty);
      expect(container.read(financeSearchProvider).error, isNotNull);
      final old = notifier.search(FinanceSearchQuery(query: '1'));
      final current = notifier.search(FinanceSearchQuery(query: '2'));
      expect(repo.searches.first.token?.isCancelled, isTrue);
      repo.searches.first.completer.complete([
        const FinanceSearchResult(kind: 'entry', no: 1),
      ]);
      await old;
      expect(container.read(financeSearchProvider).items, isEmpty);
      repo.searches.last.completer.complete([
        const FinanceSearchResult(kind: 'entry', no: 2),
      ]);
      await current;
      expect(container.read(financeSearchProvider).items.single.no, 2);
    },
  );

  test('double submission sends exactly one mutation', () async {
    final repo = _Repository();
    final container = _containerFor(repo);
    container.listen(financeMutationsProvider, (_, _) {});
    final notifier = container.read(financeMutationsProvider.notifier);
    final form = EntryFormData(
      mode: EntryFormMode.temp,
      date: DateTime(2026),
      details: 'x',
      lines: [],
    );
    final first = notifier.saveEntry(form);
    expect(container.read(financeMutationsProvider).isLoading, isTrue);
    expect(await notifier.saveEntry(form), isNull);
    expect(repo.saves, 1);
    repo.save.complete((status: EntryStatus.temp, entryNo: 42));
    expect(await first, (status: EntryStatus.temp, entryNo: 42));
    expect(container.read(financeMutationsProvider).hasError, isFalse);
    expect(container.read(financeMutationsProvider).isLoading, isFalse);
  });

  test(
    'document preferences persist within the session and reset on logout',
    () async {
      final container = ProviderContainer(
        overrides: [authNotifierProvider.overrideWith(_Auth.new)],
      );
      addTearDown(container.dispose);
      container.listen(financeDocPrefsProvider, (_, _) {});
      final notifier = container.read(financeDocPrefsProvider.notifier);
      notifier.update(
        const FinanceDocPrefs(
          showLetterhead: false,
          fontSize: 15,
          paperSize: FinancePaperSize.a5,
        ),
      );
      expect(container.read(financeDocPrefsProvider).fontSize, 15);
      (container.read(authNotifierProvider.notifier) as _Auth).signOut();
      await flush();
      expect(container.read(financeDocPrefsProvider).fontSize, 11);
      expect(container.read(financeDocPrefsProvider).showLetterhead, isTrue);
    },
  );
}
