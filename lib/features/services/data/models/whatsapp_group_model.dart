import '../../../../core/utils/arabic_encoding_utils.dart';

/// نموذج مجموعة واتساب — يطابق جدول `ACCOUNTS.W_MSG_GROUP`
/// WhatsApp group model — mirrors the Oracle ACCOUNTS.W_MSG_GROUP table.
///
/// `gNumber` هو معرّف المجموعة فقط بلا لاحقة `@g.us` (تُزال تلقائياً عند القراءة)،
/// و`gName`/`note` تمرّان على `ArabicEncodingUtils.fix` لأن العمود قد يحمل بايتات CP1256.
/// `gNumber` is the bare group id without `@g.us` (stripped on read), and `gName`/`note` run
/// through ArabicEncodingUtils.fix because the columns may hold CP1256 bytes.
class WhatsAppGroupModel {
  final int seq;
  final String? code;
  final String gName;
  final String gNumber;
  final String? note;
  final bool isActive;
  final int? accNo;

  const WhatsAppGroupModel({
    required this.seq,
    required this.gName,
    required this.gNumber,
    this.code,
    this.note,
    this.isActive = true,
    this.accNo,
  });

  factory WhatsAppGroupModel.fromJson(Map<String, dynamic> json) {
    return WhatsAppGroupModel(
      seq: _parseInt(_pick(json, 'seq')) ?? 0,
      code: _parseString(_pick(json, 'code'), isArabic: false),
      gName: ArabicEncodingUtils.fix(_pick(json, 'g_name') ?? ''),
      gNumber: normalizeNumber((_pick(json, 'g_number') ?? '').toString()),
      note: _parseArabic(_pick(json, 'note')),
      isActive: _parseBool(_pick(json, 'is_active')),
      accNo: _parseInt(_pick(json, 'acc_no')),
    );
  }

  /// كامل الحقول بمفاتيح snake_case كما يعيدها الخادم
  /// All fields in snake_case as the server returns them.
  Map<String, dynamic> toJson() => {
        'seq': seq,
        'code': code,
        'g_name': gName,
        'g_number': gNumber,
        'note': note,
        'is_active': isActive,
        'acc_no': accNo,
      };

  /// حمولة الكتابة للخادم (إنشاء/تعديل) — بلا `seq`/`acc_no`
  /// The write payload for the server (create/update) — no seq/acc_no.
  Map<String, dynamic> toPayload() => {
        'g_name': gName,
        'g_number': gNumber,
        'code': code ?? '',
        'note': note ?? '',
        'is_active': isActive,
      };

  WhatsAppGroupModel copyWith({
    int? seq,
    String? code,
    String? gName,
    String? gNumber,
    String? note,
    bool? isActive,
    int? accNo,
  }) {
    return WhatsAppGroupModel(
      seq: seq ?? this.seq,
      code: code ?? this.code,
      gName: gName ?? this.gName,
      gNumber: gNumber ?? this.gNumber,
      note: note ?? this.note,
      isActive: isActive ?? this.isActive,
      accNo: accNo ?? this.accNo,
    );
  }

  /// إزالة لاحقة `@g.us` والمسافات — `G_NUMBER` يخزّن المعرّف فقط
  /// Strip the `@g.us` suffix and whitespace — G_NUMBER stores the id only.
  static String normalizeNumber(String value) {
    var v = value.trim();
    if (v.toLowerCase().endsWith('@g.us')) {
      v = v.substring(0, v.length - 5).trim();
    }
    return v;
  }

  static dynamic _pick(Map<String, dynamic> json, String key) {
    return json[key] ?? json[key.toUpperCase()];
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }

  static bool _parseBool(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v.toInt() == 1;
    final s = v.toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'y';
  }

  static String? _parseString(dynamic v, {bool isArabic = true}) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return isArabic ? ArabicEncodingUtils.fix(s) : s;
  }

  static String? _parseArabic(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return ArabicEncodingUtils.fix(s);
  }
}
