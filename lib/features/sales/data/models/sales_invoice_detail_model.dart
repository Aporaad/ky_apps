import 'sales_invoice_summary_model.dart';
import 'sales_parse.dart';

/// سطر صنف واحد داخل فاتورة المبيعات (من SALES_DETAILES + اسم الصنف من SANFS).
/// One item line inside a sales invoice (SALES_DETAILES joined to its SANFS name).
class SalesInvoiceLine {
  final int? seq;
  final int? sanfNo;
  final String? sanfName;
  final double? qty;
  final double? cap;
  final double? pcs;
  final double? price;
  final double? discountRate;
  final double? discount;
  final double? bouns;
  final double? total;
  final String? category;
  final String? remarks;

  const SalesInvoiceLine({
    this.seq,
    this.sanfNo,
    this.sanfName,
    this.qty,
    this.cap,
    this.pcs,
    this.price,
    this.discountRate,
    this.discount,
    this.bouns,
    this.total,
    this.category,
    this.remarks,
  });

  factory SalesInvoiceLine.fromJson(Map<String, dynamic> json) {
    return SalesInvoiceLine(
      seq: salesInt(json, 'seq'),
      sanfNo: salesInt(json, 'sanf_no'),
      sanfName: salesText(json, 'sanf_name'),
      qty: salesDouble(json, 'qty'),
      cap: salesDouble(json, 'cap'),
      pcs: salesDouble(json, 'pcs'),
      price: salesDouble(json, 'price'),
      discountRate: salesDouble(json, 'discount_rate'),
      discount: salesDouble(json, 'discount'),
      bouns: salesDouble(json, 'bouns'),
      total: salesDouble(json, 'total'),
      category: salesText(json, 'category'),
      remarks: salesText(json, 'remarks'),
    );
  }

  String get name => sanfName ?? '—';

  String get qtyLabel => salesNumber(qty);

  String get priceLabel => salesNumber(price);

  String get totalLabel => salesNumber(total);
}

/// فاتورة مبيعات كاملة: الرأس + سطور الأصناف.
/// A full sales invoice: the header plus its item lines.
///
/// الحقول المالية كلها اختيارية القراءة؛ المتبقي = NET − AMOUNT_PAID، ويحسبه الخادم.
/// NET is never presented as a balance; remaining is NET − AMOUNT_PAID, computed server-side.
class SalesInvoiceDetail {
  final int billNo;
  final int year;
  final int? manualBillNo;
  final int? billType;
  final int? billsKinds;
  final String? date;
  final String? handingDate;
  final int? custNo;
  final String custName;
  final String? telNo1;
  final String? telNo2;
  final String? address;
  final String? beneficiaryName;
  final String? voucherNo;
  final String? transferToAccName;
  final String? createdByName;
  final String? paymentMethod;
  final String? note;
  final int? storeNo;
  final int? branchNo;
  final int? curNo;
  final String? curName;
  final int? itemsCount;
  final double? total;
  final double? discount;
  final double? disRate;
  final double? net;
  final double? amountPaid;
  final double? remaining;
  final SalesPaymentStatus? paymentStatus;
  final int? handingDone;
  final List<SalesInvoiceLine> lines;

  const SalesInvoiceDetail({
    required this.billNo,
    required this.year,
    this.manualBillNo,
    this.billType,
    this.billsKinds,
    this.date,
    this.handingDate,
    this.custNo,
    this.custName = '',
    this.telNo1,
    this.telNo2,
    this.address,
    this.beneficiaryName,
    this.voucherNo,
    this.transferToAccName,
    this.createdByName,
    this.paymentMethod,
    this.note,
    this.storeNo,
    this.branchNo,
    this.curNo,
    this.curName,
    this.itemsCount,
    this.total,
    this.discount,
    this.disRate,
    this.net,
    this.amountPaid,
    this.remaining,
    this.paymentStatus,
    this.handingDone,
    this.lines = const [],
  });

  factory SalesInvoiceDetail.fromJson(Map<String, dynamic> json) {
    return SalesInvoiceDetail(
      billNo: salesInt(json, 'bill_no') ?? 0,
      year: salesInt(json, 'year') ?? 0,
      manualBillNo: salesInt(json, 'manual_bill_no'),
      billType: salesInt(json, 'bill_type'),
      billsKinds: salesInt(json, 'bills_kinds'),
      date: salesPlainText(json, 'date'),
      handingDate: salesPlainText(json, 'handing_date'),
      custNo: salesInt(json, 'cust_no'),
      custName: salesText(json, 'cust_name') ?? '',
      telNo1: salesPlainText(json, 'tel_no1'),
      telNo2: salesPlainText(json, 'tel_no2'),
      address: salesText(json, 'address'),
      beneficiaryName: salesText(json, 'beneficiary_name'),
      voucherNo: salesPlainText(json, 'voucher_no'),
      transferToAccName: salesText(json, 'transfer_to_acc_name'),
      createdByName: salesText(json, 'created_by_name'),
      paymentMethod: salesText(json, 'payment_method'),
      note: salesText(json, 'note'),
      storeNo: salesInt(json, 'store_no'),
      branchNo: salesInt(json, 'branch_no'),
      curNo: salesInt(json, 'cur_no'),
      curName: salesText(json, 'cur_name'),
      itemsCount: salesInt(json, 'items_count'),
      total: salesDouble(json, 'total'),
      discount: salesDouble(json, 'discount'),
      disRate: salesDouble(json, 'dis_rate'),
      net: salesDouble(json, 'net'),
      amountPaid: salesDouble(json, 'amount_paid'),
      remaining: salesDouble(json, 'remaining'),
      paymentStatus: SalesPaymentStatus.fromKey(
        salesPlainText(json, 'payment_status'),
      ),
      handingDone: salesInt(json, 'handing_done'),
      lines: (json['details'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SalesInvoiceLine.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  SalesBillKey get key => SalesBillKey(billNo: billNo, year: year);

  String get referenceLabel => '$billNo / $year';

  /// نوع الفاتورة بلغة المُدخل: «نقدية» للنوع 1 و«آجلة» للنوع 2.
  /// The bill type in the clerk's vocabulary: 'نقدية' for 1, 'آجلة' for 2.
  String? get billTypeLabel => switch (billType) {
    1 => 'نقدية',
    2 => 'آجلة',
    _ => null,
  };

  String get currencyLabel => curName ?? 'ر.ي';

  /// ملخّص قابل للتلخيص في سطر واحد تحت العنوان.
  /// A one-line subtitle for the app bar.
  String get subtitle =>
      salesJoin([custName.isEmpty ? null : custName, date], separator: ' · ');
}
