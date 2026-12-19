import 'tailoring_create_models.dart';
import 'tailoring_parse.dart';

/// إصدار مخطط المسودة — مسودة بإصدار آخر تُرفض بدل أن تُفكّ خطأً.
/// The draft schema version — a draft from another version is refused instead of
/// being decoded wrongly.
const int kTailoringDraftSchemaVersion = 1;

/// مدخل فهرس المسودات: ما يكفي لعرض القائمة بلا فتح المسودة كاملة.
/// One drafts-index entry: enough to show the list without decoding a whole draft.
class TailoringDraftIndexEntry {
  final String draftId;
  final DateTime savedAt;
  final String? customerLabel;
  final int modelsCount;

  const TailoringDraftIndexEntry({
    required this.draftId,
    required this.savedAt,
    this.customerLabel,
    this.modelsCount = 0,
  });

  Map<String, dynamic> toJson() => {
    'draft_id': draftId,
    'saved_at': savedAt.toIso8601String(),
    'customer_label': customerLabel,
    'models_count': modelsCount,
  };

  static TailoringDraftIndexEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final id = tailoringPlainText(json, 'draft_id');
    final savedAt = DateTime.tryParse(
      tailoringPlainText(json, 'saved_at') ?? '',
    );
    if (id == null || savedAt == null) return null;

    return TailoringDraftIndexEntry(
      draftId: id,
      savedAt: savedAt,
      customerLabel: tailoringPlainText(json, 'customer_label'),
      modelsCount: tailoringInt(json, 'models_count') ?? 0,
    );
  }
}

/// مسودة إنشاء فاتورة تفصيل — نسخة كاملة من مدخلات المستخدم فقط، تُقبل ناقصة.
/// A cutting-bill creation draft — a complete copy of the user's own inputs only,
/// accepted while still incomplete.
///
/// ── لا تُسلسل الحقول المشتقة من الخادم (معاينة الأرقام، الاستهلاك، الأسعار
///    الافتراضية): تُجلب من جديد عند الاسترجاع. ولا تُلمس [ArabicEncodingUtils]:
///    المسودة JSON محلي UTF-8، وإصلاح الترميز يخصّ أوراكل وحده.
/// ── Server-derived fields (number previews, consumption, default prices) are not
///    serialised: they are fetched again on restore. ArabicEncodingUtils is never
///    touched: the draft is local UTF-8 JSON, encoding repair belongs to Oracle only.
class TailoringLocalDraft {
  final int schemaVersion;
  final String draftId;
  final DateTime savedAt;
  final String? customerLabel;
  final int billKind;
  final int selectedModel;

  /// بيانات الطلب / the order data.
  final Map<String, dynamic> header;

  /// العميل والعامل المرتبطان / the customer and the linked worker.
  final Map<String, dynamic> customer;

  /// الموديلات كاملة (مقاسات ومواصفات وقطع) / the full models.
  final List<Map<String, dynamic>> models;

  /// المال / the money.
  final Map<String, dynamic> finance;

  /// أسعار بيع القطع بمفتاح المعرّف المحلي / piece sale prices by local id.
  final Map<int, double> piecePrices;

  const TailoringLocalDraft({
    required this.draftId,
    required this.savedAt,
    required this.header,
    required this.customer,
    required this.models,
    required this.finance,
    this.schemaVersion = kTailoringDraftSchemaVersion,
    this.customerLabel,
    this.billKind = 1,
    this.selectedModel = 0,
    this.piecePrices = const {},
  });

  int get modelsCount => models.length;

  TailoringDraftIndexEntry get indexEntry => TailoringDraftIndexEntry(
    draftId: draftId,
    savedAt: savedAt,
    customerLabel: customerLabel,
    modelsCount: modelsCount,
  );

  Map<String, dynamic> toJson() => {
    'schema_version': schemaVersion,
    'draft_id': draftId,
    'saved_at': savedAt.toIso8601String(),
    'customer_label': customerLabel,
    'bill_kind': billKind,
    'selected_model': selectedModel,
    'header': header,
    'customer': customer,
    'models': models,
    'finance': finance,
    'piece_prices': piecePrices.map((k, v) => MapEntry(k.toString(), v)),
  };

