import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/message_filter.dart';
import '../../data/models/provider_model.dart';
import '../../data/models/service_model.dart';

/// نافذة الفلترة والفرز — مضغوطة ومنظّمة في أقسام، بارتفاع محدود
/// The filter/sort sheet — compact, sectioned, and height-capped.
///
/// الحقول مصفوفة في عمودين بعرض متساوٍ وارتفاع صغير (38)؛ القيم المختارة تظهر في نفس زر التاريخ،
/// والأقسام مفصولة بعناوين صغيرة. كل خيار يخصّ القناة: المرفق ورمز الخطأ وترتيب الحالة لواتساب فقط.
/// Fields sit in two equal columns at a 38px height; a chosen date shows inside its own button; small
/// section titles separate the groups. Channel-specific options are hidden for SMS.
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
    'updated_at': 'تاريخ الإرسال/التعديل',
    'created_at': 'تاريخ الإنشاء',
    'id': 'المعرّف',
    'mobile': 'الرقم',
    'attempts': 'المحاولات',
    'status': 'الحالة',
  };

  /// خيارات الفرز المناسبة للقناة — الرسائل النصية بلا «ترتيب بالحالة» (حالتها واحدة في الطابور)
  /// The channel's sort options — SMS has no status sort because its queue state is uniform.
  Map<String, String> get _sortOptions => widget.isWhatsapp
      ? _sortLabels
      : Map.fromEntries(_sortLabels.entries.where((e) => e.key != 'status'));

  String get _sortValue => _sortOptions.containsKey(_draft.sort) ? _draft.sort : 'updated_at';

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

  Future<void> _pickDate({
    required String current,
    required ValueChanged<String> onPicked,
  }) async {
    final parsed = current.isNotEmpty ? DateTime.tryParse(current) : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    onPicked(
      '${picked.year.toString().padLeft(4, '0')}-'
      '${picked.month.toString().padLeft(2, '0')}-'
      '${picked.day.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _title('النطاق'),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final entry in const {
                            'all': 'الكل',
                            'queue': 'الطابور',
                            'archive': 'الأرشيف',
                          }.entries)
                            _chip(
                              label: entry.value,
                              selected: _draft.source == entry.key,
                              onTap: () => setState(
                                () => _draft = _draft.copyWith(source: entry.key),
                              ),
                            ),
                        ],
                      ),
                      if (widget.isWhatsapp) ...[
                        _title('نوع الوجهة'),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final entry in const {
                              'all': 'الكل',
                              'phone': 'أرقام',
                              'group': 'مجموعات',
                            }.entries)
                              _chip(
                                label: entry.value,
                                selected: _draft.destination == entry.key,
                                onTap: () => setState(
                                  () => _draft = _draft.copyWith(destination: entry.key),
                                ),
                              ),
                          ],
                        ),
                      ],
                      _title('تاريخ الإنشاء'),
                      _pair(
                        _dateButton(
                          isFrom: true,
                          value: _draft.from,
                          onPick: () => _pickDate(
                            current: _draft.from,
                            onPicked: (v) => setState(() => _draft = _draft.copyWith(from: v)),
                          ),
                          onClear: () => setState(() => _draft = _draft.copyWith(from: '')),
                        ),
                        _dateButton(
                          isFrom: false,
                          value: _draft.to,
                          onPick: () => _pickDate(
                            current: _draft.to,
                            onPicked: (v) => setState(() => _draft = _draft.copyWith(to: v)),
                          ),
                          onClear: () => setState(() => _draft = _draft.copyWith(to: '')),
                        ),
                      ),
                      _title('تاريخ الإرسال / التعديل'),
                      _pair(
                        _dateButton(
                          isFrom: true,
                          value: _draft.updatedFrom,
                          onPick: () => _pickDate(
                            current: _draft.updatedFrom,
                            onPicked: (v) =>
                                setState(() => _draft = _draft.copyWith(updatedFrom: v)),
                          ),
                          onClear: () =>
                              setState(() => _draft = _draft.copyWith(updatedFrom: '')),
                        ),
                        _dateButton(
                          isFrom: false,
                          value: _draft.updatedTo,
                          onPick: () => _pickDate(
                            current: _draft.updatedTo,
                            onPicked: (v) => setState(() => _draft = _draft.copyWith(updatedTo: v)),
                          ),
                          onClear: () => setState(() => _draft = _draft.copyWith(updatedTo: '')),
                        ),
                      ),
                      if (widget.providers.isNotEmpty || widget.services.isNotEmpty) ...[
                        _title('الوجهة'),
                        _pair(
                          widget.providers.isEmpty
                              ? const SizedBox.shrink()
                              : _dropdown<int>(
                                  value: _draft.providerId,
                                  items: [
                                    const DropdownMenuItem(value: 0, child: Text('كل المزوّدين')),
                                    for (final p in widget.providers)
                                      DropdownMenuItem(
                                        value: p.providerId,
                                        child: Text(
                                          '${p.providerName} (#${p.providerId})',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) => setState(
                                    () => _draft = _draft.copyWith(providerId: v ?? 0),
                                  ),
                                ),
                          widget.services.isEmpty
                              ? const SizedBox.shrink()
                              : _dropdown<int>(
                                  value: _draft.serviceId,
                                  items: [
                                    const DropdownMenuItem(value: 0, child: Text('كل الخدمات')),
                                    for (final s in widget.services)
                                      DropdownMenuItem(
                                        value: s.serviceId,
                                        child: Text(
                                          s.serviceName,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) => setState(
                                    () => _draft = _draft.copyWith(serviceId: v ?? 0),
                                  ),
                                ),
                        ),
                      ],
                      _title('خصائص'),
                      _pair(
                        _compactField(
                          controller: _attemptsCtrl,
                          hint: 'أقل محاولات',
                          keyboardType: TextInputType.number,
                          onChanged: (v) => setState(
                            () => _draft = _draft.copyWith(minAttempts: int.tryParse(v.trim()) ?? 0),
                          ),
                        ),
                        widget.isWhatsapp
                            ? _compactField(
                                controller: _errorCtrl,
                                hint: 'رمز الخطأ',
                                onChanged: (v) =>
                                    setState(() => _draft = _draft.copyWith(errorCode: v.trim())),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (widget.isWhatsapp) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final entry in const {
                              'all': 'كل المرفقات',
                              'yes': 'بمرفق',
                              'no': 'نصّي فقط',
                            }.entries)
                              _chip(
                                label: entry.value,
                                selected: _draft.hasFile == entry.key,
                                onTap: () => setState(
                                  () => _draft = _draft.copyWith(hasFile: entry.key),
                                ),
                              ),
                          ],
                        ),
                      ],
                      _title('الترتيب'),
                      _pair(
                        _dropdown<String>(
                          value: _sortValue,
                          items: [
                            for (final entry in _sortOptions.entries)
                              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                          ],
                          onChanged: (v) =>
                              setState(() => _draft = _draft.copyWith(sort: v ?? _sortValue)),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: _chip(
                                label: 'تنازلي',
                                icon: Icons.south_rounded,
                                selected: _draft.dir == 'desc',
                                onTap: () => setState(() => _draft = _draft.copyWith(dir: 'desc')),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _chip(
                                label: 'تصاعدي',
                                icon: Icons.north_rounded,
                                selected: _draft.dir == 'asc',
                                onTap: () => setState(() => _draft = _draft.copyWith(dir: 'asc')),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _footer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      child: Row(
        children: [
          Icon(Icons.tune_rounded, size: 17, color: AppColors.primary),
          const SizedBox(width: 6),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('تصفية وفرز',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                Text(
                  'تُطبَّق على كل التبويبات — العدّادات تتغيّر معها جميعاً',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _draft = _draft.clearedAdvanced();
              _errorCtrl.clear();
              _attemptsCtrl.clear();
            }),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('مسح', style: TextStyle(fontSize: 12)),
          ),
          IconButton(
            tooltip: 'إغلاق',
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 38,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                child: const Text('إلغاء'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 38,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                onPressed: () => Navigator.pop(context, _draft),
                icon: const Icon(Icons.filter_alt_rounded, size: 16),
                label: const Text('تطبيق'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
      );

  /// صف بعمودين متساويين — أساس التصفيف المضغوط
  /// A two-equal-column row — the compact layout's basis.
  Widget _pair(Widget left, Widget right) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 8),
        Expanded(child: right),
      ],
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: selected ? Colors.white : AppColors.textSecondary),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: selected ? Colors.white : AppColors.textSecondary,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateButton({
    required bool isFrom,
    required String value,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    final hasValue = value.isNotEmpty;

    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 13,
              color: hasValue ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                hasValue ? value : (isFrom ? 'من تاريخ' : 'إلى تاريخ'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: hasValue ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
            ),
            if (hasValue)
              InkWell(
                onTap: onClear,
                child: const Icon(Icons.close_rounded, size: 14, color: AppColors.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  Widget _compactField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          filled: true,
          fillColor: AppColors.surfaceSubtle,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border),
          ),
        ),
      ),
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          icon: const Icon(Icons.expand_more_rounded, size: 16),
          style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
