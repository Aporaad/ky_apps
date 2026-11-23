import 'message_model.dart';

/// صفحة سجل الرسائل — الصفوف + الإجمالي + عدّادات الحالات
/// One message-log page — rows, total, and per-status counts.
class MessagePage {
  final List<MessageModel> rows;
  final int total;
  final int page;
  final int limit;
  final int pages;

  /// مفاتيح الحالات كما يرسلها الخادم: all, pending, paused, sending, failed, unknown, sent,
  /// invalid, duplicate
  final Map<String, int> counts;

  const MessagePage({
    this.rows = const [],
    this.total = 0,
    this.page = 1,
    this.limit = 50,
    this.pages = 0,
    this.counts = const {},
  });

  bool get hasMore => page < pages;

  int countOf(String status) => counts[status] ?? 0;

  factory MessagePage.fromJson(Map<String, dynamic> body) {
    final data = body['data'];
    final meta = body['meta'] is Map ? Map<String, dynamic>.from(body['meta'] as Map) : <String, dynamic>{};
    final rawCounts = meta['counts'] is Map ? Map<String, dynamic>.from(meta['counts'] as Map) : <String, dynamic>{};

    return MessagePage(
      rows: data is List
          ? data
              .whereType<Map>()
              .map((e) => MessageModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      total: _int(meta['total']),
      page: _int(meta['page'], fallback: 1),
      limit: _int(meta['limit'], fallback: 50),
      pages: _int(meta['pages']),
      counts: rawCounts.map((k, v) => MapEntry(k.toString(), _int(v))),
    );
  }

  static int _int(dynamic v, {int fallback = 0}) {
    if (v == null) return fallback;
    if (v is int) return v;
    return int.tryParse(v.toString()) ?? fallback;
  }
}
