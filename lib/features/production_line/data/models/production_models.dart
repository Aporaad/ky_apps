import '../../../../core/utils/arabic_encoding_utils.dart';

/// عدد القطع والفواتير في محطة واحدة
/// Piece and invoice counts for one station.
class ProductionCount {
  final int pieces;
  final int invoices;

  const ProductionCount({this.pieces = 0, this.invoices = 0});

  factory ProductionCount.fromJson(Map<String, dynamic> json) {
    return ProductionCount(
      pieces: _int(json['pieces'] ?? json['PIECES']),
      invoices: _int(json['invoices'] ?? json['INVOICES']),
    );
  }
}

/// عدادات الأقسام الثلاثة كما يعيدها `/production/summary`
/// The three station counters returned by `/production/summary`.
class ProductionSummary {
  final Map<String, ProductionCount> sections;

  const ProductionSummary({this.sections = const {}});

  factory ProductionSummary.fromJson(Map<String, dynamic> json) {
    final map = <String, ProductionCount>{};

    json.forEach((key, value) {
      if (value is Map) {
        map[key] = ProductionCount.fromJson(Map<String, dynamic>.from(value));
      }
    });

    return ProductionSummary(sections: map);
  }

  ProductionCount of(String section) =>
      sections[section] ?? const ProductionCount();
}

/// فاتورة في قائمة محطة إنتاج
/// An invoice row in a production-station list.
class ProductionInvoice {
  final int ohid;
  final int billNo;
  final int year;
  final int? manualBillNo;
  final String? dateTxt;
  final String? dateIso;
  final int? custNo;
  final String custName;
  final String? telNo1;
  final String? beneficiaryName;
  final int? groupNo;
  final int billsKinds;
  final bool isUrgent;
  final int ordsid;
  final String? ordsName;
  final int pieces;
  final int pendingPieces;
  final int gabzorCount;
  final int tatryzCount;
  final double total;
  final double net;
  final double amountPaid;
  final int billType;
  final String? deliveredIso;
  final int? oldestDays;
  final int? cutterNo;
  final String? printedAt;
  final String? printedBy;
  final String? createdByName;
  final String? createdOn;
  final String? updatedByName;
  final String? updatedOn;

  const ProductionInvoice({
    required this.ohid,
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.dateTxt,
    this.dateIso,
    this.custNo,
    this.custName = '',
    this.telNo1,
    this.beneficiaryName,
    this.groupNo,
    this.billsKinds = 1,
    this.isUrgent = false,
    this.ordsid = 0,
    this.ordsName,
    this.pieces = 0,
    this.pendingPieces = 0,
    this.gabzorCount = 0,
    this.tatryzCount = 0,
    this.total = 0,
    this.net = 0,
    this.amountPaid = 0,
    this.billType = 2,
    this.deliveredIso,
    this.oldestDays,
    this.cutterNo,
    this.printedAt,
    this.printedBy,
    this.createdByName,
    this.createdOn,
    this.updatedByName,
    this.updatedOn,
  });

