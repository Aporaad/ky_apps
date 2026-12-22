import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dm_app/features/settings/data/repositories/api_config_repository.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/restart_widget.dart';
import '../providers/api_config_notifier.dart';
import '../providers/api_config_state.dart';

/// شاشة إعدادات خادم الـ API فقط
/// تُعرض من شاشة تسجيل الدخول ومن قسم الإعدادات (تبويبة API)
/// لا تحتوي على أي إعدادات أخرى (البصمة والمظهر موجودة في قسم الإعدادات الرئيسي)
class ApiSettingsScreen extends ConsumerStatefulWidget {
  const ApiSettingsScreen({super.key});

  @override
  ConsumerState<ApiSettingsScreen> createState() => _ApiSettingsScreenState();
}

class _ApiSettingsScreenState extends ConsumerState<ApiSettingsScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _localUrlController;
  bool _isDirty = false;
  bool _syncingControllers = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(apiConfigNotifierProvider);
    _urlController = TextEditingController(text: config.internetApiUrl);
    _localUrlController = TextEditingController(text: config.localApiUrl);
    _urlController.addListener(_onUrlChanged);
    _localUrlController.addListener(_onUrlChanged);
  }

  void _onUrlChanged() {
    if (_syncingControllers) return;
    if (!_isDirty && mounted) {
      setState(() => _isDirty = true);
    }
  }

  @override
  void dispose() {
    _urlController.removeListener(_onUrlChanged);
    _localUrlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _localUrlController.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────
  // فحص الاتصال
  // ──────────────────────────────────────────────
  Future<void> _handleTestConnection({required bool local}) async {
    final url = (local ? _localUrlController : _urlController).text.trim();
    if (url.isEmpty) {
      _showSnack('يرجى إدخال رابط الـ API أولاً', AppColors.warning);
      return;
    }
    final notifier = ref.read(apiConfigNotifierProvider.notifier);
    if (local) {
      await notifier.testLocalConnection(url);
    } else {
      await notifier.testInternetConnection(url);
    }
  }

  Future<void> _saveEndpoint({required bool local}) async {
    final selectedUrl =
        (local ? _localUrlController : _urlController).text.trim();
    if (selectedUrl.isEmpty ||
        (!selectedUrl.startsWith('http://') &&
            !selectedUrl.startsWith('https://'))) {
      _showSnack(
        'يرجى إدخال رابط صالح يبدأ بـ http:// أو https://',
        AppColors.warning,
      );
      return;
    }

    final currentSavedUrl =
        local
            ? ref.read(apiConfigNotifierProvider).localApiUrl
            : ref.read(apiConfigNotifierProvider).internetApiUrl;
    final hasChanged =
        ApiConfigRepository.normalizeUrl(selectedUrl) !=
        ApiConfigRepository.normalizeUrl(currentSavedUrl);

    final success = await ref
        .read(apiConfigNotifierProvider.notifier)
        .saveEndpoint(local: local, url: selectedUrl);
    if (success && mounted) {
      setState(() => _isDirty = false);
      if (hasChanged) {
        RestartWidget.restart(() {});
        return;
      }
      _showSnack(
        'لم يتغير الرابط، لم تتم إعادة تشغيل التطبيق',
        AppColors.success,
      );
    }
  }

  // ──────────────────────────────────────────────
  // إعادة الضبط إلى الافتراضي
  // ──────────────────────────────────────────────
  Future<void> _handleResetToDefault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text('استعادة الرابط الافتراضي'),
            content: const Text(
              'هل تريد إعادة تعيين رابط الـ API إلى الرابط الافتراضي؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('استعادة'),
              ),
            ],
          ),
    );

    if (confirmed == true && mounted) {
      final changed =
          await ref.read(apiConfigNotifierProvider.notifier).resetToDefault();
      _urlController.text = ApiConstants.defaultInternetApiUrl;
      _localUrlController.text = ApiConstants.defaultLocalApiUrl;
      setState(() => _isDirty = false);
      if (changed) {
        RestartWidget.restart(() {});
        return;
      }
      _showSnack('تمت استعادة رابط الـ API الافتراضي', AppColors.info);
    }
  }

  void _showSnack(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _handleUseLocalChanged(bool value) async {
    final changed = await ref
        .read(apiConfigNotifierProvider.notifier)
        .setUseLocalUrl(value);
    if (changed && mounted) RestartWidget.restart(() {});
  }

  // ──────────────────────────────────────────────
  // Build
  // ──────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(apiConfigNotifierProvider);
    ref.listen<ApiConfigState>(apiConfigNotifierProvider, (_, next) {
      if (_isDirty) return;
      _syncingControllers = true;
      if (next.internetApiUrl.isNotEmpty &&
          _urlController.text != next.internetApiUrl) {
        _urlController.text = next.internetApiUrl;
      }
      if (next.localApiUrl.isNotEmpty &&
          _localUrlController.text != next.localApiUrl) {
        _localUrlController.text = next.localApiUrl;
      }
      _syncingControllers = false;
    });
    final size = MediaQuery.sizeOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final isNarrow = size.width < 600;
    final scaledTitle = textScaler
        .scale(isNarrow ? 16.0 : 18.0)
        .clamp(13.0, 22.0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
        ),
        title: Text(
          'إعدادات خادم API',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: scaledTitle,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.restore_rounded),
            tooltip: 'استعادة الرابط الافتراضي',
            onPressed: state.isSaving ? null : _handleResetToDefault,
          ),
        ],
      ),
      body: _ApiEndpointTabs(
        state: state,
        internetController: _urlController,
        localController: _localUrlController,
        textScaler: textScaler,
        onTest: _handleTestConnection,
        onSave: _saveEndpoint,
        onUseLocalChanged: _handleUseLocalChanged,
      ),
    );
  }
}

