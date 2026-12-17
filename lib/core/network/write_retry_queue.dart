import 'dart:async';

import 'package:dio/dio.dart';

/// صف انتظار لطلبات الكتابة (POST/PUT) التي فشلت بسبب انقطاع شبكة مؤقت.
/// يُستأنف كل طلب مرة واحدة فقط عند أول استجابة ناجحة لاحقة، مع احترام `CancelToken`
/// واستثناء مسارات الدخول وإعدادات الـ API.
class WriteRetryQueue {
  WriteRetryQueue({required Dio Function() dioProvider})
      : _dioProvider = dioProvider;

  final Dio Function() _dioProvider;
  final List<RequestOptions> _queue = <RequestOptions>[];
  bool _isFlushing = false;

  int get length => _queue.length;

  /// هل المسار مستثنى من الاستئناف التلقائي؟ (مسارات الدخول وإعدادات الخادم)
  static bool isExcludedPath(String path) {
    final lower = path.toLowerCase();
    return lower.contains('/auth/login') ||
        lower.contains('/auth/biometric/login') ||
        lower.contains('/auth/logout') ||
        lower.contains('/hello');
  }

  /// إضافة طلب كتابة فاشل بالشبكة إلى الصف (مع منع التكرار لنفس الطلب).
  void enqueueIfEligible(RequestOptions options) {
    final method = options.method.toUpperCase();
    if (method != 'POST' && method != 'PUT') return;
    if (isExcludedPath(options.path)) return;
    if (options.cancelToken?.isCancelled == true) return;
    if (options.extra['ky_retried_from_queue'] == true) return;

    final alreadyQueued = _queue.any(
      (q) => q.method == options.method && q.path == options.path && q.data == options.data,
    );
    if (!alreadyQueued) {
      _queue.add(options);
    }
  }

  /// تفريغ الصف وإعادة إرسال الطلبات غير الملغاة عند عودة الشبكة.
  Future<void> flush() async {
    if (_isFlushing || _queue.isEmpty) return;
    _isFlushing = true;
    try {
      final pending = List<RequestOptions>.from(_queue);
      _queue.clear();
      final dio = _dioProvider();
      for (final req in pending) {
        if (req.cancelToken?.isCancelled == true) continue;
        req.extra['ky_retried_from_queue'] = true;
        try {
          await dio.fetch<dynamic>(req);
        } catch (_) {
          // إذا فشل مجدداً، لا نعيده تلقائياً لتجنب حلقة لا نهائية أو تكرار غير آمن
        }
      }
    } finally {
      _isFlushing = false;
    }
  }

  void clear() => _queue.clear();
}
