import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_form_models.dart';
import '../../data/models/sales_invoice_detail_model.dart';
import '../../data/models/sales_parse.dart';
import '../../data/repositories/sales_repository.dart';
import '../providers/sales_providers.dart';
import '../widgets/sales_form_widgets.dart';

/// نموذج إنشاء/تعديل فاتورة مبيعات — رأس ثم سطور ثم مجاميع، والكتابة بعد تحقق كامل.
/// The create/edit form of a sales invoice — header, lines, totals, then the write.
///
/// ── ترتيب الشاشة يتبع ورقة الفاتورة المطبوعة: النوع والتاريخ أعلى، ثم المخزن والعميل، ثم
///    السطور، ثم الخصم والمجاميع — فلا يبحث المُدخل عن خانة في غير موضعها.
/// ── The order follows the printed invoice: type and date first, then store and customer, then
///    the lines, then the discount and totals — the entry clerk never hunts for a box.
///
/// ── المجاميع المعروضة هنا تقديرية للمستخدم فقط؛ الخادم يعيد حسابها ويُرحّل القيد بها.
/// ── The totals shown here are a user-facing estimate only; the server recomputes them and
///    posts the journal entry with its own numbers.
class SalesInvoiceFormScreen extends ConsumerStatefulWidget {
  const SalesInvoiceFormScreen({super.key, this.initial});

  /// الفاتورة المحمَّلة عند التعديل؛ `null` يعني إنشاء جديدة.
  /// The loaded invoice while editing; `null` means a new one.
  final SalesInvoiceDetail? initial;

  @override
  ConsumerState<SalesInvoiceFormScreen> createState() =>
      _SalesInvoiceFormScreenState();
}