  factory ProductionInvoice.fromJson(Map<String, dynamic> json) {
    return ProductionInvoice(
      ohid: _int(json['ohid'] ?? json['OHID']),
      billNo: _int(json['bill_no'] ?? json['BILL_NO']),
      year: _int(json['year'] ?? json['YEAR']),
      manualBillNo: _intOrNull(json['manual_bill_no'] ?? json['MANUAL_BILL_NO']),
      dateTxt: _textOrNull(json['dat_txt'] ?? json['DAT_TXT']),
      dateIso: _textOrNull(json['dat_iso'] ?? json['DAT_ISO']),
      custNo: _intOrNull(json['cust_no'] ?? json['CUST_NO']),
      custName: _text(json['cust_name'] ?? json['CUST_NAME']),
      telNo1: _textOrNull(json['tel_no1'] ?? json['TEL_NO1']),
      beneficiaryName:
          _textOrNull(json['beneficiary_name'] ?? json['BENEFICIARY_NAME']),
      groupNo: _intOrNull(json['group_no'] ?? json['GROUP_NO']),
      billsKinds: _int(json['bills_kinds'] ?? json['BILLS_KINDS'], fallback: 1),
      isUrgent: _int(json['urgent'] ?? json['URGENT']) == 1,
      ordsid: _int(json['ordsid'] ?? json['ORDSID']),
      ordsName: _textOrNull(json['ordsname'] ?? json['ORDSNAME']),
      pieces: _int(json['pieces'] ?? json['PIECES']),
      pendingPieces: _int(json['pending_pieces'] ?? json['PENDING_PIECES']),
      gabzorCount: _int(json['gabzor_count'] ?? json['GABZOR_COUNT']),
      tatryzCount: _int(json['tatryz_count'] ?? json['TATRYZ_COUNT']),
      total: _double(json['total'] ?? json['TOTAL']) ?? 0,
      net: _double(json['net'] ?? json['NET']) ?? 0,
      amountPaid: _double(json['amount_paid'] ?? json['AMOUNT_PAID']) ?? 0,
      billType: _int(json['bill_type'] ?? json['BILL_TYPE'], fallback: 2),
      deliveredIso: _textOrNull(json['delivered_iso'] ?? json['DELIVERED_ISO']),
      oldestDays: _intOrNull(json['oldest_days'] ?? json['OLDEST_DAYS']),
      cutterNo: _intOrNull(json['cutter_no'] ?? json['CUTTER_NO']),
      printedAt: _textOrNull(json['printed_at'] ?? json['PRINTED_AT']),
      // PRINT_USER لا يحمل اسماً مستعاراً — يُقرأ بالحالتين لأن حالة أعمدة أوراكل غير موثوقة
      // PRINT_USER has no alias — read in both cases since Oracle column case is unreliable.
      printedBy: _textOrNull(
        json['printed_by'] ?? json['print_user'] ?? json['PRINT_USER'] ??
            json['printed_by_name'] ?? json['PRINTED_BY'],
      ),
      createdByName: _textOrNull(
        json['created_by_name'] ?? json['CREATED_BY_NAME'],
      ),
      createdOn: _textOrNull(json['created_on'] ?? json['CREATED_ON']),
      updatedByName: _textOrNull(
        json['updated_by_name'] ?? json['last_updated_by_name'] ??
            json['LAST_UPDATED_BY_NAME'],
      ),
      updatedOn: _textOrNull(
        json['updated_on'] ?? json['last_updated_on'] ?? json['LAST_UPDATED_ON'],
      ),
    );
  }

  /// هل سُجِّلت طباعة الفاتورة؟
  /// Was the bill's print recorded?
  bool get isPrinted => printedAt != null && printedAt!.trim().isNotEmpty;

  /// شريط التدقيق السفلي — إنشاء/تعديل بالتاريخ والمنفّذ
  /// The bottom audit strip — creation/update with who and when.
  String get auditLabel {
    final parts = <String>[];
    if (createdOn != null || createdByName != null) {
      parts.add('الإنشاء في ${createdOn ?? '—'} بواسطة ${createdByName ?? '—'}');
    }
    if (updatedOn != null || updatedByName != null) {
      parts.add('التعديل في ${updatedOn ?? '—'} بواسطة ${updatedByName ?? '—'}');
    }
    return parts.isEmpty ? '' : parts.join('   ·   ');
  }

  /// هل الفاتورة موقوفة/ملغية/معلقة؟ تُعرض للقراءة ولا تُعتمد.
  /// Is the bill stopped/cancelled/pending? Read-only, never approved.
  bool get isBlocked => billsKinds == 2 || billsKinds == 3 || billsKinds == 4;

  String get kindLabel => switch (billsKinds) {
    1 => 'عادية',
    2 => 'موقفة',
    3 => 'ملغية',
    4 => 'معلقة',
    _ => 'غير محدد',
  };

