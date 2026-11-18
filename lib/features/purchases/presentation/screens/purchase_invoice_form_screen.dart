import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/purchase_form_models.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/models/purchase_supplier_models.dart';
import '../../data/repositories/purchases_repository.dart';
import '../providers/purchases_providers.dart';
import '../providers/suppliers_providers.dart';
import '../widgets/purchase_ui.dart';

/// نموذج فاتورة مشتريات — إنشاء وتعديل
/// The purchase invoice form — create and edit.
///
/// العملة لا تُدخل: تُشتق من رقم الحساب الدائن (الخانة الرابعة)، فلا يُقبل من المستخدم ما
/// يستنتجه الخادم أصلاً. السعر وحده قابل للتعديل عند العملة الأجنبية.
/// The currency is never entered: it derives from the paying account number, so the form does not
/// ask for what the server already derives. Only the FX rate is editable on foreign currency.
class PurchaseInvoiceFormScreen extends ConsumerStatefulWidget {
  const PurchaseInvoiceFormScreen({super.key, this.billNo, this.year});

  final int? billNo;
  final int? year;

  bool get isEdit => billNo != null && year != null;

  @override
  ConsumerState<PurchaseInvoiceFormScreen> createState() =>
      _PurchaseInvoiceFormScreenState();
}

class _PurchaseInvoiceFormScreenState
    extends ConsumerState<PurchaseInvoiceFormScreen> {
  final _provBill = TextEditingController();
  final _rate = TextEditingController(text: '1');
  final _discount = TextEditingController(text: '0');
  final _details = TextEditingController();

  final List<PurchaseDraftLine> _lines = [];

  int _type = 1;
  int? _storeNo;
  SupplierOption? _supplier;
  PurchaseCashAccount? _cashAccount;
  DateTime _date = DateTime.now();
  bool _saving = false;
  bool _bootstrapped = false;

  @override
  void dispose() {
    _provBill.dispose();
    _rate.dispose();
    _discount.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reference = ref.watch(purchaseReferenceProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'تعديل فاتورة مشتريات' : 'فاتورة مشتريات جديدة'),
      ),
      body: reference.when(
        loading: () => PurchaseUi.loading(context),
        error: (error, _) => PurchaseUi.error(
          error.toString(),
          () => ref.invalidate(purchaseReferenceProvider),
        ),
        data: (ref0) {
          _bootstrap(ref0);

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _headerCard(ref0),
              const SizedBox(height: 12),
              _linesCard(),
              const SizedBox(height: 12),
              _totalsCard(ref0),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : () => _save(ref0),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: Text(widget.isEdit ? 'حفظ التعديل' : 'حفظ الفاتورة'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }

  // ── الهيئة ──────────────────────────────────────────────

  Widget _headerCard(PurchaseReference reference) {
    final stores = widget.isEdit ? reference.stores : reference.stockStores;

    return Container(
      padding: PurchaseUi.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('بيانات الفاتورة', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: _type,
            decoration: const InputDecoration(labelText: 'نوع السداد', isDense: true),
            items: const [
              DropdownMenuItem(value: 1, child: Text('نقدي')),
              DropdownMenuItem(value: 2, child: Text('آجل')),
            ],
            onChanged: (value) {
              setState(() {
                _type = value ?? 1;
                _supplier = null;
                _cashAccount = null;
              });
            },
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            value: _storeNo,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المخزن', isDense: true),
            items: [
              for (final store in stores)
                DropdownMenuItem(
                  value: store.storeNo,
                  child: Text(
                    store.isStock ? store.name : '${store.name} (غير مخزوني)',
                    softWrap: true,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _storeNo = value),
          ),
          const SizedBox(height: 8),
          _dateField(),
          const SizedBox(height: 8),
          if (_type == 2) _supplierField() else _cashField(),
          const SizedBox(height: 8),
          if (_curNo(reference) != 1)
            TextField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'سعر الصرف لعملة ${_currencyName(reference, _curNo(reference))}',
                isDense: true,
                helperText: 'مقترح: ${purchaseNumber(reference.currency(_curNo(reference))?.price ?? 1)}',
              ),
              onChanged: (_) => setState(() {}),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _provBill,
            decoration: const InputDecoration(
              labelText: 'رقم فاتورة المورد (اختياري)',
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'خصم رأسي إضافي',
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
            maxLines: 2,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'البيان (يُترك فارغاً للبيان التلقائي)',
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _date,
          firstDate: DateTime(2015),
          lastDate: DateTime.now(),
        );

        if (picked != null) setState(() => _date = picked);
      },
      child: InputDecorator(
        decoration: const InputDecoration(labelText: 'التاريخ', isDense: true),
        child: Text(purchaseFormatDate(_date)),
      ),
    );
  }

  Widget _supplierField() {
    final options = ref.watch(supplierOptionsProvider(''));

    return options.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (error, _) => Text(
        'تعذّر تحميل الموردين: $error',
        style: const TextStyle(fontSize: 11.5, color: AppColors.error),
      ),
      data: (suppliers) => DropdownButtonFormField<int>(
        value: _supplier?.provNo,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'المورد', isDense: true),
        items: [
          for (final supplier in suppliers)
            DropdownMenuItem(
              value: supplier.provNo,
              child: Text(
                '${supplier.name} · حساب ${supplier.accNo ?? "—"}',
                softWrap: true,
              ),
            ),
        ],
        onChanged: (value) {
          setState(() {
            _supplier = suppliers.where((s) => s.provNo == value).firstOrNull;
          });
        },
      ),
    );
  }

  Widget _cashField() {
    final cash = ref.watch(purchaseCashAccountsProvider);

    return cash.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (error, _) => Text(
        'تعذّر تحميل حسابات الدفع: $error',
        style: const TextStyle(fontSize: 11.5, color: AppColors.error),
      ),
      data: (accounts) => DropdownButtonFormField<int>(
        value: _cashAccount?.accNo,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'حساب الدفع (صندوق/بنك)',
          isDense: true,
        ),
        items: [
          for (final account in accounts)
            DropdownMenuItem(
              value: account.accNo,
              child: Text('${account.name} · عملة ${account.curNo}', softWrap: true),
            ),
        ],
        onChanged: (value) {
          setState(() {
            _cashAccount = accounts.where((a) => a.accNo == value).firstOrNull;
          });
        },
      ),
    );
  }

  Widget _linesCard() {
    return Container(
      padding: PurchaseUi.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'السطور (${_lines.length})',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addLine,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('إضافة سطر'),
              ),
            ],
          ),
          if (_lines.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'لا سطور بعد — أضف سطراً واحداً على الأقل. الصنف الفرعي إلزامي في المشتريات.',
                softWrap: true,
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
          for (var index = 0; index < _lines.length; index++)
            _lineTile(index),
        ],
      ),
    );
  }

  Widget _lineTile(int index) {
    final line = _lines[index];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.sanfName,
                  softWrap: true,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                Text(
                  '${line.subName} · ${purchaseNumber(line.qty)} × ${purchaseNumber(line.price)}',
                  softWrap: true,
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          PurchaseUi.totalPill('الإجمالي', purchaseNumber(line.total)),
          IconButton(
            tooltip: 'تعديل',
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () => _editLine(index),
          ),
          IconButton(
            tooltip: 'حذف',
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.error),
            onPressed: () => setState(() => _lines.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _totalsCard(PurchaseReference reference) {
    final totals = PurchaseDraftTotals.of(
      _lines,
      extraDiscount: _extraDiscount,
      rate: _effectiveRate(reference),
    );

    return Container(
      padding: PurchaseUi.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          PurchaseUi.totalPill('الإجمالي', purchaseNumber(totals.total)),
          PurchaseUi.totalPill('الخصم', purchaseNumber(totals.discount)),
          PurchaseUi.totalPill('الصافي', purchaseNumber(totals.net)),
          PurchaseUi.totalPill('معادل الريال', purchaseNumber(totals.netBase), color: AppColors.success),
        ],
      ),
    );
  }

  // ── السطور ──────────────────────────────────────────────

  Future<void> _addLine() async {
    final line = await showDialog<PurchaseDraftLine>(
      context: context,
      builder: (_) => const _LineDialog(),
    );

    if (line != null) setState(() => _lines.add(line));
  }

  Future<void> _editLine(int index) async {
    final existing = _lines[index];
    final line = await showDialog<PurchaseDraftLine>(
      context: context,
      builder: (_) => _LineDialog(existing: existing),
    );

    if (line != null) setState(() => _lines[index] = line);
  }

  // ── الحفظ ───────────────────────────────────────────────

  Future<void> _save(PurchaseReference reference) async {
    final storeNo = _storeNo;
    final partyAcc = _type == 2 ? _supplier?.accNo : _cashAccount?.accNo;

    if (storeNo == null) return _toast('اختر المخزن');
    if (partyAcc == null) {
      return _toast(_type == 2 ? 'اختر المورد (له حساب مالي)' : 'اختر حساب الدفع');
    }
    if (_lines.isEmpty) return _toast('أضف سطراً واحداً على الأقل');

    setState(() => _saving = true);

    final payload = PurchaseInvoicePayload(
      billType: _type,
      date: purchaseIsoDate(_date),
      storeNo: storeNo,
      branchNo: reference.defaultBranch,
      provNo: _type == 2 ? _supplier?.provNo : null,
      provName: _type == 2 ? _supplier?.name : null,
      provBill: _provBill.text.trim().isEmpty ? null : _provBill.text.trim(),
      accNo1: partyAcc,
      accNo: null,
      curPrice: _curNo(reference) == 1 ? null : _effectiveRate(reference),
      discount: _extraDiscount,
      details: _details.text.trim().isEmpty ? null : _details.text.trim(),
      manualBillNo: null,
      lines: _lines,
    );

    try {
      final repo = ref.read(purchasesRepositoryProvider);

      if (widget.isEdit) {
        await repo.updateInvoice(widget.billNo!, widget.year!, payload);
      } else {
        await repo.createInvoice(payload);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on PurchasesException catch (e) {
      _toast(e.firstFieldError ?? e.displayMessage);
    } catch (_) {
      _toast('تعذّر حفظ الفاتورة');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── مشتقات ──────────────────────────────────────────────

  double get _extraDiscount => double.tryParse(_discount.text.trim()) ?? 0;

  int _curNo(PurchaseReference reference) {
    if (_type == 2) {
      return _supplier?.curNo ?? 1;
    }

    return _cashAccount?.curNo ?? 1;
  }

  double _effectiveRate(PurchaseReference reference) {
    final curNo = _curNo(reference);

    if (curNo == 1) return 1;

    final typed = double.tryParse(_rate.text.trim());

    return (typed != null && typed > 0)
        ? typed
        : reference.currency(curNo)?.price ?? 1;
  }

  String _currencyName(PurchaseReference reference, int curNo) =>
      reference.currency(curNo)?.name ?? 'أجنبية';

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// التهيئة الأولى في وضع التعديل: تحميل الفاتورة وملء الحقول والسطور
  /// First fill in edit mode: load the invoice into the fields and lines.
  void _bootstrap(PurchaseReference reference) {
    if (_bootstrapped) return;
    _bootstrapped = true;

    if (!widget.isEdit) return;

    Future.microtask(() async {
      try {
        final invoice = await ref.read(purchasesRepositoryProvider).fetchInvoice(
          widget.billNo!,
          widget.year!,
        );

        if (!mounted) return;

        setState(() {
          _type = invoice.billType;
          _storeNo = invoice.storeNo;
          _date = invoice.date ?? DateTime.now();
          _provBill.text = invoice.provBill ?? '';
          _details.text = invoice.details ?? '';
          _discount.text = invoice.discount.toStringAsFixed(2);
          _rate.text = invoice.curPrice1.toStringAsFixed(4);
          _lines
            ..clear()
            ..addAll(
              invoice.lines.map(
                (line) => PurchaseDraftLine(
                  seq: line.seq,
                  sanfNo: line.sanfNo,
                  sanfName: line.sanfName ?? '—',
                  sanfDno: line.sanfDno,
                  subName: line.subName ?? '—',
                  cap: line.cap,
                  qty: line.qty,
                  price: line.price,
                  discountRate: line.discountRate,
                ),
              ),
            );
        });

        // المورد يُقرأ من حسابه لأن رأس الفاتورة لا يحمل `PROV_NO` في 98% من الصفوف
        // The supplier is resolved from its account because 98% of headers carry no PROV_NO.
        final suppliers = await ref
            .read(suppliersRepositoryProvider)
            .fetchOptions();

        if (!mounted) return;

        final match = suppliers
            .where((s) => s.provNo == invoice.provNo || s.accNo == invoice.accNo1)
            .firstOrNull;

        if (match != null) setState(() => _supplier = match);
      } catch (_) {
        // الفشل لا يمنع النموذج من العمل يدوياً / failure never blocks manual entry
      }
    });
  }
}

/// حوار إضافة/تعديل سطر — الصنف ثم الصنف الفرعي ثم الكمية والسعر
/// The add/edit line dialog — item, then sub item, then quantity and price.
class _LineDialog extends ConsumerStatefulWidget {
  const _LineDialog({this.existing});

  final PurchaseDraftLine? existing;

  @override
  ConsumerState<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends ConsumerState<_LineDialog> {
  final _search = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController(text: '0');
  final _rate = TextEditingController(text: '0');

  PurchaseItemOption? _item;
  PurchaseSubItemOption? _sub;
  String _query = '';

  @override
  void initState() {
    super.initState();

    final existing = widget.existing;

    if (existing != null) {
      _qty.text = existing.qty.toString();
      _price.text = existing.price.toString();
      _rate.text = existing.discountRate.toString();
      _item = PurchaseItemOption(
        sanfNo: existing.sanfNo,
        name: existing.sanfName,
        cap: existing.cap,
        cost: 0,
        price: existing.price,
        category: existing.category,
        subCount: 1,
      );
      _sub = PurchaseSubItemOption(
        sanfDno: existing.sanfDno,
        name: existing.subName,
        len: 0,
        wid: 0,
        barcode: null,
        colorNo: 0,
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _qty.dispose();
    _price.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة سطر' : 'تعديل سطر'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_item == null) ...[
                TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    labelText: 'بحث عن صنف بالاسم أو الرقم',
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 8),
                _itemResults(),
              ] else ...[
                Text(
                  _item!.name,
                  softWrap: true,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                _subList(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _qty,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'الكمية', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'السعر', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _rate,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'خصم %', isDense: true),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          onPressed: _sub == null ? null : _submit,
          child: const Text('تم'),
        ),
      ],
    );
  }

  Widget _itemResults() {
    final results = ref.watch(purchaseItemSearchProvider(_query));

    return results.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (error, _) => Text(
        '$error',
        style: const TextStyle(fontSize: 11.5, color: AppColors.error),
      ),
      data: (items) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: items.length,
          itemBuilder: (_, index) {
            final item = items[index];

            return ListTile(
              dense: true,
              title: Text(item.name, softWrap: true, style: const TextStyle(fontSize: 12.5)),
              subtitle: Text(
                '${item.sanfNo} · ${item.subCount} صنف فرعي',
                style: const TextStyle(fontSize: 11),
              ),
              onTap: () => setState(() {
                _item = item;
                _price.text = item.cost > 0 ? item.cost.toString() : '0';
              }),
            );
          },
        ),
      ),
    );
  }

  Widget _subList() {
    final subs = ref.watch(purchaseSubItemsProvider(_item!.sanfNo));

    return subs.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (error, _) => Text(
        '$error',
        style: const TextStyle(fontSize: 11.5, color: AppColors.error),
      ),
      data: (list) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 200),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: list.length,
          itemBuilder: (_, index) {
            final sub = list[index];

            return ListTile(
              dense: true,
              selected: _sub?.sanfDno == sub.sanfDno,
              title: Text(sub.name, softWrap: true, style: const TextStyle(fontSize: 12)),
              subtitle: Text(
                purchaseJoin([sub.sizeLabel, sub.barcode]),
                style: const TextStyle(fontSize: 10.5),
              ),
              onTap: () => setState(() => _sub = sub),
            );
          },
        ),
      ),
    );
  }

  void _submit() {
    final item = _item;
    final sub = _sub;

    if (item == null || sub == null) return;

    final qty = double.tryParse(_qty.text.trim()) ?? 0;
    final price = double.tryParse(_price.text.trim()) ?? 0;
    final rate = double.tryParse(_rate.text.trim()) ?? 0;

    if (qty <= 0) return;

    Navigator.pop(
      context,
      PurchaseDraftLine(
        seq: widget.existing?.seq,
        sanfNo: item.sanfNo,
        sanfName: item.name,
        sanfDno: sub.sanfDno,
        subName: sub.name,
        cap: item.cap <= 0 ? 1 : item.cap,
        qty: qty,
        price: price,
        discountRate: rate,
        category: item.category,
      ),
    );
  }
}

/// احتياط لأن `firstOrNull` يعيش في حزمة `collection` وقد لا تُستورد هنا
/// A local fallback for `firstOrNull`, which lives in the `collection` package.
extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
