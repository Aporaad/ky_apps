import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../data/models/whatsapp_group_model.dart';
import '../../../data/repositories/service_result.dart';
import '../../../providers/whatsapp_groups_provider.dart';

/// شاشة إدارة مجموعات واتساب — بحث وترتيب وتصفية + إضافة/تعديل/حذف/تفعيل
/// WhatsApp-groups administration — search, sort, filter, and add/edit/delete/toggle.
///
/// كل زر محكوم بصلاحية واتساب المقابلة (`whatsapp.create/update/delete/toggle`)،
/// والخادم يفرض المنح نفسه — البوابة هنا تعكس ما سيقبله الـ API لا أكثر.
/// Every button is gated by the matching WhatsApp grant, and the server enforces the same
/// grants — the gate mirrors what the API will accept, nothing more.
class WhatsAppGroupsScreen extends ConsumerStatefulWidget {
  const WhatsAppGroupsScreen({super.key});

  @override
  ConsumerState<WhatsAppGroupsScreen> createState() => _WhatsAppGroupsScreenState();
}

class _WhatsAppGroupsScreenState extends ConsumerState<WhatsAppGroupsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(whatsappGroupsProvider.notifier).resetTransient(reload: true),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(whatsappGroupsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('مجموعات واتساب'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(whatsappGroupsProvider.notifier).load(),
          ),
        ],
      ),
      floatingActionButton: PermissionGate(
        code: Perm.whatsappCreate,
        child: FloatingActionButton(
          heroTag: 'add_whatsapp_group',
          onPressed: () => _openForm(),
          backgroundColor: AppColors.primary,
          child: const Icon(Icons.add_rounded),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (q) => ref.read(whatsappGroupsProvider.notifier).search(q),
              decoration: InputDecoration(
                hintText: 'بحث باسم المجموعة أو المعرّف أو الكود...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(whatsappGroupsProvider.notifier).search('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surfaceSubtle,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          _Toolbar(state: state),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(WhatsAppGroupsState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 52, color: AppColors.error),
              const SizedBox(height: 14),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => ref.read(whatsappGroupsProvider.notifier).load(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.groups.isEmpty) {
      final filtered = state.query.isNotEmpty || state.activeFilter != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.groups_outlined, size: 56, color: AppColors.textMuted),
              const SizedBox(height: 14),
              Text(
                filtered ? 'لا مجموعات بهذه التصفية' : 'لا توجد مجموعات واتساب',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              if (filtered) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    _searchCtrl.clear();
                    final n = ref.read(whatsappGroupsProvider.notifier);
                    n.resetTransient(reload: true);
                  },
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                  label: const Text('مسح التصفية'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(whatsappGroupsProvider.notifier).load(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        itemCount: state.groups.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _GroupCard(group: state.groups[i]),
      ),
    );
  }

  Future<void> _openForm([WhatsAppGroupModel? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _GroupFormDialog(
        initial: existing,
        onSubmit: (payload) {
          final notifier = ref.read(whatsappGroupsProvider.notifier);
          return existing == null
              ? notifier.create(payload)
              : notifier.update(existing.seq, payload);
        },
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(existing == null ? 'تمت إضافة المجموعة' : 'تم تعديل المجموعة')),
      );
    }
  }
}

class _Toolbar extends ConsumerWidget {
  const _Toolbar({required this.state});

  final WhatsAppGroupsState state;

