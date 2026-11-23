/// نتيجة فحص اتصال اشتراك — حكم واحد ونص عربي جاهز للعرض
/// The subscription probe result — one verdict plus ready-to-show Arabic text.
class SubscriptionProbeResult {
  final String? serviceType;
  final bool reachable;
  final int? httpStatus;
  final int latencyMs;
  final String verdict;
  final String detailAr;
  final String? checkedAt;

  const SubscriptionProbeResult({
    this.serviceType,
    this.reachable = false,
    this.httpStatus,
    this.latencyMs = 0,
    this.verdict = 'unreachable',
    this.detailAr = '',
    this.checkedAt,
  });

  /// الأحكام الممكنة — مطابقة لـ`SubscriptionProbe` في الخادم
  /// The possible verdicts — mirrors the server's SubscriptionProbe.
  static const verdicts = <String, String>{
    'ready': 'جاهز',
    'unauthorized': 'المفتاح غير صالح',
    'session_down': 'الجلسة غير متصلة',
    'not_found': 'غير موجود',
    'unreachable': 'لا يمكن الوصول',
    'misconfigured': 'إعداد ناقص',
    'template_incomplete': 'قالب ناقص',
  };

  bool get isReady => verdict == 'ready';

  String get verdictLabelAr => verdicts[verdict] ?? verdict;

  factory SubscriptionProbeResult.fromJson(Map<String, dynamic> json) {
    return SubscriptionProbeResult(
      serviceType: _string(json['service_type']),
      reachable: json['reachable'] == true,
      httpStatus: _int(json['http_status']),
      latencyMs: _int(json['latency_ms']) ?? 0,
      verdict: (_string(json['verdict']) ?? 'unreachable'),
      detailAr: _string(json['detail_ar']) ?? '',
      checkedAt: _string(json['checked_at']),
    );
  }

  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  static String? _string(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }
}
