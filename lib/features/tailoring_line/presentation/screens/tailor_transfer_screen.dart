import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/tailor_models.dart';
import '../providers/tailor_line_providers.dart';
import '../utils/tailor_delivery_reports_pdf_builder.dart';
import '../widgets/tailor_picker_dialog.dart';
import '../../../production_line/presentation/screens/production_section_screen.dart';
import '../../../production_line/presentation/widgets/production_sections_shortcut.dart';
import '../../../production_line/presentation/widgets/section_picker_dialog.dart';
import '../widgets/tailor_transfer_reason_dialog.dart';
import '../../../tailoring/data/models/cutting_bill_summary_model.dart';
import '../../../tailoring/presentation/screens/cutting_bill_view_screen.dart';

/// شاشة مستقلة لتحويل القماش من خياط إلى آخر داخل خط الإنتاج
/// A dedicated production-line screen for transferring a fabric between tailors.
class TailorTransferScreen extends ConsumerStatefulWidget {
  const TailorTransferScreen({super.key});

  @override
  ConsumerState<TailorTransferScreen> createState() =>
      _TailorTransferScreenState();
}

class _TailorTransferScreenState extends ConsumerState<TailorTransferScreen>
    with ProductionSectionExitMixin<TailorTransferScreen> {
  final TextEditingController _tailorSearchController = TextEditingController();
  final TextEditingController _fabricSearchController = TextEditingController();
  final TextEditingController _topSearchController = TextEditingController();

  static const _statusOptions = <String, String>{
    'all': 'الكل',
    'approved': 'معتمدة',
    'stopped': 'موقفة',
    'cancelled': 'ملغية',
    'pending': 'معلقة',
  };

  static const _classificationOptions = <String, String>{
    'all': 'الكل',
    'detail': 'تفصيل',
    'ready': 'جاهز',
    'urgent': 'المستعجل',
  };

  static const _sortOptions = <String, String>{
    'asc': 'تصاعدي',
    'desc': 'تنازلي',
  };

  String _status = 'approved';
  String _classification = 'all';
  String _sort = 'asc';

  List<TailorWorker> _workers = const [];
  List<TailorDistributedFabric> _fabrics = const [];
  TailorWorker? _selectedTailor;
  bool _workersLoading = false;
  bool _fabricsLoading = false;
  bool _showTailorSearch = false;
  bool _showFabricSearch = false;
  bool _printing = false;
  String? _workersError;
  String? _fabricsError;
  CancelToken? _workersToken;
  CancelToken? _fabricsToken;
  CancelToken? _transferToken;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadWorkers);
  }

  @override
  void dispose() {
    _workersToken?.cancel('cutting-transfer-disposed');
    _fabricsToken?.cancel('cutting-transfer-disposed');
    _transferToken?.cancel('cutting-transfer-disposed');
    _tailorSearchController.dispose();
    _fabricSearchController.dispose();
    _topSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkers() async {
    _workersToken?.cancel('tailor-list-refreshed');
    final token = _workersToken = CancelToken();
    setState(() {
      _workersLoading = true;
      _workersError = null;
    });

    try {
      final workers = await ref
          .read(tailorLineRepositoryProvider)
          .fetchWorkers('to_tailor', cancelToken: token);
      if (!mounted || token.isCancelled) return;
      setState(() => _workers = workers);
      if (workers.isNotEmpty && _selectedTailor == null) {
        _selectTailor(workers.first);
      }
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
      setState(() => _workersError = error.toString());
    } finally {
      if (mounted && identical(token, _workersToken)) {
        setState(() => _workersLoading = false);
      }
    }
  }

  Future<void> _loadFabrics(int tailorNo) async {
    _fabricsToken?.cancel('distributed-fabrics-refreshed');
    final token = _fabricsToken = CancelToken();
    setState(() {
      _fabrics = const [];
      _fabricsLoading = true;
      _fabricsError = null;
    });

    try {
      final fabrics = await ref
          .read(tailorLineRepositoryProvider)
          .fetchDistributedFabrics(tailorNo, cancelToken: token);
      if (!mounted || token.isCancelled || _selectedTailor?.no != tailorNo) {
        return;
      }
      setState(() => _fabrics = fabrics);
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
      setState(() => _fabricsError = error.toString());
    } finally {
      if (mounted && identical(token, _fabricsToken)) {
        setState(() => _fabricsLoading = false);
      }
    }
  }

  Future<void> _refresh() async {
    await _loadWorkers();
    final tailorNo = _selectedTailor?.no;
    if (tailorNo != null && mounted) await _loadFabrics(tailorNo);
  }

  Future<void> _selectTailor(TailorWorker worker) async {
    setState(() {
      _selectedTailor = worker;
      _fabricSearchController.clear();
    });
    await _loadFabrics(worker.no);
  }

  Future<void> _transferFabric(TailorDistributedFabric fabric) async {
    final oldTailor = _selectedTailor;
    if (oldTailor == null || !mounted) return;

    final newTailor = await showTailorPickerDialog(
      context: context,
      workers: _workers,
      currentTailorNo: oldTailor.no,
    );
    if (!mounted || newTailor == null) return;

    final confirmed = await showTransferReasonDialog(
      context: context,
      fabric: fabric,
      oldTailor: oldTailor,
      newTailor: newTailor,
      onConfirm: (reason) async {
        _transferToken?.cancel('transfer-replaced');
        final token = _transferToken = CancelToken();
        try {
          await ref
              .read(tailorLineRepositoryProvider)
              .transferFabric(
                ohdid: fabric.ohdid,
                newTailorNo: newTailor.no,
                reason: reason,
                cancelToken: token,
              );
          return null;
        } on TailorApiException catch (error) {
          if (error.statusCode == 409 && mounted) {
            await _loadFabrics(oldTailor.no);
          }
          return error.message;
        } catch (error) {
          if (error is DioException && CancelToken.isCancel(error)) {
            if (mounted) await _loadFabrics(oldTailor.no);
            return 'أُلغي انتظار النتيجة؛ تحقّق من حالة القماش قبل إعادة المحاولة.';
          }
          return error.toString();
        }
      },
    );

    if (confirmed != true || !mounted) return;
    _fabricSearchController.clear();
    setState(() {});
    await _loadFabrics(oldTailor.no);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('تم تحويل القماش بنجاح')));
  }

  Future<(DateTime, DateTime)?> _pickRange() async {
    final now = DateTime.now();
    final from = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'من تاريخ',
    );
    if (from == null || !mounted) return null;

    final to = await showDatePicker(
      context: context,
      initialDate: from,
      firstDate: from,
      lastDate: DateTime(2100),
      helpText: 'إلى تاريخ',
    );
    if (to == null || !mounted) return null;
    return (from, to);
  }

  Future<DateTime?> _pickDate(String help) => showDatePicker(
    context: context,
    initialDate: DateTime.now(),
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
    helpText: help,
  );

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  ReportLetterheadInfo get _letterhead => ReportLetterheadInfo.fromConfig(
    ref.read(appConfigNotifierProvider).config,
  );

  Future<void> _printReport(Future<List<int>> Function() build) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final bytes = await build();
      if (!mounted) return;
      await Printing.layoutPdf(onLayout: (_) => Uint8List.fromList(bytes));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر إصدار التقرير: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _qtyReportForAll() async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;
    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutQtyReport(_formatDate(from), _formatDate(to));
      return buildTailorToQtyPdf(
        rows: rows,
        fromDate: _formatDate(from),
        toDate: _formatDate(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _detReportForAll() async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;
    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutReportDet(_formatDate(from), _formatDate(to));
      return buildTailorToDetPdf(
        rows: rows,
        fromDate: _formatDate(from),
        toDate: _formatDate(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _qtyReportForOne(TailorWorker worker) async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;
    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutQtyReport(
            _formatDate(from),
            _formatDate(to),
            tailorNo: worker.no,
          );
      return buildTailorToQtyOnePdf(
        rows: rows,
        tailorName: worker.name,
        fromDate: _formatDate(from),
        toDate: _formatDate(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _unReportForOne(TailorWorker worker) async {
    final to = await _pickDate('حتى تاريخ');
    if (to == null || !mounted) return;
    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutReportUn(_formatDate(to), tailorNo: worker.no);
      return buildTailorToUnPdf(
        rows: rows,
        toDate: _formatDate(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _openSectionPicker() async {
    final result = await showProductionSectionPicker(context);
    if (!mounted || result == null) return;
    if (result.exitToTailoring) {
      exitProductionSection();
      return;
    }
    final section = result.section!;
    if (section.id == 'tailor_transfer') return;

    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => ProductionSectionScreen(section: section),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    if (!auth.can(Perm.prodTailorTransferView)) {
      return Scaffold(
        body: Center(
          child: Text(
            'لا تملك صلاحية عرض التحويل بين الخياطين',
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'التحويل بين الخياطين',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'نقل القماش إلى خياط آخر مع حفظ سجل الحركة',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          ProductionSectionsShortcut(onPressed: _openSectionPicker),
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ProductionSectionsBackGuard(
        onBack: _openSectionPicker,
        canPop: canExitProduction,
        child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 340;
          if (compact) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    key: const ValueKey('tailors-panel'),
                    height: _tailorsPanelHeight(constraints.maxHeight),
                    child: _tailorsPanel(),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(height: 240, child: _fabricsPanel()),
                  _auditDivider(),
                  const SizedBox(
                    key: ValueKey('fabric-audit-spacer'),
                    height: 12,
                  ),
                  _auditStrip(),
                ],
              ),
            );
          }

          return Column(
            children: [
              _topBar(),
              const SizedBox(height: 6),
              SizedBox(
                key: const ValueKey('tailors-panel'),
                height: _tailorsPanelHeight(constraints.maxHeight),
                child: _tailorsPanel(),
              ),
              const SizedBox(height: 6),
              Expanded(child: _fabricsPanel()),
              _auditDivider(),
              const SizedBox(key: ValueKey('fabric-audit-spacer'), height: 12),
              _auditStrip(),
            ],
          );
        },
        ),
      ),
    );
  }

  double _tailorsPanelHeight(double availableHeight) {
    final term = _tailorSearchController.text.trim();
    final visibleRows =
        term.isEmpty
            ? _workers.length
            : _workers.where((worker) => worker.name.contains(term)).length;
    final hasRows =
        !_workersLoading && _workersError == null && visibleRows > 0;
    final rowsHeight = hasRows ? visibleRows * 42.0 : 60.0;
    final searchHeight = _showTailorSearch ? 31.0 : 0.0;
    final desiredHeight = 30.0 + searchHeight + rowsHeight;
    final maxHeight = math.max(84.0, availableHeight * 0.42).toDouble();
    return math.min(desiredHeight, maxHeight).toDouble();
  }

  Widget _topBar() {
    return Row(
      children: [
        Expanded(flex: 6, child: _topSearchField()),
        const SizedBox(width: 6),
        _filter(
          label: 'الحالة',
          value: _status,
          options: _statusOptions,
          flex: 3,
          onChanged: (value) => setState(() => _status = value!),
        ),
        const SizedBox(width: 6),
        _filter(
          label: 'التصنيف',
          value: _classification,
          options: _classificationOptions,
          flex: 3,
          key: const ValueKey('classification-filter'),
          onChanged: (value) => setState(() => _classification = value!),
        ),
        const SizedBox(width: 6),
        _filter(
          label: 'الترتيب',
          value: _sort,
          options: _sortOptions,
          flex: 3,
          onChanged: (value) => setState(() => _sort = value!),
        ),
      ],
    );
  }

  Widget _topSearchField() {
    return TextField(
      controller: _topSearchController,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'رقم الطلب أو الفاتورة أو اسم العميل أو الهاتف…',
        hintStyle: const TextStyle(fontSize: 11),
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        suffixIcon:
            _topSearchController.text.isEmpty
                ? null
                : IconButton(
                  onPressed: () {
                    _topSearchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.8),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }

  Widget _filter({
    required String label,
    required String value,
    required Map<String, String> options,
    required int flex,
    Key? key,
    required ValueChanged<String?> onChanged,
  }) {
    return Expanded(
      flex: flex,
      child: DropdownButtonFormField<String>(
        key: key,
        value: value,
        isDense: true,
        isExpanded: true,
        style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          labelStyle: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 9,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.8),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.8),
            ),
          ),
        ),
        items:
            options.entries
                .map(
                  (e) => DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _tailorsPanel() {
    final term = _tailorSearchController.text.trim();
    final workers =
        term.isEmpty
            ? _workers
            : _workers
                .where((worker) => worker.name.contains(term))
                .toList(growable: false);

    return Column(
      children: [
        _panelTitle(
          'قائمة الخياطين',
          actions: [
            _searchToggle(_showTailorSearch, () {
              setState(() {
                _showTailorSearch = !_showTailorSearch;
                if (!_showTailorSearch) _tailorSearchController.clear();
              });
            }),
            _reportButton(
              'خلاصة للكل',
              Icons.summarize_outlined,
              _qtyReportForAll,
            ),
            _reportButton('كشف كلي', Icons.list_alt_outlined, _detReportForAll),
          ],
        ),
        if (_showTailorSearch)
          _searchBar(_tailorSearchController, 'بحث عن خياط…'),
        Expanded(
          child: Container(
            decoration: _panelDecoration(bottom: true),
            child: _workersBody(workers),
          ),
        ),
      ],
    );
  }

  Widget _workersBody(List<TailorWorker> workers) {
    if (_workersLoading && _workers.isEmpty) return _panelLoading();
    if (_workersError != null) {
      return _panelError('تعذر جلب الخياطين: $_workersError');
    }
    if (_workers.isEmpty) return _panelEmpty('لا يوجد خياطون');
    if (workers.isEmpty) return _panelEmpty('لا توجد نتائج مطابقة');

    return ListView.builder(
      itemCount: workers.length,
      itemBuilder: (context, index) {
        final worker = workers[index];
        final selected = _selectedTailor?.no == worker.no;
        return Container(
          height: 42,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withValues(alpha: 0.06) : null,
            border: Border(
              bottom: BorderSide(
                color: AppColors.border.withValues(alpha: 0.4),
              ),
            ),
          ),
          child: InkWell(
            onTap: () => _selectTailor(worker),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Icon(
                    Icons.content_cut_rounded,
                    size: 14,
                    color: selected ? AppColors.primary : AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      worker.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color:
                            selected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          _reportButton(
                            'خلاصه',
                            Icons.summarize_outlined,
                            () => _qtyReportForOne(worker),
                          ),
                          const SizedBox(width: 3),
                          _reportButton(
                            'الغير منجَز',
                            Icons.pending_actions_outlined,
                            () => _unReportForOne(worker),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fabricsPanel() {
    final tailor = _selectedTailor;
    final canViewBills = ref.watch(
      authNotifierProvider.select((auth) => auth.can(Perm.tailoringView)),
    );
    final topTerm = _topSearchController.text.trim();
    final panelTerm = _fabricSearchController.text.trim();
    final filtered =
        _fabrics.where((fabric) {
          if (_status != 'all') {
            final bk = fabric.billsKinds;
            if (_status == 'approved' && bk != null && bk != 1) return false;
            if (_status == 'stopped' && bk != 2) return false;
            if (_status == 'cancelled' && bk != 3) return false;
            if (_status == 'pending' && bk != 4) return false;
          }
          if (_classification != 'all') {
            if (_classification == 'ready' && fabric.customerGroupId != 6) {
              return false;
            }
            if (_classification == 'detail' &&
                (fabric.customerGroupId ?? 5) != 5) {
              return false;
            }
            if (_classification == 'urgent' && !fabric.urgent) {
              return false;
            }
          }
          final searchable = [
            fabric.manualBillNo,
            fabric.ohdid,
            fabric.custName,
            fabric.dateTxt,
            fabric.styleName,
            fabric.color,
            fabric.l1,
            fabric.l5,
            fabric.beneficiaryName,
          ].join(' ');
          if (topTerm.isNotEmpty && !searchable.contains(topTerm)) {
            return false;
          }
          if (panelTerm.isNotEmpty && !searchable.contains(panelTerm)) {
            return false;
          }
          return true;
        }).toList();

    filtered.sort((a, b) {
      if (a.urgent != b.urgent) {
        return a.urgent ? -1 : 1;
      }
      final dateCmp = (a.dateIso ?? '').compareTo(b.dateIso ?? '');
      if (dateCmp != 0) {
        return _sort == 'desc' ? -dateCmp : dateCmp;
      }
      final idCmp = a.ohdid.compareTo(b.ohdid);
      return _sort == 'desc' ? -idCmp : idCmp;
    });
    final fabrics = filtered;

    return Column(
      children: [
        _panelTitle(
          tailor == null
              ? 'أقمشة الخياط المحدد'
              : 'أقمشة ${tailor.name} — ${_fabrics.length}',
          actions: [
            _searchToggle(_showFabricSearch, () {
              setState(() {
                _showFabricSearch = !_showFabricSearch;
                if (!_showFabricSearch) _fabricSearchController.clear();
              });
            }),
          ],
        ),
        if (_showFabricSearch)
          _searchBar(_fabricSearchController, 'ابحث في أقمشة الخياط…'),
        Expanded(
          child: Container(
            decoration: _panelDecoration(bottom: true),
            child: _fabricsBody(fabrics, canViewBills: canViewBills),
          ),
        ),
      ],
    );
  }

  Widget _fabricsBody(
    List<TailorDistributedFabric> fabrics, {
    required bool canViewBills,
  }) {
    if (_selectedTailor == null) {
      return _panelEmpty('اختر خياطاً لعرض أقمشته الموجودة في مرحلة الخياط');
    }
    if (_fabricsLoading && _fabrics.isEmpty) return _panelLoading();
    if (_fabricsError != null) return _panelError(_fabricsError!);
    if (_fabrics.isEmpty) return _panelEmpty('لا توجد أقمشة سارية لهذا الخياط');
    if (fabrics.isEmpty) return _panelEmpty('لا توجد أقمشة مطابقة للبحث');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 700;
        return SizedBox(
          key: const ValueKey('fabric-table'),
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: Column(
            children: [
              _fabricHeader(isNarrow: isNarrow),
              Expanded(
                child: ListView.builder(
                  itemCount: fabrics.length,
                  itemBuilder:
                      (context, index) => _fabricRow(
                        fabrics[index],
                        isNarrow: isNarrow,
                        canViewBill: canViewBills,
                      ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static const List<int> _fabricColumnFlex = [
    8, // رقم الفاتورة
    8, // الطلب الفرعي
    14, // العميل
    8, // التاريخ
    7, // الموديل
    9, // القماش
    5, // اللون
    5, // الطول
    5, // العرض
    11, // المستفيد
    8, // مستعجل
    6, // الإجراء
  ];

  Widget _fabricHeader({required bool isNarrow}) {
    const labels = [
      'رقم الفاتورة',
      'الطلب الفرعي',
      'العميل',
      'التاريخ',
      'موديل',
      'القماش',
      'لون',
      'طول',
      'عرض',
      'المستفيد',
      'مستعجل',
      'الإجراء',
    ];
    return Container(
      key: const ValueKey('fabric-table-header'),
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(vertical: 4),
      color: AppColors.surfaceSubtle,
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              flex: _fabricColumnFlex[i],
              child: _fabricCell(
                labels[i],
                bold: true,
                isNarrow: isNarrow,
                shrinkToFit: isNarrow && !labels[i].contains(' '),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fabricRow(
    TailorDistributedFabric fabric, {
    required bool isNarrow,
    required bool canViewBill,
  }) {
    final values = [
      fabric.ohdid.toString(),
      fabric.custName ?? '—',
      fabric.dateTxt ?? '—',
      fabric.styleName ?? '—',
      fabric.clothName ?? '—',
      fabric.color ?? '—',
      _formatMeasure(fabric.l1),
      _formatMeasure(fabric.l5),
      fabric.beneficiaryName ?? '—',
      fabric.urgent ? 'مستعجل' : '_',
    ];

    return Container(
      key: ValueKey('fabric-row-${fabric.ohdid}'),
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.45)),
        ),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            flex: _fabricColumnFlex[0],
            child: _billNumberCell(
              fabric,
              isNarrow: isNarrow,
              canViewBill: canViewBill,
            ),
          ),
          for (var i = 0; i < values.length; i++)
            Expanded(
              flex: _fabricColumnFlex[i + 1],
              child: _fabricCell(
                values[i],
                urgent: i == values.length - 1 && fabric.urgent,
                isNarrow: isNarrow,
                shrinkToFit:
                    i == 0 ||
                    i == 2 ||
                    i == 5 ||
                    i == 6 ||
                    (isNarrow && !values[i].contains(' ')),
              ),
            ),
          Expanded(
            flex: _fabricColumnFlex.last,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _transferAction(fabric, isNarrow: isNarrow),
            ),
          ),
        ],
      ),
    );
  }

  Widget _billNumberCell(
    TailorDistributedFabric fabric, {
    required bool isNarrow,
    required bool canViewBill,
  }) {
    final billNo = fabric.billNo;
    final year = fabric.year;
    final label = (fabric.manualBillNo ?? billNo)?.toString() ?? '—';
    if (!canViewBill || billNo == null || year == null) {
      return _fabricCell(label, isNarrow: isNarrow, shrinkToFit: true);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextButton(
        key: ValueKey('bill-detail-$billNo-$year'),
        onPressed: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder:
                  (_) => CuttingBillViewScreen(
                    billKey: CuttingBillKey(billNo: billNo, year: year),
                  ),
            ),
          );
        },
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          minimumSize: const Size(0, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            softWrap: false,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isNarrow ? 9 : 11.5,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    );
  }

  Widget _fabricCell(
    String value, {
    bool bold = false,
    bool urgent = false,
    required bool isNarrow,
    bool shrinkToFit = false,
  }) {
    final text = Text(
      value,
      softWrap: !shrinkToFit,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: bold ? (isNarrow ? 9.5 : 11) : (isNarrow ? 10 : 11.5),
        fontWeight: bold || urgent ? FontWeight.bold : FontWeight.w500,
        color: urgent ? AppColors.error : AppColors.textPrimary,
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isNarrow ? 1 : 4),
      child: shrinkToFit ? FittedBox(fit: BoxFit.scaleDown, child: text) : text,
    );
  }

  Widget _transferAction(
    TailorDistributedFabric fabric, {
    required bool isNarrow,
  }) {
    return PermissionGate(
      code: Perm.prodTailorTransferTransfer,
      child: OutlinedButton(
        key: ValueKey('transfer-${fabric.ohdid}'),
        onPressed: () => _transferFabric(fabric),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: Size(0, isNarrow ? 30 : 28),
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 1 : 6,
            vertical: isNarrow ? 1 : 0,
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        child: Icon(
          Icons.swap_horiz_rounded,
          size: isNarrow ? 13 : 15,
          semanticLabel: 'تحويل',
        ),
      ),
    );
  }

  String _formatMeasure(double? value) {
    if (value == null) return '—';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  Widget _panelTitle(String title, {List<Widget> actions = const []}) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                textDirection: TextDirection.rtl,
                mainAxisSize: MainAxisSize.min,
                children: actions,
              ),
            ),
          ],
        ],
      ),
    );
  }

  BoxDecoration _panelDecoration({bool bottom = false}) => BoxDecoration(
    color: AppColors.surface,
    borderRadius:
        bottom
            ? const BorderRadius.vertical(bottom: Radius.circular(10))
            : BorderRadius.circular(10),
    border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
  );

  Widget _searchToggle(bool active, VoidCallback onPressed) => SizedBox(
    width: 24,
    height: 24,
    child: IconButton(
      tooltip: 'بحث',
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      iconSize: 15,
      color: active ? AppColors.primary : AppColors.textMuted,
      icon: const Icon(Icons.search_rounded),
    ),
  );

  Widget _searchBar(TextEditingController controller, String hint) => SizedBox(
    height: 31,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: TextField(
        controller: controller,
        onChanged: (_) => setState(() {}),
        textDirection: TextDirection.rtl,
        style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 14,
            color: AppColors.textMuted,
          ),
          suffixIcon:
              controller.text.isEmpty
                  ? null
                  : IconButton(
                    onPressed: () {
                      controller.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded, size: 14),
                  ),
          hintText: hint,
          hintStyle: TextStyle(fontSize: 10, color: AppColors.textMuted),
          contentPadding: EdgeInsets.zero,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border),
          ),
        ),
      ),
    ),
  );

  Widget _reportButton(
    String label,
    IconData icon,
    Future<void> Function() action,
  ) => ActionChip(
    avatar: Icon(icon, size: 12, color: AppColors.primary),
    label: Text(
      label,
      style: TextStyle(fontSize: 8.5, color: AppColors.primary),
    ),
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
    onPressed: _printing ? null : action,
  );

  Widget _workersLoadingWidget() =>
      Center(child: CircularProgressIndicator(color: AppColors.primary));

  Widget _panelLoading() => _workersLoadingWidget();

  Widget _panelEmpty(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
      ),
    ),
  );

  Widget _panelError(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, color: AppColors.error),
      ),
    ),
  );

  Widget _auditDivider() => Container(
    key: const ValueKey('fabric-audit-divider'),
    height: 2,
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.primary.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _auditStrip() => Container(
    height: 34,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: AppColors.surface),
    child: Align(
      alignment: Alignment.centerRight,
      child: Text(
        _selectedTailor == null
            ? 'الخياط المحدد: لا يوجد'
            : 'الخياط المحدد: ${_selectedTailor!.name}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
      ),
    ),
  );
}
