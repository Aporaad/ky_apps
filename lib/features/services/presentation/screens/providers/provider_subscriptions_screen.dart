import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../data/models/provider_subscription_model.dart';
import '../../../data/models/service_model.dart';
import '../../../data/models/subscription_probe_result.dart';
import '../../../data/repositories/provider_repository.dart';
import '../../../data/repositories/service_result.dart';
import '../../../providers/providers_provider.dart';
import '../../../providers/service_config_provider.dart';
import '../../../providers/services_providers.dart';
import '../../widgets/wide_dialog.dart';

/// اشتراكات مزوّد — استعراض كل التفاصيل (بما فيها الأسرار)، تعديل، تفعيل/تعطيل، فحص اتصال
/// A provider's subscriptions — full details (secrets included), edit, toggle, connection probe.
class ProviderSubscriptionsScreen extends ConsumerWidget {
  const ProviderSubscriptionsScreen({
    required this.providerId,
    required this.providerName,
    super.key,
  });

  final int providerId;
  final String providerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(providerSubscriptionsProvider(providerId));
    final services = ref.watch(serviceConfigProvider).services;
    final nameById = {for (final s in services) s.serviceId: s.serviceName};

    void refresh() => ref.invalidate(providerSubscriptionsProvider(providerId));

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
        title: Text('اشتراكات $providerName'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: refresh,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'إضافة اشتراك',
        onPressed: () => _openForm(
          context,
          ref,
          providerId: providerId,
          services: services,
          onSaved: refresh,
        ),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text('فشل تحميل الاشتراكات',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: refresh, child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
        data: (subs) => subs.isEmpty
            ? const Center(
                child: Text('لا توجد اشتراكات لهذا المزود',
                    style: TextStyle(color: AppColors.textMuted)),
              )
            : RefreshIndicator(
                onRefresh: () async => refresh(),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: subs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _SubscriptionCard(
                    providerId: providerId,
                    sub: subs[i],
                    serviceName: nameById[subs[i].serviceId],
                    onChanged: refresh,
                    services: services,
                  ),
                ),
              ),
      ),
    );
  }
}

/// بطاقة اشتراك واحدة
/// One subscription card.
class _SubscriptionCard extends ConsumerWidget {
  const _SubscriptionCard({
    required this.providerId,
    required this.sub,
    required this.onChanged,
    required this.services,
    this.serviceName,
  });