  static const _sortLabels = <String, String>{
    'seq': 'التسلسل',
    'g_name': 'الاسم',
    'g_number': 'المعرّف',
    'is_active': 'الحالة',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(whatsappGroupsProvider.notifier);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in const <MapEntry<String, bool?>>[
                  MapEntry('الكل', null),
                  MapEntry('النشطة', true),
                  MapEntry('المعطّلة', false),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      selected: state.activeFilter == entry.value,
                      onSelected: (_) => notifier.setActiveFilter(entry.value),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        entry.key,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: state.activeFilter == entry.value
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: state.activeFilter == entry.value
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceSubtle,
                      side: BorderSide(
                        color: state.activeFilter == entry.value
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.sort_rounded, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _sortLabels.containsKey(state.sort) ? state.sort : 'seq',
                    isExpanded: true,
                    isDense: true,
                    style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    items: [
                      for (final e in _sortLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) {
                      if (v != null) notifier.setSort(v);
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: state.dir == 'asc' ? 'تصاعدي' : 'تنازلي',
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                onPressed: notifier.toggleDir,
                icon: Icon(
                  state.dir == 'asc' ? Icons.north_rounded : Icons.south_rounded,
                  color: AppColors.primary,
                ),
              ),
              Text(
                'الإجمالي: ${state.total}',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends ConsumerWidget {
  const _GroupCard({required this.group});

  final WhatsAppGroupModel group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: group.isActive
                    ? AppColors.success.withValues(alpha: 0.12)
                    : AppColors.error.withValues(alpha: 0.12),
                child: Text(
                  '#${group.seq}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: group.isActive ? AppColors.success : AppColors.error,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.gName.isEmpty ? 'مجموعة #${group.seq}' : group.gName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      group.gNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              _ActiveChip(active: group.isActive),
            ],
          ),
          if ((group.code ?? '').isNotEmpty || (group.note ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if ((group.code ?? '').isNotEmpty)
                  Text(
                    'الكود: ${group.code}',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                if ((group.note ?? '').isNotEmpty)
                  Text(
                    group.note!,
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              PermissionGate(
                code: Perm.whatsappUpdate,
                child: _ActionButton(
                  icon: Icons.edit_rounded,
                  label: 'تعديل',
                  color: AppColors.accent,
                  onTap: () => _openEdit(context, ref),
                ),
              ),
              PermissionGate(
                code: Perm.whatsappToggle,
                child: _ActionButton(
                  icon: group.isActive
                      ? Icons.toggle_on_rounded
                      : Icons.toggle_off_rounded,
                  label: group.isActive ? 'تعطيل' : 'تفعيل',
                  color: group.isActive ? AppColors.success : AppColors.textMuted,
                  onTap: () => _toggle(context, ref),
                ),
              ),
              PermissionGate(
                code: Perm.whatsappDelete,
                child: _ActionButton(
                  icon: Icons.delete_outline_rounded,
                  label: 'حذف',
                  color: AppColors.error,
                  onTap: () => _confirmDelete(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openEdit(BuildContext context, WidgetRef ref) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _GroupFormDialog(
        initial: group,
        onSubmit: (payload) =>
            ref.read(whatsappGroupsProvider.notifier).update(group.seq, payload),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تعديل المجموعة')),
      );
    }
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final res = await ref.read(whatsappGroupsProvider.notifier).toggle(group.seq);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('حذف المجموعة #${group.seq}'),
        content: Text('حذف «${group.gName}» نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final res = await ref.read(whatsappGroupsProvider.notifier).delete(group.seq);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
    }
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.success : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? 'نشطة' : 'معطّلة',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// حوار إضافة/تعديل مجموعة — يتحقق من الحقول ويعرض خطأ الخادم
/// Add/edit group dialog — validates fields and shows the server error.
class _GroupFormDialog extends StatefulWidget {
  const _GroupFormDialog({required this.initial, required this.onSubmit});

  final WhatsAppGroupModel? initial;
  final Future<ServiceResult> Function(Map<String, dynamic> payload) onSubmit;

  @override
  State<_GroupFormDialog> createState() => _GroupFormDialogState();
}

class _GroupFormDialogState extends State<_GroupFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _number;
  late final TextEditingController _code;
  late final TextEditingController _note;
  bool _active = true;
  bool _saving = false;
  Map<String, dynamic> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    final g = widget.initial;
    _name = TextEditingController(text: g?.gName ?? '');
    _number = TextEditingController(text: g?.gNumber ?? '');
    _code = TextEditingController(text: g?.code ?? '');
    _note = TextEditingController(text: g?.note ?? '');
    _active = g?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _code.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _errorOf(String key) {
    final value = _serverErrors[key];
    if (value is List && value.isNotEmpty) return value.first.toString();
    if (value is String) return value;
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _serverErrors = const {};
    });

    final payload = <String, dynamic>{
      'g_name': _name.text.trim(),
      'g_number': WhatsAppGroupModel.normalizeNumber(_number.text),
      'code': _code.text.trim(),
      'note': _note.text.trim(),
      'is_active': _active,
    };

    final result = await widget.onSubmit(payload);
    if (!mounted) return;

    setState(() => _saving = false);

    if (result.success) {
      Navigator.pop(context, true);
      return;
    }

    final body = result.data;
    if (body is Map && body['errors'] is Map) {
      setState(() => _serverErrors = Map<String, dynamic>.from(body['errors'] as Map));
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message.isEmpty ? 'فشل حفظ المجموعة' : result.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;

    return AlertDialog(
      title: Text(editing ? 'تعديل مجموعة' : 'إضافة مجموعة'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _label('اسم المجموعة *'),
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(
                    isDense: true,
                    errorText: _errorOf('g_name'),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'الاسم مطلوب' : null,
                ),
                const SizedBox(height: 10),
                _label('معرّف المجموعة (بدون @g.us) *'),
                TextFormField(
                  controller: _number,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '120363xxxxxxxxx',
                    errorText: _errorOf('g_number'),
                  ),
                  validator: (v) {
                    final n = WhatsAppGroupModel.normalizeNumber(v ?? '');
                    if (n.isEmpty) return 'معرّف المجموعة مطلوب';
                    if (!RegExp(r'^[0-9A-Za-z._-]+$').hasMatch(n)) {
                      return 'معرّف المجموعة غير صالح';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                _label('الكود (اختياري)'),
                TextFormField(
                  controller: _code,
                  decoration: InputDecoration(isDense: true, errorText: _errorOf('code')),
                ),
                const SizedBox(height: 10),
                _label('الملاحظة (اختياري)'),
                TextFormField(
                  controller: _note,
                  maxLines: 2,
                  decoration: InputDecoration(isDense: true, errorText: _errorOf('note')),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('نشطة', style: TextStyle(fontSize: 13)),
                  value: _active,
                  onChanged: _saving ? null : (v) => setState(() => _active = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Icon(editing ? Icons.save_rounded : Icons.add_rounded, size: 18),
          label: Text(_saving ? 'جارٍ الحفظ…' : (editing ? 'حفظ التعديلات' : 'إضافة')),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text(text, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      );
}
