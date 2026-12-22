import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../data/models/provider_model.dart';
import '../../../data/models/provider_subscription_model.dart';
import '../../../data/models/whatsapp_group_model.dart';
import '../../../providers/messages_provider.dart';
import '../../../providers/services_providers.dart';

/// إرسال رسالة — طابور أو مباشر، مع اختيار الوجهة من الاشتراكات النشطة
/// Compose a message — queue or direct, with the destination picked from active subscriptions.
///
/// «الإرسال المباشر» لا يتجاوز خطّ الإرسال: تُدرَج الرسالة أولاً في الطابور (فيبقى لها أثر حتى لو
/// فشل الإرسال)، ثم تُستدعى `send-now` على المعرّف الناتج. ولا يظهر الخيار إلا لمن يملك
/// `whatsapp.toggle` لأن الخادم يرفضه بلا هذا الكود.
/// "Direct" never bypasses the pipeline: the row is enqueued first (so it leaves a trace even when
/// sending fails), then `send-now` runs on the resulting id. The option is hidden without
/// `whatsapp.toggle` because the server refuses it.
class MessageComposeScreen extends ConsumerStatefulWidget {
  const MessageComposeScreen({required this.channel, super.key});

  final MessageChannel channel;

  @override
  ConsumerState<MessageComposeScreen> createState() => _MessageComposeScreenState();
}

