import 'tailoring_create_models.dart';
import 'tailoring_parse.dart';

/// وضع شاشة فاتورة التفصيل.
/// The tailoring invoice screen mode.
enum TailoringInvoiceMode { create, edit }

/// وضع تعديل محتوى الفاتورة.
/// The invoice content-edit mode.
enum TailoringEditMode {
  full('full'),
  financialSafe('financial_safe'),
  readOnly('read_only');

  const TailoringEditMode(this.value);
  final String value;

  static TailoringEditMode fromValue(dynamic value) {
    return TailoringEditMode.values.firstWhere(
      (mode) => mode.value == value?.toString(),
      orElse: () => TailoringEditMode.readOnly,
    );
  }
}

/// قدرات التعديل التي يقررها الخادم.
/// Server-decided edit capabilities.
class TailoringEditCapability {
  final TailoringEditMode mode;
  final bool cuttingHandoverReached;
  final bool financialEditable;
  final List<String> reasons;
  final List<String> lockedGroups;

  const TailoringEditCapability({
    required this.mode,
    required this.cuttingHandoverReached,
    required this.financialEditable,
    this.reasons = const [],
    this.lockedGroups = const [],
  });

  factory TailoringEditCapability.fromJson(Map<String, dynamic> json) {
    return TailoringEditCapability(
      mode: TailoringEditMode.fromValue(json['mode']),
      cuttingHandoverReached:
          json['cutting_handover_reached'] == true ||
          tailoringInt(json, 'cutting_handover_reached') == 1,
      financialEditable:
          json['financial_editable'] == true ||
          tailoringInt(json, 'financial_editable') == 1,
      reasons: _strings(json['reasons']),
      lockedGroups: _strings(json['locked_groups']),
    );
  }

  bool get isFull => mode == TailoringEditMode.full;
  bool get isFinancialSafe => mode == TailoringEditMode.financialSafe;
  bool get isReadOnly => mode == TailoringEditMode.readOnly;
  bool get locksContent => !isFull;
}

/// هوية الفاتورة الثابتة.
/// The immutable invoice identity.
class TailoringEditIdentity {
  final int billNo;
  final int year;
  final int? manualBillNo;
  final int? ohid;
  final int? entryNo;
  final String? date;
  final int? billType;
  final int? billKind;
  final int? branchNo;

  const TailoringEditIdentity({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.ohid,
    this.entryNo,
    this.date,
    this.billType,
    this.billKind,
    this.branchNo,
  });

  factory TailoringEditIdentity.fromJson(Map<String, dynamic> json) {
    return TailoringEditIdentity(
      billNo: tailoringInt(json, 'bill_no') ?? 0,
      year: tailoringInt(json, 'year') ?? 0,
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      ohid: tailoringInt(json, 'ohid'),
      entryNo: tailoringInt(json, 'entry_no'),
      date: tailoringPlainText(json, 'date'),
      billType: tailoringInt(json, 'bill_type'),
      billKind: tailoringInt(json, 'bill_kind'),
      branchNo: tailoringInt(json, 'branch_no'),
    );
  }
}

/// رأس الفاتورة القابل للتعديل.
/// The editable invoice header.
class TailoringEditHeader {
  final int? custNo;
  final String? custName;
  final String? telNo1;
  final String? telNo2;
  final String? address;
  final String? refNo;
  final String? details;
  final bool permanentCust;
  final bool urgent;
  final String? givingIn;
  final String? measurementsBy;
  final bool custKnown;
  final String? createdOn;
  final String? lastUpdatedOn;
  final int? createdBy;
  final String? createdByName;
  final int? lastUpdatedBy;
  final String? lastUpdatedByName;

  const TailoringEditHeader({
    this.custNo,
    this.custName,
    this.telNo1,
    this.telNo2,
    this.address,
    this.refNo,
    this.details,
    this.permanentCust = false,
    this.urgent = false,
    this.givingIn,
    this.measurementsBy,
    this.custKnown = false,
    this.createdOn,
    this.lastUpdatedOn,
    this.createdBy,
    this.createdByName,
    this.lastUpdatedBy,
    this.lastUpdatedByName,
  });