  final int providerId;
  final ProviderSubscriptionModel sub;
  final VoidCallback onChanged;
  final List<ServiceModel> services;
  final String? serviceName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(providerRepositoryProvider);
    final enabled = sub.isEnabled;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: enabled ? AppColors.border : AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  serviceName ?? sub.serviceName ?? 'خدمة #${sub.serviceId ?? '—'}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (enabled ? AppColors.success : AppColors.error).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  enabled ? 'مفعّل' : 'موقوف',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: enabled ? AppColors.success : AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'الخدمة: ${sub.serviceName ?? serviceName ?? '—'}'
            '${sub.serviceType != null ? ' · ${sub.serviceType}' : ''}'
            ' · #${sub.serviceId ?? '—'}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _chip('محاولات ${sub.sendAttemptCnt ?? '—'}'),
              _chip('أرشفة ${sub.sentArchive == 1 ? 'نعم' : 'لا'}'),
              _chip(sub.hasToken || sub.token == '***' ? 'مفتاح ✓' : 'مفتاح —',
                  danger: !(sub.hasToken || sub.token == '***')),
              _chip(sub.hasSession || sub.password == '***' ? 'جلسة ✓' : 'جلسة —',
                  danger: !(sub.hasSession || sub.password == '***')),
            ],
          ),
          if (sub.url != null) ...[
            const SizedBox(height: 6),
            Text(
              sub.url!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
          const Divider(height: 18),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => _openDetails(context, ref),
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('تفاصيل'),
              ),
              TextButton.icon(
                onPressed: () => _openEdit(context, ref),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('تعديل'),
              ),
              TextButton.icon(
                onPressed: () => _toggle(context, repo),
                icon: Icon(
                  enabled ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                  size: 19,
                  color: enabled ? AppColors.success : AppColors.textMuted,
                ),
                label: Text(enabled ? 'تعطيل' : 'تفعيل'),
              ),
              TextButton.icon(
                onPressed: () => _probe(context, repo),
                icon: const Icon(Icons.network_check_rounded, size: 17),
                label: const Text('فحص الاتصال'),
              ),
              TextButton.icon(
                onPressed: () => _reveal(context, ref),
                icon: const Icon(Icons.key_rounded, size: 17),
                label: const Text('الأسرار'),
              ),
              TextButton.icon(
                onPressed: () => _delete(context, repo),
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.error),
                label: const Text('حذف', style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, {bool danger = false}) {
    final color = danger ? AppColors.error : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 10, color: color)),
    );
  }

  /// تعديل: نجلب الأسرار الحقيقية أولاً لتظهر في الحقول وتُحرَّر مباشرة
  /// Edit: fetch the real secrets first so every field is visible and directly editable.
  Future<void> _openEdit(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(providerRepositoryProvider).revealSubscription(providerId, sub.id);

    if (!context.mounted) return;

    final secrets = result.success && result.data is Map
        ? Map<String, dynamic>.from(result.data as Map)
        : null;

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }

    await _openForm(
      context,
      ref,
      providerId: providerId,
      services: services,
      existing: sub,
      secrets: secrets,
      onSaved: onChanged,
    );
  }

  Future<void> _toggle(BuildContext context, ProviderRepository repo) async {
    final result = await repo.toggleSubscription(sub.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) onChanged();
  }

  Future<void> _delete(BuildContext context, ProviderRepository repo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الاشتراك'),
        content: Text('حذف الاشتراك #${sub.id} نهائياً؟'),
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

    final result = await repo.deleteSubscription(sub.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) onChanged();
  }

  Future<void> _probe(BuildContext context, ProviderRepository repo) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final result = await repo.testSubscription(sub.id);

    if (context.mounted) Navigator.pop(context); // أغلق مؤشر الانتظار

    if (!context.mounted) return;

    if (!result.success || result.data is! SubscriptionProbeResult) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }

    final probe = result.data as SubscriptionProbeResult;
    await showWideDialog<void>(
      context: context,
      title: 'فحص اتصال الاشتراك #${sub.id}',
      icon: Icons.network_check_rounded,
      maxWidth: 520,
      builder: (_) => _ProbeResultView(probe: probe),
    );
  }

  Future<void> _reveal(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(providerRepositoryProvider).revealSubscription(
          providerId,
          sub.id,
        );

    if (!context.mounted) return;

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }

    final data = result.data is Map ? Map<String, dynamic>.from(result.data as Map) : <String, dynamic>{};

    await showWideDialog<void>(
      context: context,
      title: 'البيانات السرية للاشتراك #${sub.id}',
      icon: Icons.key_rounded,
      maxWidth: 620,
      builder: (_) => _RevealDialog(data: data),
    );
  }

  Future<void> _openDetails(BuildContext context, WidgetRef ref) async {
    final full = await ref.read(providerRepositoryProvider).fetchSubscription(providerId, sub.id);

    if (!context.mounted) return;

    await showWideDialog<void>(
      context: context,
      title: 'تفاصيل الاشتراك #${sub.id}',
      icon: Icons.receipt_long_rounded,
      maxWidth: 680,
      builder: (_) => _SubscriptionDetails(sub: full ?? sub, serviceName: serviceName),
    );
  }
}

/// تفاصيل الاشتراك — أقسام مرتّبة
/// The subscription details — organised sections.
class _SubscriptionDetails extends StatelessWidget {
  const _SubscriptionDetails({required this.sub, this.serviceName});