class _MessageComposeScreenState extends ConsumerState<MessageComposeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _numbersCtrl = TextEditingController();
  final _textCtrl = TextEditingController();
  final _customerCtrl = TextEditingController();
  final _fileNameCtrl = TextEditingController();
  final _filePathCtrl = TextEditingController();
  final _fileTypeCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  final _groupSearchCtrl = TextEditingController();

  bool _busy = false;
  bool _byGroups = false;
  bool _loadingGroups = false;
  List<WhatsAppGroupModel> _groups = const [];
  final Set<int> _selectedGroupIds = {};
  bool _direct = false;
  bool _loadingDestinations = true;
  List<_Destination> _destinations = const [];
  _Destination? _destination;

  bool get _isWhatsapp => widget.channel == MessageChannel.whatsapp;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadDestinations);
    if (_isWhatsapp) Future.microtask(_loadGroups);
  }

  @override
  void dispose() {
    for (final c in [
      _numbersCtrl,
      _textCtrl,
      _customerCtrl,
      _fileNameCtrl,
      _filePathCtrl,
      _fileTypeCtrl,
      _captionCtrl,
      _groupSearchCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// تحميل الوجهات: مزوّدون ← اشتراكاتهم النشطة، مفلترة على نوع القناة
  /// Load destinations: providers → their active subscriptions, filtered to the channel's type.
  Future<void> _loadDestinations() async {
    final repo = ref.read(providerRepositoryProvider);
    final wanted = _isWhatsapp ? 'WHATSAPP' : null;

    try {
      final providers = await repo.fetchProviders(limit: 100);
      final destinations = <_Destination>[];

      for (final ProviderModel provider in providers) {
        final subs = await repo.fetchSubscriptions(provider.providerId);
        for (final ProviderSubscriptionModel sub in subs) {
          if (!sub.isEnabled) continue;
          if (wanted != null && (sub.serviceType ?? '') != wanted) continue;
          if (wanted == null &&
              !const ['URL', 'FIREBASE'].contains((sub.serviceType ?? '').toUpperCase())) {
            continue;
          }
          destinations.add(_Destination(provider: provider, subscription: sub));
        }
      }

      if (!mounted) return;
      setState(() {
        _destinations = destinations;
        _destination = destinations.isNotEmpty ? destinations.first : null;
        _loadingDestinations = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDestinations = false);
    }
  }

  /// تحميل المجموعات النشطة فقط لاختيار وجهة الإرسال
  /// Load active groups only for the send-destination picker.
  Future<void> _loadGroups() async {
    if (!_isWhatsapp) return;
    if (mounted) setState(() => _loadingGroups = true);
    try {
      final page = await ref
          .read(whatsappGroupRepositoryProvider)
          .fetchGroups(active: true, limit: 200);
      if (!mounted) return;
      setState(() {
        _groups = page.rows;
        _loadingGroups = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingGroups = false);
    }
  }

  /// الحد الأقصى للوجهات: 20 للإرسال المباشر، 50 للطابور
  /// Destination ceiling: 20 for direct send, 50 for the queue.
  int get _maxTargets => _direct && _isWhatsapp ? 20 : 50;

  void _toggleGroup(WhatsAppGroupModel group) {
    if (_selectedGroupIds.contains(group.seq)) {
      setState(() => _selectedGroupIds.remove(group.seq));
      return;
    }
    if (_selectedGroupIds.length >= _maxTargets) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الحد الأقصى $_maxTargets مجموعة في الطلب الواحد')),
      );
      return;
    }
    setState(() => _selectedGroupIds.add(group.seq));
  }

  /// تطبيع الرقم اليمني: إزالة الفواصل، ثم `0` بادئة ← `967`، ثم تسعة أرقام تبدأ بـ7 ← `967`
  /// Normalise a Yemeni number: strip separators, then a leading 0 → 967, then a 9-digit 7… → 967.
  static String normalizeNumber(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith('0')) {
      digits = '967${digits.substring(1)}';
    } else if (digits.length == 9 && digits.startsWith('7')) {
      digits = '967$digits';
    }

    return digits;
  }

  List<String> _numbers() => _numbersCtrl.text
      .split(RegExp(r'[,\n\s;]+'))
      .map((e) => normalizeNumber(e.trim()))
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();

  bool _validNumber(String n) => n.length >= 11 && n.length <= 15;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isWhatsapp
                ? 'لا يوجد اشتراك واتساب نشط — أضِف/فعّل اشتراكاً أولاً'
                : 'لا يوجد اشتراك SMS نشط — أضِف/فعّل اشتراكاً أولاً',
          ),
        ),
      );
      return;
    }

    if (_byGroups && !_isWhatsapp) {
      return;
    }

    List<String> valid = const [];
    List<int> selectedIds = const [];

    if (_byGroups) {
      selectedIds = _selectedGroupIds.toList();
      if (selectedIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اختر مجموعة واحدة على الأقل')),
        );
        return;
      }
      if (selectedIds.length > _maxTargets) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('الحد الأقصى $_maxTargets مجموعة في الطلب الواحد')),
        );
        return;
      }
    } else {
      final numbers = _numbers();
      valid = numbers.where(_validNumber).toList();
      if (valid.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أدخل رقماً واحداً صالحاً على الأقل')),
        );
        return;
      }
    }

    if (_textCtrl.text.trim().isEmpty && !(_isWhatsapp && _filePathCtrl.text.trim().isNotEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نص الرسالة مطلوب (أو مرفق مع تعليق)')),
      );
      return;
    }

    setState(() => _busy = true);

    final payload = <String, dynamic>{
      if (_byGroups) 'group_ids': selectedIds else 'mobile_nos': valid,
      'msg_text': _textCtrl.text.trim(),
      'mode': _direct ? 'direct' : 'queue',
      if (_customerCtrl.text.trim().isNotEmpty) 'customer_name': _customerCtrl.text.trim(),
      'provider_id': _destination!.subscription.providerId,
      'service_id': _destination!.subscription.serviceId,
      if (_isWhatsapp) ...{
        if (_fileNameCtrl.text.trim().isNotEmpty) 'file_name': _fileNameCtrl.text.trim(),
        if (_filePathCtrl.text.trim().isNotEmpty) 'file_path': _filePathCtrl.text.trim(),
        if (_fileTypeCtrl.text.trim().isNotEmpty) 'file_type': _fileTypeCtrl.text.trim(),
        if (_captionCtrl.text.trim().isNotEmpty) 'caption': _captionCtrl.text.trim(),
      },
    };

    final repo = _isWhatsapp
        ? ref.read(whatsappRepositoryProvider)
        : ref.read(smsRepositoryProvider);

    final result = await repo.enqueue(payload);

    if (!mounted) return;
    setState(() => _busy = false);

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message.isEmpty ? 'تم إرسال الرسالة' : result.message),
          backgroundColor: AppColors.success,
        ),
      );
      ref.read(messagesProvider(widget.channel).notifier).refresh();
      Navigator.pop(context);
      return;
    }

    // فشل: نعرض **سبب الخادم الفعلي** (مفتاح/جلسة/حقل) لا عبارة عامة
    // Failure: show the server's actual reason (key/session/field), never a generic phrase.
    var message = result.message.trim();
    final data = result.data;

    if (data is Map) {
      final results = data['results'];
      if (results is List) {
        for (final entry in results) {
          if (entry is Map &&
              entry['status'] != 'sent' &&
              (entry['message'] ?? '').toString().trim().isNotEmpty) {
            message = entry['message'].toString();
            break;
          }
        }
      }

      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) message = first.first.toString();
      }
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message.isEmpty ? 'فشل إرسال الرسالة' : message),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 7),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSendNow = ref.watch(
      authNotifierProvider.select(
        (a) => a.can(_isWhatsapp ? Perm.whatsappToggle : Perm.smsToggle),
      ),
    );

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
        title: Text(_isWhatsapp ? 'إرسال واتساب' : 'إرسال رسالة نصية'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('الوجهة'),
              if (_loadingDestinations)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_destinations.isEmpty)
                _NoDestinationCard(isWhatsapp: _isWhatsapp)
              else
                DropdownButtonFormField<_Destination>(
                  value: _destination,
                  isExpanded: true,
                  decoration: const InputDecoration(isDense: true),
                  items: [
                    for (final d in _destinations)
                      DropdownMenuItem(
                        value: d,
                        child: Text(d.label, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _destination = v),
                ),
              if (_destination != null && _destination!.missingSecret)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'تحذير: هذا الاشتراك ينقصه معرّف الجلسة أو المفتاح — الإرسال سيفشل حتى يُستكمل.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.error),
                  ),
                ),
              const SizedBox(height: 14),
              if (_isWhatsapp) ...[
                _sectionTitle('نوع المستلم'),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.phone_rounded, size: 17),
                      label: Text('أرقام'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.groups_rounded, size: 17),
                      label: Text('مجموعات'),
                    ),
                  ],
                  selected: {_byGroups},
                  onSelectionChanged: (s) => setState(() => _byGroups = s.first),
                ),
                const SizedBox(height: 14),
              ],
              if (!_byGroups) ...[
                _sectionTitle('الأرقام (مفصولة بفواصل أو أسطر) *'),
                TextFormField(
                  controller: _numbersCtrl,
                  minLines: 2,
                  maxLines: 4,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: '9677xxxxxxxx, 7xxxxxxxx',
                    isDense: true,
                  ),
                  validator: (v) {
                    final numbers = (v ?? '')
                        .split(RegExp(r'[,\n\s;]+'))
                        .map((e) => normalizeNumber(e.trim()))
                        .where((e) => e.isNotEmpty)
                        .toList();
                    if (numbers.isEmpty) return 'الأرقام مطلوبة';
                    if (!numbers.any(_validNumber)) return 'لا يوجد رقم صالح';
                    return null;
                  },
                ),
                if (_numbers().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${_numbers().where(_validNumber).length} رقم صالح'
                      '${_numbers().where((n) => !_validNumber(n)).isNotEmpty ? ' · ${_numbers().where((n) => !_validNumber(n)).length} مرفوض' : ''}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ),
              ] else ...[
                _buildGroupPicker(),
              ],
              const SizedBox(height: 14),
              _sectionTitle('نص الرسالة *'),
              TextFormField(
                controller: _textCtrl,
                minLines: 3,
                maxLines: 8,
                maxLength: 4000,
                decoration: const InputDecoration(isDense: true),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'نص الرسالة مطلوب' : null,
              ),
              const SizedBox(height: 6),
              _sectionTitle('اسم العميل'),
              TextFormField(
                controller: _customerCtrl,
                decoration: const InputDecoration(isDense: true),
              ),
              if (_isWhatsapp) ...[
                const SizedBox(height: 16),
                _sectionTitle('المرفق (اختياري)'),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _fileNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'اسم الملف',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _fileTypeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'النوع (IMAGE/PDF…)',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _filePathCtrl,
                  decoration: const InputDecoration(labelText: 'مسار الملف', isDense: true),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _captionCtrl,
                  decoration: const InputDecoration(labelText: 'التعليق (Caption)', isDense: true),
                ),
              ],
              const SizedBox(height: 18),
              _sectionTitle('طريقة الإرسال'),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(
                    value: false,
                    icon: Icon(Icons.queue_rounded, size: 17),
                    label: Text('إدراج في الطابور'),
                  ),
                  if (_isWhatsapp && canSendNow)
                    const ButtonSegment(
                      value: true,
                      icon: Icon(Icons.bolt_rounded, size: 17),
                      label: Text('إرسال مباشر'),
                    ),
                ],
                selected: {_direct && _isWhatsapp && canSendNow},
                onSelectionChanged: (s) => setState(() => _direct = s.first),
              ),
              const SizedBox(height: 6),
              Text(
                _direct && _isWhatsapp && canSendNow
                    ? 'ستُرسل الآن عبر البوابة، ولن تنتظر دورة الطابور.'
                    : 'تُدرج الرسالة في الطابور وتُرسلها مهمة أوراكل في دورتها القادمة.',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _busy ? null : _submit,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(_direct ? Icons.bolt_rounded : Icons.send_rounded),
                label: Text(
                  _busy
                      ? 'جارٍ التنفيذ…'
                      : (_direct ? 'إرسال مباشر الآن' : 'إدراج في الطابور'),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupPicker() {
    final query = _groupSearchCtrl.text.trim().toLowerCase();
    final filtered = _groups.where((g) {
      if (query.isEmpty) return true;
      return g.gName.toLowerCase().contains(query) ||
          g.gNumber.toLowerCase().contains(query) ||
          (g.code ?? '').toLowerCase().contains(query) ||
          (g.note ?? '').toLowerCase().contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle('المجموعات (اختيار متعدد) *')),
            Text(
              'المحدد: ${_selectedGroupIds.length}',
              style: TextStyle(fontSize: 11.5, color: AppColors.primary, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        TextField(
          controller: _groupSearchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'بحث في المجموعات النشطة...',
            isDense: true,
            prefixIcon: Icon(Icons.search_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 8),
        if (_loadingGroups)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_groups.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Text(
              'لا توجد مجموعات نشطة. افتح «مجموعات واتساب» وأضف/فعّل مجموعة أولاً.',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          )
        else if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text('لا مجموعات بهذا البحث', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ),
          )
        else
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final g = filtered[i];
                return CheckboxListTile(
                  dense: true,
                  value: _selectedGroupIds.contains(g.seq),
                  onChanged: (_) => _toggleGroup(g),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    g.gName.isEmpty ? 'مجموعة #${g.seq}' : g.gName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    g.gNumber,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 4),
        Text(
          _direct && _isWhatsapp
              ? 'الحد الأقصى للإرسال المباشر: 20 مجموعة'
              : 'الحد الأقصى للطابور: 50 مجموعة',
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      );
}

/// وجهة إرسال واحدة — مزوّد + اشتراك
/// One send destination — a provider plus its subscription.
class _Destination {
  const _Destination({required this.provider, required this.subscription});

  final ProviderModel provider;
  final ProviderSubscriptionModel subscription;

  String get label {
    final service = subscription.serviceName ?? 'خدمة #${subscription.serviceId ?? '—'}';
    final type = subscription.serviceType ?? '';
    return '${provider.providerName} · $service${type.isNotEmpty ? ' ($type)' : ''}';
  }

  bool get missingSecret => !subscription.hasSession || !subscription.hasToken;
}

/// حالة «لا وجهة» — اليوم تظهر حين لا يوجد اشتراك نشط للقناة
/// The "no destination" state — shown when the channel has no active subscription.
class _NoDestinationCard extends StatelessWidget {
  const _NoDestinationCard({required this.isWhatsapp});

  final bool isWhatsapp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isWhatsapp
                  ? 'لا يوجد اشتراك واتساب نشط. افتح «المزودون ← الاشتراكات» وفعّل اشتراكاً بمعرّف جلسة ومفتاح.'
                  : 'لا يوجد اشتراك SMS نشط. افتح «المزودون ← الاشتراكات» وفعّل اشتراكاً بخدمة URL أو FIREBASE.',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