  factory TailoringEditHeader.fromJson(Map<String, dynamic> json) {
    return TailoringEditHeader(
      custNo: tailoringInt(json, 'cust_no'),
      custName: tailoringText(json, 'cust_name'),
      telNo1: tailoringPlainText(json, 'tel_no1'),
      telNo2: tailoringPlainText(json, 'tel_no2'),
      address: tailoringText(json, 'address'),
      refNo: tailoringPlainText(json, 'ref_no'),
      details: tailoringText(json, 'details'),
      permanentCust: _bool(json, 'permanent_cust'),
      urgent: _bool(json, 'urgent'),
      givingIn: tailoringText(json, 'giving_in'),
      measurementsBy: tailoringText(json, 'measurements_by'),
      custKnown: _bool(json, 'cust_known'),
      createdOn: tailoringPlainText(json, 'created_on'),
      lastUpdatedOn: tailoringPlainText(json, 'last_updated_on'),
      createdBy: tailoringInt(json, 'created_by'),
      createdByName: tailoringText(json, 'created_by_name'),
      lastUpdatedBy: tailoringInt(json, 'last_updated_by'),
      lastUpdatedByName: tailoringText(json, 'last_updated_by_name'),
    );
  }
}

/// لقطة الحقول المالية؛ التعديل يقتصر على العربون والحسابات الدائنة/العربون ورقم الحوالة،
/// والإجمالي يُحسب على الخادم من الأسعار والخصومات المحفوظة ولا يُدخل من واجهة التعديل.
/// The finance snapshot; editing is limited to deposit, credit/deposit accounts, and transfer
/// number. The server calculates the total from prices and stored discounts; the edit UI has no total field.
class TailoringEditFinance {
  final double gross;
  final double lineDiscount;
  final double discount;
  final double discountRate;
  final double total;
  final double net;
  final double paid;
  final double remaining;
  final int? accNo;
  final int? accNo1;
  final int? accNo2;
  final int? curNo;
  final double? curPrice;
  final int? curNo1;
  final double? curPrice1;
  final int? select1;
  final String? transferNo;
  final String? transferThrough;

  const TailoringEditFinance({
    this.gross = 0,
    this.lineDiscount = 0,
    this.discount = 0,
    this.discountRate = 0,
    this.total = 0,
    this.net = 0,
    this.paid = 0,
    this.remaining = 0,
    this.accNo,
    this.accNo1,
    this.accNo2,
    this.curNo,
    this.curPrice,
    this.curNo1,
    this.curPrice1,
    this.select1,
    this.transferNo,
    this.transferThrough,
  });

  factory TailoringEditFinance.fromJson(Map<String, dynamic> json) {
    return TailoringEditFinance(
      gross: tailoringDouble(json, 'gross') ?? 0,
      lineDiscount: tailoringDouble(json, 'line_discount') ?? 0,
      discount: tailoringDouble(json, 'discount') ?? 0,
      discountRate: tailoringDouble(json, 'discount_rate') ?? 0,
      total: tailoringDouble(json, 'total') ?? 0,
      net: tailoringDouble(json, 'net') ?? 0,
      paid: tailoringDouble(json, 'paid') ?? 0,
      remaining: tailoringDouble(json, 'remaining') ?? 0,
      accNo: tailoringInt(json, 'acc_no'),
      accNo1: tailoringInt(json, 'acc_no1'),
      accNo2: tailoringInt(json, 'acc_no2'),
      curNo: tailoringInt(json, 'cur_no'),
      curPrice: tailoringDouble(json, 'cur_price'),
      curNo1: tailoringInt(json, 'cur_no1'),
      curPrice1: tailoringDouble(json, 'cur_price1'),
      select1: tailoringInt(json, 'select1'),
      transferNo: tailoringPlainText(json, 'transfer_no'),
      transferThrough: tailoringText(json, 'transfer_through'),
    );
  }
}