class _SalesInvoiceFormScreenState
    extends ConsumerState<SalesInvoiceFormScreen> {
  final TextEditingController _paymentMethod = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _extraDiscount = TextEditingController(text: '0');
  final TextEditingController _paid = TextEditingController(text: '0');
  final CancelToken _cancel = CancelToken();

  SalesReference _reference = const SalesReference();
  List<SalesDraftLine> _lines = [];
  SalesCustomerOption? _customer;

  int _billType = 1;
  DateTime _date = DateTime.now();
  int? _storeNo;
  int? _branchNo;
  int _curNo = 1;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.initial != null;

  bool get _isCredit => _billType == 2;

  SalesDraftTotals get _totals =>
      SalesDraftTotals.of(_lines, extra: double.tryParse(_extraDiscount.text) ?? 0);

  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrap);
  }

  @override
  void dispose() {
    _cancel.cancel();
    _paymentMethod.dispose();
    _note.dispose();
    _extraDiscount.dispose();
    _paid.dispose();
    super.dispose();
  }

  /// تحميل المراجع ثم تعبئة الحقول من الفاتورة القائمة عند التعديل.
  /// Load the references, then fill the fields from the loaded invoice while editing.
  Future<void> _bootstrap() async {
    try {
      final reference = await ref
          .read(salesRepositoryProvider)
          .fetchReference(cancelToken: _cancel);

      if (!mounted) return;

      setState(() {
        _reference = reference;
        _storeNo = reference.stores.isEmpty ? null : reference.stores.first.storeNo;
        _curNo = reference.currencies.isEmpty
            ? 1
            : reference.currencies.first.curNo;
        _loading = false;
      });

      final initial = widget.initial;
      if (initial != null) _applyInitial(initial);
    } on SalesException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.displayMessage;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() {
        _loading = false;
        _error = 'تعذّر جلب مراجع النموذج';
      });
    }
  }

  void _applyInitial(SalesInvoiceDetail initial) {
    final date = DateTime.tryParse(initial.date ?? '');

    final lines = initial.lines
        .map(
          (l) => SalesDraftLine.fromInvoiceLine(
            sanfNo: l.sanfNo ?? 0,
            name: l.name,
            qty: l.qty,
            price: l.price,
            discountRate: l.discountRate,
            cap: l.cap,
            remarks: l.remarks,
          ),
        )
        .where((l) => l.sanfNo > 0)
        .toList();

    final lineDiscount =
        lines.fold<double>(0, (sum, line) => sum + line.discount);
    final extra = (initial.discount ?? 0) - lineDiscount;

    setState(() {
      _billType = initial.billType ?? 1;
      _date = date ?? _date;
      _storeNo = initial.storeNo ?? _storeNo;
      _branchNo = initial.branchNo ?? _branchNo;
      _curNo = initial.curNo ?? _curNo;
      _lines = lines;
      _extraDiscount.text = extra > 0 ? extra.toStringAsFixed(2) : '0';
      _paid.text = (initial.amountPaid ?? 0).toStringAsFixed(0);
      _paymentMethod.text = initial.paymentMethod ?? '';
      _note.text = initial.note ?? '';
      _customer = (initial.custNo ?? 0) > 0
          ? SalesCustomerOption(
              custNo: initial.custNo!,
              custName: initial.custName,
              accNo: null,
              telNo1: initial.telNo1,
              address: initial.address,
            )
          : null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
      helpText: 'تاريخ الفاتورة',
    );

    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickStore() async {
    final store = await showModalBottomSheet<SalesStoreOption>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 10),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'المخزن',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
            ..._reference.stores.map(
              (s) => ListTile(
                dense: true,
                selected: s.storeNo == _storeNo,
                title: Text(s.label, style: const TextStyle(fontSize: 13)),
                subtitle: s.invAccNo == null
                    ? null
                    : Text(
                        'حساب المخزون ${s.invAccNo}',
                        style: const TextStyle(fontSize: 11),
                      ),
                onTap: () => Navigator.pop(sheetContext, s),
              ),
            ),
          ],
        ),
      ),
    );

    if (store != null && mounted) setState(() => _storeNo = store.storeNo);
  }

  Future<void> _pickCustomer() async {
    final customer = await showSalesLookup<SalesCustomerOption>(
      context: context,
      title: 'اختيار عميل',
      hint: 'اسم العميل أو رقمه',
      loader: (query, token) => ref
          .read(salesRepositoryProvider)
          .searchCustomers(query, cancelToken: token),
      labelOf: (c) => c.label,
      subtitleOf: (c) => salesJoin([c.telNo1, c.address]),
    );

    if (customer != null && mounted) setState(() => _customer = customer);
  }

  Future<void> _addItem() async {
    if (_lines.length >= _reference.maxLines) {
      _snack('وصلت للحد الأقصى لسطور الفاتورة (${_reference.maxLines})');
      return;
    }

    final item = await showSalesLookup<SalesItemOption>(
      context: context,
      title: 'إضافة صنف',
      hint: 'اسم الصنف أو رقمه',
      loader: (query, token) =>
          ref.read(salesRepositoryProvider).searchItems(query, cancelToken: token),
      labelOf: (i) => i.label,
      subtitleOf: (i) => salesJoin([
        i.sanfNo.toString(),
        i.price == null ? null : 'السعر ${salesNumber(i.price)}',
      ]),
    );

    if (item == null || !mounted) return;

    setState(() {
      _lines = [..._lines, SalesDraftLine.fromItem(item)];
    });
  }

  void _updateLine(int index, SalesDraftLine line) {
    setState(() {
      final next = [..._lines];
      next[index] = line;
      _lines = next;
    });
  }

  void _removeLine(int index) {
    setState(() {
      final next = [..._lines]..removeAt(index);
      _lines = next;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// التحقق المحلي قبل الإرسال — نفس قواعد الخادم لكنها تُبلَّغ فوراً بلا رحلة شبكة.
  /// Local validation before sending — the server's rules, reported instantly without a round-trip.
  String? _validate() {
    if (_storeNo == null) return 'اختر المخزن';
    if (_lines.isEmpty) return 'أضف سطراً واحداً على الأقل';
    if (_lines.any((l) => l.qty <= 0)) return 'كل سطر يحتاج كمية أكبر من صفر';
    if (_lines.any((l) => l.price < 0)) return 'السعر لا يكون سالباً';
    if (_lines.any((l) => l.discountRate < 0 || l.discountRate > 100)) {
      return 'نسبة الخصم بين 0 و100';
    }
    if (_isCredit && _customer == null) return 'الفاتورة الآجلة تحتاج عميلاً';
    if (_totals.net <= 0) return 'صافي الفاتورة يجب أن يكون أكبر من صفر';
    return null;
  }

  Future<void> _save() async {
    final invalid = _validate();

    if (invalid != null) {
      _snack(invalid);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final payload = SalesWritePayload(
      billType: _billType,
      date: _date,
      storeNo: _storeNo!,
      branchNo: _branchNo,
      custNo: _customer?.custNo,
      custName: _customer?.custName,
      telNo1: _customer?.telNo1,
      address: _customer?.address,
      accNo: null,
      accNo1: null,
      curNo: _curNo,
      curPrice: 1,
      discount: double.tryParse(_extraDiscount.text) ?? 0,
      amountPaid: _isCredit ? double.tryParse(_paid.text) ?? 0 : null,
      paymentMethod: _paymentMethod.text,
      note: _note.text,
      lines: _lines,
    );

    try {
      final repository = ref.read(salesRepositoryProvider);
      final result = _isEdit
          ? await repository.updateInvoice(
              widget.initial!.billNo,
              widget.initial!.year,
              payload,
            )
          : await repository.createInvoice(payload);

      if (!mounted) return;

      // تحديث القائمة بلا رحلة إضافية: الشاشة السابقة تعيد التحميل عند النجاح.
      // Refresh the list without an extra trip: the previous screen reloads on success.
      ref.read(salesInvoicesListProvider.notifier).refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'تم تعديل الفاتورة ${result.number}/${result.year}'
                : 'تم إنشاء الفاتورة ${result.number}/${result.year} وقيدها ${result.entryNo ?? '—'}',
          ),
        ),
      );

      Navigator.pop(context, true);
    } on SalesException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(e.firstFieldError ?? e.displayMessage);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _saving = false);
      _snack('تعذّر حفظ الفاتورة — تحقّق من الاتصال');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 22),
          onPressed: _saving ? null : () => Navigator.pop(context),
        ),
        title: Text(
          _isEdit ? 'تعديل فاتورة مبيعات' : 'فاتورة مبيعات جديدة',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: _saving || _loading ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded, size: 18),
            label: Text(_isEdit ? 'تحديث' : 'حفظ'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                  children: [
                    _headerCard(),
                    const SizedBox(height: 10),
                    _linesCard(),
                    const SizedBox(height: 10),
                    _totalsCard(),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                        label: Text(_isEdit ? 'حفظ التعديلات' : 'حفظ الفاتورة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _headerCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('نقدي')),
                    ButtonSegment(value: 2, label: Text('آجل')),
                  ],
                  selected: {_billType},
                  onSelectionChanged: _saving
                      ? null
                      : (values) => setState(() => _billType = values.first),
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    textStyle: WidgetStateProperty.all(
                      const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickDate,
                icon: const Icon(Icons.event_rounded, size: 16),
                label: Text(
                  salesFormatDate(_date),
                  style: const TextStyle(fontSize: 11.5),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SalesPickField(
            label: 'المخزن',
            value: _reference.stores
                .where((s) => s.storeNo == _storeNo)
                .map((s) => s.label)
                .fold<String?>(null, (a, b) => a ?? b),
            icon: Icons.warehouse_outlined,
            enabled: !_saving,
            onTap: _pickStore,
          ),
          const SizedBox(height: 8),
          SalesPickField(
            label: 'العميل',
            value: _customer?.label,
            icon: Icons.person_outline_rounded,
            enabled: !_saving,
            onTap: _pickCustomer,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: salesFormField(
                  label: 'طريقة السداد',
                  controller: _paymentMethod,
                  enabled: !_saving,
                  hint: 'نقداً / شبكة / حوالة',
                ),
              ),
              if (_isCredit) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: salesFormField(
                    label: 'المدفوع الآن',
                    controller: _paid,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          salesFormField(
            label: 'البيان',
            controller: _note,
            enabled: !_saving,
            maxLines: 2,
            hint: 'يظهر في سند القيد وورقة الفاتورة',
          ),
        ],
      ),
    );
  }

  Widget _linesCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.list_alt_rounded, size: 17, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'الأصناف (${_lines.length})',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _saving ? null : _addItem,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('إضافة صنف', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          if (_lines.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'لا سطور بعد — أضف صنفاً للبدء',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            )
          else
            ...List.generate(
              _lines.length,
              (index) => SalesLineRow(
                key: ValueKey('$_billType-${_lines[index].sanfNo}-$index'),
                line: _lines[index],
                index: index,
                enabled: !_saving,
                onChanged: (line) => _updateLine(index, line),
                onRemove: () => _removeLine(index),
              ),
            ),
        ],
      ),
    );
  }

  Widget _totalsCard() {
    final totals = _totals;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _totalRow('الإجمالي', totals.totalLabel, bold: false),
              ),
              Expanded(
                child: _totalRow('الخصم', totals.discountLabel, bold: false),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: salesFormField(
                  label: 'خصم إضافي على الفاتورة',
                  controller: _extraDiscount,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _totalRow('الصافي', totals.netLabel, bold: true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value, {required bool bold}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 17 : 13.5,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: bold ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
