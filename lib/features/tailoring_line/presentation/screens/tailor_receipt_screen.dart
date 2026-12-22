// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../tailoring/presentation/providers/tailoring_providers.dart';
import '../../../tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';
import '../../data/models/tailor_models.dart';
import '../providers/tailor_line_providers.dart';
import '../utils/tailor_receipt_reports_pdf_builder.dart';
import '../../../production_line/presentation/screens/production_section_screen.dart';
import '../../../production_line/presentation/widgets/production_sections_shortcut.dart';
import '../../../production_line/presentation/widgets/section_picker_dialog.dart';

/// شاشة «الاستلام من الخياط» المخصّصة — شريط واحد للبحث والفلاتر، وأربعة جداول:
/// الخياطون، الفواتير، أقمشة الفاتورة، والأقمشة التي ما زالت بحالة استلام للخياط،
/// وشريط تدقيق سفلي — بنفس بنية شاشة التسليم إلى الخياط مع تقارير الاستلام.
/// The dedicated receive-from-cutting screen — one search/filter bar over four
/// tables (tailors, invoices, invoice fabrics, fabrics still at the tailor)
/// plus a bottom audit strip, mirroring the cutting-delivery screen structure.
class TailorReceiptScreen extends ConsumerStatefulWidget {
  const TailorReceiptScreen({super.key});

  @override
  ConsumerState<TailorReceiptScreen> createState() =>
      _TailorReceiptScreenState();
}

