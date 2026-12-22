import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dm_app/features/auth/presentation/providers/auth_notifier.dart';
import 'package:dm_app/features/services/data/models/message_filter.dart';
import 'package:dm_app/features/services/data/models/message_model.dart';
import 'package:dm_app/features/services/data/models/provider_model.dart';
import 'package:dm_app/features/services/data/models/provider_subscription_model.dart';
import 'package:dm_app/features/services/data/models/whatsapp_group_model.dart';
import 'package:dm_app/features/services/data/repositories/provider_repository.dart';
import 'package:dm_app/features/services/data/repositories/whatsapp_group_repository.dart';
import 'package:dm_app/features/services/presentation/screens/messaging/message_compose_screen.dart';
import 'package:dm_app/features/services/presentation/screens/messaging/whatsapp_groups_screen.dart';
import 'package:dm_app/features/services/presentation/widgets/message_card.dart';
import 'package:dm_app/features/services/presentation/widgets/message_filter_sheet.dart';
import 'package:dm_app/features/services/providers/messages_provider.dart';
import 'package:dm_app/features/services/providers/services_providers.dart';
import 'package:dm_app/features/services/providers/whatsapp_groups_provider.dart';

import '../../support/quiet_network.dart';

/// شبكة وهمية تعيد JSON جاهزاً وتلتقط آخر طلب
/// A fake network that returns canned JSON and captures the last request.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final ResponseBody Function(RequestOptions options) onFetch;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

WhatsAppGroupRepository _repo(_FakeAdapter adapter) {
  final client = quietDioClient();
  client.dio.httpClientAdapter = adapter;
  return WhatsAppGroupRepository(client: client);
}

/// مستودع مجموعات وهمي للاختبارات — يعيد صفوفاً فورية ويتحكم في التأخير
/// Fake groups repository for tests — returns rows immediately with optional delay.
class _FakeGroupRepo extends WhatsAppGroupRepository {
  _FakeGroupRepo({this.rows = const [], this.delayBySort = const {}})
      : super(client: quietDioClient());

  final List<WhatsAppGroupModel> rows;
  final Map<String, Duration> delayBySort;
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<WhatsAppGroupsPage> fetchGroups({
    String search = '',
    bool? active,
    String sort = 'seq',
    String dir = 'asc',
    int page = 1,
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    calls.add({
      'search': search,
      'active': active,
      'sort': sort,
      'dir': dir,
      'page': page,
      'limit': limit,
    });

    final delay = delayBySort[sort] ?? Duration.zero;
    if (delay > Duration.zero) await Future.delayed(delay);

    if (cancelToken?.isCancelled == true) {
      throw DioException(
        requestOptions: RequestOptions(path: '/whatsapp/groups'),
        type: DioExceptionType.cancel,
      );
    }

    final filtered = search.isEmpty
        ? rows
        : rows.where((g) => g.gName.contains(search)).toList();

    return WhatsAppGroupsPage(
      rows: filtered,
      total: filtered.length,
      page: page,
      limit: limit,
      pages: 1,
    );
  }
}

class _FakeProviderRepo extends ProviderRepository {
  _FakeProviderRepo() : super(client: quietDioClient());