  /// قراءة مسودة مخزّنة — أي خلل أو إصدار آخر يرمي [FormatException]
  /// Read a stored draft — any damage or another version throws [FormatException].
  factory TailoringLocalDraft.fromJson(Map<String, dynamic> json) {
    final version = tailoringInt(json, 'schema_version') ?? 0;
    if (version != kTailoringDraftSchemaVersion) {
      throw FormatException('draft schema $version');
    }

    final draftId = tailoringPlainText(json, 'draft_id');
    final savedAt = DateTime.tryParse(
      tailoringPlainText(json, 'saved_at') ?? '',
    );
    if (draftId == null || savedAt == null) {
      throw const FormatException('draft identity missing');
    }

    Map<String, dynamic> mapOf(Object? raw) =>
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

    final rawModels = json['models'];
    final models = <Map<String, dynamic>>[
      if (rawModels is List)
        for (final item in rawModels)
          if (item is Map) Map<String, dynamic>.from(item),
    ];

    final rawPrices = json['piece_prices'];
    final prices = <int, double>{};
    if (rawPrices is Map) {
      for (final entry in rawPrices.entries) {
        final localId = int.tryParse('${entry.key}');
        final value = entry.value;
        final price =
            value is num
                ? value.toDouble()
                : double.tryParse('${value ?? ''}');
        if (localId != null && price != null) prices[localId] = price;
      }
    }

    return TailoringLocalDraft(
      schemaVersion: version,
      draftId: draftId,
      savedAt: savedAt,
      customerLabel: tailoringPlainText(json, 'customer_label'),
      billKind: tailoringInt(json, 'bill_kind') ?? 1,
      selectedModel: tailoringInt(json, 'selected_model') ?? 0,
      header: mapOf(json['header']),
      customer: mapOf(json['customer']),
      models: models,
      finance: mapOf(json['finance']),
      piecePrices: prices,
    );
  }
}

/// موديل مسودة ⇐ خريطة JSON — مقاسات كنصوص كما كتبها المستخدم، والقطع كاملة.
/// A draft model to JSON — measurements as typed text, pieces complete.
Map<String, dynamic> tailoringModelDraftToJson(TailoringModelDraft model) => {
  'family': model.family,
  'server_seq_no': model.serverSeqNo,
  'server_ohd_id': model.serverOhdId,
  'tailor_grade': model.tailorGrade,
  'beneficiary': model.beneficiary,
  'notes': model.notes,
  'gabzor_hand': model.gabzorHand,
  'deferred': model.deferred,
  'measures': {
    for (final field in TailoringMeasurementsDraft.fields)
      field: model.measurements.textOf(field),
  },
  'specs': {
    'button_type': model.specs.buttonType,
    'button_no': model.specs.buttonNo,
    'buttons_num': model.specs.buttonsNum,
    'com_cabak_type': model.specs.comCabakType,
    'neck_type': model.specs.neckType,
    'pocket_or_without': model.specs.pocketOrWithout,
    'gabzor_type': model.specs.gabzorType,
    'mobile_pocket': model.specs.mobilePocket,
    'pen_pocket': model.specs.penPocket,
    'hegazi_type': model.specs.hegaziType,
    'tipper_type': model.specs.tipperType,
  },
  'pieces': [for (final piece in model.pieces) tailoringPieceDraftToJson(piece)],
};

/// قطعة مسودة ⇐ خريطة JSON كاملة الحقول / a draft piece to a full JSON map.
Map<String, dynamic> tailoringPieceDraftToJson(TailoringPieceDraft piece) => {
  'local_id': piece.localId,
  'server_seq_no1': piece.serverSeqNo1,
  'sanf_no': piece.sanfNo,
  'sanf_dno': piece.sanfDno,
  'cloth_name': piece.clothName,
  'cloth_type': piece.clothType,
  'color_no': piece.colorNo,
  'color_text': piece.colorText,
  'gabzor_hand': piece.gabzorHand,
  'tatryz_in': piece.tatryzIn,
  'tatryz_no': piece.tatryzNo,
  'button_no': piece.buttonNo,
  'habna_duabl': piece.habnaDuabl,
  'hinsh': piece.hinsh,
  'yards': piece.yards,
  'hinsh1': piece.hinsh1,
  'sharkh': piece.sharkh,
  'price': piece.price,
  'from_store': piece.fromStore,
  'sanf_cost': piece.sanfCost,
  'stk_cost': piece.stkCost,
  'available': piece.available,
  'default_price': piece.defaultPrice,
  'ohdid_preview': piece.ohdidPreview,
};

