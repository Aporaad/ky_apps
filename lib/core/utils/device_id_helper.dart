import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

import '../storage/secure_storage_service.dart';

/// مساعد توليد معرّف الجهاز الآمن (Device Token)
/// يولّد SHA-256 من معرّف تثبيت عشوائي يُحفظ مرة واحدة + salt ثابت للمشروع
/// Device-token helper: SHA-256 over a random per-install id plus the project salt.
///
/// لماذا لا يُستخدم `androidInfo.id`؟ لأن `device_info_plus` يملؤه من `Build.ID`
/// (مثل `TP1A.220624.014`) وهو **بناء نظام أندرويد مشترك** بين كل الأجهزة على نفس
/// إصدار البناء، وليس معرّفاً للجهاز. النتيجة كانت أن جهازين من نفس البناء يُنتجان
/// نفس `device_token`، فيُرفض تفعيل البصمة على الثاني برسالة «هذا الجهاز مسجّل لمستخدم آخر».
/// `androidInfo.id` is filled from `Build.ID` (e.g. `TP1A.220624.014`) — an Android
/// build label shared by every handset on that build, not a device identifier. Two devices
/// on the same build produced the same token, so the second enrollment was refused with 409.
class DeviceIdHelper {
  static const String _salt = 'ky_apps_biometric_v1_2026';
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// معرّف احتياطي داخل الجلسة حين يتعذّر التخزين الآمن — يبقى ثابتاً حتى إغلاق التطبيق
  /// An in-session fallback when secure storage fails — stable until the app closes.
  static String? _sessionInstallId;

  /// الحصول على device_token المحسوب من معرّف التثبيت المحفوظ
  /// The device token derived from the persisted install id.
  static Future<String> getDeviceToken({
    required SecureStorageService storage,
  }) async {
    final rawId = await _installId(storage);
    return _hashId(rawId);
  }

  /// الحصول على اسم الجهاز للعرض
  /// The device name, for display only.
  static Future<String> getDeviceName() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final info = await _deviceInfo.androidInfo;
        return '${info.brand} ${info.model}';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final info = await _deviceInfo.iosInfo;
        return info.name;
      }
    } catch (_) {}
    return 'Unknown Device';
  }

  /// المنصة الحالية كنص
  /// The current platform as text.
  static String getPlatform() {
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'unknown';
  }

  // ── private ──────────────────────────────────────────────

  /// معرّف التثبيت: عشوائي، يُحفظ مرة واحدة، ويبقى بعد تسجيل الخروج
  /// The install id: random, written once, and kept across logout.
  static Future<String> _installId(SecureStorageService storage) async {
    try {
      final stored = await storage.getBiometricDeviceId();
      if (stored != null && stored.length >= 32) {
        return stored;
      }

      final generated = _generateInstallId();
      await storage.saveBiometricDeviceId(generated);
      _sessionInstallId = generated;
      return generated;
    } catch (_) {
      // مخزن مفاتيح تالف: معرّف الجلسة يُبقي الميزة تعمل، ويُعاد التسجيل عند الإقلاع التالي
      // A broken keystore: the session id keeps the feature usable; the next start re-enrolls.
      return _sessionInstallId ??= _generateInstallId();
    }
  }

  /// 16 بايت عشوائية آمنة (32 خانة hex) — احتمال التصادم مهمل
  /// 16 secure random bytes (32 hex chars) — a negligible collision chance.
  static String _generateInstallId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String _hashId(String rawId) {
    final input = '$rawId:$_salt';
    final bytes = utf8.encode(input);
    return sha256.convert(bytes).toString();
  }
}
