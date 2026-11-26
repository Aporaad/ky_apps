import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../data/models/provider_model.dart';
import '../../../data/repositories/service_result.dart';
import '../../../providers/providers_provider.dart';
import '../../../providers/services_providers.dart';
import 'provider_subscriptions_screen.dart';

/// نموذج إنشاء/تعديل مزوّد — كل حقول الجدول، والاعتبارات لا تُرسل كأقنعة `***`
/// Provider create/edit form — every table column; credentials are never submitted as `***` masks.
///
/// `TYPE` إلزامي لأن العمود `NOT NULL` في القاعدة: تركه فارغاً كان يُنتج ORA-01400 و500.
/// `TYPE` is required because the column is NOT NULL: leaving it empty used to raise ORA-01400.
class ProviderFormScreen extends ConsumerStatefulWidget {
  const ProviderFormScreen({this.provider, super.key});

  final ProviderModel? provider;

  bool get isEdit => provider != null;

  @override
  ConsumerState<ProviderFormScreen> createState() => _ProviderFormScreenState();
}

class _ProviderFormScreenState extends ConsumerState<ProviderFormScreen> {
  static const _types = ['URL', 'FIREBASE', 'WHATSAPP', 'API', 'OTHER'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _passCtrl;
  late String _type;
  late int _status;
  bool _saving = false;

  /// كلمة المرور صريحة افتراضياً وزر الإخفاء في آخر الحقل
  /// The password is plain by default with a hide button at the field's end.
  bool _hidePassword = false;

  @override
  void initState() {
    super.initState();
    final p = widget.provider;
    _nameCtrl = TextEditingController(text: p?.providerName ?? '');
    _urlCtrl = TextEditingController(text: p?.url ?? '');
    // القيم المقنّعة `***` لا تُعبَّأ في الحقول (لا معنى لإعادة إرسالها)
    // Masked `***` values are not prefilled (resending them is meaningless).
    _userCtrl = TextEditingController(
      text: (p?.userName != null && p!.userName != '***') ? p.userName : '',
    );
    _passCtrl = TextEditingController(
      text: (p?.password != null && p!.password != '***') ? p.password : '',
    );
    _type = (p?.type ?? 'URL').toUpperCase();
    if (!_types.contains(_type)) _type = 'OTHER';
    _status = p?.status ?? 1;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final payload = <String, dynamic>{
      'provider_name': _nameCtrl.text.trim(),
      'type': _type,
      'url': _urlCtrl.text.trim(),
      'status': _status,
    };
    // نُرسل الاعتمادات فقط عند الكتابة الفعلية، لا الأقنعة
    // Send credentials only when actually typed, never the mask.
    if (_userCtrl.text.trim().isNotEmpty) payload['user_name'] = _userCtrl.text.trim();
    if (_passCtrl.text.trim().isNotEmpty) payload['password'] = _passCtrl.text.trim();

    final repo = ref.read(providerRepositoryProvider);
    final ServiceResult result = widget.isEdit
        ? await repo.updateProvider(widget.provider!.providerId, payload)
        : await repo.createProvider(payload);

    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));

    if (result.success) {
      ref.read(providersListProvider.notifier).load();
      Navigator.pop(context, true);
      return;
    }

    final data = result.data;
    if (data is Map && data['errors'] is Map) {
      final errors = Map<String, dynamic>.from(data['errors'] as Map);
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(first.first.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.isEdit ? 'تعديل مزوّد' : 'إضافة مزوّد'),
        actions: [
          if (widget.isEdit)
            IconButton(
              tooltip: 'الاشتراكات',
              icon: const Icon(Icons.subscriptions_rounded, size: 20),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProviderSubscriptionsScreen(
                    providerId: p!.providerId,
                    providerName: p.providerName,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('اسم المزود *'),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(isDense: true),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'اسم المزود مطلوب';
                  if (value.length < 2) return 'الاسم قصير جداً';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _label('النوع *'),
              DropdownButtonFormField<String>(
                value: _type,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  for (final type in _types)
                    DropdownMenuItem(value: type, child: Text(type)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'URL'),
              ),
              const SizedBox(height: 12),
              _label('الرابط (URL)'),
              TextFormField(
                controller: _urlCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'https://… أو قالب فيه #PHONE_NO# و#MESSAGE#',
                ),
              ),
              const SizedBox(height: 16),
              _label('بيانات الاعتماد'),
              TextFormField(
                controller: _userCtrl,
                decoration: InputDecoration(
                  labelText: 'اسم المستخدم',
                  isDense: true,
                  helperText: widget.isEdit ? 'اتركه فارغاً للإبقاء على الحالي' : null,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _passCtrl,
                obscureText: _hidePassword,
                decoration: InputDecoration(
                  labelText: 'كلمة المرور',
                  isDense: true,
                  helperText: widget.isEdit ? 'اتركها فارغة للإبقاء على الحالية' : null,
                  suffixIcon: IconButton(
                    tooltip: _hidePassword ? 'إظهار' : 'إخفاء',
                    icon: Icon(
                      _hidePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      size: 18,
                    ),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('مفعّل'),
                value: _status == 1,
                activeColor: AppColors.success,
                onChanged: (v) => setState(() => _status = v ? 1 : 0),
              ),
              if (widget.isEdit) _auditPanel(p!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(widget.isEdit ? 'حفظ التعديلات' : 'إضافة المزوّد'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// لوحة القراءة فقط — هوية الصف وتاريخه وعدد اشتراكاته
  /// The read-only panel — the row's identity, its history, and its subscription count.
  Widget _auditPanel(ProviderModel p) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _meta('المعرّف', '#${p.providerId}'),
          _meta('أُنشئ', '${p.createdBy ?? '—'} · ${p.createdAt ?? '—'}'),
          _meta('عُدّل', '${p.updatedBy ?? '—'} · ${p.updatedAt ?? '—'}'),
          _meta('الاشتراكات', '${p.subscriptionsCount}'),
        ],
      ),
    );
  }

  Widget _meta(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 90,
              child: Text(label,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            ),
            Expanded(
              child: Text(value,
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary)),
            ),
          ],
        ),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      );
}
