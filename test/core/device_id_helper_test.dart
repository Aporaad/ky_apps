import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/core/utils/device_id_helper.dart';

/// تخزين آمن في الذاكرة — لا لمس لمخزن المفاتيح الحقيقي
/// In-memory secure storage — the real keystore is never touched.
class _MemoryStorage extends SecureStorageService {
  String? deviceId;

  @override
  Future<String?> getBiometricDeviceId() async => deviceId;

  @override
  Future<void> saveBiometricDeviceId(String value) async {
    deviceId = value;
  }
}

void main() {
  group('DeviceIdHelper.getDeviceToken', () {
    // العطل الذي نحميه: كان المعرّف الخام `Build.ID`، فيتشارك كل جهاز على نفس بناء
    // أندرويد نفس التوكن، ويُرفض الثاني بـ 409 «مسجّل لمستخدم آخر».
    // Regression under guard: the raw id was Build.ID, so every device on the same Android
    // build shared one token and the second was refused with 409.
    test('two installs on the same Android build get different tokens', () async {
      final tablet = _MemoryStorage();
      final phone = _MemoryStorage();

      final tabletToken = await DeviceIdHelper.getDeviceToken(storage: tablet);
      final phoneToken = await DeviceIdHelper.getDeviceToken(storage: phone);

      expect(tabletToken, isNot(phoneToken));
    });

    test('one install keeps the same token across calls', () async {
      final storage = _MemoryStorage();

      final first = await DeviceIdHelper.getDeviceToken(storage: storage);
      final second = await DeviceIdHelper.getDeviceToken(storage: storage);

      expect(second, first);
      expect(storage.deviceId, isNotNull);
      expect(storage.deviceId!.length, 32);
    });

    test('the stored install id is reused verbatim, never regenerated', () async {
      final storage = _MemoryStorage()..deviceId = 'a' * 32;

      await DeviceIdHelper.getDeviceToken(storage: storage);
      await DeviceIdHelper.getDeviceToken(storage: storage);

      expect(storage.deviceId, 'a' * 32);
    });

    test('a short or corrupt stored id is replaced with a full one', () async {
      final storage = _MemoryStorage()..deviceId = 'short';

      await DeviceIdHelper.getDeviceToken(storage: storage);

      expect(storage.deviceId, isNotNull);
      expect(storage.deviceId!.length, 32);
    });

    test('the same install id always hashes to the same token', () async {
      final first = _MemoryStorage()..deviceId = 'b' * 32;
      final second = _MemoryStorage()..deviceId = 'b' * 32;

      expect(
        await DeviceIdHelper.getDeviceToken(storage: first),
        await DeviceIdHelper.getDeviceToken(storage: second),
      );
    });
  });
}