  @override
  Future<List<ProviderModel>> fetchProviders({
    String search = '',
    int page = 1,
    int limit = 100,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<List<ProviderSubscriptionModel>> fetchSubscriptions(
    int providerId, {
    CancelToken? cancelToken,
  }) async =>
      const [];
}

ProviderContainer _container(_FakeGroupRepo repo) {
  final container = ProviderContainer(
    overrides: [whatsappGroupRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('WhatsAppGroupModel', () {
    test('reads lowercase snake_case keys and fixes mojibake', () {
      final g = WhatsAppGroupModel.fromJson(const {
        'seq': '12',
        'code': 'grp-1',
        'g_name': '\u00DA\u00D1\u00C8\u00ED',
        'g_number': '120363406809653223',
        'note': '\u00DA\u00D1\u00C8\u00ED',
        'is_active': true,
        'acc_no': '7',
      });

      expect(g.seq, 12);
      expect(g.code, 'grp-1');
      expect(g.gName, 'عربي');
      expect(g.gNumber, '120363406809653223');
      expect(g.note, 'عربي');
      expect(g.isActive, isTrue);
      expect(g.accNo, 7);
    });

    test('reads UPPERCASE Oracle keys, numeric flags, and strips @g.us', () {
      final g = WhatsAppGroupModel.fromJson(const {
        'SEQ': 4,
        'G_NAME': 'مجموعة',
        'G_NUMBER': '120363406809653223@g.us',
        'IS_ACTIVE': '0',
      });

      expect(g.seq, 4);
      expect(g.gName, 'مجموعة');
      expect(g.gNumber, '120363406809653223');
      expect(g.isActive, isFalse);
    });

    test('normalizeNumber removes a trailing @g.us only', () {
      expect(WhatsAppGroupModel.normalizeNumber(' 12345@g.us '), '12345');
      expect(WhatsAppGroupModel.normalizeNumber('12345'), '12345');
      expect(WhatsAppGroupModel.normalizeNumber('12345@G.US'), '12345');
    });

    test('toPayload carries the write fields and copyWith preserves the rest', () {
      const g = WhatsAppGroupModel(
        seq: 3,
        gName: 'مجموعة',
        gNumber: '123',
        code: 'C',
        note: 'N',
        isActive: true,
      );

      final payload = g.toPayload();
      expect(payload['g_name'], 'مجموعة');
      expect(payload['g_number'], '123');
      expect(payload['code'], 'C');
      expect(payload['note'], 'N');
      expect(payload['is_active'], isTrue);
      expect(payload.containsKey('seq'), isFalse);

      final copy = g.copyWith(isActive: false);
      expect(copy.seq, 3);
      expect(copy.gName, 'مجموعة');
      expect(copy.isActive, isFalse);
    });
  });

  group('WhatsAppGroupRepository', () {
    test('fetchGroups parses rows and meta and sends the query contract', () async {
      final adapter = _FakeAdapter((o) => _json({
            'success': true,
            'data': [
              {
                'seq': 1,
                'g_name': 'مجموعة',
                'g_number': '120363406809653223',
                'is_active': true,
              },
            ],
            'meta': {'total': 1, 'page': 2, 'limit': 50, 'pages': 1},
          }));
      final repo = _repo(adapter);

      final page = await repo.fetchGroups(
        search: 'مجموعة',
        active: true,
        sort: 'g_name',
        dir: 'desc',
        page: 2,
        limit: 50,
      );

      expect(adapter.last!.path, '/whatsapp/groups');
      expect(adapter.last!.queryParameters['search'], 'مجموعة');
      expect(adapter.last!.queryParameters['active'], 1);
      expect(adapter.last!.queryParameters['sort'], 'g_name');
      expect(adapter.last!.queryParameters['dir'], 'desc');
      expect(adapter.last!.queryParameters['page'], 2);
      expect(adapter.last!.queryParameters['limit'], 50);

      expect(page.rows, hasLength(1));
      expect(page.rows.first.gName, 'مجموعة');
      expect(page.total, 1);
      expect(page.pages, 1);
    });

    test('fetchGroups omits the active filter when null and returns empty on failure', () async {
      final adapter = _FakeAdapter((o) => _json({'success': false, 'data': []}));
      final repo = _repo(adapter);

      final page = await repo.fetchGroups();

      expect(adapter.last!.queryParameters.containsKey('active'), isFalse);
      expect(page.rows, isEmpty);
    });

    test('create/update/delete/toggle hit the exact routes', () async {
      final adapter = _FakeAdapter((o) => _json({
            'success': true,
            'message': 'ok',
            'data': {'seq': 5},
          }));
      final repo = _repo(adapter);

      final created = await repo.create({'g_name': 'G', 'g_number': '123'});
      expect(adapter.last!.method, 'POST');
      expect(adapter.last!.path, '/whatsapp/groups');
      expect(adapter.last!.data, {'g_name': 'G', 'g_number': '123'});
      expect(created.success, isTrue);

      await repo.update(5, {'g_name': 'G2', 'g_number': '456'});
      expect(adapter.last!.method, 'PUT');
      expect(adapter.last!.path, '/whatsapp/groups/5');

      await repo.delete(5);
      expect(adapter.last!.method, 'DELETE');
      expect(adapter.last!.path, '/whatsapp/groups/5');

      await repo.toggle(5);
      expect(adapter.last!.method, 'POST');
      expect(adapter.last!.path, '/whatsapp/groups/5/toggle');
    });

    test('a transport error becomes a failed ServiceResult', () async {
      final repo = _repo(_FakeAdapter((o) => throw DioException(
            requestOptions: o,
            type: DioExceptionType.connectionTimeout,
            message: 'timeout',
          )));

      final res = await repo.create({'g_name': 'G', 'g_number': '123'});
      expect(res.success, isFalse);
      expect(res.message, isNotEmpty);
    });
  });

  group('WhatsAppGroupsNotifier', () {
    test('search is debounced to a single request with the latest query', () async {
      final repo = _FakeGroupRepo(rows: const [
        WhatsAppGroupModel(seq: 1, gName: 'مجموعة أ', gNumber: '1'),
      ]);
      final container = _container(repo);
      container.listen(whatsappGroupsProvider, (_, __) {});

      await Future.delayed(const Duration(milliseconds: 30));
      repo.calls.clear();

      final notifier = container.read(whatsappGroupsProvider.notifier);
      notifier.search('م');
      notifier.search('مج');
      notifier.search('مجموعة');

      expect(repo.calls, isEmpty);

      await Future.delayed(const Duration(milliseconds: 400));
      expect(repo.calls, hasLength(1));
      expect(repo.calls.single['search'], 'مجموعة');
      expect(container.read(whatsappGroupsProvider).query, 'مجموعة');
    });

    test('a stale slower reply is ignored when a newer one lands first', () async {
      final repo = _FakeGroupRepo(
        rows: const [
          WhatsAppGroupModel(seq: 1, gName: 'أ', gNumber: '1'),
        ],
        delayBySort: const {'g_name': Duration(milliseconds: 150)},
      );
      final container = _container(repo);
      container.listen(whatsappGroupsProvider, (_, __) {});

      await Future.delayed(const Duration(milliseconds: 30));

      final notifier = container.read(whatsappGroupsProvider.notifier);
      notifier.setSort('g_name'); // slow
      notifier.setSort('g_number'); // fast

      await Future.delayed(const Duration(milliseconds: 60));
      expect(container.read(whatsappGroupsProvider).sort, 'g_number');
      expect(container.read(whatsappGroupsProvider).isLoading, isFalse);

      await Future.delayed(const Duration(milliseconds: 200));
      expect(
        container.read(whatsappGroupsProvider).sort,
        'g_number',
        reason: 'a superseded reply must not overwrite the newer state',
      );
    });

    test('the active filter and sort are sent to the repository', () async {
      final repo = _FakeGroupRepo();
      final container = _container(repo);
      container.listen(whatsappGroupsProvider, (_, __) {});
      await Future.delayed(const Duration(milliseconds: 30));
      repo.calls.clear();

      final notifier = container.read(whatsappGroupsProvider.notifier);
      notifier.setActiveFilter(false);
      await Future.delayed(const Duration(milliseconds: 30));
      expect(repo.calls.last['active'], isFalse);

      notifier.setSort('g_name');
      await Future.delayed(const Duration(milliseconds: 30));
      expect(repo.calls.last['sort'], 'g_name');
      expect(repo.calls.last['active'], isFalse);

      notifier.toggleDir();
      await Future.delayed(const Duration(milliseconds: 30));
      expect(repo.calls.last['dir'], 'desc');
    });

    test('a failed load surfaces an error state', () async {
      final container = ProviderContainer(
        overrides: [
          whatsappGroupRepositoryProvider.overrideWithValue(_ThrowingGroupRepo()),
        ],
      );
      addTearDown(container.dispose);
      container.listen(whatsappGroupsProvider, (_, __) {});

      await Future.delayed(const Duration(milliseconds: 30));
      final state = container.read(whatsappGroupsProvider);
      expect(state.isLoading, isFalse);
      expect(state.error, isNotNull);
    });
  });

  group('MessageFilter destination', () {
    test('default destination is omitted and group destination is mapped', () {
      expect(const MessageFilter().toQuery(page: 1, limit: 50).containsKey('destination'), isFalse);
      final q = const MessageFilter(destination: 'group').toQuery(page: 1, limit: 50);
      expect(q['destination'], 'group');
    });

    test('destination counts as an active filter and changes equality', () {
      expect(const MessageFilter(destination: 'group').activeCount, 1);
      expect(const MessageFilter() == const MessageFilter(destination: 'phone'), isFalse);
      expect(const MessageFilter().clearedAdvanced().destination, 'all');
    });
  });

  group('UI', () {
    testWidgets('a group message card shows the group badge and name, not the phone',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final message = MessageModel.fromJson(const {
        'id': 9,
        'status': 'sent',
        'is_group': true,
        'group_id': 3,
        'group_name': 'مجموعة الاختبار',
        'mobile_no': '0',
        'customer_name': 'مجموعة الاختبار',
        'message_text': 'مرحبا',
        'actions': ['view', 'edit', 'resend', 'delete'],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MessageCard(
                message: message,
                onAction: (_) {},
                onLongPress: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(message.isGroup, isTrue);
      expect(message.groupId, 3);
      expect(message.groupName, 'مجموعة الاختبار');
      expect(find.text('مجموعة'), findsOneWidget);
      expect(find.textContaining('مجموعة الاختبار'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the filter sheet shows the destination chips for WhatsApp only',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageFilterSheet(
              initial: const MessageFilter(),
              isWhatsapp: true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('نوع الوجهة'), findsOneWidget);
      expect(find.text('مجموعات'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageFilterSheet(
              initial: const MessageFilter(),
              isWhatsapp: false,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('نوع الوجهة'), findsNothing);
    });

    testWidgets('the groups screen loads and fits a 360-wide phone', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = _FakeGroupRepo(rows: const [
        WhatsAppGroupModel(
          seq: 1,
          gName: 'مجموعة الاختبار',
          gNumber: '120363406809653223',
          code: 'G1',
          note: 'ملاحظة',
          isActive: true,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(() => StubAuthNotifier(stubAdminState())),
            whatsappGroupRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(home: WhatsAppGroupsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مجموعات واتساب'), findsOneWidget);
      expect(find.text('مجموعة الاختبار'), findsOneWidget);
      expect(find.text('120363406809653223'), findsOneWidget);
      expect(find.text('نشطة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('compose screen offers a groups picker for WhatsApp', (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = _FakeGroupRepo(rows: const [
        WhatsAppGroupModel(seq: 2, gName: 'مجموعة الإرسال', gNumber: '120363000'),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authNotifierProvider.overrideWith(() => StubAuthNotifier(stubAdminState())),
            providerRepositoryProvider.overrideWithValue(_FakeProviderRepo()),
            whatsappGroupRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: MessageComposeScreen(channel: MessageChannel.whatsapp),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أرقام'), findsOneWidget);
      expect(find.text('مجموعات'), findsOneWidget);

      await tester.tap(find.text('مجموعات'));
      await tester.pumpAndSettle();

      expect(find.text('المجموعات (اختيار متعدد) *'), findsOneWidget);
      expect(find.text('مجموعة الإرسال'), findsOneWidget);
      expect(find.text('المحدد: 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _ThrowingGroupRepo extends WhatsAppGroupRepository {
  _ThrowingGroupRepo() : super(client: quietDioClient());

  @override
  Future<WhatsAppGroupsPage> fetchGroups({
    String search = '',
    bool? active,
    String sort = 'seq',
    String dir = 'asc',
    int page = 1,
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/whatsapp/groups'),
      type: DioExceptionType.connectionTimeout,
    );
  }
}