  final ProviderSubscriptionModel sub;
  final String? serviceName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DialogSection(
          title: 'الهوية',
          icon: Icons.badge_outlined,
          child: Column(
            children: [
              DialogRow('المعرّف', '#${sub.id}'),
              DialogRow('المزوّد', '#${sub.providerId}'),
              DialogRow('الحالة', sub.isEnabled ? 'مفعّل' : 'موقوف'),
            ],
          ),
        ),
        DialogSection(
          title: 'الخدمة',
          icon: Icons.category_rounded,
          child: Column(
            children: [
              DialogRow('الاسم', sub.serviceName ?? serviceName ?? '—'),
              DialogRow('النوع', sub.serviceType ?? '—'),
              DialogRow('المعرّف', '#${sub.serviceId ?? '—'}'),
            ],
          ),
        ),
        DialogSection(
          title: 'الاتصال',
          icon: Icons.link_rounded,
          child: Column(
            children: [
              DialogRow('الرابط', sub.url ?? '—'),
              DialogRow('محاولات الإرسال', '${sub.sendAttemptCnt ?? '—'}'),
              DialogRow('أرشفة بعد الإرسال', sub.sentArchive == 1 ? 'نعم' : 'لا'),
              DialogRow('اسم المستخدم', sub.userName ?? '—'),
              DialogRow('معرّف الجلسة (PASSWORD)', sub.password ?? '—'),
              DialogRow('مفتاح الـAPI (TOKEN)', sub.token ?? '—'),
            ],
          ),
        ),
        DialogSection(
          title: 'الجسم (BODY)',
          icon: Icons.article_outlined,
          child: SelectableText(
            // لا `!` بعد فحص null: القيمة الفارغة كانت تُسقط النافذة بـ«Unexpected null value»
            // No `!` after a null check: a null body used to crash the dialog.
            (sub.body ?? '').trim().isEmpty ? '—' : sub.body!.trim(),
            style: const TextStyle(fontSize: 12, height: 1.5),
          ),
        ),
        DialogSection(
          title: 'التدقيق',
          icon: Icons.history_rounded,
          child: Column(
            children: [
              DialogRow('أُنشئ', '${sub.createdBy ?? '—'} · ${sub.createdAt ?? '—'}'),
              DialogRow('عُدّل', '${sub.updatedBy ?? '—'} · ${sub.updatedAt ?? '—'}'),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'القيم السرّية تُقنَّع في هذا العرض؛ استخدم زر «الأسرار» لكشفها (يُسجَّل كل كشف).',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }
}

/// نافذة الأسرار — تنغلق تلقائياً بعد 60 ثانية
/// The secrets dialog — auto-closes after 60 seconds.
class _RevealDialog extends StatefulWidget {
  const _RevealDialog({required this.data});

  final Map<String, dynamic> data;

  @override
  State<_RevealDialog> createState() => _RevealDialogState();
}

class _RevealDialogState extends State<_RevealDialog> {
  Timer? _timer;
  int _remaining = 60;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remaining <= 1) {
        timer.cancel();
        Navigator.maybePop(context);
        return;
      }
      setState(() => _remaining--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = <MapEntry<String, String>>[
      MapEntry('اسم المستخدم', '${widget.data['user_name'] ?? ''}'),
      MapEntry('معرّف الجلسة (PASSWORD)', '${widget.data['password'] ?? ''}'),
      MapEntry('مفتاح الـAPI (TOKEN)', '${widget.data['token'] ?? ''}'),
      MapEntry('الجسم (BODY)', '${widget.data['body'] ?? ''}'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.timer_outlined, size: 16, color: AppColors.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'تُغلق هذه النافذة تلقائياً بعد $_remaining ثانية. كل كشف مسجَّل في سجل النشاط.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: Text(entry.key,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ),
                Expanded(
                  child: SelectableText(
                    entry.value.isEmpty ? '—' : entry.value,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'نسخ',
                  iconSize: 16,
                  visualDensity: VisualDensity.compact,
                  onPressed: entry.value.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: entry.value));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم النسخ')),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// نتيجة فحص الاتصال
/// The probe result.
class _ProbeResultView extends StatelessWidget {
  const _ProbeResultView({required this.probe});

  final SubscriptionProbeResult probe;

  @override
  Widget build(BuildContext context) {
    final color = probe.isReady
        ? AppColors.success
        : (probe.verdict == 'unauthorized' || probe.verdict == 'session_down'
            ? AppColors.error
            : AppColors.warning);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(
                probe.isReady ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                color: color,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  probe.verdictLabelAr,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(probe.detailAr, style: const TextStyle(fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 10),
        DialogRow('النوع', probe.serviceType ?? '—'),
        DialogRow('HTTP', probe.httpStatus?.toString() ?? '—'),
        DialogRow('زمن الاستجابة', '${probe.latencyMs} ms'),
        DialogRow('الوصول', probe.reachable ? 'نعم' : 'لا'),
        DialogRow('وقت الفحص', probe.checkedAt ?? '—'),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'الفحص لا يرسل أي رسالة؛ لواتساب يقرأ حالة الجلسة فقط، وللـSMS يتحقق من الوصول واكتمال القالب.',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }
}

/// نموذج إضافة/تعديل اشتراك — كل الحقول، والأسرار تبقى فارغة عند التعديل
/// The subscription add/edit form — every field; secrets stay blank while editing.
Future<void> _openForm(
  BuildContext context,
  WidgetRef ref, {
  required int providerId,
  required List<ServiceModel> services,
  required VoidCallback onSaved,
  ProviderSubscriptionModel? existing,
  Map<String, dynamic>? secrets,
}) async {
  final saved = await showWideDialog<bool>(
    context: context,
    title: existing == null ? 'إضافة اشتراك' : 'تعديل الاشتراك #${existing.id}',
    icon: existing == null ? Icons.add_rounded : Icons.edit_outlined,
    maxWidth: 640,
    builder: (_) => _SubscriptionForm(
      services: services,
      existing: existing,
      initialSecrets: secrets,
      onSubmit: (payload) async {
        final repo = ref.read(providerRepositoryProvider);
        return existing == null
            ? repo.createSubscription(providerId, payload)
            : repo.updateSubscription(existing.id, payload);
      },
    ),
  );

  if (saved == true) onSaved();
}

class _SubscriptionForm extends StatefulWidget {
  const _SubscriptionForm({
    required this.services,
    required this.onSubmit,
    this.existing,
    this.initialSecrets,
  });

  final List<ServiceModel> services;
  final ProviderSubscriptionModel? existing;

  /// القيم السرية الحقيقية (من مسار الكشف) — تُعبّأ الحقول بها للتحرير المباشر
  /// The real secret values (from the reveal route) — prefilled for direct editing.
  final Map<String, dynamic>? initialSecrets;

  final Future<ServiceResult> Function(Map<String, dynamic>) onSubmit;

  @override
  State<_SubscriptionForm> createState() => _SubscriptionFormState();
}

class _SubscriptionFormState extends State<_SubscriptionForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _url;
  late final TextEditingController _user;
  late final TextEditingController _pass;
  late final TextEditingController _token;
  late final TextEditingController _body;
  late final TextEditingController _attempts;
  late int _serviceId;
  late int _status;
  late int _sentArchive;
  bool _saving = false;

  /// إخفاء السرّين: الافتراضي صريح، والزر في آخر كل حقل يخفيه
  /// Secret hiding: plain by default; each field's end button hides it.
  bool _hidePassword = false;
  bool _hideToken = false;

  /// هل تعذّر كشف الأسرار؟ (صلاحية مفقودة) — يظهر تنبيه في الحقول
  /// Did the reveal fail? (missing grant) — a hint is shown in the fields.
  bool get _secretsUnavailable =>
      widget.existing != null && widget.initialSecrets == null;

  /// تلميح الحقول السرية: القيمة معروضة للتحرير، أو غير متاحة بسبب الصلاحية
  /// The secret field hint: the value is shown for editing, or unavailable by grant.
  String? get _secretHint {
    if (widget.existing == null) return null;

    return _secretsUnavailable
        ? 'لا تملك صلاحية كشف الأسرار — اتركه فارغاً للإبقاء'
        : 'القيمة الحالية معروضة — عدّلها مباشرة';
  }

  String _secret(String key, String? fallback) {
    final revealed = (widget.initialSecrets?[key] ?? '').toString().trim();
    if (revealed.isNotEmpty) return revealed;

    return (fallback != null && fallback != '***') ? fallback : '';
  }

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _url = TextEditingController(text: s?.url ?? '');
    _user = TextEditingController(text: _secret('user_name', s?.userName));
    _pass = TextEditingController(text: _secret('password', s?.password));
    _token = TextEditingController(text: _secret('token', s?.token));
    _body = TextEditingController(
      text: _secret('body', s?.body),
    );
    _attempts = TextEditingController(text: s?.sendAttemptCnt?.toString() ?? '3');
    _serviceId = s?.serviceId ?? (widget.services.isNotEmpty ? widget.services.first.serviceId : 0);
    _status = s?.status ?? 1;
    _sentArchive = s?.sentArchive ?? 1;
  }

  @override
  void dispose() {
    for (final c in [_url, _user, _pass, _token, _body, _attempts]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final payload = <String, dynamic>{
      'service_id': _serviceId,
      'status': _status,
      'url': _url.text.trim(),
      'send_attempt_cnt': int.tryParse(_attempts.text.trim()) ?? 3,
      'sent_archive': _sentArchive,
      if (_user.text.trim().isNotEmpty) 'user_name': _user.text.trim(),
      if (_pass.text.trim().isNotEmpty) 'password': _pass.text.trim(),
      if (_token.text.trim().isNotEmpty) 'token': _token.text.trim(),
      if (_body.text.trim().isNotEmpty) 'body': _body.text.trim(),
    };

    final result = await widget.onSubmit(payload);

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
          _label('الخدمة *'),
          DropdownButtonFormField<int>(
            value: _serviceId,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true),
            items: [
              for (final s in widget.services)
                DropdownMenuItem(
                  value: s.serviceId,
                  child: Text('${s.serviceName} (${s.serviceType ?? '—'})',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _serviceId = v ?? _serviceId),
            validator: (v) => (v == null || v == 0) ? 'اختر الخدمة' : null,
          ),
          const SizedBox(height: 10),
          _label('الرابط (URL)'),
          TextFormField(
            controller: _url,
            decoration: const InputDecoration(isDense: true),
          ),
          const SizedBox(height: 10),
          _label('اسم المستخدم'),
          TextFormField(
            controller: _user,
            decoration: InputDecoration(
              isDense: true,
              helperText: _secretHint,
            ),
          ),
          const SizedBox(height: 10),
          _label('معرّف الجلسة (PASSWORD)'),
          TextFormField(
            controller: _pass,
            // النص صريح افتراضياً (كما هو مخزّن) وزر الإخفاء في آخر الحقل
            // Plain by default (the stored value itself) with a hide button at the field's end.
            obscureText: _hidePassword,
            decoration: InputDecoration(
              isDense: true,
              helperText: _secretHint,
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
          const SizedBox(height: 10),
          _label('مفتاح الـAPI (TOKEN)'),
          TextFormField(
            controller: _token,
            obscureText: _hideToken,
            decoration: InputDecoration(
              isDense: true,
              helperText: _secretHint,
              suffixIcon: IconButton(
                tooltip: _hideToken ? 'إظهار' : 'إخفاء',
                icon: Icon(
                  _hideToken ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  size: 18,
                ),
                onPressed: () => setState(() => _hideToken = !_hideToken),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _label('الجسم (BODY)'),
          TextFormField(
            controller: _body,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(isDense: true),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('حد المحاولات'),
                    TextFormField(
                      controller: _attempts,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(isDense: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('أرشفة بعد الإرسال'),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('نعم', style: TextStyle(fontSize: 12)),
                      value: _sentArchive == 1,
                      onChanged: (v) => setState(() => _sentArchive = v ? 1 : 0),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('مفعّل'),
            value: _status == 1,
            activeColor: AppColors.success,
            onChanged: (v) => setState(() => _status = v ? 1 : 0),
          ),
          const SizedBox(height: 10),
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
                : Text(widget.existing == null ? 'حفظ الاشتراك' : 'حفظ التعديلات'),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text(text, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      );
}