  /// مرحلة الفاتورة مترجمة من جدول ORDSTATE (جديد / معتمد / تسليم للقص ...)
  /// Invoice workflow stage translated from ORDSTATE.
  String get orderStateLabel {
    final name = ordsName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return ordsid == 0 ? 'جديد' : 'معتمد';
  }

  /// حالة الطلب كما يطلبها فلتر الاعتماد — تجمع نوع الفاتورة وحالة الاعتماد
  /// The order state the approval filter asks for — bill kind plus approval state.
  String get approvalStatusLabel {
    if (billsKinds == 2) return 'موقفة';
    if (billsKinds == 3) return 'ملغية';
    if (billsKinds == 4) return 'معلقة';
    return ordsid == 0 ? 'غير معتمدة' : 'معتمدة';
  }

  String get classificationLabel => switch (billType) {
    1 => 'جاهز',
    2 => 'طلبات',
    _ => '—',
  };

  String get displayBillNo => manualBillNo == null
      ? '#$billNo'
      : '#$manualBillNo / $billNo';
}

/// قطعة (قماش) داخل فاتورة
/// One piece (fabric) inside an invoice.
class ProductionPiece {
  final int ohdid;
  final int ohid;
  final int billNo;
  final int year;
  final int seqNo1;
  final int seqNo;
  final int? sanfNo;
  final int? sanfDno;
  final String? clothName;
  final String? clothType;
  final int? color;
  final String? color2;
  final double? hinsh;
  final double? yards;
  final int qty;
  final int? shapeStyleNo;
  final String? styleName;
  final int ordsDid;
  final int? cutterNo;
  final String? cuttingDateIso;
  final String? cuttingDateTxt;
  final String? time;
  final bool gabzorHand;
  final double? gabzorHandAmt;
  final bool tatryzIn;
  final double? tatryzAmt;
  final String? fixedFlexed;
  final double? l1;
  final double? l5;
  final String? beneficiaryName;

  const ProductionPiece({
    required this.ohdid,
    required this.ohid,
    required this.billNo,
    required this.year,
    this.seqNo1 = 0,
    this.seqNo = 0,
    this.sanfNo,
    this.sanfDno,
    this.clothName,
    this.clothType,
    this.color,
    this.color2,
    this.hinsh,
    this.yards,
    this.qty = 1,
    this.shapeStyleNo,
    this.styleName,
    this.ordsDid = 0,
    this.cutterNo,
    this.cuttingDateIso,
    this.cuttingDateTxt,
    this.time,
    this.gabzorHand = false,
    this.gabzorHandAmt,
    this.tatryzIn = false,
    this.tatryzAmt,
    this.fixedFlexed,
    this.l1,
    this.l5,
    this.beneficiaryName,
  });

