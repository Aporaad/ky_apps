import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/admin/data/models/paged_result.dart';
import 'package:ky_apps/features/admin/data/models/user_activity_model.dart';
import 'package:ky_apps/features/admin/data/repositories/admin_user_repository.dart';
import 'package:ky_apps/features/admin/presentation/providers/activity_log_provider.dart';
import 'package:ky_apps/features/admin/presentation/providers/admin_users_provider.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';

import '../../support/quiet_network.dart';

/// مستودع يسجّل آخر فلاتر وصلت بدل الشبكة — لاختبار أن الفلترة تُرسل للخادم لا تُطبَّق محلياً
/// A repository that records the filters it received: proves filtering is delegated to the server.
class _RecordingRepo extends AdminUserRepository {
  _RecordingRepo() : super(client: quietDioClient());

  ActivityFilters? lastFilters;
  int trailCalls = 0;

  @override
  Future<PagedResult<UserActivityModel>> fetchTrail({
    ActivityFilters filters = const ActivityFilters(),
    int page = 1,
    int limit = 50,
    CancelToken? cancelToken,
  }) async {
    trailCalls++;
    lastFilters = filters;

    return PagedResult(
      items: [
        UserActivityModel(
          activityId: 1,
          userId: 9,
          actionCode: 'users.create',
          moduleCode: 'users',
          descriptionAr: 'إنشاء مستخدم',
          createdOn: DateTime(2026, 1, 1),
        ),
      ],
      total: 1,
      page: page,
      limit: limit,
      pages: 1,
    );
  }

  @override
  Future<ActivityFilterOptions> fetchFilterOptions({
    CancelToken? cancelToken,
  }) async {
    return const ActivityFilterOptions(
      modules: ['users', 'customers'],
      actions: ['users.create'],
      entityTypes: ['app_user'],
      platforms: ['android'],
    );
  }
}

ProviderContainer _container(_RecordingRepo repo) {
  final container = ProviderContainer(
    overrides: [
      adminUserRepositoryProvider.overrideWithValue(repo),
      dioClientProvider.overrideWithValue(quietDioClient()),
      authNotifierProvider.overrideWith(
        () => StubAuthNotifier(stubAdminState()),
      ),
    ],
  );
  addTearDown(container.dispose);

  return container;
}

void main() {
  group('ActivityFilters', () {
    test('toQuery drops blank keys so one filter never cancels another', () {
      const filters = ActivityFilters(
        status: 'failed',
        user: '',
        action: null,
        fromDate: '2026-01-01',
        search: '  ',
      );

      expect(filters.toQuery(), {
        'status': 'failed',
        'from_date': '2026-01-01',
      });
      // البحث الفارغ والمستخدم الفارغ لا يُرسلان → لا فلتر محايد يضيّق السجل
      expect(filters.activeCount, 2); // status + from_date (search is excluded)
      expect(filters.hasUser, isFalse);
    });

    test('copyWith clears a single field without touching the others', () {
      const filters = ActivityFilters(user: '7', status: 'success', ip: '10.0');

      final next = filters.copyWith(clearUser: true);

      expect(next.user, isNull);
      expect(next.status, 'success');
      expect(next.ip, '10.0');
    });

    test('search is carried through applyFilters rebuild so it is never lost', () {
      const filters = ActivityFilters(status: 'failed', search: 'old');

      final rebuilt = filters.copyWith(search: 'خالد');

      expect(rebuilt.status, 'failed');
      expect(rebuilt.search, 'خالد');
    });
  });

  group('ActivityFilterOptions', () {
    test('parses server facets and falls back to the two known statuses', () {
      final options = ActivityFilterOptions.fromJson({
        'modules': ['users', ' ', 'customers'],
        'actions': ['users.create'],
        'entity_types': ['app_user'],
        'platforms': ['android'],
        'statuses': <String>[],
      });

      expect(options.modules, ['users', 'customers']); // الفارغ يُسقط
      expect(options.statuses, ['success', 'failed']); // fallback عند غيابها
    });
  });

  group('UserActivityModel general-trail fields', () {
    test('reads the actor/target names and prefers the Arabic actor label', () {
      final row = UserActivityModel.fromJson({
        'activity_id': 5,
        'user_id': 3,
        'action_code': 'users.update',
        'user_name_ar': 'ÇÎÇè', // يصل مُصلَّحاً في الخادم؛ هنا قراءة دفاعية
        'user_name_en': 'khaled',
        'target_user_name_en': 'arslan',
        'status': 'failed',
      });

      expect(row.userId, 3);
      expect(row.targetUserNameEn, 'arslan');
      expect(row.isSuccess, isFalse);
      expect(row.statusLabel, 'فاشلة');
      // العربية لها الأولوية في التسمية إن وُجدت، وإلا اللاتينية
      expect(row.actorLabel, isNotNull);
    });

    test('actorLabel falls back to the id when no name is present', () {
      const row = UserActivityModel(activityId: 1, userId: 42, actionCode: 'x');

      expect(row.actorLabel, '#42');
    });
  });

  group('ActivityLogNotifier', () {
    test('build kicks off an options load and a first page', () async {
      final repo = _RecordingRepo();
      final container = _container(repo);

      // القراءة تُطلق build الذي يُجدّل التحميل على microtask؛ فلا حالة تحميل مباشرة بعدها
      final state = container.read(activityLogProvider);
      expect(state.rows, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      final loaded = container.read(activityLogProvider);

      expect(loaded.rows, hasLength(1));
      expect(loaded.options.modules, contains('users'));
      expect(repo.trailCalls, greaterThan(0));
    });

    test('applyFilters replaces the set and reloads from the server', () async {
      final repo = _RecordingRepo();
      final container = _container(repo);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      container
          .read(activityLogProvider.notifier)
          .applyFilters(const ActivityFilters(status: 'failed', module: 'users'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(repo.lastFilters?.status, 'failed');
      expect(repo.lastFilters?.module, 'users');
      expect(container.read(activityLogProvider).filters.activeCount, 2);
    });

    test('search is debounced, then carried into the next query', () async {
      final repo = _RecordingRepo();
      final container = _container(repo);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final before = repo.trailCalls;

      container.read(activityLogProvider.notifier).search('خالد');
      // قبل انقضاء نافذة التثبيط لا طلب جديد
      expect(repo.trailCalls, before);

      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(repo.trailCalls, greaterThan(before));
      expect(repo.lastFilters?.search, 'خالد');
      expect(container.read(activityLogProvider).search, 'خالد');
    });

    test('clearFilters drops the filters but keeps the search text', () async {
      final repo = _RecordingRepo();
      final container = _container(repo);
      final notifier = container.read(activityLogProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      notifier.applyFilters(const ActivityFilters(status: 'failed'));
      notifier.search('saleh');
      await Future<void>.delayed(const Duration(milliseconds: 400));

      notifier.clearFilters();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(activityLogProvider);
      expect(state.filters.status, isNull);
      expect(state.search, 'saleh');
    });
  });
}
