import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../data/models/corp_model.dart';
import '../../../data/models/service_model.dart';
import '../../../data/repositories/service_result.dart';
import '../../../providers/service_config_provider.dart';
import '../../widgets/wide_dialog.dart';

/// إعدادات الخدمات — تحرير CORP (settings_manage) وقاموس SERVICES (update)
/// Service-config — editing CORP (settings_manage) and the SERVICES dictionary (update).
///
/// `SERVICE_TYPE` قائمة مغلقة: محرّك SMS يفرّع على القيمة الحرفية (`URL`/`FIREBASE`/`WHATSAPP`)،
/// فأي قيمة أخرى تعني رسائل لا تُرسل بصمت. وحذف خدمة مستخدمة يمنعه الخادم بـ409 ويعرض السبب.
/// `SERVICE_TYPE` is a closed list because the SMS engine branches on the literal value; deleting a
/// service still in use is refused by the server with 409 and an explanation.
class ServiceConfigScreen extends ConsumerStatefulWidget {
  const ServiceConfigScreen({super.key});

  @override
  ConsumerState<ServiceConfigScreen> createState() => _ServiceConfigScreenState();
}

class _ServiceConfigScreenState extends ConsumerState<ServiceConfigScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _initialized = false;

  final _corpName = TextEditingController();
  final _corpAddr = TextEditingController();
  final _corpTel1 = TextEditingController();
  final _corpTel2 = TextEditingController();
  final _sanfType = TextEditingController();
  final _filePath = TextEditingController();

  @override
  void dispose() {
    for (final c in [_corpName, _corpAddr, _corpTel1, _corpTel2, _sanfType, _filePath]) {
      c.dispose();
    }
    super.dispose();
  }

  void _seed(CorpModel? corp) {
    if (_initialized || corp == null) return;
    _corpName.text = corp.corpName ?? '';
    _corpAddr.text = corp.corpAddr ?? '';
    _corpTel1.text = corp.corpTel1 ?? '';
    _corpTel2.text = corp.corpTel2 ?? '';
    _sanfType.text = corp.sanfType?.toString() ?? '';
    _filePath.text = corp.filePath ?? '';
    _initialized = true;
  }

  Future<void> _saveCorp() async {
    if (!_formKey.currentState!.validate()) return;

    final res = await ref.read(serviceConfigProvider.notifier).saveCorp({
      'corp_name': _corpName.text.trim(),
      'corp_addr': _corpAddr.text.trim(),
      if (_corpTel1.text.trim().isNotEmpty) 'corp_tel1': _corpTel1.text.trim(),
      if (_corpTel2.text.trim().isNotEmpty) 'corp_tel2': _corpTel2.text.trim(),
      'sanf_type': int.tryParse(_sanfType.text.trim()) ?? 0,
      'file_path': _filePath.text.trim(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(serviceConfigProvider);
    _seed(state.corp);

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
        title: const Text('إعدادات الخدمات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(serviceConfigProvider.notifier).load(),
          ),
        ],
      ),
      body: state.isLoading && state.corp == null
          ? const Center(child: CircularProgressIndicator())
          : state.error != null && state.corp == null
              ? Center(
                  child: Text(state.error!,
                      style: TextStyle(color: AppColors.textSecondary)),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _SectionCard(
                      title: 'بيانات الشركة (CORP)',
                      icon: Icons.business_rounded,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _field(_corpName, 'اسم الشركة *', required: true),
                            _field(_corpAddr, 'العنوان *', required: true),
                            _field(_corpTel1, 'هاتف 1', number: true),
                            _field(_corpTel2, 'هاتف 2', number: true),
                            _field(_sanfType, 'نوع الفوترة (SANF) *', number: true, required: true),
                            _field(_filePath, 'مسار الملفات'),
                            const SizedBox(height: 8),
                            PermissionGate(
                              code: Perm.servicesSettingsManage,
                              child: ElevatedButton.icon(
                                onPressed: _saveCorp,
                                icon: const Icon(Icons.save_rounded),
                                label: const Text('حفظ بيانات الشركة'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ServicesPanel(services: state.services),
                  ],
                ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool number = false,
    bool required = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: c,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: label, isDense: true),
          validator: required
              ? (v) => (v == null || v.trim().isEmpty) ? '$label مطلوب' : null
              : null,
        ),
      );
}

/// لوحة قاموس SERVICES — عرض + إضافة/تعديل/حذف خلف services.update
/// The SERVICES dictionary panel — view plus add/edit/delete behind services.update.
class _ServicesPanel extends ConsumerStatefulWidget {
  const _ServicesPanel({required this.services});

  final List<ServiceModel> services;

  @override
  ConsumerState<_ServicesPanel> createState() => _ServicesPanelState();
}

class _ServicesPanelState extends ConsumerState<_ServicesPanel> {
  Future<void> _openEditor({ServiceModel? existing}) async {
    final saved = await showWideDialog<bool>(
      context: context,
      title: existing == null ? 'إضافة خدمة' : 'تعديل الخدمة #${existing.serviceId}',
      icon: existing == null ? Icons.add_rounded : Icons.edit_outlined,
      maxWidth: 520,
      builder: (_) => _ServiceEditor(
        existing: existing,
        onSubmit: (payload) {
          final notifier = ref.read(serviceConfigProvider.notifier);
          return existing == null
              ? notifier.addService(payload)
              : notifier.updateService(existing.serviceId, payload);
        },
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم الحفظ')),
      );
    }
  }

  Future<void> _delete(ServiceModel s) async {
    if (s.isUsed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'الخدمة مستخدمة في ${s.usageCount} اشتراكاً — عطّل الاشتراكات أو احذفها أولاً.',
          ),
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف خدمة'),
        content: Text('حذف «${s.serviceName}» نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final res = await ref.read(serviceConfigProvider.notifier).removeService(s.serviceId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'قاموس الخدمات (SERVICES)',
      icon: Icons.category_rounded,
      trailing: PermissionGate(
        code: Perm.servicesUpdate,
        child: IconButton(
          tooltip: 'إضافة خدمة',
          icon: const Icon(Icons.add_rounded),
          onPressed: () => _openEditor(),
        ),
      ),
      child: widget.services.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('لا توجد خدمات مسجلة', style: TextStyle(color: AppColors.textMuted)),
            )
          : Column(
              children: [
                for (final s in widget.services)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        '${s.serviceId}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    title: Text(
                      s.serviceName.isEmpty ? 'خدمة بلا اسم' : s.serviceName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'النوع: ${s.serviceType ?? '—'} • تستخدمها ${s.usageCount} اشتراكاً',
                      style: TextStyle(
                        fontSize: 12,
                        color: s.isUsed ? AppColors.textMuted : AppColors.textSecondary,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PermissionGate(
                          code: Perm.servicesUpdate,
                          child: IconButton(
                            tooltip: 'تعديل',
                            iconSize: 19,
                            icon: Icon(Icons.edit_outlined, color: AppColors.accent),
                            onPressed: () => _openEditor(existing: s),
                          ),
                        ),
                        PermissionGate(
                          code: Perm.servicesUpdate,
                          child: IconButton(
                            tooltip: s.isUsed ? 'مستخدمة — لا تُحذف' : 'حذف',
                            iconSize: 19,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: s.isUsed ? AppColors.textMuted : AppColors.error,
                            ),
                            onPressed: () => _delete(s),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// محرّر خدمة واحدة — الاسم والنوع من قائمة مغلقة
/// One service editor — name and type from a closed list.
class _ServiceEditor extends StatefulWidget {
  const _ServiceEditor({required this.onSubmit, this.existing});

  final ServiceModel? existing;
  final Future<ServiceResult> Function(Map<String, dynamic>) onSubmit;

  @override
  State<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends State<_ServiceEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late String _type;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.serviceName ?? '');
    _type = widget.existing?.serviceType ?? 'WHATSAPP';
    if (!ServiceModel.serviceTypes.contains(_type)) _type = 'WHATSAPP';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final result = await widget.onSubmit({
      'service_name': _name.text.trim(),
      'service_type': _type,
    });

    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));

    if (result.success) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('اسم الخدمة *', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(isDense: true),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'الاسم مطلوب' : null,
          ),
          const SizedBox(height: 12),
          const Text('النوع *', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: _type,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true),
            items: [
              for (final type in ServiceModel.serviceTypes)
                DropdownMenuItem(value: type, child: Text(type)),
            ],
            onChanged: (v) => setState(() => _type = v ?? 'WHATSAPP'),
          ),
          const SizedBox(height: 6),
          const Text(
            'النوع يحدّد محرّك الإرسال: URL وFIREBASE للرسائل النصية، WHATSAPP لواتساب.',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(widget.existing == null ? 'إضافة الخدمة' : 'حفظ التعديلات'),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