class _TailorReceiptScreenState extends ConsumerState<TailorReceiptScreen>
    with ProductionSectionExitMixin<TailorReceiptScreen> {
  static const _statusOptions = <String, String>{
    'all': 'الكل',
    'approved': 'معتمدة',
    'stopped': 'موقفة',
    'cancelled': 'ملغية',
    'pending': 'معلقة',
  };

  // التصنيف من مجموعة حساب العميل المالي: 6 = جاهز، و5 أو الفارغة = تفصيل
  // Classification by the customer account's group: 6 = ready, 5/empty = detail.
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

  final TextEditingController _searchCtrl = TextEditingController();
  String _status = 'approved';
  String _classification = 'all';
  String _sort = 'asc';

  /// الفواتير غير المطبوعة المحددة لطباعتها دفعة واحدة
  /// The selected unprinted invoices, for batch printing.
  final Set<int> _selectedInvoiceOhids = {};

  /// الأقمشة المحددة لاستلامها من الخياط المحدد
  /// The selected fabrics, to deliver to the selected tailor.
  final Set<int> _selectedFabricOhdids = {};

  /// الأقمشة المحددة لإلغاء استلامها من الخياط المحدد
  /// The selected distributed fabrics, to cancel their delivery.
  final Set<int> _selectedCancelOhdids = {};

  /// حقل سبب الإلغاء النصي لكل قماش مستلم — يُملأ عند الجلب ويُقرأ عند الإلغاء
  /// A per-fabric cancel-reason input, seeded on load and read on cancel.
  final Map<int, TextEditingController> _cancelReasonCtrls = {};

  /// شرائط البحث المحلي في لوحات الخياطين والأقمشة والأقمشة الموزعة
  /// Local search strips for the tailors, fabrics and distributed panels.
  bool _showTailorSearch = false;
  bool _showFabricSearch = false;
  bool _showDistributedSearch = false;
  final TextEditingController _tailorSearchCtrl = TextEditingController();
  final TextEditingController _fabricSearchCtrl = TextEditingController();
  final TextEditingController _distributedSearchCtrl = TextEditingController();

  void _rebuildCancelReasonCtrls(List<TailorDistributedFabric> rows) {
    for (final ctrl in _cancelReasonCtrls.values) {
      ctrl.dispose();
    }
    _cancelReasonCtrls.clear();
    for (final fabric in rows) {
      _cancelReasonCtrls[fabric.ohdid] = TextEditingController(
        text: fabric.cancelNote ?? '',
      );
    }
  }

  List<TailorWorker> _workers = const [];
  bool _workersLoading = false;
  String? _workersError;
  int? _selectedTailorNo;
  String _selectedTailorName = '';

  List<TailorDistributedFabric> _distributed = const [];
  bool _distributedLoading = false;
  String? _distributedError;

  List<TailorPiece> _invoiceFabrics = const [];
  bool _fabricsLoading = false;
  TailorInvoice? _selectedInvoice;

  bool _printing = false;
  CancelToken? _cancelToken;

  /// متحكم تمرير جدول الفواتير — يحمّل الصفحة التالية تلقائياً قرب نهاية الأسطر
  /// The invoices-table scroll controller — loads the next page near the bottom.
  final ScrollController _invoicesScroll = ScrollController();

  /// ارتفاع سطر الجدول الثابت — خمسة أسطر ظاهرة داخل كل قسم والباقي بالتمرير
  /// The fixed table row height — five rows visible per section, rest scrolls.
  static const double _kRowHeight = 30.0;

  /// عدد الأسطر الظاهرة في كل جدول قبل أن يبدأ التمرير الداخلي
  /// How many rows each table shows before its internal scrolling starts.
  static const int _kVisibleRows = 5;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadWorkers);
    _invoicesScroll.addListener(_invoicesOnScroll);
  }

  /// تحميل الصفحة التالية تلقائياً عند الاقتراب من نهاية أسطر جدول الفواتير
  /// Auto-load the next page when the invoices table nears its last row.
  void _invoicesOnScroll() {
    if (!_invoicesScroll.hasClients) return;
    if (!_invoicesScroll.position.hasContentDimensions) return;

    final state = ref.read(tailorListProvider(_args));
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;

    final remaining =
        _invoicesScroll.position.maxScrollExtent - _invoicesScroll.offset;
    if (remaining <= 60) {
      ref.read(tailorListProvider(_args).notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('cutting-receipt-disposed');
    _searchCtrl.dispose();
    _invoicesScroll.dispose();
    for (final ctrl in _cancelReasonCtrls.values) {
      ctrl.dispose();
    }
    _tailorSearchCtrl.dispose();
    _fabricSearchCtrl.dispose();
    _distributedSearchCtrl.dispose();
    super.dispose();
  }

  CancelToken get _token => _cancelToken ??= CancelToken();

  TailorListArgs get _args => TailorListArgs(
    section: 'from_tailor',
    // قائمة الفواتير تخص الخياط المحدد فقط — null قبل اختياره فتظهر الكل
    // The invoice list belongs to the selected tailor only — null shows all.
    workerNo: _selectedTailorNo,
    status: _status,
    classification: _classification,
    sort: _sort,
  );

  // ─────────────────────────────── تحميل البيانات ───────────────────────────────

  Future<void> _loadWorkers() async {
    setState(() {
      _workersLoading = true;
      _workersError = null;
    });

    try {
      final workers = await ref
          .read(tailorLineRepositoryProvider)
          .fetchWorkers('from_tailor', cancelToken: _token);
      if (!mounted) return;
      setState(() => _workers = workers);

      // أول خياط يُحدَّد تلقائياً عند الفتح، فتُحمَّل فواتيره وأقمشته دفعة واحدة.
      // يُعاد الاختيار أيضاً إن اختفى الخياط المحدد من القائمة بعد التحديث.
      // The first tailor is auto-selected on open, loading its invoices and fabrics
      // at once. Re-selected too when the chosen tailor disappears after a refresh.
      final stillListed = workers.any(
        (worker) => worker.no == _selectedTailorNo,
      );
      if (workers.isNotEmpty && (_selectedTailorNo == null || !stillListed)) {
        await _selectTailor(workers.first);
      }
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      setState(() => _workersError = error.toString());
    } finally {
      if (mounted) setState(() => _workersLoading = false);
    }
  }

  Future<void> _loadDistributed(int tailorNo) async {
    setState(() {
      _distributedLoading = true;
      _distributedError = null;
    });

    try {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchReceivedFabrics(tailorNo, cancelToken: _token);
      if (!mounted) return;
      setState(() {
        _distributed = rows;
        _selectedFabricOhdids.clear();
        _selectedCancelOhdids.clear();
        _rebuildCancelReasonCtrls(rows);
      });
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      setState(() => _distributedError = error.toString());
    } finally {
      if (mounted) setState(() => _distributedLoading = false);
    }
  }

  Future<void> _loadInvoiceFabrics(TailorInvoice invoice) async {
    setState(() {
      _selectedInvoice = invoice;
      _fabricsLoading = true;
      _invoiceFabrics = const [];
      _selectedFabricOhdids.clear();
    });

    try {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchPieces(
            'from_tailor',
            invoice.ohid,
            workerNo: _selectedTailorNo,
            cancelToken: _token,
          );
      if (!mounted) return;
      setState(() => _invoiceFabrics = rows);
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      setState(() => _invoiceFabrics = const []);
    } finally {
      if (mounted) setState(() => _fabricsLoading = false);
    }
  }

  Future<void> _refresh() async {
    await ref.read(tailorListProvider(_args).notifier).refresh();
    ref.invalidate(tailorSummaryProvider);
    await _loadWorkers();
    final tailorNo = _selectedTailorNo;
    if (tailorNo != null) await _loadDistributed(tailorNo);
    final invoice = _selectedInvoice;
    if (invoice != null) await _loadInvoiceFabrics(invoice);
  }

  // ─────────────────────────────── الأفعال ───────────────────────────────

  void _setFilter(VoidCallback change) {
    _searchCtrl.clear();
    setState(change);
    ref.read(tailorListProvider(_args).notifier).load();
  }

  Future<void> _selectTailor(TailorWorker worker) async {
    setState(() {
      _selectedTailorNo = worker.no;
      _selectedTailorName = worker.name;
      // تغيير الخياط يجدد قائمة الفواتير (مفتاح القائمة يتضمن الخياط)
      // ويفرغ التحديد لأن الفواتير السابقة تخص خياطاً آخر.
      // Changing the tailor re-keys the invoice list and clears the stale
      // print selections that belonged to the previous tailor.
      _selectedInvoiceOhids.clear();
      _selectedFabricOhdids.clear();
      _selectedCancelOhdids.clear();
    });
    ref.read(tailorListProvider(_args).notifier).load();
    await _loadDistributed(worker.no);
    final invoice = _selectedInvoice;
    if (invoice != null) await _loadInvoiceFabrics(invoice);
  }

  // ─────────────────────────────── التقارير ───────────────────────────────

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
    if (to == null) return null;

    return (from, to);
  }

  Future<DateTime?> _pickDate(String help) => showDatePicker(
    context: context,
    initialDate: DateTime.now(),
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
    helpText: help,
  );

  String _fmt(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  /// هوية ترويسة التقرير من إعدادات التطبيق
  /// Report letterhead identity from the effective app config.
  ReportLetterheadInfo get _letterhead => ReportLetterheadInfo.fromConfig(
    ref.read(appConfigNotifierProvider).config,
  );

  Future<void> _printReport(Future<List<int>> Function() build) async {
    try {
      final bytes = await build();
      await Printing.layoutPdf(onLayout: (_) => Uint8List.fromList(bytes));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر إصدار التقرير: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _qtyReportForAll() async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;

    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutReceiptQtyReport(_fmt(from), _fmt(to), cancelToken: _token);
      return buildTailorReceiptQtyPdf(
        rows: rows,
        fromDate: _fmt(from),
        toDate: _fmt(to),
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
          .fetchCutReceiptReportDet(_fmt(from), _fmt(to), cancelToken: _token);
      return buildTailorReceiptDetPdf(
        rows: rows,
        fromDate: _fmt(from),
        toDate: _fmt(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _qtyOneReportForOne(TailorWorker worker) async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;

    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutReceiptQtyOneReport(
            _fmt(from),
            _fmt(to),
            worker.no,
            cancelToken: _token,
          );
      return buildTailorReceiptQtyOnePdf(
        rows: rows,
        tailorName: worker.name,
        fromDate: _fmt(from),
        toDate: _fmt(to),
        letterhead: _letterhead,
      );
    });
  }

  Future<void> _doneReportForOne(TailorWorker worker) async {
    final range = await _pickRange();
    if (range == null || !mounted) return;
    final (from, to) = range;

    await _printReport(() async {
      final rows = await ref
          .read(tailorLineRepositoryProvider)
          .fetchCutReceiptDoneReport(
            _fmt(from),
            _fmt(to),
            tailorNo: worker.no,
            cancelToken: _token,
          );
      return buildTailorFromDonePdf(
        rows: rows,
        fromDate: _fmt(from),
        toDate: _fmt(to),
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
          .fetchCutReceiptUnReport(
            _fmt(to),
            tailorNo: worker.no,
            cancelToken: _token,
          );
      return buildTailorReceiptUnPdf(
        rows: rows,
        toDate: _fmt(to),
        letterhead: _letterhead,
      );
    });
  }

  // ─────────────────────────────── الواجهة ───────────────────────────────

  Future<void> _openSectionPicker() async {
    final result = await showProductionSectionPicker(context);
    if (!mounted || result == null) return;
    if (result.exitToTailoring) {
      exitProductionSection();
      return;
    }
    final section = result.section!;
    if (section.id == 'from_tailor') return;

    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => ProductionSectionScreen(section: section),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);

    if (!auth.can(Perm.prodFromTailorView)) {
      return Scaffold(
        body: Center(
          child: Text(
            'لا تملك صلاحية عرض الاستلام من الخياط',
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
      );
    }

    final args = _args;
    final state = ref.watch(tailorListProvider(args));

    return Scaffold(
      backgroundColor: AppColors.background,
      // التقليص الافتراضي مفعّل: فتح الكيبورد يرفع كل المساحة خلفه فتبقى الحقول
      // ظاهرة. وضع «الضيق» يُحسب من حجم الشاشة نفسها لا من الارتفاع المتاح،
      // فلا يقلب الكيبورد LayoutBuilder بين وضعي التخطيط فيُفقد التركيز.
      // Default shrinking stays on: opening the IME lifts everything above it so
      // no field hides behind the keyboard. The tight mode reads the screen size
      // itself, not the available height, so the IME never flips the LayoutBuilder
      // between layout modes and never drops focus.
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الاستلام من الخياط',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'التقارير والطباعة والاستلام من الجداول',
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
          // شاشة قصيرة في الأصل (هاتف بالوضع الأفقي مثلاً) لا تتسع لأدنى ارتفاع
          // طبيعي للأقسام الأربعة ⇒ كل المحتوى بارتفاعات ثابتة داخل تمرير رأسي
          // بدل فيض الأعمدة. حجم الشاشة ثابت أثناء الكتابة، فالبنية لا تتغير.
          // A screen that is short by nature (a landscape phone, say) cannot fit
          // the four panels' minimum height, so everything switches to fixed
          // heights inside a vertical scroll. The screen size never changes while
          // typing, so the structure stays put.
          final tight =
              MediaQuery.sizeOf(context).height < 4 * 96 + 3 * 6 + 100;

          if (tight) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: _topBar(state),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                    child: Column(children: _panels(state, fixedHeight: true)),
                  ),
                  _auditStrip(state),
                ],
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: _topBar(state),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                  child: Column(children: _panels(state, fixedHeight: false)),
                ),
              ),
              _auditStrip(state),
            ],
          );
        },
        ),
      ),
    );
  }

  /// الشريط العلوي — سطر واحد دائماً: بحث يتمدد + ثلاث قوائم مرنة + تحديث
  /// The top bar — always one line: an expanding search + three flexible
  /// dropdowns + refresh. Flex widths keep it inside any viewport width.
  /// الشريط العلوي — سطر واحد دائماً: بحث يتمدد + ثلاث قوائم مرنة (بدون زر
  /// التحديث هنا؛ زر التحديث في شريط العنوان العلوي للواجهة فقط).
  /// The top bar — always one line: an expanding search + three flexible
  /// dropdowns. The refresh action lives in the AppBar only.
  Widget _topBar(TailorListState state) {
    return Row(
      children: [
        Expanded(flex: 6, child: _searchField()),
        const SizedBox(width: 6),
        _filter(
          label: 'الحالة',
          value: _status,
          options: _statusOptions,
          flex: 3,
          onChanged: (value) => _setFilter(() => _status = value!),
        ),
        const SizedBox(width: 6),
        _filter(
          label: 'التصنيف',
          value: _classification,
          options: _classificationOptions,
          flex: 3,
          onChanged: (value) => _setFilter(() => _classification = value!),
        ),
        const SizedBox(width: 6),
        _filter(
          label: 'الترتيب',
          value: _sort,
          options: _sortOptions,
          flex: 3,
          onChanged: (value) => _setFilter(() => _sort = value!),
        ),
      ],
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged:
          (value) =>
              ref.read(tailorListProvider(_args).notifier).search(value),
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'رقم الطلب أو الفاتورة أو اسم العميل أو الهاتف…',
        hintStyle: const TextStyle(fontSize: 11),
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        suffixIcon:
            _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                  onPressed: () {
                    _searchCtrl.clear();
                    ref.read(tailorListProvider(_args).notifier).search('');
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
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
    );
  }

  Widget _filter({
    required String label,
    required String value,
    required Map<String, String> options,
    required int flex,
    required ValueChanged<String?> onChanged,
  }) {
    return Expanded(
      flex: flex,
      child: DropdownButtonFormField<String>(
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
        items: [
          for (final entry in options.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(
                entry.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  /// جسم الشاشة — الأقسام الأربعة تتقاسم المساحة الرأسية بنسب ثابتة،
  /// فيظهرها كلها في الشاشة نفسها؛ والتمرير الطولي يقتصر على داخل كل قسم إن لزم.
  /// The screen body — the four panels share the vertical space by fixed flexes,
  /// so all of them are on screen at once; scrolling stays inside each panel.
  /// لوحات الأقسام الأربعة — بنسب مرنة متساوية على الشاشات العادية (كل قسم يظهر
  /// خمسة أسطر على الأقل)، وبارتفاع ثابت 96 على الشاشات القصيرة جداً داخل التمرير.
  /// The four panels — equal flexible shares on normal screens (five rows minimum
  /// each), or fixed 96px heights inside the scroll on very short screens.
  List<Widget> _panels(TailorListState state, {required bool fixedHeight}) {
    Widget wrap(Widget panel) =>
        fixedHeight
            ? SizedBox(height: 96, child: panel)
            : Expanded(child: panel);

    return [
      wrap(_tailorsPanel()),
      const SizedBox(height: 6),
      wrap(_invoicesPanel(state)),
      const SizedBox(height: 6),
      wrap(_invoiceFabricsPanel()),
      const SizedBox(height: 6),
      wrap(_distributedPanel()),
    ];
  }

  /// شريط عنوان قسم قائمة الخياطين مع إجراءات التقارير الكلية
  /// The tailors-panel title strip with the report actions.
  /// شريط عنوان قسم — العنوان والإجراءات في سطر واحد: العنوان يتمدد مع الاختصار،
  /// والإجراءات في نهاية السطر داخل FittedBox تتقلص معاً فلا فيض أبداً.
  /// A panel title strip — title and actions on one row: the title expands with an
  /// ellipsis and the actions sit at the row end inside a shared FittedBox.
  Widget _panelTitle(String title, {List<Widget> actions = const []}) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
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
              const SizedBox(width: 6),
              // على الشاشات الضيقة تتقلص الأزرار داخل عرض متاح محدود بدل أن تفيض.
              // On narrow screens the buttons scale inside the bounded width.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (constraints.maxWidth - 56).clamp(0.0, double.infinity),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    textDirection: TextDirection.rtl,
                    mainAxisSize: MainAxisSize.min,
                    children: actions,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tailorsPanel() {
    return Column(
      children: [
        _panelTitle(
          'قائمة الخياطين',
          actions: [
            _panelSearchToggle(_showTailorSearch, () {
              setState(() {
                _showTailorSearch = !_showTailorSearch;
                if (!_showTailorSearch) _tailorSearchCtrl.clear();
              });
            }),
            _reportButton(
              'خلاصه استلام كلي',
              Icons.summarize_outlined,
              _qtyReportForAll,
            ),
            _reportButton(
              'كشف استلام كلي',
              Icons.list_alt_outlined,
              _detReportForAll,
            ),
          ],
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(10),
              ),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
            ),
            child: _tailorsBody(),
          ),
        ),
        if (_showTailorSearch)
          _panelSearchBar(_tailorSearchCtrl, 'بحث عن خياط…'),
      ],
    );
  }

  Widget _tailorsBody() {
    if (_workersLoading && _workers.isEmpty) {
      return _panelLoading();
    }

    if (_workersError != null) {
      return _panelError('تعذر جلب الخياطين: $_workersError');
    }

    if (_workers.isEmpty) {
      return _panelEmpty('لا يوجد خياطون');
    }

    final term = _tailorSearchCtrl.text.trim();
    final workers =
        term.isEmpty
            ? _workers
            : _workers
                .where((worker) => worker.name.contains(term))
                .toList(growable: false);

    return _rowsViewport(
      count: workers.length,
      headers: null,
      flexes: const [3, 1.4],
      // الأسطر أصبحت سطراً واحداً مضموناً (الأزرار تتقلص معاً) فنستخدم الارتفاع التكيفي
      // Rows are now guaranteed single-line (chips shrink together), so the adaptive
      // extent applies and three-plus tailors always show.
      fixedExtent: true,
      itemBuilder: (context, index) {
        final worker = workers[index];
        final selected = _selectedTailorNo == worker.no;

        return Container(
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
            // اسم الخياط وزرا الإجراءين في سطر واحد مهما ضاق العرض
            // The tailor name and its two actions share one line at any width.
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
                  // إجراءات الخياط في نهاية السطر: مرنة فتتقلص هي أولاً عند الضيق
                  // ولا تقتص اسم الخياط أبداً — الاسم يأخذ حصته كاملاً.
                  // The tailor's actions at the line end: they shrink first when tight,
                  // so the name is never clipped — it keeps its full share.
                  Flexible(
                    flex: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          _reportButton(
                            'خلاصه استلام',
                            Icons.summarize_outlined,
                            () => _qtyOneReportForOne(worker),
                          ),
                          const SizedBox(width: 3),
                          _reportButton(
                            'كشف المنجز',
                            Icons.task_alt_outlined,
                            () => _doneReportForOne(worker),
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

  Widget _reportButton(
    String label,
    IconData icon,
    Future<void> Function() action,
  ) {
    return ActionChip(
      avatar: Icon(icon, size: 12, color: AppColors.primary),
      label: Text(
        label,
        style: TextStyle(fontSize: 8.5, color: AppColors.primary),
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
      onPressed: action,
    );
  }

  /// زر أيقونة بحث صغير بجانب عنوان القسم — يفتح/يغلق شريط البحث
  /// A small search icon button beside the panel title — toggles the strip.
  Widget _panelSearchToggle(bool active, VoidCallback onPressed) {
    return SizedBox(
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
  }

  /// شريط بحث محلي داخل اللوحة — يصفّي القائمة الظاهرة فوراً
  /// A local search strip inside the panel — filters the visible list at once.
  Widget _panelSearchBar(TextEditingController controller, String hint) {
    return SizedBox(
      height: 30,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: TextField(
          controller: controller,
          onChanged: (_) => setState(() {}),
          style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            isDense: true,
            isCollapsed: true,
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 14,
              color: AppColors.textMuted,
            ),
            suffixIcon:
                controller.text.isEmpty
                    ? null
                    : GestureDetector(
                      onTap: () {
                        controller.clear();
                        setState(() {});
                      },
                      child: Icon(
                        Icons.close_rounded,
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
            contentPadding: EdgeInsets.zero,
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: AppColors.border.withValues(alpha: 0.7),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: AppColors.border.withValues(alpha: 0.7),
              ),
            ),
            hintText: hint,
            hintStyle: TextStyle(fontSize: 10, color: AppColors.textMuted),
          ),
        ),
      ),
    );
  }

  /// زر إجراء مدمج يظهر بجانب عنوان القسم في نفس السطر
  /// A compact action button beside a panel title, on the same row.
  Widget _panelActionButton(
    String label,
    IconData icon,
    VoidCallback? action, {
    bool busy = false,
  }) {
    return SizedBox(
      height: 24,
      child: FilledButton.icon(
        onPressed: action,
        icon:
            busy
                ? const SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: Colors.white,
                  ),
                )
                : Icon(icon, size: 12, color: Colors.white),
        label: Text(label, style: const TextStyle(fontSize: 9.5)),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 24),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  Widget _invoicesPanel(TailorListState state) {
    return Column(
      children: [
        _panelTitle(
          'الفواتير — ${state.total}',
          actions: [
            if (state.isLoading && state.items.isNotEmpty)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            PermissionGate(
              code: Perm.prodFromTailorView,
              child: _panelActionButton(
                'طباعة',
                Icons.print_outlined,
                _printing ? null : _printSelectedInvoices,
                busy: _printing,
              ),
            ),
          ],
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(10),
              ),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
            ),
            child: _invoicesBody(state),
          ),
        ),
      ],
    );
  }

  Widget _invoicesBody(TailorListState state) {
    if (state.isLoading && state.items.isEmpty) {
      return _panelLoading();
    }

    if (state.error != null && state.items.isEmpty) {
      return _panelError(state.error!);
    }

    if (state.items.isEmpty) {
      return _panelEmpty('لا توجد فواتير بهذه الحالة');
    }

    final selectableInvoiceOhids = [
      for (final inv in state.items)
        if (!inv.isPrinted) inv.ohid,
    ];
    final allInvoicesSelected =
        selectableInvoiceOhids.isNotEmpty &&
        selectableInvoiceOhids.every(_selectedInvoiceOhids.contains);

    return _rowsViewport(
      count: state.items.length,
      headers: const [
        'اختيار',
        'رقم الفاتورة',
        'اسم العميل',
        'التاريخ',
        'العدد',
        'مستعجل',
        'الطباعة',
        'تاريخ الطباعة',
        'المستخدم',
      ],
      headerOverrides: {
        0: _selectAllHeader(
          label: 'اختيار',
          checked: allInvoicesSelected,
          enabled: selectableInvoiceOhids.isNotEmpty,
          onChanged: () {
            setState(() {
              if (allInvoicesSelected) {
                _selectedInvoiceOhids.removeAll(selectableInvoiceOhids);
              } else {
                _selectedInvoiceOhids.addAll(selectableInvoiceOhids);
              }
            });
          },
        ),
      },
      flexes: const [0.7, 1.2, 2.2, 1.1, 0.7, 0.9, 0.9, 1.2, 1.1],
      controller: _invoicesScroll,
      itemBuilder: (context, index) {
        final invoice = state.items[index];
        final selected = _selectedInvoiceOhids.contains(invoice.ohid);

        // النقر على الصف يختار الفاتورة لعرض أقمشتها؛ خانة التحديد للطباعة فقط
        // Tapping the row selects it to show its fabrics; the checkbox is print-only.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _loadInvoiceFabrics(invoice),
          child: Container(
            color:
                _selectedInvoice?.ohid == invoice.ohid
                    ? AppColors.primary.withValues(alpha: 0.06)
                    : null,
            child: _fitRow(
              flexes: const [0.7, 1.2, 2.2, 1.1, 0.7, 0.9, 0.9, 1.2, 1.1],
              cells: [
                _rowCheckbox(
                  checked: selected,
                  // خانة التحديد للفواتير غير المطبوعة فقط، وللطباعة لا لعرض الأقمشة
                  // Only unprinted invoices may be checked — for printing, not for fabrics.
                  enabled: !invoice.isPrinted,
                  onChanged: () => _toggleInvoiceSelection(invoice.ohid),
                ),
                _cellText('${invoice.manualBillNo ?? invoice.billNo}'),
                _cellText(invoice.custName.isEmpty ? '—' : invoice.custName),
                _cellText(invoice.dateTxt ?? '—'),
                _cellText('${invoice.pieces}'),
                _urgentCell(invoice),
                _printedChip(invoice),
                _cellText(invoice.printedAt ?? '—'),
                _cellText(invoice.printedBy ?? '—'),
              ],
            ),
          ),
        );
      },
    );
  }

  /// تحديد/إلغاء تحديد فاتورة غير مطبوعة
  /// Toggle one unprinted invoice's selection.
  void _toggleInvoiceSelection(int ohid) {
    setState(() {
      if (!_selectedInvoiceOhids.add(ohid)) {
        _selectedInvoiceOhids.remove(ohid);
      }
    });
  }

  /// طباعة الفواتير المحددة بالقالب الرسمي وتسجيل كل طباعة
  /// Print the selected invoices with the official template and record each print.
  Future<void> _printSelectedInvoices() async {
    if (_printing) return;

    final selected =
        ref
            .read(tailorListProvider(_args))
            .items
            .where((invoice) => _selectedInvoiceOhids.contains(invoice.ohid))
            .toList();

    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدد فاتورة واحدة على الأقل غير مطبوعة'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    setState(() => _printing = true);

    try {
      final printedBy = ref.read(authNotifierProvider).user?.displayName;
      final repository = ref.read(tailorLineRepositoryProvider);
      final tailoring = ref.read(tailoringRepositoryProvider);

      for (final invoice in selected) {
        final detail = await tailoring.fetchBill(
          invoice.billNo,
          invoice.year,
          cancelToken: _token,
        );
        final bytes = await buildCuttingBillOfficialReceiptPdf(
          detail: detail,
          printedBy: printedBy,
        );
        await Printing.layoutPdf(onLayout: (_) => bytes);

        // تسجيل الطباعة — لا يُعطل العملية إن فشل
        // Record the print — never fails the action itself.
        try {
          await repository.recordPrinted(
            invoice.billNo,
            invoice.year,
            cancelToken: _token,
          );
        } catch (_) {}
      }

      if (!mounted) return;
      _selectedInvoiceOhids.clear();
      await ref.read(tailorListProvider(_args).notifier).refresh();
      if (_selectedInvoice != null) {
        await _loadInvoiceFabrics(_selectedInvoice!);
      }
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر طباعة الفواتير: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Widget _urgentCell(TailorInvoice invoice) {
    final urgent = invoice.isUrgent;
    return Text(
      urgent ? 'مستعجل' : '—',
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.bold,
        color: urgent ? AppColors.error : AppColors.textMuted,
      ),
    );
  }

  Widget _printedChip(TailorInvoice invoice) {
    final color = invoice.isPrinted ? AppColors.success : AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        invoice.isPrinted ? 'نعم' : 'لا',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _invoiceFabricsPanel() {
    final invoice = _selectedInvoice;

    return Column(
      children: [
        _panelTitle(
          invoice == null
              ? 'أقمشة الفاتورة — اختر فاتورة من الجدول'
              : 'أقمشة الفاتورة ${invoice.manualBillNo ?? invoice.billNo}',
          actions: [
            _panelSearchToggle(_showFabricSearch, () {
              setState(() {
                _showFabricSearch = !_showFabricSearch;
                if (!_showFabricSearch) _fabricSearchCtrl.clear();
              });
            }),
            if (_fabricsLoading)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            PermissionGate(
              code: Perm.prodFromTailorReceive,
              child: _panelActionButton(
                'استلام',
                Icons.inbox_outlined,
                _receiveSelectedFabrics,
              ),
            ),
          ],
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(10),
              ),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
            ),
            child: _invoiceFabricsBody(invoice),
          ),
        ),
        if (_showFabricSearch)
          _panelSearchBar(_fabricSearchCtrl, 'بحث عن قماش…'),
      ],
    );
  }

  Widget _invoiceFabricsBody(TailorInvoice? invoice) {
    if (invoice == null) {
      return _panelEmpty('لم تُحدَّد فاتورة بعد');
    }

    if (_fabricsLoading) {
      return _panelLoading();
    }

    if (_invoiceFabrics.isEmpty) {
      return _panelEmpty('لا توجد أقمشة في هذه الفاتورة');
    }

    final term = _fabricSearchCtrl.text.trim().toLowerCase();
    final fabrics =
        term.isEmpty
            ? _invoiceFabrics
            : _invoiceFabrics
                .where(
                  (piece) =>
                      (piece.clothName ?? '').toLowerCase().contains(term) ||
                      (piece.styleName ?? '').toLowerCase().contains(term) ||
                      (piece.beneficiaryName ?? '').toLowerCase().contains(
                        term,
                      ),
                )
                .toList(growable: false);

    final selectableFabricOhdids = [for (final p in fabrics) p.ohdid];
    final allFabricsSelected =
        selectableFabricOhdids.isNotEmpty &&
        selectableFabricOhdids.every(_selectedFabricOhdids.contains);

    return _rowsViewport(
      count: fabrics.length,
      headers: const [
        'اختيار',
        'رقم الطلب الفرعي',
        'الموديل',
        'اسم القماش',
        'اللون',
        'الطول',
        'العرض',
        'العدد',
        'المستفيد',
      ],
      headerOverrides: {
        0: _selectAllHeader(
          label: 'اختيار',
          checked: allFabricsSelected,
          enabled: selectableFabricOhdids.isNotEmpty,
          onChanged: () {
            setState(() {
              if (allFabricsSelected) {
                _selectedFabricOhdids.removeAll(selectableFabricOhdids);
              } else {
                _selectedFabricOhdids.addAll(selectableFabricOhdids);
              }
            });
          },
        ),
      },
      flexes: const [0.7, 1.1, 1.2, 1.8, 1.0, 0.7, 0.7, 0.7, 1.3],
      itemBuilder: (context, index) {
        final piece = fabrics[index];
        final selected = _selectedFabricOhdids.contains(piece.ohdid);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggleFabricSelection(piece.ohdid),
          child: Container(
            color: selected ? AppColors.primary.withValues(alpha: 0.06) : null,
            child: _fitRow(
              flexes: const [0.7, 1.1, 1.2, 1.8, 1.0, 0.7, 0.7, 0.7, 1.3],
              cells: [
                _rowCheckbox(
                  checked: selected,
                  enabled: true,
                  onChanged: () => _toggleFabricSelection(piece.ohdid),
                ),
                _cellText('${piece.ohdid}'),
                _cellText(piece.styleName ?? '—'),
                _cellText(piece.clothName ?? '—'),
                _cellText(piece.colorLabel),
                _cellText(_numText(piece.l1)),
                _cellText(_numText(piece.l5)),
                _cellText('${piece.qty}'),
                _cellText(piece.beneficiaryName ?? '—'),
              ],
            ),
          ),
        );
      },
    );
  }

  /// تحديد/إلغاء تحديد قماش للاستلام
  /// Toggle one fabric's selection for delivery.
  void _toggleFabricSelection(int ohdid) {
    setState(() {
      if (!_selectedFabricOhdids.add(ohdid)) {
        _selectedFabricOhdids.remove(ohdid);
      }
    });
  }

  /// استلام الأقمشة المحددة من الخياط المحدد — الاستلام على مستوى القماش لا الفاتورة
  /// Receive the selected fabrics from the selected tailor — per fabric, not per invoice.
  Future<void> _receiveSelectedFabrics() async {
    if (_selectedTailorNo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اختر الخياط الذي تُستلم منه الأقمشة أولاً'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    if (_selectedFabricOhdids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدد قماشاً واحداً على الأقل من جدول الأقمشة'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    // تجميع الأقمشة المحددة حسب الفاتورة لتشكيل بنود الاستلام
    // Group the selected fabrics by invoice to form the receipt items.
    final byOhid = <int, List<int>>{};
    for (final piece in _invoiceFabrics) {
      if (_selectedFabricOhdids.contains(piece.ohdid)) {
        (byOhid[piece.ohid] ??= []).add(piece.ohdid);
      }
    }
    final items = [
      for (final entry in byOhid.entries)
        {'ohid': entry.key, 'ohdids': entry.value},
    ];

    try {
      final result = await ref
          .read(tailorLineRepositoryProvider)
          .receive(
            tailorNo: _selectedTailorNo!,
            date: _isoToday(),
            items: items,
            cancelToken: _token,
          );
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم استلام ${result.pieces} قماش من ${_selectedTailorName}',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      _selectedFabricOhdids.clear();
      await _refresh();
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر استلام الأقمشة: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  /// تاريخ الاستلام بصيغة Y-m-d كما يتطلب الخادم
  /// The receipt date as Y-m-d, as the server requires.
  String _isoToday() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Widget _distributedPanel() {
    final name = _selectedTailorName;

    return Column(
      children: [
        _panelTitle(
          name.isEmpty
              ? 'الأقمشة المسلمة من الخياط — اختر خياطاً من القائمة'
              : 'الأقمشة المسلمة من الخياط: $name',
          actions: [
            _panelSearchToggle(_showDistributedSearch, () {
              setState(() {
                _showDistributedSearch = !_showDistributedSearch;
                if (!_showDistributedSearch) _distributedSearchCtrl.clear();
              });
            }),
            PermissionGate(
              code: Perm.prodFromTailorUndo,
              child: _panelActionButton(
                'إلغاء استلام',
                Icons.undo_rounded,
                _cancelSelectedReceipts,
              ),
            ),
          ],
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(10),
              ),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
            ),
            child: _distributedBody(),
          ),
        ),
        if (_showDistributedSearch)
          _panelSearchBar(_distributedSearchCtrl, 'بحث عن قماش موزع…'),
      ],
    );
  }

  Widget _distributedBody() {
    if (_selectedTailorNo == null) {
      return _panelEmpty('لم يُحدَّد خياط بعد');
    }

    if (_distributedLoading) {
      return _panelLoading();
    }

    if (_distributedError != null) {
      return _panelError('تعذر الجلب: $_distributedError');
    }

    if (_distributed.isEmpty) {
      return _panelEmpty(
        'لا توجد أقمشة مستلمة من هذا الخياط لم تنتقل للمرحلة التالية',
      );
    }

    final term = _distributedSearchCtrl.text.trim().toLowerCase();
    final distributed =
        term.isEmpty
            ? _distributed
            : _distributed
                .where(
                  (fabric) =>
                      (fabric.clothName ?? '').toLowerCase().contains(term) ||
                      (fabric.styleName ?? '').toLowerCase().contains(term) ||
                      (fabric.custName ?? '').toLowerCase().contains(term) ||
                      '${fabric.ohdid}'.contains(term),
                )
                .toList(growable: false);

    final selectableCancelOhdids = [
      for (final f in distributed)
        if (!f.cancelled) f.ohdid,
    ];
    final allCancelSelected =
        selectableCancelOhdids.isNotEmpty &&
        selectableCancelOhdids.every(_selectedCancelOhdids.contains);

    return _rowsViewport(
      count: distributed.length,
      headers: const [
        'Ohdid',
        'الموديل',
        'الطول',
        'العرض',
        'تاريخ الطلب',
        'تاريخ التسليم',
        'القماش',
        'العميل',
        'إلغاء',
        'السبب',
      ],
      headerOverrides: {
        8: _selectAllHeader(
          label: 'إلغاء',
          checked: allCancelSelected,
          enabled: selectableCancelOhdids.isNotEmpty,
          onChanged: () {
            setState(() {
              if (allCancelSelected) {
                _selectedCancelOhdids.removeAll(selectableCancelOhdids);
              } else {
                _selectedCancelOhdids.addAll(selectableCancelOhdids);
              }
            });
          },
        ),
      },
      flexes: const [1.2, 1.0, 0.6, 0.6, 1.0, 1.0, 1.4, 1.3, 0.8, 1.4],
      itemBuilder: (context, index) {
        final fabric = distributed[index];
        final selected = _selectedCancelOhdids.contains(fabric.ohdid);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap:
              fabric.cancelled
                  ? null
                  : () => _toggleCancelSelection(fabric.ohdid),
          child: Container(
            color: selected ? AppColors.primary.withValues(alpha: 0.09) : null,
            child: _fitRow(
              flexes: const [1.2, 1.0, 0.6, 0.6, 1.0, 1.0, 1.4, 1.3, 0.8, 1.4],
              cells: [
                _cellText('${fabric.ohdid}'),
                _cellText(fabric.styleName ?? '—'),
                _cellText(_numText(fabric.l1 ?? 0)),
                _cellText(_numText(fabric.l5 ?? 0)),
                _cellText(fabric.dateTxt ?? '—'),
                _cellText(fabric.deliveredTxt ?? '—'),
                _cellText(fabric.clothName ?? '—'),
                _cellText(fabric.custName ?? '—'),
                // _cellText('${fabric.qty}'),
                // عمود الإلغاء خانة اختيار: تُحدَّد للأقمشة السارية فقط، والمُلغاة معطلة
                // The cancel column is a checkbox: selectable for active rows only.
                _rowCheckbox(
                  checked: selected || fabric.cancelled,
                  enabled: !fabric.cancelled,
                  onChanged: () => _toggleCancelSelection(fabric.ohdid),
                ),
                // سبب الإلغاء حقل إدخال نصي داخل الصف نفسه
                // The cancel reason is an inline text field on the row.
                _cancelReasonField(fabric, selected: selected),
              ],
            ),
          ),
        );
      },
    );
  }

  /// حقل سبب الإلغاء داخل الصف — نصي مضغوط يعمل مع ارتفاع السطر التكيفي؛
  /// الصف الملغى مسبقاً يعرض سببه كنص ثابت.
  /// The inline cancel-reason field — a compact input for the adaptive row height;
  /// an already-cancelled row shows its reason as static text.
  Widget _cancelReasonField(
    TailorDistributedFabric fabric, {
    required bool selected,
  }) {
    final controller = _cancelReasonCtrls[fabric.ohdid];

    if (controller == null || fabric.cancelled) {
      return _cellText(fabric.cancelLabel.isEmpty ? '—' : fabric.cancelLabel);
    }

    // عرض ثابت داخل الخلية: خلية الجدول تمر عبر FittedBox الذي لا يقيد العرض،
    // فـTextField يحتاج عرضاً محدداً صراحةً.
    // A fixed width inside the cell: the cell passes through a FittedBox which
    // provides unbounded width, so the TextField needs an explicit width.
    return SizedBox(
      width: 120,
      height: 22,
      child: TextField(
        controller: controller,
        enabled: !fabric.cancelled,
        maxLines: 1,
        maxLength: 100,
        style: TextStyle(fontSize: 9.5, color: AppColors.textPrimary),
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          isDense: true,
          isCollapsed: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          filled: true,
          fillColor: AppColors.surfaceSubtle,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.7),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.7),
            ),
          ),
          counterText: '',
          hintText: 'سبب الإلغاء…',
          hintStyle: TextStyle(fontSize: 9, color: AppColors.textMuted),
        ),
      ),
    );
  }

  /// تحديد/إلغاء تحديد قماش لإلغاء تسليمه
  /// Toggle one distributed fabric's cancel selection.
  void _toggleCancelSelection(int ohdid) {
    setState(() {
      if (!_selectedCancelOhdids.add(ohdid)) {
        _selectedCancelOhdids.remove(ohdid);
      }
    });
  }

  /// إلغاء استلام الأقمشة المحددة من الخياط المحدد — سبب واحد للدفعة كلها
  /// Undo the selected fabrics' receipt — one reason for the whole batch.
  Future<void> _cancelSelectedReceipts() async {
    if (_selectedTailorNo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اختر الخياط من قائمة الخياطين أولاً'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    if (_selectedCancelOhdids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدد قماشاً واحداً على الأقل من جدول الأقمشة المسلمة'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      final repository = ref.read(tailorLineRepositoryProvider);
      final fabrics =
          _distributed
              .where((fabric) => _selectedCancelOhdids.contains(fabric.ohdid))
              .toList();

      for (final fabric in fabrics) {
        // سبب الإلغاء يُقرأ من حقل الصف نفسه إن كُتب، وإلا يبقى بدون سبب
        // The reason comes from the row's own field when typed in.
        final ctrl = _cancelReasonCtrls[fabric.ohdid];
        final reason = ctrl?.text.trim();

        await repository.undoReceipt(
          items: [
            {
              'ohid': fabric.ohid,
              'ohdids': [fabric.ohdid],
            },
          ],
          reason: (reason == null || reason.isEmpty) ? null : reason,
          cancelToken: _token,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم إلغاء استلام ${fabrics.length} قماش من ${_selectedTailorName}',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      _selectedCancelOhdids.clear();
      await _refresh();
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error)))
        return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر إلغاء الاستلام: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  /// نافذة أسطر الجدول — خمسة أسطر ظاهرة والباقي بالتمرير داخل القسم نفسه
  /// The table-rows viewport — five rows visible, the rest scroll in place.
  Widget _rowsViewport({
    required int count,
    List<String>? headers,
    Map<int, Widget> headerOverrides = const {},
    required List<double> flexes,
    required IndexedWidgetBuilder itemBuilder,
    ScrollController? controller,
    bool fixedExtent = true,
  }) {
    // خمسة أسطر على الأقل ظاهرة دائماً (أو كل الأسطر إن كانت القائمة أقصر من خمسة)
    // والباقي بالتمرير داخل الجدول. ارتفاع السطر يتكيف مع مساحة القسم:
    // مساحة_الأسطر ÷ 5، بسقف 30 وأرضية 20، فلا فيض ولا أقل من خمسة أسطر.
    // At least five rows are always visible (or the whole short list), the rest scrolls
    // in place. The row height adapts to the panel: rows-area ÷ 5, capped at 30 and
    // floored at 20 — never an overflow, never fewer than five rows.
    return Column(
      children: [
        headers != null && headers.isNotEmpty
            ? _fitHeader(headers, flexes, headerOverrides: headerOverrides)
            : SizedBox.shrink(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // أرضية 18 تكفي محتوى السطر وتضمن خمسة أسطر حتى في أضيق قسم
              // A floor of 18 fits the row content and keeps five rows in the
              // narrowest panel.
              final extent = (constraints.maxHeight / _kVisibleRows).clamp(
                22.0,
                _kRowHeight,
              );

              return ListView.builder(
                controller: controller,
                padding: EdgeInsets.zero,
                // كل الأسطر مرنة الارتفاع التكيفي؛ صفوف الخياطين قد تحتاج سطراً أطول قليلاً
                // Every list uses the adaptive extent; tailor rows may need slightly more.
                itemExtent: fixedExtent ? extent : null,
                itemCount: count,
                itemBuilder: itemBuilder,
              );
            },
          ),
        ),
      ],
    );
  }

  /// صف رأس الجدول — أعمدة مرنة بنِسَب معكوسة RTL
  /// The table header row — RTL-reversed flex columns.
  Widget _fitHeader(
    List<String> headers,
    List<double> flexes, {
    Map<int, Widget> headerOverrides = const {},
  }) {
    return Container(
      height: _kRowHeight,
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: _fitRow(
        flexes: flexes,
        isHeader: true,
        cells: [
          for (var i = 0; i < headers.length; i++)
            headerOverrides[i] ??
                Text(
                  headers[i],
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
        ],
      ),
    );
  }

  /// عنوان عمود اختيار قابل للتحديد لتحديد/إلغاء تحديد جميع الصفوف القابلة للاختيار
  /// Selectable column header to toggle selection of all eligible rows.
  Widget _selectAllHeader({
    required String label,
    required bool checked,
    required bool enabled,
    required VoidCallback onChanged,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onChanged : null,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: checked,
              tristate: false,
              onChanged: enabled ? (_) => onChanged() : null,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
            ),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color:
                    enabled ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// صف جدول يملأ عرض القسم بالكامل — أعمدة مرنة، فتظهر كل الأعمدة دون تمرير جانبي،
  /// والنص يتقلص تلقائياً داخل خليته (FittedBox) لتتناسب الخلايا مع حجم الشاشة.
  /// A table row filling the panel width — flex columns mean every column is visible
  /// with no horizontal scrolling, and each cell's text shrinks to fit (FittedBox).
  Widget _fitRow({
    required List<double> flexes,
    required List<Widget> cells,
    bool isHeader = false,
  }) {
    // اتجاه الجدول من اليمين إلى الشمال صراحةً: textDirection rtl يجعل الطفل الأول
    // (الخلية المنطقية 0) في أقصى اليمين بغض النظر عن Directionality الشاشة،
    // فالترتيب منطقي طبيعي بنسَب الأعمدة كما تُعرَّف بالترتيب نفسه.
    // Explicit right-to-left: textDirection rtl puts the first child (logical cell 0)
    // at the far right regardless of the screen Directionality, so both the order and
    // the flex mapping follow the natural declaration order.
    return Container(
      height: _kRowHeight,
      decoration: BoxDecoration(
        color: isHeader ? AppColors.surfaceSubtle : null,
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.4)),
        ),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: (flexes[i] * 100).round(),
              child: _fitCell(cells[i]),
            ),
        ],
      ),
    );
  }

  /// خلية جدول مرنة — النص يتقلص ليبقى بسطر واحد داخل العمود
  /// A flexible table cell — the text shrinks to stay on one line in its column.
  Widget _fitCell(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
    );
  }

  /// خانة اختيار مضغوطة تناسب ارتفاع أسطر الجدول
  /// A compact checkbox that fits the table row height.
  Widget _rowCheckbox({
    required bool checked,
    required bool enabled,
    required VoidCallback onChanged,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Checkbox(
        value: checked,
        tristate: false,
        onChanged: enabled ? (_) => onChanged() : null,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
      ),
    );
  }

  /// نص خلية عادي
  /// A plain cell text.
  Widget _cellText(String text, {Color? color, bool bold = false}) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.clip,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 10.5,
        color: color ?? AppColors.textPrimary,
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  /// حالات القسم المشتركة / Shared panel states.
  Widget _panelLoading() {
    return const Padding(
      padding: EdgeInsets.all(12),
      child: Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _panelError(String message) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.error),
        ),
      ),
    );
  }

  Widget _panelEmpty(String message) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
      ),
    );
  }

  /// الشريط السفلي — حقول التدقيق للفاتورة المحددة
  /// The bottom strip — audit fields of the selected invoice.
  Widget _auditStrip(TailorListState state) {
    final invoice = _selectedInvoice;
    final audit = invoice?.auditLabel ?? '';
    final tailor =
        _selectedTailorName.isEmpty
            ? ''
            : 'الخياط المحدد: $_selectedTailorName';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          audit.isEmpty && tailor.isEmpty
              ? 'حدد فاتورة لعرض التدقيق · حدد خياطاً لعرض الأقمشة المسلمة من الخياط'
              : [
                tailor,
                audit,
              ].where((part) => part.isNotEmpty).join('   ·   '),
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ),
    );
  }

  String _numText(double? value) {
    if (value == null) return '—';
    final rounded = value.roundToDouble();
    return rounded == value ? rounded.toInt().toString() : value.toString();
  }
}
