import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/purchase_form_models.dart';
import '../../data/models/purchase_invoice_models.dart';
import '../../data/models/purchase_parse.dart';
import '../../data/repositories/purchases_repository.dart';
import '../providers/purchases_providers.dart';
import '../widgets/purchase_ui.dart';

/// نموذج مردود مشتريات — يرث كل شيء من فاتورته
/// The purchase return form — everything is inherited from its invoice.
class PurchaseReturnFormScreen extends ConsumerStatefulWidget {
  const PurchaseReturnFormScreen({
    super.key,
    this.billNo,
    this.billYear,
    this.returnNo,
    this.returnYear,
  });

  final int? billNo;
  final int? billYear;
  final int? returnNo;
  final int? returnYear;

  bool get isEdit => returnNo != null && returnYear != null;

  @override
  ConsumerState<PurchaseReturnFormScreen> createState() =>
      _PurchaseReturnFormScreenState();
}

class _PurchaseReturnFormScreenState
    extends ConsumerState<PurchaseReturnFormScreen> {
  final _discount = TextEditingController(text: '0');
  final _details = TextEditingController();

  PurchaseBillKey? _invoiceKey;
  PurchaseReturnableInvoice? _returnable;
  final Map<String, double> _qty = {};
  bool _auto = true;
  bool _loading = false;
  bool _saving = false;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();

    if (widget.billNo != null && widget.billYear != null) {
      _invoiceKey = PurchaseBillKey(billNo: widget.billNo!, year: widget.billYear!);
      Future.microtask(_loadReturnable);
    } else if (widget.isEdit) {
      Future.microtask(_loadForEdit);
    }
  }

  @override
  void dispose() {
    _discount.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'تعديل مردود مشتريات' : 'مردود مشتريات جديد'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _invoiceCard(),
          const SizedBox(height: 12),
          if (_returnable != null) _linesCard(),
          if (_returnable != null) ...[
            const SizedBox(height: 12),
            _footerCard(),
          ],
          const SizedBox(height: 16),
          if (_returnable != null)
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: Text(widget.isEdit ? 'حفظ التعديل' : 'حفظ المردود'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _invoiceCard() {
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
          const Text('الفاتورة الأصلية', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_invoiceKey == null)
            OutlinedButton.icon(
              onPressed: _pickInvoice,
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('اختيار فاتورة مشتريات'),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    'فاتورة ${_invoiceKey!.billNo} / ${_invoiceKey!.year} · ${_returnable?.provName ?? "—"}',
                    softWrap: true,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                if (!widget.isEdit)
                  IconButton(
                    tooltip: 'تغيير',
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    onPressed: _pickInvoice,
                  ),
              ],
            ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 6),
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'تاريخ المردود', isDense: true),
              child: Text(purchaseFormatDate(_date)),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'خصم إضافي', isDense: true),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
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

  Widget _linesCard() {
    final lines = _returnable!.lines;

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
              const Text('السطور القابلة للرد', style: TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('تلقائي', style: TextStyle(fontSize: 11))),
                  ButtonSegment(value: false, label: Text('يدوي', style: TextStyle(fontSize: 11))),
                ],
                selected: {_auto},
                onSelectionChanged: (value) {
                  setState(() {
                    _auto = value.first;
                    if (_auto) _fillRemaining();
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (lines.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'لا سطور متبقية في هذه الفاتورة — كل كمياتها مردودة سابقاً.',
                softWrap: true,
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
          for (final line in lines) _lineTile(line),
        ],
      ),
    );
  }

  Widget _lineTile(PurchaseReturnableLine line) {
    final selected = _qty[line.key] ?? 0;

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
                  '${line.sanfName ?? "—"} · ${line.subName ?? "—"}',
                  softWrap: true,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                Text(
                  'المتبقي ${purchaseNumber(line.remaining)} · السعر ${purchaseNumber(line.price)}'
                  '${line.available == null ? "" : " · المتاح ${purchaseNumber(line.available)}"}',
                  softWrap: true,
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 92,
            child: TextFormField(
              initialValue: selected == 0 ? '' : purchaseNumber(selected),
              enabled: !_auto,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'الكمية', isDense: true),
              onChanged: (value) {
                final qty = double.tryParse(value.trim()) ?? 0;
                setState(() => _qty[line.key] = qty.clamp(0, line.remaining));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _footerCard() {
    final draft = _draftLines();
    final totals = PurchaseDraftTotals.of(
      draft,
      extraDiscount: double.tryParse(_discount.text.trim()) ?? 0,
      rate: _returnable!.curPrice,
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
          PurchaseUi.totalPill('عدد السطور', draft.length.toString()),
          PurchaseUi.totalPill('الصافي', purchaseNumber(totals.net)),
          PurchaseUi.totalPill('معادل الريال', purchaseNumber(totals.netBase), color: AppColors.success),
        ],
      ),
    );
  }

  // ── التحميل والحفظ ──────────────────────────────────────

  Future<void> _loadReturnable() async {
    final key = _invoiceKey;
    if (key == null) return;

    setState(() => _loading = true);

    try {
      final data = await ref.read(purchasesRepositoryProvider).fetchReturnable(
        key.billNo,
        key.year,
        excludeReturnNo: widget.returnNo,
        excludeReturnYear: widget.returnYear,
      );

      if (!mounted) return;

      setState(() {
        _returnable = data;
        _qty.clear();
        if (_auto) _fillRemaining();
      });
    } on PurchasesException catch (e) {
      _toast(e.displayMessage);
    } catch (_) {
      _toast('تعذّر تحميل السطور القابلة للرد');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadForEdit() async {
    try {
      final detail = await ref
          .read(purchasesRepositoryProvider)
          .fetchReturn(widget.returnNo!, widget.returnYear!);

      if (!mounted) return;

      setState(() {
        _invoiceKey = PurchaseBillKey(
          billNo: detail.billNo ?? 0,
          year: detail.billYear ?? widget.returnYear!,
        );
        _date = detail.date ?? DateTime.now();
        _details.text = detail.details ?? '';
        _discount.text = detail.discount.toStringAsFixed(2);
      });

      await _loadReturnable();

      if (!mounted) return;

      setState(() {
        _qty.clear();
        for (final line in detail.lines) {
          _qty['${line.sanfNo}|${line.sanfDno}|${line.cap}'] = line.qty;
        }
      });
    } catch (_) {
      _toast('تعذّر تحميل المردود');
    }
  }

  void _fillRemaining() {
    final data = _returnable;
    if (data == null) return;

    _qty.clear();
    for (final line in data.lines) {
      if (line.remaining > 0) _qty[line.key] = line.remaining;
    }
  }

  List<PurchaseDraftLine> _draftLines() {
    final data = _returnable;
    if (data == null) return const [];

    final lines = <PurchaseDraftLine>[];

    for (final line in data.lines) {
      final qty = _qty[line.key] ?? 0;
      if (qty <= 0) continue;

      lines.add(
        PurchaseDraftLine(
          sanfNo: line.sanfNo,
          sanfName: line.sanfName ?? '—',
          sanfDno: line.sanfDno,
          subName: line.subName ?? '—',
          cap: line.cap,
          qty: qty,
          price: line.price,
          category: line.category,
          seqSales: line.seqSales,
          maxQty: line.remaining,
          available: line.available,
        ),
      );
    }

    return lines;
  }

  Future<void> _save() async {
    final data = _returnable;
    final lines = _draftLines();

    if (data == null) return _toast('اختر الفاتورة أولاً');
    if (lines.isEmpty) return _toast('حدّد كمية سطر واحد على الأقل');

    setState(() => _saving = true);

    final payload = PurchaseReturnPayload(
      billNo: data.billNo,
      billYear: data.year,
      date: purchaseIsoDate(_date),
      discount: double.tryParse(_discount.text.trim()) ?? 0,
      details: _details.text.trim().isEmpty ? null : _details.text.trim(),
      lines: lines,
    );

    try {
      final repo = ref.read(purchasesRepositoryProvider);

      if (widget.isEdit) {
        await repo.updateReturn(widget.returnNo!, widget.returnYear!, payload);
      } else {
        await repo.createReturn(payload);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on PurchasesException catch (e) {
      _toast(e.firstFieldError ?? e.displayMessage);
    } catch (_) {
      _toast('تعذّر حفظ المردود');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── منتقيات ─────────────────────────────────────────────

  Future<void> _pickInvoice() async {
    final page = await ref
        .read(purchasesRepositoryProvider)
        .fetchInvoices(limit: 30, hasReturns: null);

    if (!mounted) return;

    final picked = await showModalBottomSheet<PurchaseInvoiceSummary>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: page.items.isEmpty
              ? PurchaseUi.empty('لا فواتير متاحة')
              : ListView.builder(
                  itemCount: page.items.length,
                  itemBuilder: (_, index) {
                    final item = page.items[index];

                    return ListTile(
                      dense: true,
                      title: Text(
                        'فاتورة ${item.billNo} / ${item.year}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      subtitle: Text(
                        '${item.provName ?? "—"} · ${purchaseFormatDate(item.date)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => Navigator.pop(sheet, item),
                    );
                  },
                ),
        ),
      ),
    );

    if (picked == null) return;

    setState(() {
      _invoiceKey = picked.key;
      _returnable = null;
      _qty.clear();
    });

    await _loadReturnable();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );

    if (picked != null) setState(() => _date = picked);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