/// مواصفات موديل محفوظة.
/// Stored model specifications.
class TailoringEditSpecs {
  final String? buttonType;
  final String? buttonNo;
  final int? buttonsNum;
  final String? comCabakType;
  final String? neckType;
  final String? pocketOrWithout;
  final String? gabzorType;
  final String? mobilePocket;
  final String? penPocket;
  final String? hegaziType;
  final String? tipperType;

  const TailoringEditSpecs({
    this.buttonType,
    this.buttonNo,
    this.buttonsNum,
    this.comCabakType,
    this.neckType,
    this.pocketOrWithout,
    this.gabzorType,
    this.mobilePocket,
    this.penPocket,
    this.hegaziType,
    this.tipperType,
  });

  factory TailoringEditSpecs.fromJson(Map<String, dynamic> json) {
    return TailoringEditSpecs(
      buttonType: tailoringText(json, 'button_type'),
      buttonNo: tailoringText(json, 'button_no'),
      buttonsNum: tailoringInt(json, 'buttons_num'),
      comCabakType: tailoringText(json, 'com_cabak_type'),
      neckType: tailoringText(json, 'neck_type'),
      pocketOrWithout: tailoringText(json, 'pocket_or_without'),
      gabzorType: tailoringText(json, 'gabzor_type'),
      mobilePocket: tailoringText(json, 'mobile_pocket'),
      penPocket: tailoringText(json, 'pen_pocket'),
      hegaziType: tailoringText(json, 'hegazi_type'),
      tipperType: tailoringText(json, 'tipper_type'),
    );
  }

  TailoringSpecsDraft toDraft() =>
      TailoringSpecsDraft()
        ..buttonType = buttonType
        ..buttonNo = buttonNo
        ..buttonsNum = buttonsNum
        ..comCabakType = comCabakType
        ..neckType = neckType
        ..pocketOrWithout = pocketOrWithout
        ..gabzorType = gabzorType
        ..mobilePocket = mobilePocket
        ..penPocket = penPocket
        ..hegaziType = hegaziType
        ..tipperType = tipperType;
}

/// قطعة قماش محفوظة.
/// A stored fabric piece.
class TailoringEditPiece {
  final int seqNo1;
  final int seqNo;
  final int? ohdid;
  final int? sanfNo;
  final int? sanfDno;
  final int? prodNo;
  final String? clothName;
  final String? clothType;
  final int? colorNo;
  final String? colorText;
  final int? shapeStyleNo;
  final String? styleName;
  final double? qty;
  final double? hinsh;
  final double? yards;
  final double? hinsh1;
  final String? sharkh;
  final double? price;
  final double? sanfCost;
  final double? stkCost;
  final int? fromStore;
  final String? shelfNo;
  final bool gabzorHand;
  final bool tatryzIn;
  final int? tatryzNo;
  final String? buttonNo;
  final bool habnaDuabl;
  final int? cutterNo;
  final int? tailorNo;
  final double? cuttingPrice;
  final double? tailorPrice;
  final bool cuttingDone;
  final bool tailorDone;
  final bool handingDone;
  final int ordsdid;
  final String? cuttingDate;
  final String? tailorDate;
  final String? handingDate;
  final int? cutTransferNo;
  final int? tailorTransferNo;
  final bool cancelled;

