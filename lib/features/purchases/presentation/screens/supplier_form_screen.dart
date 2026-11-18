import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/repositories/purchases_repository.dart';
import '../providers/suppliers_providers.dart';
import '../widgets/purchase_ui.dart';

/// نموذج المورد — الاسم والعملة عند الإنشاء، وبقية بيانات الاتصال
/// The supplier form — name and currency on create, plus contact data.
///
/// العملة تُشفَّر في رقم الحساب المالي ولا تتغيّر بعد الإنشاء، لأن تغييرها يعني نقل كل أرصدة
/// المورد إلى حساب آخر.
/// The currency is encoded in the ledger account number and never changes after creation,
/// because changing it would relocate every balance.
class SupplierFormScreen extends ConsumerStatefulWidget {
  const SupplierFormScreen({super.key, this.provNo});

  final int? provNo;

  bool get isEdit => provNo != null;

  @override
  ConsumerState<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends ConsumerState<SupplierFormScreen> {
  final _name = TextEditingController();
  final _phone1 = TextEditingController();
  final _phone2 = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _postbox = TextEditingController();
  final _fax = TextEditingController();

  int _curNo = 1;
  String _nextNumber = '—';
  bool _saving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone1.dispose();
    _phone2.dispose();
    _address.dispose();
    _email.dispose();
    _postbox.dispose();
    _fax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.isEdit ? 'تعديل مورد' : 'مورد جديد')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: PurchaseUi.cardPadding,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'اسم المورد', isDense: true),
                ),
                const SizedBox(height: 8),
                if (!widget.isEdit) ...[
                  DropdownButtonFormField<int>(
                    value: _curNo,
                    decoration: const InputDecoration(
                      labelText: 'العملة (تُشفَّر في رقم الحساب ولا تتغيّر)',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('ريال يمني')),
                      DropdownMenuItem(value: 2, child: Text('دولار')),
                      DropdownMenuItem(value: 3, child: Text('ريال سعودي')),
                    ],
                    onChanged: (value) async {
                      setState(() => _curNo = value ?? 1);
                      await _loadNextNumber();
                    },
                  ),
                  const SizedBox(height: 8),
                  PurchaseUi.fieldRow('الرقم التالي', _nextNumber),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _phone1,
                  decoration: const InputDecoration(labelText: 'الهاتف 1', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _phone2,
                  decoration: const InputDecoration(labelText: 'الهاتف 2', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'العنوان', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _email,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني', isDense: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _postbox,
                        decoration: const InputDecoration(labelText: 'ص.ب', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _fax,
                        decoration: const InputDecoration(labelText: 'فاكس', isDense: true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_rounded, size: 18),
            label: Text(widget.isEdit ? 'حفظ التعديل' : 'إنشاء المورد'),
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

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;

    if (widget.isEdit) {
      try {
        final supplier = await ref
            .read(suppliersRepositoryProvider)
            .fetchSupplier(widget.provNo!);

        if (!mounted) return;

        setState(() {
          _name.text = supplier.name;
          _curNo = supplier.curNo;
          _phone1.text = supplier.phone1 ?? '';
          _phone2.text = supplier.phone2 ?? '';
          _address.text = supplier.address ?? '';
          _email.text = supplier.email ?? '';
          _postbox.text = supplier.postbox ?? '';
          _fax.text = supplier.fax ?? '';
          _nextNumber = supplier.accNo?.toString() ?? '—';
        });
      } catch (_) {
        // لا يمنع الفشل التحرير اليدوي / failure never blocks manual editing
      }

      return;
    }

    await _loadNextNumber();
  }

  Future<void> _loadNextNumber() async {
    try {
      final data = await ref
          .read(suppliersRepositoryProvider)
          .fetchNextNumber(_curNo);

      if (!mounted) return;

      setState(() {
        _nextNumber = 'مورد ${data['prov_no'] ?? "—"} · حساب ${data['acc_no'] ?? "—"}';
      });
    } catch (_) {
      if (mounted) setState(() => _nextNumber = '—');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اسم المورد مطلوب')),
      );
      return;
    }

    setState(() => _saving = true);

    final payload = {
      'name': name,
      if (!widget.isEdit) 'cur_no': _curNo,
      'address': _address.text.trim(),
      'phone1': _phone1.text.trim(),
      'phone2': _phone2.text.trim(),
      'postbox': _postbox.text.trim(),
      'email': _email.text.trim(),
      'fax': _fax.text.trim(),
    };

    try {
      final repo = ref.read(suppliersRepositoryProvider);

      if (widget.isEdit) {
        await repo.updateSupplier(widget.provNo!, payload);
      } else {
        await repo.createSupplier(payload);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on PurchasesException catch (e) {
      _toast(e.firstFieldError ?? e.displayMessage);
    } catch (_) {
      _toast('تعذّر حفظ المورد');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