  factory ProductionPiece.fromJson(Map<String, dynamic> json) {
    return ProductionPiece(
      ohdid: _int(json['ohdid'] ?? json['OHDID']),
      ohid: _int(json['ohid'] ?? json['OHID']),
      billNo: _int(json['bill_no'] ?? json['BILL_NO']),
      year: _int(json['year'] ?? json['YEAR']),
      seqNo1: _int(json['seq_no1'] ?? json['SEQ_NO1']),
      seqNo: _int(json['seq_no'] ?? json['SEQ_NO']),
      sanfNo: _intOrNull(json['sanf_no'] ?? json['SANF_NO']),
      sanfDno: _intOrNull(json['sanf_dno'] ?? json['SANF_DNO']),
      clothName: _textOrNull(json['cloth_name'] ?? json['CLOTH_NAME']),
      clothType: _textOrNull(json['cloth_type'] ?? json['CLOTH_TYPE']),
      color: _intOrNull(json['cloths_color'] ?? json['CLOTHS_COLOR']),
      color2: _textOrNull(json['cloths_color2'] ?? json['CLOTHS_COLOR2']),
      hinsh: _double(json['consumed_cloth_qty_hinsh'] ?? json['CONSUMED_CLOTH_QTY_HINSH']),
      yards: _double(json['consumed_cloth_qty_yards'] ?? json['CONSUMED_CLOTH_QTY_YARDS']),
      qty: _int(json['qty'] ?? json['QTY'], fallback: 1),
      shapeStyleNo: _intOrNull(json['shape_style_no'] ?? json['SHAPE_STYLE_NO']),
      styleName: _textOrNull(json['style_name'] ?? json['STYLE_NAME']),
      ordsDid: _int(json['ordsdid'] ?? json['ORDSDID']),
      cutterNo: _intOrNull(json['cutter_no1'] ?? json['CUTTER_NO1']),
      cuttingDateIso: _textOrNull(json['cutting_date_iso'] ?? json['CUTTING_DATE_ISO']),
      cuttingDateTxt: _textOrNull(json['cutting_date_txt'] ?? json['CUTTING_DATE_TXT']),
      time: _textOrNull(json['time1'] ?? json['TIME1']),
      gabzorHand: _int(json['gabzor_hand'] ?? json['GABZOR_HAND']) == 1,
      gabzorHandAmt: _double(json['gabzor_hand_amt'] ?? json['GABZOR_HAND_AMT']),
      tatryzIn: _int(json['tatryz_in'] ?? json['TATRYZ_IN']) == 1,
      tatryzAmt: _double(json['tatryz_amt'] ?? json['TATRYZ_AMT']),
      fixedFlexed: _textOrNull(json['fixed_flexed'] ?? json['FIXED_FLEXED']),
      l1: _double(json['l1'] ?? json['L1']),
      l5: _double(json['l5'] ?? json['L5']),
      beneficiaryName: _textOrNull(json['beneficiary_name'] ?? json['BENEFICIARY_NAME']),
    );
  }

  String get colorLabel {
    if (color2 != null && color2!.trim().isNotEmpty) return color2!;
    if (color != null) return 'لون $color';
    return '—';
  }

  String get measurements {
    final parts = <String>[];
    if (l1 != null) parts.add('طول ${_num(l1!)}');
    if (l5 != null) parts.add('عرض ${_num(l5!)}');
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}

/// قصاص/خياط في شريط العاملين
/// A cutter/tailor row in the worker rail.
class ProductionWorker {
  final int no;
  final String name;
  final String? phone;
  final String? status;
  final int pieces;
  final int invoices;
  final int? oldestDays;

  const ProductionWorker({
    required this.no,
    required this.name,
    this.phone,
    this.status,
    this.pieces = 0,
    this.invoices = 0,
    this.oldestDays,
  });

  factory ProductionWorker.fromJson(Map<String, dynamic> json) {
    return ProductionWorker(
      no: _int(json['cutter_no'] ?? json['CUTTER_NO'] ?? json['no'] ?? json['NO']),
      name: _text(json['cutter_name'] ?? json['CUTTER_NAME'] ?? json['name'] ?? json['NAME']),
      phone: _textOrNull(json['cutter_phone1'] ?? json['CUTTER_PHONE1'] ?? json['phone']),
      status: _textOrNull(json['cutter_status'] ?? json['CUTTER_STATUS'] ?? json['status']),
      pieces: _int(json['pieces'] ?? json['PIECES']),
      invoices: _int(json['invoices'] ?? json['INVOICES']),
      oldestDays: _intOrNull(json['oldest_days'] ?? json['OLDEST_DAYS']),
    );
  }

  bool get isActive => status == null || status == '1';

  String get statusLabel => status == '1' ? 'نشط' : (status == null ? '—' : 'موقوف');
}

/// صفحة قائمة من الخادم
/// One list page from the server.
class ProductionPage<T> {
  final List<T> items;
  final int total;
  final int page;
  final int limit;
  final int pages;