class _ApiEndpointTabs extends StatelessWidget {
  final ApiConfigState state;
  final TextEditingController internetController;
  final TextEditingController localController;
  final TextScaler textScaler;
  final Future<void> Function({required bool local}) onTest;
  final Future<void> Function({required bool local}) onSave;
  final Future<void> Function(bool value) onUseLocalChanged;

  const _ApiEndpointTabs({
    required this.state,
    required this.internetController,
    required this.localController,
    required this.textScaler,
    required this.onTest,
    required this.onSave,
    required this.onUseLocalChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: AppColors.surface,
            child: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.public_rounded), text: 'api_internet_url'),
                Tab(icon: Icon(Icons.lan_rounded), text: 'api_local_url'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _EndpointTab(
                  title: 'رابط الإنترنت',
                  description: 'يُستخدم افتراضياً عند عدم تحديد «بدون انترنت».',
                  controller: internetController,
                  savedUrl: state.internetApiUrl,
                  isLocal: false,
                  isActive: !state.useLocalUrl,
                  result: state.internetTestResult,
                  defaultUrl: ApiConstants.defaultInternetApiUrl,
                  textScaler: textScaler,
                  isTesting: state.isTestingInternet,
                  isSaving: state.isSaving,
                  suggestions: const [
                    ApiConstants.defaultInternetApiUrl,
                    'http://dmapi.alkaboudy.com/api',
                  ],
                  onTest: () => onTest(local: false),
                  onSave: () => onSave(local: false),
                  onActiveChanged: (value) => onUseLocalChanged(!value),
                ),
                _EndpointTab(
                  title: 'رابط الشبكة الداخلية',
                  description:
                      'يُستخدم عند تحديد «بدون انترنت» في شاشة الدخول.',
                  controller: localController,
                  savedUrl: state.localApiUrl,
                  isLocal: true,
                  isActive: state.useLocalUrl,
                  result: state.localTestResult,
                  defaultUrl: ApiConstants.defaultLocalApiUrl,
                  textScaler: textScaler,
                  isTesting: state.isTestingLocal,
                  isSaving: state.isSaving,
                  suggestions: const [
                    ApiConstants.defaultLocalApiUrl,
                    'http://192.168.0.11:8000/api',
                  ],
                  onTest: () => onTest(local: true),
                  onSave: () => onSave(local: true),
                  onActiveChanged: onUseLocalChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EndpointTab extends StatelessWidget {
  final String title;
  final String description;
  final TextEditingController controller;
  final String savedUrl;
  final bool isLocal;
  final bool isActive;
  final ApiConnectionTestResult? result;
  final String defaultUrl;
  final TextScaler textScaler;
  final bool isTesting;
  final bool isSaving;
  final List<String> suggestions;
  final VoidCallback onTest;
  final VoidCallback onSave;
  final ValueChanged<bool> onActiveChanged;

  const _EndpointTab({
    required this.title,
    required this.description,
    required this.controller,
    required this.savedUrl,
    required this.isLocal,
    required this.isActive,
    required this.result,
    required this.defaultUrl,
    required this.textScaler,
    required this.isTesting,
    required this.isSaving,
    required this.suggestions,
    required this.onTest,
    required this.onSave,
    required this.onActiveChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: controller,
                    style: TextStyle(
                      fontSize: textScaler.scale(12).clamp(9.0, 13.0),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      labelText: isLocal ? 'api_local_url' : 'api_internet_url',
                      hintText: defaultUrl,
                      prefixIcon: Icon(
                        isLocal ? Icons.lan_rounded : Icons.public_rounded,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'اقتراحات سريعة',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children:
                      suggestions
                          .map(
                            (url) => ActionChip(
                              avatar: Icon(
                                isLocal
                                    ? Icons.lan_rounded
                                    : Icons.public_rounded,
                                size: 14,
                              ),
                              label: Text(
                                url,
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(fontSize: 10),
                              ),
                              onPressed: () => controller.text = url,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: isActive,
                  onChanged: onActiveChanged,
                  title: Text(
                    isActive
                        ? 'هذا هو الرابط النشط حالياً'
                        : 'استخدام هذا الرابط',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    isLocal
                        ? 'وضع بدون انترنت'
                        : 'الوضع الافتراضي عبر الإنترنت',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: isTesting ? null : onTest,
                  icon:
                      isTesting
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Icon(
                            isLocal ? Icons.lan_rounded : Icons.public_rounded,
                          ),
                  label: Text(isTesting ? 'جاري الفحص...' : 'فحص هذا الرابط'),
                ),
                if (result != null) ...[
                  const SizedBox(height: 10),
                  _TestResultCard(result: result!),
                ],
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: isSaving ? null : onSave,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(
                    isSaving
                        ? 'جاري الحفظ...'
                        : 'حفظ ${isLocal ? 'api_local_url' : 'api_internet_url'}',
                  ),
                ),
                const SizedBox(height: 14),
                _ActiveUrlCard(
                  title: 'القيمة الحالية المحفوظة',
                  activeUrl: savedUrl,
                  textScaler: textScaler,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// بطاقة نتيجة الفحص
// ─────────────────────────────────────────────
class _TestResultCard extends StatelessWidget {
  final dynamic result;

  const _TestResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final bool isSuccess = result.success as bool;
    final Color color = isSuccess ? AppColors.success : AppColors.error;
    final IconData icon =
        isSuccess ? Icons.check_circle_rounded : Icons.cancel_rounded;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSuccess ? 'نجح الاتصال بالخادم' : 'فشل الاتصال بالخادم',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: color,
                  ),
                ),
              ),
              if (result.latencyMs != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${result.latencyMs} ms',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            result.message as String,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
          if (!isSuccess) ...[
            const SizedBox(height: 6),
            Text(
              'تأكد من تشغيل الخادم واتصال الشبكة.',
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// بطاقة الرابط النشط
// ─────────────────────────────────────────────
class _ActiveUrlCard extends StatelessWidget {
  final String title;
  final String activeUrl;
  final TextScaler textScaler;

  const _ActiveUrlCard({
    required this.title,
    required this.activeUrl,
    required this.textScaler,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                color: AppColors.success,
                size: 16,
              ),
              SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              activeUrl,
              style: TextStyle(
                fontSize: textScaler.scale(9.5).clamp(8.5, 11.0),
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              textDirection: TextDirection.ltr,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
