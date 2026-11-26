import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/services/data/models/message_filter.dart';
import 'package:ky_apps/features/services/data/models/message_model.dart';
import 'package:ky_apps/features/services/data/models/message_page.dart';
import 'package:ky_apps/features/services/data/repositories/sms_repository.dart';
import 'package:ky_apps/features/services/providers/messages_provider.dart';
import 'package:ky_apps/features/services/providers/services_providers.dart';

/// اختبار مُزوِّد سجل الرسائل: إهالة البحث (300ms) وحارس التسابق بالرقم الرقمي للنسخة
/// Message-log notifier test: the 300ms search debounce and the version race guard.
///
/// المستودع الوهمي يتأخر حسب تبويب الحالة، فيصل رد قديم بعد رد أحدث — والمنطق يجب أن يتجاهله.
/// The fake repository delays per status tab, so a stale reply can land after a newer one — and the
/// notifier must drop it (the `_searchVersion` guard).
class _FakeMessageRepo extends SmsRepository {
  _FakeMessageRepo() : super(client: DioClient(storage: SecureStorageService()));

  final List<String> searches = [];
  final List<String> statuses = [];
  final List<MessageFilter> filters = [];
  final Map<String, Duration> delayByStatus = {};

  @override
  Future<MessagePage> fetchPage(
    MessageFilter filter, {
    int page = 1,
    int limit = 50,
    CancelToken? cancelToken,
  }) async {
    searches.add(filter.search);
    statuses.add(filter.status);
    filters.add(filter);

    final delay = delayByStatus[filter.status] ?? Duration.zero;
    if (delay > Duration.zero) await Future.delayed(delay);

    // نحترم الإلغاء كما تفعله الشبكة الحقيقية، وإلا انقلب منطق حارس التسابق
    // Honour cancellation like the real network, or the race guard would not be exercised.
    if (cancelToken?.isCancelled == true) {
      throw DioException(
        requestOptions: RequestOptions(path: '/sms/messages'),
        type: DioExceptionType.cancel,
      );
    }

    return MessagePage(
      rows: [
        MessageModel.fromJson({
          'id': 1,
          'source': 'archive',
          'status': filter.status == 'sent' ? 'sent' : 'pending',
          'message_text': filter.status,
          'mobile_no': '967711507016',
          'created_at': '2026-11-22 10:00:00',
        }),
      ],
      total: 1,
      page: 1,
      limit: limit,
      pages: 1,
      counts: const {'all': 1},
    );
  }
}