  const ProductionPage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.pages = 0,
  });
}

/// نتيجة عملية كتابة
/// A write-operation result.
class ProductionActionResult {
  final int? documentNo;
  final int pieces;
  final int invoices;

  const ProductionActionResult({
    this.documentNo,
    this.pieces = 0,
    this.invoices = 0,
  });

  factory ProductionActionResult.fromJson(Map<String, dynamic> json) {
    return ProductionActionResult(
      documentNo: _intOrNull(json['document_no'] ?? json['DOCUMENT_NO']),
      pieces: _int(json['pieces'] ?? json['PIECES']),
      invoices: _int(json['invoices'] ?? json['INVOICES']),
    );
  }
}

/// صف في كشف تسليم القصاصين (CUTTING_TO_DET / CUTTING_TO_UN)
/// A row of the delivered-to-cutters reports (CUTTING_TO_DET / CUTTING_TO_UN).
class ProductionCutReportRow {
  final int ohdid;
  final int ohid;
  final int? cutterNo;
  final String cutterName;
  final String? deliveryDate;
  final String? billDate;
  final String? styleName;
  final int qty;
  final int? manualBillNo;
  final String? custName;
  final int? post;
  final String? statusName;
  final String? time;
  final double? calcCutter;

  const ProductionCutReportRow({
    required this.ohdid,
    required this.ohid,
    this.cutterNo,
    this.cutterName = '',
    this.deliveryDate,
    this.billDate,
    this.styleName,
    this.qty = 0,
    this.manualBillNo,
    this.custName,
    this.post,
    this.statusName,
    this.time,
    this.calcCutter,
  });

  factory ProductionCutReportRow.fromJson(Map<String, dynamic> json) {
    return ProductionCutReportRow(
      ohdid: _int(json['ohdid'] ?? json['OHDID']),
      ohid: _int(json['ohid'] ?? json['OHID']),
      cutterNo: _intOrNull(json['cutter_no1'] ?? json['CUTTER_NO1']),
      cutterName: _text(json['cutter_name'] ?? json['CUTTER_NAME']),
      deliveryDate: _textOrNull(json['ddate'] ?? json['DDATE']),
      billDate: _textOrNull(json['dat'] ?? json['DAT']),
      styleName: _textOrNull(json['style_name'] ?? json['STYLE_NAME']),
      qty: _int(json['qty'] ?? json['QTY']),
      manualBillNo: _intOrNull(json['manual_bill_no'] ?? json['MANUAL_BILL_NO']),
      custName: _textOrNull(json['cust_name'] ?? json['CUST_NAME']),
      post: _intOrNull(json['post'] ?? json['POST']),
      statusName: _textOrNull(json['ordstat_name'] ?? json['ORDSTAT_NAME']),
      time: _textOrNull(json['time1'] ?? json['TIME1']),
      calcCutter: _double(json['calc_cutter'] ?? json['CALC_CUTTER']),
    );
  }

  bool get isUnposted => post == 0;
}

/// صف في خلاص تسليم القصاصين حسب الموديل (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE)
/// A row of the quantities-per-model report (CUTTING_TO_QTY / CUTTING_TO_QTY_ONE).
class ProductionCutQtyRow {
  final int? cutterNo;
  final String cutterName;
  final String? date;
  final String? styleName;
  final int qty;

  const ProductionCutQtyRow({
    this.cutterNo,
    this.cutterName = '',
    this.date,
    this.styleName,
    this.qty = 0,
  });

  factory ProductionCutQtyRow.fromJson(Map<String, dynamic> json) {
    return ProductionCutQtyRow(
      cutterNo: _intOrNull(json['cutter_no'] ?? json['CUTTER_NO']),
      cutterName: _text(json['cutter_name'] ?? json['CUTTER_NAME']),
      date: _textOrNull(json['ddate'] ?? json['DDATE']),
      styleName: _textOrNull(json['style_name'] ?? json['STYLE_NAME']),
      qty: _int(json['sqty'] ?? json['SQTY'] ?? json['qty'] ?? json['QTY']),
    );
  }
}

