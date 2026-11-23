import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/provider_model.dart';
import '../models/provider_subscription_model.dart';
import '../models/subscription_probe_result.dart';
import 'service_result.dart';

/// مستودع المزودين واشتراكاتهم — Dio هو طبقة الشبكة الوحيدة
/// Providers & subscriptions repository — Dio is the only network layer.
///
/// كشف الأسرار له مسار مستقل في الخادم؛ هذا المستودع لا يطلبه إلا من زر صريح في الواجهة.
/// Revealing secrets has its own server route; this repository asks for it only from an explicit
/// button in the UI.
class ProviderRepository {
  final DioClient client;

  ProviderRepository({required this.client});

  Future<List<ProviderModel>> fetchProviders({
    String search = '',
    int page = 1,
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        '/providers',
        queryParameters: {
          if (search.isNotEmpty) 'search': search,
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true) {
        final list = (body['data'] as List? ?? []);
        return list
            .whereType<Map>()
            .map((e) => ProviderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return [];
      rethrow;
    }
  }

  Future<ProviderModel?> fetchProvider(int id, {CancelToken? cancelToken}) async {
    try {
      final resp = await client.dio.get('/providers/$id', cancelToken: cancelToken);
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true && body['data'] != null) {
        return ProviderModel.fromJson(Map<String, dynamic>.from(body['data'] as Map));
      }
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return null;
      rethrow;
    }
  }

  /// كشف اعتماد المزود — يتطلب `providers.reveal_credentials`
  /// Reveal the provider's credentials — requires `providers.reveal_credentials`.
  Future<ServiceResult> revealProvider(int id) async {
    try {
      final resp = await client.dio.get('/providers/$id/credentials');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: 'تم كشف بيانات الاعتماد / Credentials revealed.',
        data: body['data'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> createProvider(Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.post('/providers', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['provider_id'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> updateProvider(int id, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('/providers/$id', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body,
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> toggleProvider(int id) async {
    try {
      final resp = await client.dio.patch('/providers/$id/toggle');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['status'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> deleteProvider(int id) async {
    try {
      final resp = await client.dio.delete('/providers/$id');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<List<ProviderSubscriptionModel>> fetchSubscriptions(
    int providerId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await client.dio.get(
        '/providers/$providerId/subscriptions',
        cancelToken: cancelToken,
      );
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true) {
        final list = (body['data'] as List? ?? []);
        return list
            .whereType<Map>()
            .map((e) => ProviderSubscriptionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return [];
      rethrow;
    }
  }

  Future<ProviderSubscriptionModel?> fetchSubscription(int providerId, int dtlId) async {
    try {
      final resp = await client.dio.get('/providers/$providerId/subscriptions/$dtlId');
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true && body['data'] != null) {
        return ProviderSubscriptionModel.fromJson(Map<String, dynamic>.from(body['data'] as Map));
      }
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return null;
      rethrow;
    }
  }

  /// كشف أسرار الاشتراك — يُرجَع كخريطة جاهزة للعرض المؤقّت
  /// Reveal the subscription's secrets — returned as a map for a timed display.
  Future<ServiceResult> revealSubscription(int providerId, int dtlId) async {
    try {
      final resp = await client.dio.get('/providers/$providerId/subscriptions/$dtlId/credentials');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: 'تم كشف البيانات السرية / Secrets revealed.',
        data: body['data'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> createSubscription(int providerId, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.post('/providers/$providerId/subscriptions', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['id'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> updateSubscription(int dtlId, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('/provider-subscriptions/$dtlId', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> toggleSubscription(int dtlId) async {
    try {
      final resp = await client.dio.patch('/provider-subscriptions/$dtlId/toggle');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['status'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  /// فحص الاتصال — لا يرسل رسالة
  /// Connection probe — sends no message.
  Future<ServiceResult> testSubscription(int dtlId) async {
    try {
      final resp = await client.dio.post('/provider-subscriptions/$dtlId/test');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: '',
        data: body['data'] == null
            ? null
            : SubscriptionProbeResult.fromJson(Map<String, dynamic>.from(body['data'] as Map)),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }

  Future<ServiceResult> deleteSubscription(int dtlId) async {
    try {
      final resp = await client.dio.delete('/provider-subscriptions/$dtlId');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e));
    }
  }
}
