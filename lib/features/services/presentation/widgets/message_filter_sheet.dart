import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/message_filter.dart';
import '../../data/models/provider_model.dart';
import '../../data/models/service_model.dart';

/// نافذة الفلترة المتقدمة والفرز — تُعيد فلتراً كاملاً عند «تطبيق»
/// The advanced filter/sort sheet — returns a complete filter on "apply".
class MessageFilterSheet extends StatefulWidget {
  const MessageFilterSheet({
    required this.initial,
    required this.isWhatsapp,
    this.providers = const [],
    this.services = const [],
    super.key,
  });

  final MessageFilter initial;

  /// يحدّد الخيارات المتاحة: المرفق ورمز الخطأ وترتيب الحالة لواتساب فقط
  /// Decides the available options: file, error code, and status sorting are WhatsApp-only.
  final bool isWhatsapp;
  final List<ProviderModel> providers;
  final List<ServiceModel> services;

  @override
  State<MessageFilterSheet> createState() => _MessageFilterSheetState();
}

class _MessageFilterSheetState extends State<MessageFilterSheet> {
  late MessageFilter _draft;
  late final TextEditingController _errorCtrl;
  late final TextEditingController _attemptsCtrl;

  static const _sortLabels = <String, String>{
    'created_at': 'التاريخ',
    'id': 'المعرّف',
    'mobile': 'الرقم',
    'attempts': 'المحاولات',
    'status': 'الحالة',
  };

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _errorCtrl = TextEditingController(text: _draft.errorCode);
    _attemptsCtrl = TextEditingController(
      text: _draft.minAttempts > 0 ? _draft.minAttempts.toString() : '',
    );
  }

  @override
  void dispose() {
    _errorCtrl.dispose();
    _attemptsCtrl.dispose();
    super.dispose();
  }

  /// خيارات الفرز المناسبة للقناة — الرسائل النصية بلا "ترتيب بالحالة" (حالتها واحدة في الطابور)
  /// The channel's sort options — SMS has no status sort because its queue state is uniform.
  Map<String, String> get _sortOptions => widget.isWhatsapp
      ? _sortLabels
      : Map.fromEntries(_sortLabels.entries.where((e) => e.key != 'status'));

  String get _sortValue => _sortOptions.containsKey(_draft.sort) ? _draft.sort : 'created_at';

  Future<void> _pickDate({required bool isFrom}) async {
    final current = isFrom ? _draft.from : _draft.to;
    final parsed = current.isNotEmpty ? DateTime.tryParse(current) : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    final text = '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';

    setState(() {
      _draft = isFrom ? _draft.copyWith(from: text) : _draft.copyWith(to: text);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('تصفية وفرز',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _draft = _draft.clearedAdvanced();
                    _errorCtrl.clear();
                    _attemptsCtrl.clear();
                  }),
                  child: const Text('مسح'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _label('المصدر'),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'all', label: Text('الكل')),
                ButtonSegment(value: 'queue', label: Text('الطابور')),
                ButtonSegment(value: 'archive', label: Text('الأرشيف')),
              ],
              selected: {_draft.source},
              onSelectionChanged: (s) => setState(() => _draft = _draft.copyWith(source: s.first)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _DateField(
                    label: 'من تاريخ',
                    value: _draft.from,
                    onPick: () => _pickDate(isFrom: true),
                    onClear: () => setState(() => _draft = _draft.copyWith(from: '')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DateField(
                    label: 'إلى تاريخ',
                    value: _draft.to,
                    onPick: () => _pickDate(isFrom: false),
                    onClear: () => setState(() => _draft = _draft.copyWith(to: '')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.providers.isNotEmpty) ...[
              _label('المزوّد'),
              DropdownButtonFormField<int>(
                value: _draft.providerId,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('كل المزوّدين')),
                  for (final p in widget.providers)
                    DropdownMenuItem(
                      value: p.providerId,
                      child: Text('${p.providerName} (#${p.providerId})',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _draft = _draft.copyWith(providerId: v ?? 0)),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.services.isNotEmpty) ...[
              _label('الخدمة'),
              DropdownButtonFormField<int>(
                value: _draft.serviceId,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('كل الخدمات')),
                  for (final s in widget.services)
                    DropdownMenuItem(
                      value: s.serviceId,
                      child: Text('${s.serviceName} (${s.serviceType ?? '—'})',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _draft = _draft.copyWith(serviceId: v ?? 0)),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('أقل عدد محاولات'),
                      TextField(
                        controller: _attemptsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true, hintText: '0'),
                        onChanged: (v) => setState(() {
                          _draft = _draft.copyWith(minAttempts: int.tryParse(v.trim()) ?? 0);
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (widget.isWhatsapp)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label('المرفق'),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'all', label: Text('الكل')),
                            ButtonSegment(value: 'yes', label: Text('مرفق')),
                            ButtonSegment(value: 'no', label: Text('نصي')),
                          ],
                          selected: {_draft.hasFile},
                          onSelectionChanged: (s) =>
                              setState(() => _draft = _draft.copyWith(hasFile: s.first)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (widget.isWhatsapp) ...[
              const SizedBox(height: 12),
              _label('رمز الخطأ'),
              TextField(
                controller: _errorCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'TRANSIENT_NET…',
                ),
                onChanged: (v) => setState(() => _draft = _draft.copyWith(errorCode: v.trim())),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('الترتيب حسب'),
                      DropdownButtonFormField<String>(
                        value: _sortValue,
                        isExpanded: true,
                        decoration: const InputDecoration(isDense: true),
                        items: [
                          for (final entry in _sortOptions.entries)
                            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                        ],
                        onChanged: (v) => setState(() => _draft = _draft.copyWith(sort: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('الاتجاه'),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: 'desc',
                            icon: Icon(Icons.south_rounded, size: 16),
                            label: Text('تنازلي'),
                          ),
                          ButtonSegment(
                            value: 'asc',
                            icon: Icon(Icons.north_rounded, size: 16),
                            label: Text('تصاعدي'),
                          ),
                        ],
                        selected: {_draft.dir},
                        onSelectionChanged: (s) =>
                            setState(() => _draft = _draft.copyWith(dir: s.first)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context, _draft),
                    icon: const Icon(Icons.filter_alt_rounded, size: 18),
                    label: const Text('تطبيق'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      );
}

/// حقل تاريخ بسيط بزر اختيار وزر مسح
/// A simple date field with pick and clear buttons.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(label,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 15, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value.isEmpty ? 'غير محدد' : value,
                    style: TextStyle(
                      fontSize: 12,
                      color: value.isEmpty ? AppColors.textMuted : AppColors.textPrimary,
                    ),
                  ),
                ),
                if (value.isNotEmpty)
                  InkWell(
                    onTap: onClear,
                    child: const Icon(Icons.close_rounded, size: 15, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