/// صف في خلاص استلام قصاص واحد (CUTTING_FROM_QTY_ONE)
/// A row of the one-cutter receipt summary (CUTTING_FROM_QTY_ONE).
/// الشق D=1 رصيد مرحّل من ما قبل الفترة، والشق D=2 حركات الفترة نفسها.
/// Branch D=1 is the carry-forward from before the range, D=2 the in-range movements.
class ProductionCutQtyOneRow {
  final bool isCarry;
  final int? cutterNo;
  final String cutterName;
  final String? date;
  final int pal;
  final String? styleName;
  final int qty;
  final int posted;
  final int un;
  final String? accNo;

  const ProductionCutQtyOneRow({
    this.isCarry = false,
    this.cutterNo,
    this.cutterName = '',
    this.date,
    this.pal = 0,
    this.styleName,
    this.qty = 0,
    this.posted = 0,
    this.un = 0,
    this.accNo,
  });

  factory ProductionCutQtyOneRow.fromJson(Map<String, dynamic> json) {
    return ProductionCutQtyOneRow(
      isCarry: _int(json['d'] ?? json['D']) == 1,
      cutterNo: _intOrNull(json['cutter_no'] ?? json['CUTTER_NO']),
      cutterName: _text(json['cutter_name'] ?? json['CUTTER_NAME']),
      date: _textOrNull(json['ddate'] ?? json['DDATE']),
      pal: _int(json['pal'] ?? json['PAL']),
      styleName: _textOrNull(json['style_name'] ?? json['STYLE_NAME']),
      qty: _int(json['sqty'] ?? json['SQTY']),
      posted: _int(json['posted'] ?? json['POSTED']),
      un: _int(json['un'] ?? json['UN']),
      accNo: _textOrNull(json['acc_no'] ?? json['ACC_NO']),
    );
  }
}

/// قماش موزَّع على قصاص — قطع المحطة 2 مع حالة إلغاء التسليم
/// A fabric distributed to one cutter — a station-2 piece with the delivery-cancel state.
class ProductionDistributedFabric {
  final int ohdid;
  final int ohid;
  final int? billNo;
  final int? year;
  final int? seqNo1;
  final int? seqNo;
  final String? styleName;
  final String? clothName;
  final String? color;
  final double? hinsh;
  final double? yards;
  final int qty;
  final int? manualBillNo;
  final String? custName;
  final String? beneficiaryName;
  final String? dateTxt;
  final String? dateIso;
  final String? deliveredTxt;
  final String? deliveredIso;
  final bool cancelled;
  final String? cancelNote;
  final String? cancelDate;
  final double? l1;
  final double? l5;
  final int? billsKinds;
  final int? groupNo;
  /// مجموعة حساب العميل المالية من `CHART_ACC.GROUP_ID`، وليست `SALES_BILL.GROUP_NO`.
  /// The customer's financial account group from `CHART_ACC.GROUP_ID`, not `SALES_BILL.GROUP_NO`.
  final int? customerGroupId;
  final bool urgent;

  const ProductionDistributedFabric({
    required this.ohdid,
    required this.ohid,
    this.billNo,
    this.year,
    this.seqNo1,
    this.seqNo,
    this.styleName,
    this.clothName,
    this.color,
    this.hinsh,
    this.yards,
    this.qty = 0,
    this.manualBillNo,
    this.custName,
    this.beneficiaryName,
    this.dateTxt,
    this.dateIso,
    this.deliveredTxt,
    this.deliveredIso,
    this.cancelled = false,
    this.cancelNote,
    this.cancelDate,
    this.l1,
    this.l5,
    this.billsKinds,
    this.groupNo,
    this.customerGroupId,
    this.urgent = false,
  });