  const TailoringEditPiece({
    required this.seqNo1,
    required this.seqNo,
    this.ohdid,
    this.sanfNo,
    this.sanfDno,
    this.prodNo,
    this.clothName,
    this.clothType,
    this.colorNo,
    this.colorText,
    this.shapeStyleNo,
    this.styleName,
    this.qty,
    this.hinsh,
    this.yards,
    this.hinsh1,
    this.sharkh,
    this.price,
    this.sanfCost,
    this.stkCost,
    this.fromStore,
    this.shelfNo,
    this.gabzorHand = false,
    this.tatryzIn = false,
    this.tatryzNo,
    this.buttonNo,
    this.habnaDuabl = false,
    this.cutterNo,
    this.tailorNo,
    this.cuttingPrice,
    this.tailorPrice,
    this.cuttingDone = false,
    this.tailorDone = false,
    this.handingDone = false,
    this.ordsdid = 0,
    this.cuttingDate,
    this.tailorDate,
    this.handingDate,
    this.cutTransferNo,
    this.tailorTransferNo,
    this.cancelled = false,
  });

  factory TailoringEditPiece.fromJson(Map<String, dynamic> json) {
    return TailoringEditPiece(
      seqNo1: tailoringInt(json, 'seq_no1') ?? 0,
      seqNo: tailoringInt(json, 'seq_no') ?? 0,
      ohdid: tailoringInt(json, 'ohdid'),
      sanfNo: tailoringInt(json, 'sanf_no'),
      sanfDno: tailoringInt(json, 'sanf_dno'),
      prodNo: tailoringInt(json, 'prod_no'),
      clothName: tailoringText(json, 'cloth_name'),
      clothType: tailoringText(json, 'cloth_type'),
      colorNo: tailoringInt(json, 'color_no'),
      colorText: tailoringText(json, 'color_text'),
      shapeStyleNo: tailoringInt(json, 'shape_style_no'),
      styleName: tailoringText(json, 'style_name'),
      qty: tailoringDouble(json, 'qty'),
      hinsh: tailoringDouble(json, 'hinsh'),
      yards: tailoringDouble(json, 'yards'),
      hinsh1: tailoringDouble(json, 'hinsh1'),
      sharkh: tailoringText(json, 'sharkh'),
      price: tailoringDouble(json, 'price'),
      sanfCost: tailoringDouble(json, 'sanf_cost'),
      stkCost: tailoringDouble(json, 'stk_cost'),
      fromStore: tailoringInt(json, 'from_store'),
      shelfNo: tailoringText(json, 'shelf_no'),
      gabzorHand: _bool(json, 'gabzor_hand'),
      tatryzIn: _bool(json, 'tatryz_in'),
      tatryzNo: tailoringInt(json, 'tatryz_no'),
      buttonNo: tailoringText(json, 'button_no'),
      habnaDuabl: _bool(json, 'habna_duabl'),
      cutterNo: tailoringInt(json, 'cutter_no'),
      tailorNo: tailoringInt(json, 'tailor_no'),
      cuttingPrice: tailoringDouble(json, 'cutting_price'),
      tailorPrice: tailoringDouble(json, 'tailor_price'),
      cuttingDone: _bool(json, 'cutting_done'),
      tailorDone: _bool(json, 'tailor_done'),
      handingDone: _bool(json, 'handing_done'),
      ordsdid: tailoringInt(json, 'ordsdid') ?? 0,
      cuttingDate: tailoringPlainText(json, 'cutting_date'),
      tailorDate: tailoringPlainText(json, 'tailor_date'),
      handingDate: tailoringPlainText(json, 'handing_date'),
      cutTransferNo: tailoringInt(json, 'cut_transfer_no'),
      tailorTransferNo: tailoringInt(json, 'tailor_transfer_no'),
      cancelled: (tailoringInt(json, 'f_cancel') ?? 0) != 0,
    );
  }

  TailoringPieceDraft toDraft() => TailoringPieceDraft(
    serverSeqNo1: seqNo1,
    sanfNo: sanfNo ?? 0,
    sanfDno: sanfDno ?? 0,
    clothName: clothName ?? '',
    clothType: clothType ?? 'عرضين',
    colorNo: colorNo,
    colorText: colorText,
    gabzorHand: gabzorHand,
    tatryzIn: tatryzIn,
    tatryzNo: tatryzNo,
    buttonNo: buttonNo,
    habnaDuabl: habnaDuabl,
    hinsh: hinsh,
    yards: yards,
    hinsh1: hinsh1,
    sharkh: sharkh,
    price: price ?? 0,
    fromStore: fromStore ?? 1,
    sanfCost: sanfCost,
    stkCost: stkCost,
  );
}