/// خريطة JSON ⇐ قطعة مسودة (بلا معرّفات خادم في الإنشاء)
/// A JSON map to a draft piece (no server ids in creation).
TailoringPieceDraft tailoringPieceDraftFromJson(Map<String, dynamic> json) {
  return TailoringPieceDraft(
    localId: tailoringInt(json, 'local_id'),
    serverSeqNo1: tailoringInt(json, 'server_seq_no1'),
    sanfNo: tailoringInt(json, 'sanf_no') ?? 0,
    sanfDno: tailoringInt(json, 'sanf_dno') ?? 0,
    clothName: tailoringPlainText(json, 'cloth_name') ?? '',
    clothType: tailoringPlainText(json, 'cloth_type') ?? '',
    colorNo: tailoringInt(json, 'color_no'),
    colorText: tailoringPlainText(json, 'color_text'),
    gabzorHand: json['gabzor_hand'] == true,
    tatryzIn: json['tatryz_in'] == true,
    tatryzNo: tailoringInt(json, 'tatryz_no'),
    buttonNo: tailoringPlainText(json, 'button_no'),
    habnaDuabl: json['habna_duabl'] == true,
    hinsh: tailoringDouble(json, 'hinsh'),
    yards: tailoringDouble(json, 'yards'),
    hinsh1: tailoringDouble(json, 'hinsh1'),
    sharkh: tailoringPlainText(json, 'sharkh'),
    price: tailoringDouble(json, 'price') ?? 0,
    fromStore: tailoringInt(json, 'from_store') ?? 1,
    sanfCost: tailoringDouble(json, 'sanf_cost'),
    stkCost: tailoringDouble(json, 'stk_cost'),
    available: tailoringDouble(json, 'available'),
    defaultPrice: tailoringDouble(json, 'default_price'),
    ohdidPreview: tailoringInt(json, 'ohdid_preview'),
  );
}

/// خريطة JSON ⇐ موديل مسودة كامل / a JSON map to a complete draft model.
TailoringModelDraft tailoringModelDraftFromJson(Map<String, dynamic> json) {
  final model = TailoringModelDraft(family: tailoringInt(json, 'family'))
    ..serverSeqNo = tailoringInt(json, 'server_seq_no')
    ..serverOhdId = tailoringInt(json, 'server_ohd_id')
    ..tailorGrade = tailoringPlainText(json, 'tailor_grade') ?? ''
    ..beneficiary = tailoringPlainText(json, 'beneficiary') ?? ''
    ..notes = tailoringPlainText(json, 'notes') ?? ''
    ..gabzorHand = json['gabzor_hand'] == true
    ..deferred = json['deferred'] == true;

  final measures = json['measures'];
  if (measures is Map) {
    for (final field in TailoringMeasurementsDraft.fields) {
      final value = measures[field];
      if (value != null) {
        model.measurements.controllers[field]?.text = value.toString();
      }
    }
  }

  final specs = json['specs'];
  if (specs is Map) {
    final map = Map<String, dynamic>.from(specs);
    model.specs
      ..buttonType = tailoringPlainText(map, 'button_type')
      ..buttonNo = tailoringPlainText(map, 'button_no')
      ..buttonsNum = tailoringInt(map, 'buttons_num')
      ..comCabakType = tailoringPlainText(map, 'com_cabak_type')
      ..neckType = tailoringPlainText(map, 'neck_type')
      ..pocketOrWithout = tailoringPlainText(map, 'pocket_or_without')
      ..gabzorType = tailoringPlainText(map, 'gabzor_type')
      ..mobilePocket = tailoringPlainText(map, 'mobile_pocket')
      ..penPocket = tailoringPlainText(map, 'pen_pocket')
      ..hegaziType = tailoringPlainText(map, 'hegazi_type')
      ..tipperType = tailoringPlainText(map, 'tipper_type');
  }

  final pieces = json['pieces'];
  if (pieces is List) {
    model.pieces.addAll([
      for (final item in pieces)
        if (item is Map)
          tailoringPieceDraftFromJson(Map<String, dynamic>.from(item)),
    ]);
  }

  return model;
}
