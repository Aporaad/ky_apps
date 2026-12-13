/// نموذج إعدادات قناة الإشعارات (APP_NOTIF_CONFIG)
class NotificationConfigModel {
  const NotificationConfigModel({
    required this.apiBaseUrl,
    required this.ingestPath,
    required this.ingestToken,
    required this.batchSize,
    required this.httpTimeout,
    required this.maxAttempts,
    required this.stuckMinutes,
  });

  final String apiBaseUrl;
  final String ingestPath;
  final String ingestToken;
  final int batchSize;
  final int httpTimeout;
  final int maxAttempts;
  final int stuckMinutes;

  factory NotificationConfigModel.fromJson(Map<String, dynamic> json) {
    return NotificationConfigModel(
      apiBaseUrl: (json['API_BASE_URL'] ?? '').toString(),
      ingestPath: (json['INGEST_PATH'] ?? '/notifications/ingest').toString(),
      ingestToken: (json['INGEST_TOKEN'] ?? '').toString(),
      batchSize: int.tryParse((json['BATCH_SIZE'] ?? '20').toString()) ?? 20,
      httpTimeout:
          int.tryParse((json['HTTP_TIMEOUT'] ?? '10').toString()) ?? 10,
      maxAttempts: int.tryParse((json['MAX_ATTEMPTS'] ?? '5').toString()) ?? 5,
      stuckMinutes:
          int.tryParse((json['STUCK_MINUTES'] ?? '30').toString()) ?? 30,
    );
  }

  Map<String, dynamic> toJson() => {
    'API_BASE_URL': apiBaseUrl,
    'INGEST_PATH': ingestPath,
    'INGEST_TOKEN': ingestToken,
    'BATCH_SIZE': batchSize,
    'HTTP_TIMEOUT': httpTimeout,
    'MAX_ATTEMPTS': maxAttempts,
    'STUCK_MINUTES': stuckMinutes,
  };
}