ProviderContainer _container(_FakeMessageRepo repo) {
  final container = ProviderContainer(
    overrides: [smsRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('search is debounced to a single request with the latest query', () async {
    final repo = _FakeMessageRepo();
    final container = _container(repo);
    container
        .listen(messagesProvider(MessageChannel.sms), (_, __) {})
        .close(); // keep the notifier alive while we drive it manually

    // نترك التحميل الأولي يمر ثم نفرّغ السجل
    await Future.delayed(const Duration(milliseconds: 30));
    repo.searches.clear();

    final notifier = container.read(messagesProvider(MessageChannel.sms).notifier);
    notifier.search('a');
    notifier.search('ab');
    notifier.search('abc');

    // لم تُستدعِ الشبكة بعد: الإهالة لم تنقضِ
    expect(repo.searches, isEmpty);

    await Future.delayed(const Duration(milliseconds: 400));
    // استدعاء واحد فقط، بالاستعلام الأخير
    expect(repo.searches, ['abc']);
    expect(container.read(messagesProvider(MessageChannel.sms)).filter.search, 'abc');
  });

  test('a stale slower reply is ignored when a newer one lands first', () async {
    final repo = _FakeMessageRepo()
      ..delayByStatus['sent'] = const Duration(milliseconds: 150)
      ..delayByStatus['pending'] = const Duration(milliseconds: 10);
    final container = _container(repo);
    container.listen(messagesProvider(MessageChannel.sms), (_, __) {});

    await Future.delayed(const Duration(milliseconds: 30));

    final notifier = container.read(messagesProvider(MessageChannel.sms).notifier);

    // «المرسلة» بطيئة تبدأ أولًا، ثم «المنتظلة» السريعة تلغيها وتتجاوزها
    // The slow 'sent' starts first, then the fast 'pending' supersedes it.
    notifier.setStatus('sent');
    notifier.setStatus('pending');

    // بعد وصول السريعة وقبل وصول البطيئة
    await Future.delayed(const Duration(milliseconds: 60));
    expect(
      container.read(messagesProvider(MessageChannel.sms)).rows.single.messageText,
      'pending',
    );
    expect(container.read(messagesProvider(MessageChannel.sms)).isLoading, isFalse);

    // ننتظر البطيئة لترد — فيجب أن تُتجاهل ولا تُبدّل الحالة
    await Future.delayed(const Duration(milliseconds: 200));
    expect(
      container.read(messagesProvider(MessageChannel.sms)).rows.single.messageText,
      'pending',
      reason: 'a superseded reply must not overwrite the newer state',
    );
  });

  test('an advanced filter survives switching tabs', () async {
    final repo = _FakeMessageRepo();
    final container = _container(repo);
    container.listen(messagesProvider(MessageChannel.sms), (_, __) {});

    await Future.delayed(const Duration(milliseconds: 30));

    final notifier = container.read(messagesProvider(MessageChannel.sms).notifier);

    notifier.applyFilter(const MessageFilter(
      updatedFrom: '2026-11-01',
      providerId: 1,
      minAttempts: 2,
    ));
    await Future.delayed(const Duration(milliseconds: 30));

    expect(repo.filters.last.updatedFrom, '2026-11-01');

    notifier.setStatus('sent');
    await Future.delayed(const Duration(milliseconds: 30));

    final last = repo.filters.last;
    expect(last.status, 'sent');
    expect(last.updatedFrom, '2026-11-01',
        reason: 'تبديل التبويبة لا يجوز أن يُسقط فلتر التاريخ');
    expect(last.providerId, 1);
    expect(last.minAttempts, 2);
  });

  test('applying a new filter shows its results across every tab', () async {
    final repo = _FakeMessageRepo();
    final container = _container(repo);
    container.listen(messagesProvider(MessageChannel.sms), (_, __) {});

    await Future.delayed(const Duration(milliseconds: 30));

    final notifier = container.read(messagesProvider(MessageChannel.sms).notifier);
    notifier.setStatus('pending');
    await Future.delayed(const Duration(milliseconds: 30));

    // تصفية جديدة من داخل تبويبة «المنتظرة» ⇒ تُعرض على كل التبويبات
    // A new filter raised inside the pending tab ⇒ shown across every tab.
    notifier.applyFilter(
      const MessageFilter(status: 'pending', updatedFrom: '2026-11-01'),
      acrossAllTabs: true,
    );
    await Future.delayed(const Duration(milliseconds: 30));

    expect(repo.filters.last.status, 'all');
    expect(repo.filters.last.updatedFrom, '2026-11-01');
  });

  test('the filter object maps to the server query contract', () {
    const filter = MessageFilter(
      status: 'failed',
      source: 'queue',
      search: 'خالد',
      from: '2026-11-01',
      to: '2026-11-22',
      updatedFrom: '2026-11-10',
      updatedTo: '2026-11-24',
      providerId: 1,
      serviceId: 3,
      minAttempts: 2,
      hasFile: 'yes',
      errorCode: 'TRANSIENT',
      sort: 'attempts',
      dir: 'asc',
    );

    final query = filter.toQuery(page: 2, limit: 50);

    expect(query['status'], 'failed');
    expect(query['source'], 'queue');
    expect(query['search'], 'خالد');
    expect(query['created_from'], '2026-11-01');
    expect(query['created_to'], '2026-11-22');
    expect(query['updated_from'], '2026-11-10');
    expect(query['updated_to'], '2026-11-24');
    expect(query['provider_id'], 1);
    expect(query['service_id'], 3);
    expect(query['min_attempts'], 2);
    expect(query['has_file'], 1);
    expect(query['error_code'], 'TRANSIENT');
    expect(query['sort'], 'attempts');
    expect(query['dir'], 'asc');
    expect(query['page'], 2);
    expect(query['limit'], 50);
  });

  test('an unchanged filter is equal, so the provider is not rebuilt', () {
    const a = MessageFilter(status: 'pending');
    const b = MessageFilter(status: 'pending');

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == a.copyWith(), isTrue);
    expect(a == a.copyWith(status: 'failed'), isFalse);
  });
}
