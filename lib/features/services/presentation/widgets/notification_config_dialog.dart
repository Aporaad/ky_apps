import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/notification_config_model.dart';
import '../../providers/notification_admin_provider.dart';

class NotificationConfigDialog extends ConsumerStatefulWidget {
  const NotificationConfigDialog({super.key});

  @override
  ConsumerState<NotificationConfigDialog> createState() =>
      _NotificationConfigDialogState();
}

class _NotificationConfigDialogState
    extends ConsumerState<NotificationConfigDialog> {
  final _formKey = GlobalKey<FormState>();
  final _baseUrlCtrl = TextEditingController();
  final _ingestPathCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _batchSizeCtrl = TextEditingController();
  final _timeoutCtrl = TextEditingController();
  final _maxAttemptsCtrl = TextEditingController();
  final _stuckMinutesCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _obscureToken = true;
  String? _testMessage;
  bool? _testOk;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _ingestPathCtrl.dispose();
    _tokenCtrl.dispose();
    _batchSizeCtrl.dispose();
    _timeoutCtrl.dispose();
    _maxAttemptsCtrl.dispose();
    _stuckMinutesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    final res = await ref.read(notificationAdminRepositoryProvider).getConfig();
    if (!mounted) return;
    if (res.success && res.data is NotificationConfigModel) {
      final c = res.data as NotificationConfigModel;
      _baseUrlCtrl.text = c.apiBaseUrl;
      _ingestPathCtrl.text = c.ingestPath;
      _tokenCtrl.text = c.ingestToken;
      _batchSizeCtrl.text = c.batchSize.toString();
      _timeoutCtrl.text = c.httpTimeout.toString();
      _maxAttemptsCtrl.text = c.maxAttempts.toString();
      _stuckMinutesCtrl.text = c.stuckMinutes.toString();
    } else {
      _testOk = false;
      _testMessage = res.message ?? 'تعذر تحميل الإعدادات';
    }
    setState(() => _loading = false);
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testMessage = null;
      _testOk = null;
    });
    final res = await ref
        .read(notificationAdminRepositoryProvider)
        .testConnection(_baseUrlCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = res.success;
      _testMessage = res.message;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final cfg = NotificationConfigModel(
      apiBaseUrl: _baseUrlCtrl.text.trim(),
      ingestPath: _ingestPathCtrl.text.trim(),
      ingestToken: _tokenCtrl.text.trim(),
      batchSize: int.tryParse(_batchSizeCtrl.text.trim()) ?? 20,
      httpTimeout: int.tryParse(_timeoutCtrl.text.trim()) ?? 10,
      maxAttempts: int.tryParse(_maxAttemptsCtrl.text.trim()) ?? 5,
      stuckMinutes: int.tryParse(_stuckMinutesCtrl.text.trim()) ?? 30,
    );
    final res = await ref
        .read(notificationAdminRepositoryProvider)
        .updateConfig(cfg);
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message ?? 'تم حفظ الإعدادات بنجاح')),
      );
    } else {
      setState(() {
        _testOk = false;
        _testMessage = res.message ?? 'فشل حفظ الإعدادات';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _loading
              ? const SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.settings_outlined,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'إعدادات خدمة الإشعارات',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        TextFormField(
                          controller: _baseUrlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'رابط الخدمة (API_BASE_URL)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'مطلوب'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _ingestPathCtrl,
                          decoration: const InputDecoration(
                            labelText: 'مسار الإدخال (INGEST_PATH)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'مطلوب'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _tokenCtrl,
                          obscureText: _obscureToken,
                          decoration: InputDecoration(
                            labelText: 'توكن الخدمة (INGEST_TOKEN)',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureToken
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _obscureToken = !_obscureToken,
                              ),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'مطلوب'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 120,
                              child: TextFormField(
                                controller: _batchSizeCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'حجم الدفعة',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextFormField(
                                controller: _timeoutCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'المهلة (ث)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextFormField(
                                controller: _maxAttemptsCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'أقصى محاولات',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextFormField(
                                controller: _stuckMinutesCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'دقائق التعليق',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_testMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: (_testOk == true
                                      ? Colors.green
                                      : Colors.red)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _testOk == true
                                    ? Colors.green
                                    : Colors.red,
                              ),
                            ),
                            child: Text(
                              _testMessage!,
                              softWrap: true,
                              style: TextStyle(
                                color: _testOk == true
                                    ? Colors.green.shade800
                                    : Colors.red.shade800,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _testing ? null : _testConnection,
                              icon: _testing
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.wifi_tethering),
                              label: const Text('فحص الاتصال'),
                            ),
                            ElevatedButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: const Text('حفظ الإعدادات'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
