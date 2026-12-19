import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/printing/models/thermal_printer.dart';
import '../../../../core/printing/services/thermal_print_service.dart';
import '../../../../core/printing/services/thermal_printer_store.dart';
import '../../../../core/printing/transports/bluetooth_printer_transport.dart';
import '../../../../core/printing/transports/wifi_direct_printer_transport.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../providers/app_config_notifier.dart';

/// شاشة إعدادات الفواتير والطباعة: الطابعة الافتراضية (محلية) + مقاس فاتورة
/// الكاشير الافتراضية + مفتاح الطباعة التلقائية بعد الحفظ (على الخادم).
/// Invoice & print settings screen: default printer (local) + default cashier
/// paper size + the auto-print-after-save switch (server-side).
///
/// تُفتح من قسم الإعدادات خلف `app_config.print_settings_view`، والتعديل يتطلب
/// `app_config.print_settings_update` (وإلا تُعرض للقراءة فقط).
/// Opened from settings behind `app_config.print_settings_view`; editing needs
/// `app_config.print_settings_update`, otherwise it is read-only.
class InvoicePrintSettingsScreen extends ConsumerStatefulWidget {
  const InvoicePrintSettingsScreen({super.key});

  @override
  ConsumerState<InvoicePrintSettingsScreen> createState() =>
      _InvoicePrintSettingsScreenState();
}

