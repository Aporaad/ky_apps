import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/corp_model.dart';
import '../models/service_model.dart';
import 'service_result.dart';

/// مستودع إعدادات الخدمات — CORP (singleton) + SERVICES (قاموس)
/// Service-config repository — the CORP singleton and the SERVICES dictionary.
class ServiceConfigRepository {
  final DioClient client;

  ServiceConfigRepository({required this.client});

  Future<Map<String, dynamic>?> fetchConfig({CancelToken? cancelToken}) async {
    try {
      final resp = await client.dio.get('/service-config', cancelToken: cancelToken);
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true) {
        final corp = body['corp'];
        final services = (body['services'] as List? ?? [])
            .whereType<Map>()
            .map((e) => ServiceModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return {
          'corp': corp != null ? CorpModel.fromJson(Map<String, dynamic>.from(corp as Map)) : null,
          'services': services,
        };
      }
      return null;
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return null;
      rethrow;
    }
  }

  Future<ServiceModel?> fetchService(int id) async {
    try {
      final resp = await client.dio.get('/services/$id');
      final body = resp.data as Map<String, dynamic>;
      if (body['success'] == true && body['data'] != null) {
        return ServiceModel.fromJson(Map<String, dynamic>.from(body['data'] as Map));
      }
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return null;
      rethrow;
    }
  }

  Future<ServiceResult> updateCorp(Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('/service-config/corp', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> createService(Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.post('/services', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
        data: body['service_id'],
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> updateService(int id, Map<String, dynamic> data) async {
    try {
      final resp = await client.dio.put('/services/$id', data: data);
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }

  Future<ServiceResult> deleteService(int id) async {
    try {
      final resp = await client.dio.delete('/services/$id');
      final body = resp.data as Map<String, dynamic>;
      return ServiceResult(
        success: body['success'] == true,
        message: (body['message'] ?? '').toString(),
      );
    } on DioException catch (e) {
      return ServiceResult(success: false, message: dioErrorMessage(e), data: e.response?.data);
    }
  }
}