  factory ProductionDistributedFabric.fromJson(Map<String, dynamic> json) {
    return ProductionDistributedFabric(
      ohdid: _int(json['ohdid'] ?? json['OHDID']),
      ohid: _int(json['ohid'] ?? json['OHID']),
      billNo: _intOrNull(json['bill_no'] ?? json['BILL_NO']),
      year: _intOrNull(json['year'] ?? json['YEAR']),
      seqNo1: _intOrNull(json['seq_no1'] ?? json['SEQ_NO1']),
      seqNo: _intOrNull(json['seq_no'] ?? json['SEQ_NO']),
      styleName: _textOrNull(json['style_name'] ?? json['STYLE_NAME']),
      clothName: _textOrNull(json['cloth_name'] ?? json['CLOTH_NAME']),
      color: _textOrNull(json['cloths_color'] ?? json['CLOTHS_COLOR']),
      hinsh: _double(json['hinsh'] ?? json['HINSH']),
      yards: _double(json['yards'] ?? json['YARDS']),
      qty: _int(json['qty'] ?? json['QTY']),
      manualBillNo: _intOrNull(json['manual_bill_no'] ?? json['MANUAL_BILL_NO']),
      custName: _textOrNull(json['cust_name'] ?? json['CUST_NAME']),
      beneficiaryName: _textOrNull(
        json['beneficiary_name'] ?? json['BENEFICIARY_NAME'],
      ),
      dateTxt: _textOrNull(json['dat_txt'] ?? json['DAT_TXT']),
      dateIso: _textOrNull(json['dat_iso'] ?? json['DAT_ISO']),
      deliveredTxt: _textOrNull(json['delivered_txt'] ?? json['DELIVERED_TXT']),
      deliveredIso: _textOrNull(json['delivered_iso'] ?? json['DELIVERED_ISO']),
      l1: _double(json['l1'] ?? json['L1']),
      l5: _double(json['l5'] ?? json['L5']),
      billsKinds: _intOrNull(json['bills_kinds'] ?? json['BILLS_KINDS']),
      groupNo: _intOrNull(json['group_no'] ?? json['GROUP_NO']),
      customerGroupId: _intOrNull(
        json['customer_group_id'] ?? json['CUSTOMER_GROUP_ID'],
      ),
      urgent: _int(json['urgent'] ?? json['URGENT']) == 1,
      cancelled: _int(json['cancel'] ?? json['CANCEL']) == 1,
      cancelNote: _textOrNull(json['cancel_note'] ?? json['CANCEL_NOTE']),
      cancelDate: _textOrNull(json['cancel_date_txt'] ?? json['CANCEL_DATE_TXT']),
    );
  }

  /// سبب الإلغاء المعروض — يُدمج مع تاريخ الإلغاء إن وُجد
  /// The displayed cancel reason — merged with the cancel date when present.
  String get cancelLabel {
    if (!cancelled) return '';
    final note = (cancelNote == null || cancelNote!.trim().isEmpty) ? 'بدون سبب' : cancelNote!;
    return cancelDate == null ? note : '$note ($cancelDate)';
  }
}

/// خطأ واجهة الإنتاج مع رمز HTTP ورسالة الخادم
/// A production API error carrying the HTTP status and the server message.
class ProductionApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;

  const ProductionApiException(this.message, {this.statusCode, this.data});

  @override
  String toString() => message;
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

int? _intOrNull(dynamic value) {
  if (value == null || value == '') return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double? _double(dynamic value) {
  if (value == null || value == '') return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

String _text(dynamic value) =>
    ArabicEncodingUtils.fix(value?.toString().trim() ?? '');

String? _textOrNull(dynamic value) {
  final text = _text(value);
  return text.isEmpty ? null : text;
}

String _num(double value) {
  final rounded = value.roundToDouble();
  return rounded == value ? rounded.toInt().toString() : value.toString();
}