/// موديل محفوظ داخل الفاتورة.
/// A stored invoice model.
class TailoringEditModel {
  final int seqNo;
  final int? ohid;
  final int? ohdid;
  final int? family;
  final int? stylNo;
  final String? styleName;
  final String? beneficiary;
  final String? notes;
  final bool gabzorHand;
  final double? qty;
  final int? requestNo;
  final Map<String, double?> measurements;
  final TailoringEditSpecs specs;
  final int? sanfNo;
  final int? sanfDno;
  final int? prodNo;
  final int? cutterNo;
  final int? tailorNo;
  final double? cuttingPrice;
  final double? tailorPrice;
  final List<TailoringEditPiece> pieces;

  const TailoringEditModel({
    required this.seqNo,
    this.ohid,
    this.ohdid,
    this.family,
    this.stylNo,
    this.styleName,
    this.beneficiary,
    this.notes,
    this.gabzorHand = false,
    this.qty,
    this.requestNo,
    this.measurements = const {},
    this.specs = const TailoringEditSpecs(),
    this.sanfNo,
    this.sanfDno,
    this.prodNo,
    this.cutterNo,
    this.tailorNo,
    this.cuttingPrice,
    this.tailorPrice,
    this.pieces = const [],
  });

  factory TailoringEditModel.fromJson(Map<String, dynamic> json) {
    final rawItem =
        json['item'] is Map
            ? Map<String, dynamic>.from(json['item'] as Map)
            : const <String, dynamic>{};
    final rawSpecs =
        json['specs'] is Map
            ? Map<String, dynamic>.from(json['specs'] as Map)
            : const <String, dynamic>{};
    final measures = <String, double?>{};
    final rawMeasures = json['measurements'];
    if (rawMeasures is Map) {
      rawMeasures.forEach((key, value) {
        measures[key.toString()] =
            value == null ? null : double.tryParse(value.toString());
      });
    }

    return TailoringEditModel(
      seqNo: tailoringInt(json, 'seq_no') ?? 0,
      ohid: tailoringInt(json, 'ohid'),
      ohdid: tailoringInt(json, 'ohdid'),
      family: tailoringInt(json, 'family'),
      stylNo: tailoringInt(json, 'styl_no'),
      styleName: tailoringText(json, 'style_name'),
      beneficiary: tailoringText(json, 'beneficiary'),
      notes: tailoringText(json, 'notes'),
      gabzorHand: _bool(json, 'gabzor_hand'),
      qty: tailoringDouble(json, 'qty'),
      requestNo: tailoringInt(json, 'request_no'),
      measurements: measures,
      specs: TailoringEditSpecs.fromJson(rawSpecs),
      sanfNo: tailoringInt(rawItem, 'sanf_no'),
      sanfDno: tailoringInt(rawItem, 'sanf_dno'),
      prodNo: tailoringInt(rawItem, 'prod_no'),
      cutterNo: tailoringInt(json, 'cutter_no'),
      tailorNo: tailoringInt(json, 'tailor_no'),
      cuttingPrice: tailoringDouble(json, 'cutting_price'),
      tailorPrice: tailoringDouble(json, 'tailor_price'),
      pieces:
          (json['pieces'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (e) =>
                    TailoringEditPiece.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList(),
    );
  }

  TailoringModelDraft toDraft() {
    final draft =
        TailoringModelDraft(family: family)
          ..serverSeqNo = seqNo
          ..serverOhdId = ohdid
          ..beneficiary = beneficiary ?? ''
          ..notes = notes ?? ''
          ..gabzorHand = gabzorHand;
    draft.specs
      ..buttonType = specs.buttonType
      ..buttonNo = specs.buttonNo
      ..buttonsNum = specs.buttonsNum
      ..comCabakType = specs.comCabakType
      ..neckType = specs.neckType
      ..pocketOrWithout = specs.pocketOrWithout
      ..gabzorType = specs.gabzorType
      ..mobilePocket = specs.mobilePocket
      ..penPocket = specs.penPocket
      ..hegaziType = specs.hegaziType
      ..tipperType = specs.tipperType;

    for (final field in TailoringMeasurementsDraft.fields) {
      final value = measurements[field] ?? measurements[field.toUpperCase()];
      draft.measurements.controllers[field]?.text =
          value == null ? '' : tailoringNumberText(value);
    }
    draft.pieces.addAll(pieces.map((piece) => piece.toDraft()));

    return draft;
  }
}

/// لقطة تعديل فاتورة كاملة.
/// A complete invoice edit snapshot.
class TailoringEditSnapshot {
  final TailoringEditIdentity identity;
  final TailoringCustomerOption? customer;
  final Map<String, dynamic>? worker;
  final TailoringEditHeader header;
  final TailoringEditFinance finance;
  final List<TailoringEditModel> models;
  final TailoringEditCapability capability;
  final String revision;
  final Map<String, dynamic> legacy;

  const TailoringEditSnapshot({
    required this.identity,
    this.customer,
    this.worker,
    required this.header,
    required this.finance,
    this.models = const [],
    required this.capability,
    required this.revision,
    this.legacy = const {},
  });

  factory TailoringEditSnapshot.fromJson(Map<String, dynamic> json) {
    final rawCustomer = json['customer'];
    final rawWorker = json['worker'];
    return TailoringEditSnapshot(
      identity: TailoringEditIdentity.fromJson(
        Map<String, dynamic>.from(json['identity'] as Map? ?? const {}),
      ),
      customer:
          rawCustomer is Map
              ? TailoringCustomerOption.fromJson(
                Map<String, dynamic>.from(rawCustomer),
              )
              : null,
      worker: rawWorker is Map ? Map<String, dynamic>.from(rawWorker) : null,
      header: TailoringEditHeader.fromJson(
        Map<String, dynamic>.from(json['header'] as Map? ?? const {}),
      ),
      finance: TailoringEditFinance.fromJson(
        Map<String, dynamic>.from(json['finance'] as Map? ?? const {}),
      ),
      models:
          (json['models'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (e) =>
                    TailoringEditModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList(),
      capability: TailoringEditCapability.fromJson(
        Map<String, dynamic>.from(json['capability'] as Map? ?? const {}),
      ),
      revision: (json['revision'] ?? '').toString(),
      legacy:
          json['legacy'] is Map
              ? Map<String, dynamic>.from(json['legacy'] as Map)
              : const {},
    );
  }

  int get piecesCount =>
      models.fold(0, (sum, model) => sum + model.pieces.length);
}

/// عنصر قائمة فواتير التعديل.
/// One invoice in the edit picker list.
class TailoringEditListItem {
  final int billNo;
  final int year;
  final int? manualBillNo;
  final String? date;
  final int? custNo;
  final String? custName;
  final String? telNo1;
  final bool urgent;
  final double total;
  final double paid;
  final double remaining;
  final int? billKind;
  final int? branchNo;
  final int modelsCount;
  final int piecesCount;
  final int stage;
  final TailoringEditCapability capability;

  const TailoringEditListItem({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.date,
    this.custNo,
    this.custName,
    this.telNo1,
    this.urgent = false,
    this.total = 0,
    this.paid = 0,
    this.remaining = 0,
    this.billKind,
    this.branchNo,
    this.modelsCount = 0,
    this.piecesCount = 0,
    this.stage = 0,
    required this.capability,
  });

  factory TailoringEditListItem.fromJson(Map<String, dynamic> json) {
    return TailoringEditListItem(
      billNo: tailoringInt(json, 'bill_no') ?? 0,
      year: tailoringInt(json, 'year') ?? 0,
      manualBillNo: tailoringInt(json, 'manual_bill_no'),
      date: tailoringPlainText(json, 'date'),
      custNo: tailoringInt(json, 'cust_no'),
      custName: tailoringText(json, 'cust_name'),
      telNo1: tailoringPlainText(json, 'tel_no1'),
      urgent: _bool(json, 'urgent'),
      total: tailoringDouble(json, 'total') ?? 0,
      paid: tailoringDouble(json, 'paid') ?? 0,
      remaining: tailoringDouble(json, 'remaining') ?? 0,
      billKind: tailoringInt(json, 'bill_kind'),
      branchNo: tailoringInt(json, 'branch_no'),
      modelsCount: tailoringInt(json, 'models_count') ?? 0,
      piecesCount: tailoringInt(json, 'pieces_count') ?? 0,
      stage: tailoringInt(json, 'stage') ?? 0,
      capability: TailoringEditCapability.fromJson(
        Map<String, dynamic>.from(json['capability'] as Map? ?? const {}),
      ),
    );
  }
}

/// صفحة قائمة التعديل.
/// The edit-list page.
class TailoringEditPage {
  final List<TailoringEditListItem> items;
  final int total;
  final int page;
  final int limit;
  final int pages;

  const TailoringEditPage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.pages = 0,
  });

  factory TailoringEditPage.fromJson(Map<String, dynamic> json) {
    final meta =
        json['meta'] is Map
            ? Map<String, dynamic>.from(json['meta'] as Map)
            : const <String, dynamic>{};
    return TailoringEditPage(
      items:
          (json['data'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (e) => TailoringEditListItem.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      total: tailoringInt(meta, 'total') ?? 0,
      page: tailoringInt(meta, 'page') ?? 1,
      limit: tailoringInt(meta, 'limit') ?? 20,
      pages: tailoringInt(meta, 'pages') ?? 0,
    );
  }
}

/// مرجع العملات والحسابات للتعديل المالي.
/// Currency and account reference for financial editing.
class TailoringCurrencyReference {
  final List<Map<String, dynamic>> currencies;
  final List<Map<String, dynamic>> prices;
  final List<TailoringAccountOption> cashAccounts;
  final List<TailoringAccountOption> bankAccounts;
  final List<TailoringAccountOption> creditAccounts;
  final int? exchangeDifferenceAccount;

  const TailoringCurrencyReference({
    this.currencies = const [],
    this.prices = const [],
    this.cashAccounts = const [],
    this.bankAccounts = const [],
    this.creditAccounts = const [],
    this.exchangeDifferenceAccount,
  });

  factory TailoringCurrencyReference.fromJson(Map<String, dynamic> json) {
    final accounts =
        json['accounts'] is Map
            ? Map<String, dynamic>.from(json['accounts'] as Map)
            : const <String, dynamic>{};
    List<TailoringAccountOption> readAccounts(String key) {
      final raw = accounts[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map(
            (e) =>
                TailoringAccountOption.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }

    return TailoringCurrencyReference(
      currencies:
          (json['currencies'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
      prices:
          (json['prices'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
      cashAccounts: readAccounts('cash'),
      bankAccounts: readAccounts('bank'),
      creditAccounts: readAccounts('credit'),
      exchangeDifferenceAccount: tailoringInt(
        json,
        'exchange_difference_account',
      ),
    );
  }
}

bool _bool(Map<String, dynamic> json, String key) {
  final raw = tailoringField(json, key);
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  final value = raw?.toString().trim().toLowerCase();
  return value == '1' || value == 'true' || value == 'yes';
}

List<String> _strings(dynamic raw) {
  if (raw is! List) return const [];
  return raw.map((value) => value.toString()).toList();
}