class _InvoicePrintSettingsScreenState
    extends ConsumerState<InvoicePrintSettingsScreen> {
  late ThermalPrinterStore _store;

  ThermalPrinter? _defaultPrinter;
  List<ThermalPrinter> _knownPrinters = const [];
  bool _loadingPrinters = true;
  bool _savingServer = false;
  bool _testing = false;

  bool _autoPrint = false;
  String _paperSize = '80';

  @override
  void initState() {
    super.initState();
    _store = ThermalPrinterStore(ref.read(secureStorageProvider));
    final config = ref.read(appConfigNotifierProvider).config;
    _autoPrint = config.thermalAutoPrint;
    _paperSize = config.thermalPaperSize == '58' ? '58' : '80';
    Future.microtask(_loadPrinters);
  }

  Future<void> _loadPrinters() async {
    final defaultPrinter = await _store.getDefaultPrinter();
    final known = await _store.getKnownPrinters();
    if (!mounted) return;
    setState(() {
      _defaultPrinter = defaultPrinter;
      _knownPrinters = known;
      _loadingPrinters = false;
    });
  }

  bool get _canEdit {
    final auth = ref.read(authNotifierProvider);
    return auth.can(Perm.appConfigPrintSettingsUpdate) || auth.isAdmin;
  }

  void _snack(String text, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _selectPrinter(ThermalPrinter printer) async {
    if (!_canEdit) return;
    final known = await _store.saveKnownPrinter(printer);
    await _store.saveDefaultPrinter(printer);
    if (!mounted) return;
    setState(() {
      _knownPrinters = known;
      _defaultPrinter = printer;
    });
    _snack('تم تعيين الطابعة الافتراضية: ${printer.name}', AppColors.success);
  }

  Future<void> _testPrint() async {
    final printer = _defaultPrinter;
    if (printer == null) {
      _snack('حدد طابعة افتراضية أولاً', AppColors.warning);
      return;
    }
    if (_testing) return;
    setState(() => _testing = true);
    try {
      await ThermalPrintService.printTestPage(
        printer: printer,
        size: thermalPaperSizeFromValue(_paperSize),
      );
      _snack('تم إرسال صفحة الاختبار', AppColors.success);
    } catch (e) {
      _snack('تعذّر الاختبار: $e', AppColors.error);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _saveServerSettings() async {
    if (!_canEdit || _savingServer) return;
    setState(() => _savingServer = true);
    final ok = await ref
        .read(appConfigNotifierProvider.notifier)
        .savePrintSettings(autoPrint: _autoPrint, paperSize: _paperSize);
    if (!mounted) return;
    setState(() => _savingServer = false);
    if (ok) {
      _snack('تم حفظ إعدادات الفواتير والطباعة', AppColors.success);
    } else {
      final message =
          ref.read(appConfigNotifierProvider).errorMessage ??
          'تعذّر حفظ إعدادات الطباعة';
      _snack(message, AppColors.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigNotifierProvider).config;
    final canEdit = _canEdit;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('إعدادات الفواتير والطباعة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!canEdit)
              _InfoBanner(
                icon: Icons.visibility_rounded,
                color: AppColors.warning,
                text:
                    'عرض فقط — لا تملك صلاحية تعديل إعدادات الفواتير والطباعة.',
              ),
            const SizedBox(height: 8),

            // ── الطابعة الافتراضية (محلية على الجهاز) ─────────────
            _sectionTitle('الطابعة الافتراضية للفواتير (محفوظة على الجهاز)'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loadingPrinters)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Icon(
                          _defaultPrinter == null
                              ? Icons.print_disabled_rounded
                              : Icons.print_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _defaultPrinter == null
                                    ? 'لم تُحدد طابعة'
                                    : _defaultPrinter!.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (_defaultPrinter != null)
                                Text(
                                  _defaultPrinter!.summary,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      direction: Axis.horizontal,
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        FilledButton.icon(
                          onPressed: canEdit ? _openPrinterPicker : null,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('اختيار طابعة'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              (_testing || _defaultPrinter == null)
                                  ? null
                                  : _testPrint,
                          icon:
                              _testing
                                  ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(Icons.print_rounded, size: 18),
                          label: const Text('اختبار الطباعة'),
                        ),
                        if (_defaultPrinter != null)
                          TextButton.icon(
                            onPressed:
                                canEdit
                                    ? () async {
                                      await _store.deleteDefaultPrinter();
                                      await _loadPrinters();
                                      _snack(
                                        'تم إلغاء الطابعة الافتراضية',
                                        AppColors.success,
                                      );
                                    }
                                    : null,
                            icon: const Icon(Icons.link_off_rounded, size: 18),
                            label: const Text('إلغاء الافتراضية'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── مقاس فاتورة الكاشير الافتراضية ───────────────────
            _sectionTitle('مقاس فاتورة الكاشير الافتراضية'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'مقاس الفاتورة',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: DropdownButtonFormField<String>(
                      value: _paperSize,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 4),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: '80',
                          child: Text('80 مم (افتراضي)'),
                        ),
                        DropdownMenuItem(value: '58', child: Text('58 مم')),
                      ],
                      onChanged:
                          canEdit
                              ? (v) => setState(() => _paperSize = v ?? '80')
                              : null,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── الطباعة التلقائية بعد الحفظ ───────────────────────
            _sectionTitle('الطباعة التلقائية بعد الحفظ'),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _autoPrint,
                    onChanged:
                        canEdit ? (v) => setState(() => _autoPrint = v) : null,
                    title: const Text('طباعة الكاشير تلقائياً بعد الحفظ'),
                    subtitle: const Text(
                      'عند التفعيل تُطبع فاتورة الكاشير فور حفظ فاتورة التفصيل إذا كانت هناك طابعة افتراضية. .',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed:
                  (canEdit && !_savingServer) ? _saveServerSettings : null,
              icon:
                  _savingServer
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.save_rounded),
              label: Text(
                _savingServer ? 'جارٍ الحفظ…' : 'حفظ إعدادات الطباعة',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'المقاس والمفتاح يُحفظان على الخادم لجميع الأجهزة (الحالي: '
              '${config.thermalPaperSize == '58' ? '58 مم' : '80 مم'} — '
              '${config.thermalAutoPrint ? 'مفعّل' : 'متوقف'}).',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
        fontSize: 14,
      ),
    ),
  );

  // ── نافذة اختيار الطابعة (منبثقة بالمنتصف مع تبويبات) ─────────
  Future<void> _openPrinterPicker() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder:
          (_) => _PrinterPickerDialog(
            store: _store,
            knownPrinters: _knownPrinters,
            onSelected: (printer) async {
              Navigator.of(context).pop();
              await _selectPrinter(printer);
            },
          ),
    );
  }
}

/// نافذة منبثقة في منتصف الشاشة لاختيار الطابعة، مقسّمة إلى ثلاثة تبويبات:
/// بلوتوث — شبكة (Wi-Fi/LAN) — Wi-Fi Direct.
/// Centered modal dialog to pick a printer, split into three tabs:
/// Bluetooth — Network (Wi-Fi/LAN) — Wi-Fi Direct.
class _PrinterPickerDialog extends StatefulWidget {
  final ThermalPrinterStore store;
  final List<ThermalPrinter> knownPrinters;
  final Future<void> Function(ThermalPrinter printer) onSelected;

  const _PrinterPickerDialog({
    required this.store,
    required this.knownPrinters,
    required this.onSelected,
  });

  @override
  State<_PrinterPickerDialog> createState() => _PrinterPickerDialogState();
}

class _PrinterPickerDialogState extends State<_PrinterPickerDialog> {
  List<({String name, String address, bool isPrinter})> _bluetooth = const [];
  List<({String name, String address, String ip})> _wifiDirect = const [];
  bool _loadingBluetooth = false;
  bool _loadingWifi = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadBluetooth);
  }

  Future<void> _loadBluetooth() async {
    setState(() {
      _loadingBluetooth = true;
      _error = null;
    });
    try {
      await BluetoothPrinterTransport.ensurePermissions();
      final devices = await BluetoothPrinterTransport.pairedDevices();
      if (!mounted) return;
      setState(() => _bluetooth = devices);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingBluetooth = false);
    }
  }

  Future<void> _discoverWifiDirect() async {
    setState(() {
      _loadingWifi = true;
      _error = null;
    });
    try {
      await WifiDirectPrinterTransport.ensurePermissions();
      final devices = await WifiDirectPrinterTransport.discoverDevices();
      if (!mounted) return;
      setState(() => _wifiDirect = devices);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingWifi = false);
    }
  }

  Future<void> _addManual({required ThermalTransport transport}) async {
    final nameCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final portCtrl = TextEditingController(text: '9100');

    final isBluetooth = transport == ThermalTransport.bluetooth;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(
              isBluetooth ? 'إضافة طابعة بلوتوث (MAC)' : 'إضافة طابعة (IP)',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم الطابعة'),
                  ),
                  TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                      labelText: isBluetooth ? 'عنوان MAC' : 'عنوان IP',
                      hintText:
                          isBluetooth ? '00:11:22:33:44:55' : '192.168.1.50',
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                  if (!isBluetooth)
                    TextField(
                      controller: portCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'المنفذ'),
                      textDirection: TextDirection.ltr,
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('إضافة'),
              ),
            ],
          ),
    );

    if (ok == true) {
      final address = addressCtrl.text.trim();
      if (address.isEmpty) return;
      final port = int.tryParse(portCtrl.text.trim()) ?? 9100;
      final printer = ThermalPrinter(
        id: '${transport.key}-$address',
        name: nameCtrl.text.trim().isEmpty ? address : nameCtrl.text.trim(),
        transport: transport,
        address: address,
        port: port > 0 ? port : 9100,
      );
      await widget.onSelected(printer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: DefaultTabController(
        length: 3,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: screenWidth < 600 ? screenWidth : 560,
            maxHeight: screenHeight * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── رأس النافذة ──
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.print_rounded, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'اختيار الطابعة الافتراضية',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                indicatorWeight: 3,
                labelPadding: EdgeInsets.zero,
                tabs: const [
                  Tab(
                    height: 58,
                    child: _PickerTabLabel(
                      icon: Icons.bluetooth_rounded,
                      label: 'بلوتوث',
                    ),
                  ),
                  Tab(
                    height: 58,
                    child: _PickerTabLabel(
                      icon: Icons.lan_rounded,
                      label: 'شبكة Wi-Fi/LAN',
                    ),
                  ),
                  Tab(
                    height: 58,
                    child: _PickerTabLabel(
                      icon: Icons.wifi_tethering_rounded,
                      label: 'Wi-Fi Direct',
                    ),
                  ),
                ],
              ),
              const Divider(height: 1, color: AppColors.border),
              Flexible(
                child: TabBarView(
                  children: [
                    _buildBluetoothTab(),
                    _buildNetworkTab(),
                    _buildWifiDirectTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorBanner() {
    if (_error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _InfoBanner(
        icon: Icons.error_outline_rounded,
        color: AppColors.error,
        text: _error!,
      ),
    );
  }

  Widget _emptyHint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
    ),
  );

  Widget _actionRow({required List<Widget> actions}) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Wrap(spacing: 8, runSpacing: 8, children: actions),
  );

  Widget _deviceTile({
    required IconData icon,
    required String name,
    required String subtitle,
    required VoidCallback onTap,
    bool isDefault = false,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isDefault ? AppColors.primary : AppColors.border,
        ),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(icon, color: AppColors.primary),
        title: Text(
          name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(subtitle, textDirection: TextDirection.ltr),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: onTap,
      ),
    );
  }

  // ── تبويب البلوتوث: أجهزة الطباعة فقط إن أمكن ──
  Widget _buildBluetoothTab() {
    final printers = _bluetooth.where((d) => d.isPrinter).toList();
    final others = _bluetooth.where((d) => !d.isPrinter).toList();
    final showAllFallback = printers.isEmpty && others.isNotEmpty;
    final visible = showAllFallback ? others : printers;
    final knownBluetooth =
        widget.knownPrinters
            .where((p) => p.transport == ThermalTransport.bluetooth)
            .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBanner(),
          _actionRow(
            actions: [
              OutlinedButton.icon(
                onPressed: _loadingBluetooth ? null : _loadBluetooth,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('تحديث'),
              ),
              OutlinedButton.icon(
                onPressed:
                    () => _addManual(transport: ThermalTransport.bluetooth),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('إضافة MAC يدوياً'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingBluetooth)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(),
            )
          else if (visible.isEmpty)
            _emptyHint(
              'لا توجد طابعات بلوتوث مقترنة. اقترن بالطابعة من إعدادات أندرويد أولاً.',
            )
          else ...[
            if (showAllFallback)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _InfoBanner(
                  icon: Icons.info_outline_rounded,
                  color: AppColors.warning,
                  text:
                      'لم يُعثر على أجهزة من فئة الطابعات؛ تُعرض جميع أجهزة البلوتوث المقترنة.',
                ),
              ),
            for (final device in visible)
              _deviceTile(
                icon: Icons.bluetooth_rounded,
                name: device.name,
                subtitle: device.address,
                onTap:
                    () => widget.onSelected(
                      ThermalPrinter(
                        id: 'bluetooth-${device.address}',
                        name: device.name,
                        transport: ThermalTransport.bluetooth,
                        address: device.address,
                      ),
                    ),
              ),
          ],
          if (knownBluetooth.isNotEmpty) ...[
            const SizedBox(height: 8),
            _tabSectionTitle('طابعات بلوتوث محفوظة'),
            for (final printer in knownBluetooth)
              _deviceTile(
                icon: Icons.print_rounded,
                name: printer.name,
                subtitle: printer.address,
                onTap: () => widget.onSelected(printer),
              ),
          ],
        ],
      ),
    );
  }

  // ── تبويب الشبكة (Wi-Fi/LAN) ──
  Widget _buildNetworkTab() {
    final knownNetwork =
        widget.knownPrinters
            .where((p) => p.transport == ThermalTransport.network)
            .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBanner(),
          _actionRow(
            actions: [
              OutlinedButton.icon(
                onPressed:
                    () => _addManual(transport: ThermalTransport.network),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('إضافة IP يدوياً'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _emptyHint(
              'أدخل عنوان IP للطابعة على الشبكة والمنفذ (الافتراضي 9100).',
            ),
          ),
          if (knownNetwork.isEmpty)
            _emptyHint('لا توجد طابعات شبكة محفوظة.')
          else
            for (final printer in knownNetwork)
              _deviceTile(
                icon: Icons.lan_rounded,
                name: printer.name,
                subtitle: '${printer.address}:${printer.port}',
                onTap: () => widget.onSelected(printer),
              ),
        ],
      ),
    );
  }

  // ── تبويب Wi-Fi Direct ──
  Widget _buildWifiDirectTab() {
    final knownWifi =
        widget.knownPrinters
            .where((p) => p.transport == ThermalTransport.wifiDirect)
            .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBanner(),
          _actionRow(
            actions: [
              OutlinedButton.icon(
                onPressed: _loadingWifi ? null : _discoverWifiDirect,
                icon: const Icon(Icons.wifi_find_rounded, size: 16),
                label: const Text('بحث'),
              ),
              OutlinedButton.icon(
                onPressed:
                    () => _addManual(transport: ThermalTransport.wifiDirect),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('إدخال IP يدوياً'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _emptyHint(
              'للطابعة التي تبث شبكتها الخاصة: اتصل بشبكة الطابعة من إعدادات أندرويد ثم أدخل IP (مثل 192.168.4.1) والمنفذ 9100.',
            ),
          ),
          if (_loadingWifi)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(),
            )
          else ...[
            for (final printer in knownWifi)
              _deviceTile(
                icon: Icons.wifi_tethering_rounded,
                name: printer.name,
                subtitle: '${printer.address}:${printer.port}',
                onTap: () => widget.onSelected(printer),
              ),
            for (final device in _wifiDirect)
              _deviceTile(
                icon: Icons.wifi_tethering_rounded,
                name: device.name,
                subtitle: device.ip.isNotEmpty ? device.ip : device.address,
                onTap: () {
                  final host =
                      device.ip.isNotEmpty ? device.ip : device.address;
                  widget.onSelected(
                    ThermalPrinter(
                      id: 'wifiDirect-$host',
                      name: device.name,
                      transport: ThermalTransport.wifiDirect,
                      address: host,
                    ),
                  );
                },
              ),
            if (knownWifi.isEmpty && _wifiDirect.isEmpty)
              _emptyHint('اضغط «بحث» لاكتشاف الأجهزة القريبة.'),
          ],
        ],
      ),
    );
  }

  Widget _tabSectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 13,
        color: AppColors.primary,
      ),
    ),
  );
}

/// عنوان تبويب قصير: أيقونة + نص مع تصغير تلقائي للشاشات الضيقة
/// Short tab label: icon + text, auto-fitted on narrow screens.
class _PickerTabLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PickerTabLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// شريط معلومات ملوّن قصير
/// A short coloured info banner.
class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _InfoBanner({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, color: color)),
          ),
        ],
      ),
    );
  }
}
