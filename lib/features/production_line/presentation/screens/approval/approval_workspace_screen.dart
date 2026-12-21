// ignore_for_file: unused_element

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/report_letterhead_info.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../../tailoring/data/models/cutting_bill_summary_model.dart';
import '../../../../tailoring/data/models/tailoring_create_models.dart';
import '../../../../tailoring/data/models/tailoring_edit_models.dart';
import '../../../../tailoring/data/models/tailoring_parse.dart';
import '../../../../tailoring/presentation/providers/tailoring_create_providers.dart';
import '../../../../tailoring/presentation/providers/tailoring_providers.dart';
import '../../../../tailoring/presentation/screens/edit_invoice_screen.dart';
import '../../../../tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';
import '../../../../tailoring/presentation/utils/cutting_bill_thermal_receipt_pdf_builder.dart';
import '../../../data/models/production_models.dart';
import '../../providers/production_line_providers.dart';
import '../../widgets/production_sections_shortcut.dart';
import '../../widgets/section_picker_dialog.dart';
import '../production_section_screen.dart';

/// مساحة عمل اعتماد الفواتير — كل التفاصيل والمكونات في الشاشة نفسها بلا نوافذ
/// فرعية: جدول الفواتير، مقاسات ومواصفات الموديل المحدد في أربعة أعمدة (اثنان
/// للمقاسات واثنان للمواصفات)، جدول الموديلات والمستفيدين، جدول الطلبات/الأقمشة،
/// وشريط التدقيق السفلي — والفاتورة قابلة للتعديل من مكانها.
/// The approval workspace — every component on one screen instead of dialogs:
/// the invoices table, the selected model's measurements and specs in four
/// columns (two measurements + two specs), models & beneficiaries, fabrics
/// orders, and the bottom audit strip — with the invoice editable in place.
///
/// بيانات الأقسام الثلاثة السفلية كلها من لقطة التعديل نفسها (`fetchEditSnapshot`)
/// التي تستهلكها واجهة التعديل، فتبقى الأنواع والخيارات والقوائم مطابقة لها
/// حرفياً. التعديل الكامل (فاتورة/موديل/قماش) يفتح نموذج التعديل نفسه، والتعديلات
/// السريعة للسعر تُحفظ بمسار التعديل المالي الآمن نفسه (`patchBillFinancial`)
/// مع قفل المراجعة `expected_revision`. الطباعة بالقالب الرسمي لفاتورة التفصيل
/// وتُسجَّل في حقول الطباعة.
/// Sections 2–4 all read the very edit snapshot the edit form consumes, so types,
/// options and lists stay literally identical. Full edits open the same edit
/// form; quick price edits save through the same financial-safe path with the
/// `expected_revision` lock. Printing uses the official receipt template and
/// records each print into the print fields.
class ApprovalWorkspaceScreen extends ConsumerStatefulWidget {
  const ApprovalWorkspaceScreen({super.key});

  @override
  ConsumerState<ApprovalWorkspaceScreen> createState() =>
      _ApprovalWorkspaceScreenState();
}

class _ApprovalWorkspaceScreenState
    extends ConsumerState<ApprovalWorkspaceScreen>
    with ProductionSectionExitMixin<ApprovalWorkspaceScreen> {
  static const _statusOptions = <String, String>{
    'unapproved': 'غير معتمدة',
    'approved': 'معتمدة',
    'stopped': 'موقفة',
    'cancelled': 'ملغية',
    'pending': 'معلقة',
  };

  static const _classificationOptions = <String, String>{
    'all': 'الكل',
    'orders': 'الطلبات',
    'ready': 'الجاهز',
  };

  static const _sortOptions = <String, String>{
    'asc': 'تصاعدي',
    'desc': 'تنازلي',
  };

  final TextEditingController _searchCtrl = TextEditingController();
  String _status = 'unapproved';
  String _classification = 'all';
  String _sort = 'asc';

  /// مرجع التفصيل لتسميات المقاسات — نفس المصدر الذي تستخدمه واجهة التعديل
  /// The tailoring reference for measurement labels — the edit form's own source.
  TailoringCreateReference? _reference;

  /// لقطة التعديل للفاتورة المحددة — مصدر أقسام الموديلات والمقاسات والأقمشة
  /// The selected invoice's edit snapshot — source of models, specs and fabrics.
  TailoringEditSnapshot? _snapshot;
  bool _snapshotLoading = false;
  String? _snapshotError;
  ProductionInvoice? _selectedInvoice;

  /// الموديل النشط — أول موديل يُختار تلقائياً عند وصول الفاتورة
  /// The active model — the first one is auto-selected when the invoice lands.
  int? _selectedModelSeq;

  /// الفواتير المحددة للطباعة — المطبوعة سلفاً غير قابلة للتحديد
  /// Invoices checked for printing — already-printed ones are not checkable.
  final Set<int> _selectedInvoiceOhids = {};

  /// الأقمشة المحددة للاعتماد / fabrics checked for approval.
  final Set<int> _selectedPieceOhdids = {};

  /// الموديلات المحددة (تحديد العرض كما في بقية الجداول) / checked model rows.
  final Set<int> _checkedModelSeqs = {};

  /// شرائط البحث المحلي في لوحتي الموديلات والأقمشة
  /// Local search strips for the models and fabrics panels.
  bool _showModelSearch = false;
  bool _showFabricSearch = false;
  final TextEditingController _modelSearchCtrl = TextEditingController();
  final TextEditingController _fabricSearchCtrl = TextEditingController();

  /// وضع التعديل الداخلي — عند تفعيله تتحول كل حقول الواجهة لحقول قابلة للتعديل
  /// بنفس أنواعها وخياراتها الأصلية في واجهة التعديل.
  /// Inline edit mode — when active, all workspace fields become editable using
  /// the same field types and options as the edit form.
  bool _editMode = false;
  bool _autoSelectAttempted = false;
  bool _editUrgent = false;
  final TextEditingController _editPaidCtrl = TextEditingController();
  final Map<int, _InlineModelDraft> _modelDrafts = {};

  bool _printing = false;
  bool _approving = false;
  bool _saving = false;
  CancelToken? _cancelToken;

  /// متحكم تمرير جدول الفواتير — يحمّل الصفحة التالية تلقائياً قرب نهاية الأسطر
  /// The invoices-table scroll controller — auto-loads the next page near the end.
  final ScrollController _invoicesScroll = ScrollController();

  /// ارتفاع سطر الجدول الثابت وعدد الأسطر الظاهرة في كل قسم قبل التمرير الداخلي
  /// The fixed table row height and the rows visible per section before scrolling.
  static const double _kRowHeight = 30.0;
  static const int _kVisibleRows = 5;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadReference);
    _invoicesScroll.addListener(_invoicesOnScroll);
  }

  void _invoicesOnScroll() {
    if (!_invoicesScroll.hasClients) return;
    if (!_invoicesScroll.position.hasContentDimensions) return;

    final state = ref.read(productionListProvider(_args));
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;

    final remaining =
        _invoicesScroll.position.maxScrollExtent - _invoicesScroll.offset;
    if (remaining <= 60) {
      ref.read(productionListProvider(_args).notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('approval-workspace-disposed');
    _searchCtrl.dispose();
    _modelSearchCtrl.dispose();
    _fabricSearchCtrl.dispose();
    _editPaidCtrl.dispose();
    _disposeDrafts();
    _invoicesScroll.removeListener(_invoicesOnScroll);
    _invoicesScroll.dispose();
    super.dispose();
  }

  void _disposeDrafts() {
    for (final draft in _modelDrafts.values) {
      draft.dispose();
    }
    _modelDrafts.clear();
  }

  CancelToken get _token => _cancelToken ??= CancelToken();

  ProductionListArgs get _args => ProductionListArgs(
    section: 'approval',
    status: _status,
    classification: _classification,
    sort: _sort,
  );

  TailoringEditModel? get _selectedModel {
    final snapshot = _snapshot;
    final seq = _selectedModelSeq;
    if (snapshot == null || seq == null) return null;
    for (final model in snapshot.models) {
      if (model.seqNo == seq) return model;
    }
    return null;
  }

  /// اسم الموديل للعرض — كما تعرضه واجهة التعديل: الاسم المحفوظ أو رقم الموديل
  /// The model's display name — like the edit form: the stored name or its number.
  String _modelName(TailoringEditModel model) {
    final name = model.styleName?.trim() ?? '';
    return name.isEmpty ? 'موديل ${model.seqNo}' : name;
  }

  // ─────────────────────────────── تحميل البيانات ───────────────────────────────

  /// مرجع التفصيل لتسميات المقاسات — غيابه يُظهر المفتاح بدل التسمية ولا يمنع العمل
  /// The reference for measurement labels — absent keys show instead, nothing blocks.
  Future<void> _loadReference() async {
    try {
      final reference = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchReference(cancelToken: _token);
      if (!mounted || _token.isCancelled) return;
      setState(() => _reference = reference);
    } catch (_) {
      // التسميات تحسين عرض فقط / labels are a display nicety only.
    }
  }

  /// اختيار فاتورة يجلب لقطتها، ومعها أول موديل يُختار تلقائياً
  /// Selecting an invoice fetches its snapshot; the first model auto-selects.
  Future<void> _selectInvoice(ProductionInvoice invoice) async {
    if (_editMode) _exitEditMode();
    setState(() {
      _selectedInvoice = invoice;
      _selectedPieceOhdids.clear();
    });
    await _loadSnapshot(invoice.billNo, invoice.year);
  }

  Future<void> _loadSnapshot(int billNo, int year) async {
    setState(() {
      _snapshotLoading = true;
      _snapshotError = null;
    });

    try {
      final snapshot = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchEditSnapshot(billNo, year, cancelToken: _token);
      if (!mounted || _token.isCancelled) return;
      _applySnapshot(snapshot);
    } on DioException catch (error) {
      if (!mounted || CancelToken.isCancel(error)) return;
      setState(() {
        _snapshotLoading = false;
        _snapshotError = 'تعذّر جلب تفاصيل الفاتورة';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _snapshotLoading = false;
        _snapshotError = error.toString();
      });
    }
  }

  void _applySnapshot(TailoringEditSnapshot snapshot) {
    setState(() {
      _snapshot = snapshot;
      _snapshotLoading = false;
      _snapshotError = null;

      // اختيار أول موديل تلقائياً — والبقاء على المحدد إن ما زال موجوداً
      // Auto-select the first model — stay on the current one while it exists.
      final allModels = snapshot.models;
      final models =
          _status == 'unapproved'
              ? allModels
                  .where((m) => m.pieces.any((p) => p.ordsdid == 0))
                  .toList(growable: false)
              : allModels;
      final current = _selectedModelSeq;
      _selectedModelSeq =
          (current != null && models.any((model) => model.seqNo == current))
              ? current
              : (models.isEmpty ? null : models.first.seqNo);

      if (_editMode) {
        _initDrafts();
      }
    });
  }

  /// تهيئة مسودات التعديل الداخلي من اللقطة الحالية
  /// Initialize inline edit drafts from the current snapshot.
  void _initDrafts() {
    _disposeDrafts();
    final snapshot = _snapshot;
    final invoice = _selectedInvoice;
    if (snapshot == null) return;

    _editUrgent = snapshot.header.urgent || (invoice?.isUrgent ?? false);
    _editPaidCtrl.text = tailoringNumberText(snapshot.finance.paid);

    for (final model in snapshot.models) {
      _modelDrafts[model.seqNo] = _InlineModelDraft.fromModel(model);
    }
  }

  void _enterEditMode() {
    final snapshot = _snapshot;
    if (snapshot == null || snapshot.capability.isReadOnly) return;
    setState(() {
      _editMode = true;
      _initDrafts();
    });
  }

  void _exitEditMode() {
    setState(() {
      _editMode = false;
      _disposeDrafts();
    });
  }

  Future<void> _refresh() async {
    await ref.read(productionListProvider(_args).notifier).refresh();
    ref.invalidate(productionSummaryProvider);
    final invoice = _selectedInvoice;
    if (invoice != null) await _loadSnapshot(invoice.billNo, invoice.year);
  }

  // ─────────────────────────────── الأفعال ───────────────────────────────

  void _setFilter(VoidCallback change) {
    _searchCtrl.clear();
    setState(change);
    ref.read(productionListProvider(_args).notifier).load();
  }

  void _toggleInvoiceSelection(int ohid) {
    setState(() {
      if (!_selectedInvoiceOhids.add(ohid)) {
        _selectedInvoiceOhids.remove(ohid);
      }
    });
  }

  void _togglePieceSelection(int ohdid) {
    setState(() {
      if (!_selectedPieceOhdids.add(ohdid)) {
        _selectedPieceOhdids.remove(ohdid);
      }
    });
  }

  void _toggleModelSelection(int seq) {
    setState(() {
      if (!_checkedModelSeqs.add(seq)) {
        _checkedModelSeqs.remove(seq);
      }
    });
  }

  void _selectModel(int seq) {
    setState(() => _selectedModelSeq = seq);
  }

  /// التعديل الكامل — الفاتورة والموديل والقماش كلها من نموذج التعديل نفسه،
  /// فتبقى أنواع البيانات والخيارات والقوائم مطابقة لواجهة التعديل حرفياً.
  /// Full editing — invoice, model and fabric all go through the very edit form,
  /// so data types, options and lists stay literally identical to the edit UI.
  Future<void> _openInvoiceEditor(
    ProductionInvoice invoice, {
    int? modelSeq,
    int? pieceSeq1,
  }) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder:
            (_) => EditInvoiceScreen(
              billKey: CuttingBillKey(
                billNo: invoice.billNo,
                year: invoice.year,
              ),
              approvalMode: true,
              approvalOhid: invoice.ohid,
              approvalModelSeq: modelSeq,
              approvalPieceSeq1: pieceSeq1,
            ),
      ),
    );

    if (changed == true && mounted) {
      await ref.read(productionListProvider(_args).notifier).refresh();
      ref.invalidate(productionSummaryProvider);
      final selected = _selectedInvoice;
      if (selected != null &&
          selected.billNo == invoice.billNo &&
          selected.year == invoice.year) {
        await _loadSnapshot(invoice.billNo, invoice.year);
      }
    }
  }

  /// اعتماد الأقمشة المحددة من جدول الأقمشة مباشرة — بلا نافذة فرعية
  /// Approve the fabrics checked in the fabrics table — no sub-dialog.
  Future<void> _approveSelectedPieces() async {
    final invoice = _selectedInvoice;
    if (_approving || invoice == null) return;

    if (_selectedPieceOhdids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدد قماشاً واحداً على الأقل من جدول الأقمشة'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    // حد الاعتماد 200 قطعة — نفس حد الخادم، وفحصه هنا يعرض رسالة واضحة بدل 422
    // The 200-piece approval cap — same as the server's; checked here so the
    // user sees a clear message instead of a 422.
    if (_selectedPieceOhdids.length > 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الحد الأقصى للاعتماد في المرة الواحدة 200 قطعة'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    setState(() => _approving = true);

    try {
      await ref
          .read(productionLineRepositoryProvider)
          .approve(
            items: const [],
            pieces: [
              for (final ohdid in _selectedPieceOhdids)
                {'ohid': invoice.ohid, 'ohdid': ohdid},
            ],
            cancelToken: _token,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم اعتماد ${_selectedPieceOhdids.length} قماش'),
          backgroundColor: AppColors.success,
        ),
      );
      _selectedPieceOhdids.clear();
      await _loadSnapshot(invoice.billNo, invoice.year);
      await ref.read(productionListProvider(_args).notifier).refresh();
      ref.invalidate(productionSummaryProvider);
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر الاعتماد: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _approving = false);
    }
  }

  // ─────────────────────── التعديل الداخلي والحفظ ───────────────────────

  /// السعر الفعلي للقطعة عند الحفظ — من مسودة التعديل إن وُجدت، وإلا المحفوظ
  /// A piece's effective price at save — from the inline draft when present, else stored.
  double _priceFor(int modelSeq, TailoringEditPiece piece) {
    final draft = _modelDrafts[modelSeq]?.pieces[piece.seqNo1];
    final parsed =
        draft == null ? null : double.tryParse(draft.price.text.trim());
    return parsed ?? piece.price ?? 0;
  }

  /// حمولة التعديل المالي الآمن (نمط financial_safe)
  /// Financial-safe edit payload (financial_safe mode).
  Map<String, dynamic> _financialPayload(TailoringEditSnapshot snapshot) {
    final paid =
        double.tryParse(_editPaidCtrl.text.trim()) ?? snapshot.finance.paid;
    return {
      'expected_revision': snapshot.revision,
      'header': {
        'bill_kind': snapshot.identity.billKind ?? 1,
        'ref_no': snapshot.header.refNo ?? '',
        'details': snapshot.header.details ?? '',
        'permanent_cust': snapshot.header.permanentCust,
        'urgent': _editMode ? _editUrgent : snapshot.header.urgent,
        'giving_note': snapshot.header.givingIn ?? '',
        'measurements_by': snapshot.header.measurementsBy ?? '',
      },
      'customer': {'phone': snapshot.header.telNo1 ?? ''},
      'finance': {
        'paid': paid,
        'cust_known': snapshot.header.custKnown,
        'transfer_no': snapshot.finance.transferNo ?? '',
        'acc_no1': snapshot.finance.accNo1 ?? 41210001,
        'acc_no2': snapshot.finance.accNo2 ?? 12110001,
      },
      'piece_prices': [
        for (final model in snapshot.models)
          for (final piece in model.pieces)
            if (piece.seqNo1 > 0)
              {'seq_no1': piece.seqNo1, 'price': _priceFor(model.seqNo, piece)},
      ],
    };
  }

  /// حمولة التعديل الكامل (نمط full) — مطابقة لحمولة واجهة التعديل حرفياً
  /// Full edit payload (full mode) — matches the edit form's payload verbatim.
  Map<String, dynamic> _fullPayload(TailoringEditSnapshot snapshot) {
    final paid =
        double.tryParse(_editPaidCtrl.text.trim()) ?? snapshot.finance.paid;
    final phone = snapshot.header.telNo1 ?? '';
    final modelsJson = <Map<String, dynamic>>[];

    for (final model in snapshot.models) {
      final mDraft = _modelDrafts[model.seqNo];
      final measurements = <String, dynamic>{
        for (final entry in model.measurements.entries) entry.key: entry.value,
      };
      if (mDraft != null) {
        for (var i = 1; i <= 12; i++) {
          final key = 'L$i';
          final raw = mDraft.measurements[key]?.text.trim() ?? '';
          if (raw.isEmpty) {
            measurements.remove(key);
            measurements.remove(key.toLowerCase());
          } else {
            final parsed = double.tryParse(raw);
            if (parsed != null) measurements[key] = parsed;
          }
        }
      }

      final specsMap = <String, dynamic>{
        'com_cabak_type':
            mDraft?.specValue('com_cabak_type') ??
            model.specs.comCabakType ??
            '',
        'neck_type':
            mDraft?.specValue('neck_type') ?? model.specs.neckType ?? '',
        'pocket_or_without':
            mDraft?.specValue('pocket_or_without') ??
            model.specs.pocketOrWithout ??
            '',
        'gabzor_type':
            mDraft?.specValue('gabzor_type') ?? model.specs.gabzorType ?? '',
        'mobile_pocket':
            mDraft?.specValue('mobile_pocket') ??
            model.specs.mobilePocket ??
            '',
        'button_type':
            mDraft?.specValue('button_type') ?? model.specs.buttonType ?? '',
        'button_no': model.specs.buttonNo ?? '',
        'hegazi_type':
            mDraft?.specValue('hegazi_type') ?? model.specs.hegaziType ?? '',
        'tipper_type':
            mDraft?.tipperType?.trim() ?? model.specs.tipperType ?? '',
      };

      final piecesJson = <Map<String, dynamic>>[];
      for (final piece in model.pieces) {
        final pDraft = mDraft?.pieces[piece.seqNo1];
        final draft = piece.toDraft();
        final map = draft.toJson();
        if (pDraft != null) {
          final clothType = pDraft.clothType;
          if (clothType != null && clothType.isNotEmpty) {
            map['cloth_type'] = clothType;
          }
          final hinsh = double.tryParse(pDraft.hinsh.text.trim());
          final yards = double.tryParse(pDraft.yards.text.trim());
          final price = double.tryParse(pDraft.price.text.trim());
          map['hinsh'] = hinsh ?? piece.hinsh ?? 0;
          map['yards'] = yards ?? piece.yards ?? 0;
          map['price'] = price ?? piece.price ?? 0;
          map['gabzor_hand'] = pDraft.gabzorHand;
          map['habna_duabl'] = pDraft.habnaDuabl;
        }
        piecesJson.add(map);
      }

      modelsJson.add({
        'seq_no': model.seqNo,
        'shape_style_no':
            model.pieces.isNotEmpty
                ? (model.pieces.first.shapeStyleNo ?? 1)
                : 1,
        if ((mDraft?.beneficiary.text.trim() ?? model.beneficiary ?? '')
            .trim()
            .isNotEmpty)
          'beneficiary':
              (mDraft?.beneficiary.text.trim() ?? model.beneficiary ?? '')
                  .trim(),
        if ((mDraft?.notes.text.trim() ?? model.notes ?? '').trim().isNotEmpty)
          'notes': (mDraft?.notes.text.trim() ?? model.notes ?? '').trim(),
        'gabzor_hand': model.gabzorHand,
        'measurements': measurements,
        'specs': specsMap,
        'pieces': piecesJson,
      });
    }

    final custNo = snapshot.customer?.custNo;
    return {
      'expected_revision': snapshot.revision,
      'customer': {
        'mode': custNo != null ? 'existing' : 'walk_in',
        if (custNo != null) 'cust_no': custNo,
        if (phone.isNotEmpty) 'phone': phone,
      },
      'header': {
        'bill_kind': snapshot.identity.billKind ?? 1,
        'manual_bill_no': snapshot.identity.manualBillNo,
        'date': snapshot.identity.date ?? '',
        'ref_no': snapshot.header.refNo ?? '',
        'permanent_cust': snapshot.header.permanentCust,
        'urgent': _editUrgent,
        'giving_note': snapshot.header.givingIn ?? '',
        'measurements_by': snapshot.header.measurementsBy ?? '',
        'details': snapshot.header.details ?? '',
      },
      'models': modelsJson,
      'finance': {
        'paid': paid,
        'cust_known': snapshot.header.custKnown,
        'credit_account': snapshot.finance.accNo1 ?? 41210001,
        'cash_account': snapshot.finance.accNo2 ?? 12110001,
        'transfer_no': snapshot.finance.transferNo ?? '',
      },
    };
  }

  /// حفظ التعديلات الداخلية وإغلاق وضع التعديل وتحديث الجداول
  /// Save inline edits, exit edit mode, and refresh the tables.
  Future<void> _saveEdits() async {
    if (_saving) return;
    final snapshot = _snapshot;
    if (snapshot == null || snapshot.capability.isReadOnly) return;

    setState(() => _saving = true);

    try {
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final isFinancialOnly =
          snapshot.capability.mode == TailoringEditMode.financialSafe;
      final fresh =
          isFinancialOnly
              ? await repo.patchBillFinancial(
                snapshot.identity.billNo,
                snapshot.identity.year,
                _financialPayload(snapshot),
                cancelToken: _token,
              )
              : await repo.updateBillFull(
                snapshot.identity.billNo,
                snapshot.identity.year,
                _fullPayload(snapshot),
                cancelToken: _token,
              );

      if (!mounted) return;
      setState(() {
        _editMode = false;
        _disposeDrafts();
      });
      _applySnapshot(fresh);
      await ref.read(productionListProvider(_args).notifier).refresh();
      ref.invalidate(productionSummaryProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ التعديلات بنجاح'),
          backgroundColor: AppColors.success,
        ),
      );
    } on TailoringCreateException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.displayMessage),
          backgroundColor: AppColors.error,
        ),
      );
    } on DioException catch (error) {
      if (!mounted || CancelToken.isCancel(error)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('تعذّر حفظ التعديلات'),
          backgroundColor: AppColors.error,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذّر حفظ التعديلات: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ─────────────────────────────── الطباعة ───────────────────────────────

  /// طباعة الفواتير المحددة بالقالب الرسمي لفاتورة التفصيل وتسجيل كل طباعة
  /// في حقول الطباعة — بنفس تدفق شاشة «التسليم إلى القص».
  /// Print the checked invoices with the official receipt template and record
  /// each print into the print fields — the delivery screen's own flow.
  Future<void> _printSelectedInvoices() async {
    if (_printing) return;

    final selected =
        ref
            .read(productionListProvider(_args))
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
      final repository = ref.read(productionLineRepositoryProvider);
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
      await ref.read(productionListProvider(_args).notifier).refresh();
      final invoice = _selectedInvoice;
      if (invoice != null) {
        await _loadSnapshot(invoice.billNo, invoice.year);
      }
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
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

  /// طباعة الفواتير المحددة بسند الكاشير الحراري (80مم افتراضاً أو 58مم)
  /// وتسجيل كل طباعة في حقول الطباعة.
  /// Print the checked invoices as thermal cashier receipts (80mm default or
  /// 58mm) and record each print into the print fields.
  Future<void> _printSelectedThermal(ThermalPaperSize size) async {
    if (_printing) return;

    final selected =
        ref
            .read(productionListProvider(_args))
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
      final letterhead = ReportLetterheadInfo.fromConfig(
        ref.read(appConfigNotifierProvider).config,
      );
      final repository = ref.read(productionLineRepositoryProvider);
      final tailoring = ref.read(tailoringRepositoryProvider);

      for (final invoice in selected) {
        final detail = await tailoring.fetchBill(
          invoice.billNo,
          invoice.year,
          cancelToken: _token,
        );
        final data = ThermalReceiptData.fromDetail(
          detail: detail,
          letterhead: letterhead,
          employeeName: printedBy,
        );
        final bytes = await buildCuttingBillThermalReceiptPdf(
          data: data,
          size: size,
        );
        await Printing.layoutPdf(onLayout: (_) async => bytes);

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
      await ref.read(productionListProvider(_args).notifier).refresh();
      final invoice = _selectedInvoice;
      if (invoice != null) {
        await _loadSnapshot(invoice.billNo, invoice.year);
      }
    } catch (error) {
      if (!mounted || (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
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

  // ─────────────────────────────── الواجهة ───────────────────────────────

  Future<void> _openSectionPicker() async {
    final result = await showProductionSectionPicker(context);
    if (!mounted || result == null) return;
    if (result.exitToTailoring) {
      exitProductionSection();
      return;
    }
    final section = result.section!;
    if (section.id == 'approval') return;

    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => ProductionSectionScreen(section: section),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);

    if (!auth.can(Perm.prodApprovalView)) {
      return Scaffold(
        body: Center(
          child: Text(
            'لا تملك صلاحية عرض اعتماد الفواتير',
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
      );
    }

    final args = _args;
    final state = ref.watch(productionListProvider(args));

    // اختيار أول فاتورة تلقائياً عند فتح الواجهة لجلب بقية الجداول عليها
    // Auto-select the first invoice on open so the remaining tables populate immediately.
    if (!_autoSelectAttempted &&
        _selectedInvoice == null &&
        state.items.isNotEmpty &&
        !_snapshotLoading) {
      _autoSelectAttempted = true;
      final first = state.items.first;
      Future.microtask(() {
        if (mounted && _selectedInvoice == null) {
          _selectInvoice(first);
        }
      });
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
              'اعتماد الفواتير',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'كل التفاصيل في الشاشة نفسها — والفاتورة قابلة للتعديل',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [ProductionSectionsShortcut(onPressed: _openSectionPicker)],
      ),
      body: ProductionSectionsBackGuard(
        onBack: _openSectionPicker,
        canPop: canExitProduction,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // شاشة قصيرة بطبيعتها: كل الأقسام بارتفاعات ثابتة داخل تمرير رأسي
            // بدل فيض الأعمدة. حجم الشاشة ثابت أثناء الكتابة فالبنية لا تتغير.
            // A naturally short screen: fixed panel heights inside one vertical
            // scroll instead of overflow. Screen size never changes while typing.
            final tight =
                MediaQuery.sizeOf(context).height < 5 * 96 + 4 * 6 + 100;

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
                      child: Column(
                        children: _panels(state, fixedHeight: true),
                      ),
                    ),
                    _auditStrip(),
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
                _auditStrip(),
              ],
            );
          },
        ),
      ),
    );
  }

  /// الشريط العلوي — بحث يتمدد + ثلاث قوائم مرنة + تحديث + حفظ التعديلات
  /// (الزر يظهر فقط عند وجود تعديلات غير محفوظة).
  /// The top bar — expanding search + three flexible dropdowns + refresh +
  /// save edits (the button appears only when unsaved edits exist).
  Widget _topBar(ProductionListState state) {
    final canInlineEdit =
        _selectedInvoice != null &&
        _snapshot != null &&
        !(_snapshot?.capability.isReadOnly ?? false);

    final refreshButton = IconButton(
      tooltip: 'تحديث',
      onPressed: _editMode ? null : _refresh,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.refresh_rounded, size: 18),
    );
    final editControls = _editModeControls(canInlineEdit);

    Widget statusFilter(int flex) => _filter(
      label: 'الحالة',
      value: _status,
      options: _statusOptions,
      flex: flex,
      onChanged: (value) => _setFilter(() => _status = value!),
    );
    Widget classificationFilter(int flex) => _filter(
      label: 'التصنيف',
      value: _classification,
      options: _classificationOptions,
      flex: flex,
      onChanged: (value) => _setFilter(() => _classification = value!),
    );
    Widget sortFilter(int flex) => _filter(
      label: 'فرز حسب #',
      value: _sort,
      options: _sortOptions,
      flex: flex,
      onChanged: (value) => _setFilter(() => _sort = value!),
    );

    // على الشاشات الضيقة تنقسم القوائم إلى صفين حتى لا تنحشر وتفيض
    // On narrow screens the filters move to a second row so they never cramp.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: _searchField()),
                  const SizedBox(width: 4),
                  refreshButton,
                  editControls,
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  statusFilter(1),
                  const SizedBox(width: 6),
                  classificationFilter(1),
                  const SizedBox(width: 6),
                  sortFilter(1),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(flex: 5, child: _searchField()),
            const SizedBox(width: 6),
            statusFilter(2),
            const SizedBox(width: 6),
            classificationFilter(2),
            const SizedBox(width: 6),
            sortFilter(2),
            const SizedBox(width: 4),
            refreshButton,
            editControls,
          ],
        );
      },
    );
  }

  /// أزرار وضع التعديل الداخلي: زر «تعديل» قابل للتحديد، وعند تفعيله يظهر
  /// زرا «حفظ» و«إلغاء».
  /// Inline edit mode controls: toggleable Edit button, plus Save and Cancel
  /// while in edit mode.
  Widget _editModeControls(bool canInlineEdit) {
    return PermissionGate(
      code: Perm.tailoringUpdate,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_editMode) ...[
            _panelActionButton(
              'حفظ',
              Icons.save_outlined,
              _saving ? null : _saveEdits,
              busy: _saving,
            ),
            const SizedBox(width: 4),
            SizedBox(
              height: 24,
              child: OutlinedButton(
                onPressed: _saving ? null : _exitEditMode,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('إلغاء', style: TextStyle(fontSize: 9.5)),
              ),
            ),
            const SizedBox(width: 4),
          ],
          FilterChip(
            label: Text(
              _editMode ? 'قيد التعديل' : 'تعديل',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: _editMode ? Colors.white : AppColors.primary,
              ),
            ),
            avatar: Icon(
              _editMode ? Icons.edit_rounded : Icons.edit_outlined,
              size: 13,
              color: _editMode ? Colors.white : AppColors.primary,
            ),
            selected: _editMode,
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            checkmarkColor: Colors.white,
            side: BorderSide(
              color: AppColors.primary.withValues(
                alpha: canInlineEdit ? 0.6 : 0.25,
              ),
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
            onSelected:
                canInlineEdit
                    ? (selected) =>
                        selected ? _enterEditMode() : _exitEditMode()
                    : null,
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged:
          (value) =>
              ref.read(productionListProvider(_args).notifier).search(value),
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
                    ref.read(productionListProvider(_args).notifier).search('');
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
        icon: const Icon(Icons.arrow_drop_down, size: 18),
        style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          labelStyle: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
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

  /// الأقسام الأربعة تتقاسم المساحة الرأسية بنسب ثابتة فتظهر كلها في الشاشة
  /// نفسها، والتمرير الطولي يقتصر على داخل كل قسم؛ وعلى الشاشات القصيرة جداً
  /// تُعرض بارتفاع ثابت داخل التمرير.
  /// The four panels share the vertical space by fixed flexes so all of them
  /// are on screen at once, scrolling stays inside each panel; very short
  /// screens render them at fixed heights inside the outer scroll.
  List<Widget> _panels(ProductionListState state, {required bool fixedHeight}) {
    final allModels = _snapshot?.models ?? const [];
    final modelCount =
        _status == 'unapproved'
            ? allModels.where((m) => m.pieces.any((p) => p.ordsdid == 0)).length
            : allModels.length;
    final modelFlex = (modelCount + 1).clamp(2, 6);

    Widget wrap(Widget panel, {int flex = 1, double? fixed}) =>
        fixedHeight
            ? SizedBox(height: fixed ?? 96, child: panel)
            : Expanded(flex: flex, child: panel);

    return [
      wrap(_invoicesPanel(state), flex: 5),
      const SizedBox(height: 6),
      wrap(_measurementsPanel(), flex: 5, fixed: 150),
      const SizedBox(height: 6),
      wrap(_modelsPanel(), flex: modelFlex),
      const SizedBox(height: 6),
      wrap(_fabricsPanel(), flex: 5),
    ];
  }

  // ─────────────────────── أدوات الأقسام المشتركة ───────────────────────

  /// شريط عنوان قسم — العنوان والإجراءات في سطر واحد داخل FittedBox تتقلص معاً
  /// A panel title strip — title and actions on one row inside a shared FittedBox.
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
            const SizedBox(width: 6),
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

  /// نافذة أسطر الجدول — خمسة أسطر ظاهرة والباقي بالتمرير داخل القسم نفسه
  /// The table-rows viewport — five rows visible, the rest scroll in place.
  Widget _rowsViewport({
    required int count,
    List<String>? headers,
    Map<int, Widget> headerOverrides = const {},
    required List<double> flexes,
    required IndexedWidgetBuilder itemBuilder,
    ScrollController? controller,
  }) {
    return Column(
      children: [
        headers != null && headers.isNotEmpty
            ? _fitHeader(headers, flexes, headerOverrides: headerOverrides)
            : SizedBox.shrink(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // ارتفاع السطر يتكيف مع مساحة القسم: مساحة_الأسطر ÷ 5 بسقف 30
              // وأرضية 22، فلا فيض ولا أقل من خمسة أسطر.
              // The row height adapts to the panel: rows-area ÷ 5 capped at 30
              // and floored at 22 — never an overflow, never fewer than five rows.
              final extent = (constraints.maxHeight / _kVisibleRows).clamp(
                22.0,
                _kRowHeight,
              );

              return ListView.builder(
                controller: controller,
                padding: EdgeInsets.zero,
                itemExtent: extent,
                itemCount: count,
                itemBuilder: itemBuilder,
              );
            },
          ),
        ),
      ],
    );
  }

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

  /// عنوان عمود اختيار قابل للتحديد لتحديد/إلغاء تحديد جميع الصفوف المؤهلة
  /// A selectable column header toggling all eligible rows' selection.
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

  /// صف جدول يملأ عرض القسم — أعمدة مرنة فتظهر كل الأعمدة بلا تمرير جانبي،
  /// والنص يتقلص تلقائياً داخل خليته (FittedBox).
  /// A table row filling the panel — flex columns show every column with no
  /// horizontal scrolling, and each cell's text shrinks to fit (FittedBox).
  Widget _fitRow({
    required List<double> flexes,
    required List<Widget> cells,
    bool isHeader = false,
  }) {
    // اتجاه الجدول من اليمين إلى الشمال صراحةً: الخلية المنطقية 0 في أقصى اليمين
    // والترتيب ونِسَب الأعمدة تتبع ترتيب التعريف نفسه.
    // Explicit RTL: logical cell 0 sits at the far right; order and flexes
    // follow the declaration order.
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

  Widget _fitCell(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
    );
  }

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

  String _numText(double? value) {
    if (value == null) return '—';
    final rounded = value.roundToDouble();
    return rounded == value ? rounded.toInt().toString() : value.toString();
  }

  /// زر تعديل الصف محمي بصلاحية تحديث التفصيل.
  /// The row edit button is gated by the tailoring-update permission.
  Widget _editButton(
    ProductionInvoice invoice,
    String tooltip, {
    VoidCallback? onPressed,
  }) {
    return PermissionGate(
      code: Perm.tailoringUpdate,
      child: SizedBox(
        width: 26,
        height: 24,
        child: IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          iconSize: 14,
          onPressed: onPressed ?? () => _openInvoiceEditor(invoice),
          icon: Icon(Icons.edit_outlined, color: AppColors.primary),
        ),
      ),
    );
  }

  // ─────────────────────────────── جدول الفواتير ───────────────────────────────

  Widget _invoicesPanel(ProductionListState state) {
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
              code: Perm.prodApprovalPrint,
              child: _panelActionButton(
                'طباعة المحدد',
                Icons.print_outlined,
                _printing ? null : _printSelectedInvoices,
                busy: _printing,
              ),
            ),
            const SizedBox(width: 6),
            PermissionGate(
              code: Perm.tailoringCashierPrint,
              child: PopupMenuButton<ThermalPaperSize>(
                enabled: !_printing,
                tooltip: 'طباعة الكاشير',
                padding: const EdgeInsets.symmetric(horizontal: 2),
                onSelected: _printSelectedThermal,
                itemBuilder:
                    (context) => [
                      for (final size in ThermalPaperSize.values)
                        PopupMenuItem(
                          value: size,
                          child: Text('الكاشير — ${size.label}'),
                        ),
                    ],
                child: Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 12,
                        color: Colors.white,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'الكاشير',
                        style: TextStyle(fontSize: 9.5, color: Colors.white),
                      ),
                    ],
                  ),
                ),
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

  Widget _invoicesBody(ProductionListState state) {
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
        '',
        'رقم الطلب',
        'الرقم  اليدوي',
        'اسم العميل',
        'التاريخ',
        'العدد',
        'الإجمالي',
        'المدفوع',
        'حالة الطلب',
        'النوع',
        'مستعجل',
        'تعديل',
      ],
      headerOverrides: {
        0: _selectAllHeader(
          label: '',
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
      flexes: const [
        0.7,
        0.9,
        0.8,
        1.9,
        0.8,
        0.5,
        0.85,
        0.85,
        0.8,
        0.7,
        0.7,
        0.55,
      ],
      controller: _invoicesScroll,
      itemBuilder: (context, index) {
        final invoice = state.items[index];
        final selected = _selectedInvoiceOhids.contains(invoice.ohid);

        // النقر على الصف يختار الفاتورة فيجلب تفاصيلها؛ خانة التحديد للطباعة فقط
        // Tapping the row selects the invoice and loads its details; the
        // checkbox is print-only.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectInvoice(invoice),
          child: Container(
            color:
                _selectedInvoice?.ohid == invoice.ohid
                    ? AppColors.primary.withValues(alpha: 0.06)
                    : null,
            child: _fitRow(
              flexes: const [
                0.7,
                0.9,
                0.8,
                1.9,
                0.8,
                0.5,
                0.85,
                0.85,
                0.8,
                0.7,
                0.7,
                0.55,
              ],
              cells: [
                _rowCheckbox(
                  checked: selected,
                  // الفواتير غير المطبوعة فقط قابلة للتحديد للطباعة
                  // Only unprinted invoices are checkable for printing.
                  enabled: !invoice.isPrinted,
                  onChanged: () => _toggleInvoiceSelection(invoice.ohid),
                ),
                _cellText('${invoice.ohid}'),
                _cellText('${invoice.manualBillNo ?? invoice.billNo}'),
                _cellText(invoice.custName.isEmpty ? '—' : invoice.custName),
                _cellText(invoice.dateTxt ?? '—'),
                _cellText('${invoice.pieces}'),
                _cellText(tailoringNumber(invoice.total)),
                _cellText(tailoringNumber(invoice.amountPaid)),
                _statusChip(invoice),
                _cellText(invoice.classificationLabel),
                _urgentCell(invoice),
                _editButton(invoice, 'تعديل الفاتورة'),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _urgentCell(ProductionInvoice invoice) {
    final isSelected = _selectedInvoice?.ohid == invoice.ohid;
    final canEdit = _editMode && isSelected;
    final urgent = canEdit ? _editUrgent : invoice.isUrgent;
    return SizedBox(
      width: 24,
      height: 24,
      child: Checkbox(
        value: urgent,
        onChanged:
            canEdit ? (_) => setState(() => _editUrgent = !_editUrgent) : null,
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (urgent) return AppColors.error;
          return null;
        }),
        checkColor: Colors.white,
        side: BorderSide(
          color: urgent ? AppColors.error : AppColors.border,
          width: 1.4,
        ),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _statusChip(ProductionInvoice invoice) {
    final label = invoice.orderStateLabel;
    final color = switch (invoice.billsKinds) {
      2 => AppColors.warning,
      3 => AppColors.error,
      4 => AppColors.textMuted,
      _ => invoice.ordsid == 0 ? AppColors.warning : AppColors.success,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // ─────────────────────── مقاسات ومواصفات الموديل ───────────────────────

  Widget _measurementsPanel() {
    final model = _selectedModel;
    final name = model == null ? '' : _modelName(model);

    return Column(
      children: [
        _panelTitle(
          model == null
              ? 'مقاسات ومواصفات الموديل — حدد فاتورة ثم موديلاً'
              : 'مقاسات ومواصفات الموديل — $name',
          actions: [
            if (_snapshotLoading)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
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
            child: _measurementsBody(model),
          ),
        ),
      ],
    );
  }

  Widget _measurementsBody(TailoringEditModel? model) {
    if (model == null) {
      return _panelEmpty('حدد فاتورة ثم موديلاً لعرض مقاساته ومواصفاته');
    }

    // المقاسات: المفاتيح L1..L12 كما ترسلها اللقطة، والتسمية من مرجع التفصيل
    // نفسه الذي تستخدمه واجهة التعديل، والفراغ يُسقط من العرض.
    // Measurements: L1..L12 as the snapshot sends them, labels from the same
    // reference the edit form uses, blanks dropped.
    final measureEntries = <(String, String)>[
      for (var i = 1; i <= 12; i++)
        if (_measurementValue(model, 'L$i') != null)
          (
            _measureLabel('L$i'),
            tailoringNumberText(_measurementValue(model, 'L$i')!),
          ),
    ];

    // المواصفات: نفس حقول واجهة التعديل وبترتيبها، والفارغ يُسقط من العرض
    // Specs: the edit form's own fields in its order, blanks dropped.
    final specs = model.specs;
    final specEntries = <(String, String)>[
      if (_specText(specs.comCabakType)) ('نوع الكم', specs.comCabakType!),
      if (_specText(specs.neckType)) ('نوع الرقبة', specs.neckType!),
      if (_specText(specs.pocketOrWithout)) ('الجيوب', specs.pocketOrWithout!),
      if (_specText(specs.gabzorType)) ('نوع الجبزور', specs.gabzorType!),
      if (_specText(specs.mobilePocket)) ('جيب الصدر', specs.mobilePocket!),
      if (_specText(specs.buttonType)) ('نوع الأزرار', specs.buttonType!),
      // if (_specText(specs.buttonNo)) ('رقم الأزرار', specs.buttonNo!),
      // if (_specText(specs.penPocket)) ('جيب القلم', specs.penPocket!),
      // if (_specText(specs.hegaziType)) ('نوع الحجازي', specs.hegaziType!),
      //if (_specText(specs.tipperType)) ('فئة الخياط', specs.tipperType!),
    ];

    if (!_editMode && measureEntries.isEmpty && specEntries.isEmpty) {
      return _panelEmpty('لا توجد مقاسات أو مواصفات مسجّلة لهذا الموديل');
    }

    if (_editMode) {
      final mDraft = _modelDrafts[model.seqNo];
      if (mDraft != null) {
        return _measurementsEditBody(mDraft);
      }
    }

    // أربعة أعمدة متساوية تملأ القسم كاملاً: عمودان للمقاسات وعمودان للمواصفات،
    // والملاحظة آخر حقل تمتد على عرض عمودي المواصفات — بلا تمرير ولا فيض.
    // Four equal columns filling the whole section: two for measurements and
    // two for specs, with the note last spanning the full specs width.
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: _sectionGroup(
              items: measureEntries,
              accent: AppColors.primary,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _sectionGroup(
              items: specEntries,
              accent: AppColors.info,
              note:
                  _specText(model.notes)
                      ? ('الملاحظة', model.notes!.trim())
                      : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionGroup({
    required List<(String, String)> items,
    required Color accent,
    (String, String)? note,
  }) {
    const columns = 2;
    final rows = (items.length + columns - 1) ~/ columns;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rows > 0)
          Expanded(
            flex: rows,
            child: Column(
              children: [
                for (var r = 0; r < rows; r++) ...[
                  if (r > 0) const SizedBox(height: 3),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      textDirection: TextDirection.rtl,
                      children: [
                        for (var c = 0; c < columns; c++) ...[
                          if (c > 0) const SizedBox(width: 5),
                          Expanded(
                            child: (r * columns + c) < items.length
                                ? _detailFieldCard(
                                  items[r * columns + c].$1,
                                  items[r * columns + c].$2,
                                  accent,
                                )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (note != null) ...[
          if (rows > 0) const SizedBox(height: 3),
          Expanded(child: _fullWidthNoteCard(note.$1, note.$2, accent)),
        ],
      ],
    );
  }

  Widget _detailFieldCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            textDirection: TextDirection.rtl,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fullWidthNoteCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        textDirection: TextDirection.rtl,
        children: [
          Center(
            child: Text(
              label,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    maxLines: 1,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _specOptions(String key) =>
      (_reference?.specs[key] ?? const []).map((o) => o.value).toList();

  Widget _measurementsEditBody(_InlineModelDraft mDraft) {
    final measureKeys = [for (var i = 1; i <= 12; i++) 'L$i'];
    final specFields = <(String key, String label, List<String> options)>[
      ('button_type', 'نوع الأزرار', _specOptions('button_type')),
      ('com_cabak_type', 'نوع الكم', _specOptions('com_cabak_type')),
      ('neck_type', 'نوع الرقبة', _specOptions('neck_type')),
      ('pocket_or_without', 'الجيوب', _specOptions('pocket_or_without')),
      ('gabzor_type', 'نوع الجبزور', _specOptions('gabzor_type')),
      ('mobile_pocket', 'جيب الصدر', _specOptions('mobile_pocket')),
      // ('button_no', 'رقم الأزرار', _specOptions('button_no')),
      // ('pen_pocket', 'جيب القلم', _specOptions('pen_pocket')),
      // ('hegazi_type', 'نوع الحجازي', _specOptions('hegazi_type')),
      // ('tipper_type', 'فئة الخياط', _specOptions('tipper_type')),
    ];

    // نفس تخطيط العرض: عمودان للمقاسات وعمودان للمواصفات تمتد على كامل
    // القسم، والملاحظة آخر حقل بعرض عمودي المواصفات — بلا تمرير.
    // Same layout as view: two measurement columns and two spec columns fill
    // the whole section, with the note last across the full specs width.
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: _editGrid(measureKeys.length, (index) {
              final key = measureKeys[index];
              return _editFieldRow(
                label: _measureLabel(key),
                child: TextField(
                  controller: mDraft.measureCtrl(key),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  decoration: _inlineInputDecoration(),
                ),
              );
            }),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: (specFields.length + 1) ~/ 2,
                  child: _editGrid(specFields.length, (index) {
                    final (key, label, options) = specFields[index];
                    final current = mDraft.specValue(key);
                    return _editFieldRow(
                      label: label,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value:
                              options.contains(current) ? current : null,
                          isDense: true,
                          isExpanded: true,
                          iconSize: 15,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('—', style: TextStyle(fontSize: 10)),
                            ),
                            for (final opt in options)
                              DropdownMenuItem<String>(
                                value: opt,
                                child: Text(
                                  opt,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                          ],
                          onChanged:
                              (val) => setState(() => mDraft.setSpec(key, val)),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 3),
                Expanded(
                  child: _editFieldRow(
                    label: 'الملاحظة',
                    child: TextField(
                      controller: mDraft.notes,
                      maxLines: 1,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      decoration: _inlineInputDecoration(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _editGrid(int count, Widget Function(int index) builder) {
    const columns = 2;
    final rows = (count + columns - 1) ~/ columns;
    return Column(
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: 3),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              textDirection: TextDirection.rtl,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: 5),
                  Expanded(
                    child:
                        (r * columns + c) < count
                            ? builder(r * columns + c)
                            : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _editFieldRow({required String label, required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: ClipRect(
        child: Row(
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              flex: 4,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(flex: 5, child: child),
          ],
        ),
      ),
    );
  }

  InputDecoration _inlineInputDecoration() {
    return InputDecoration(
      isDense: true,
      isCollapsed: true,
      border: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 2),
      hintText: '—',
      hintStyle: TextStyle(fontSize: 10, color: AppColors.textMuted),
    );
  }

  Widget _editSectionHeader(String title, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: accent,
        ),
      ),
    );
  }

  double? _measurementValue(TailoringEditModel model, String key) {
    final value =
        model.measurements[key] ?? model.measurements[key.toLowerCase()];
    return value;
  }

  String _measureLabel(String key) {
    final upper = key.toUpperCase();
    final label = _reference?.labelFor(upper) ?? upper;
    return label;
  }

  bool _specText(String? value) => value != null && value.trim().isNotEmpty;

  List<T> _half<T>(List<T> items, int part) {
    final split = (items.length + 1) ~/ 2;
    return part == 0 ? items.take(split).toList() : items.skip(split).toList();
  }

  Widget _detailColumn(List<(String, String)> items, Color accent) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in items)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      value,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ─────────────────────── جدول الموديلات والمستفيدين ───────────────────────

  Widget _modelsPanel() {
    return Column(
      children: [
        _panelTitle(
          'الموديلات والمستفيدين',
          actions: [
            _panelSearchToggle(_showModelSearch, () {
              setState(() {
                _showModelSearch = !_showModelSearch;
                if (!_showModelSearch) _modelSearchCtrl.clear();
              });
            }),
            if (_snapshotLoading)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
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
            child: _modelsBody(),
          ),
        ),
        if (_showModelSearch)
          _panelSearchBar(_modelSearchCtrl, 'بحث عن موديل أو مستفيد…'),
      ],
    );
  }

  Widget _modelsBody() {
    final invoice = _selectedInvoice;
    if (invoice == null) {
      return _panelEmpty('حدد فاتورة من الجدول لعرض موديلاتها');
    }

    if (_snapshotLoading && _snapshot == null) {
      return _panelLoading();
    }

    if (_snapshotError != null) {
      return _panelError(_snapshotError!);
    }

    final allModels = _snapshot?.models ?? const [];
    final models =
        _status == 'unapproved'
            ? allModels
                .where((m) => m.pieces.any((p) => p.ordsdid == 0))
                .toList(growable: false)
            : allModels;
    if (models.isEmpty) {
      return _panelEmpty('لا توجد موديلات في هذه الفاتورة');
    }

    final term = _modelSearchCtrl.text.trim().toLowerCase();
    final visible =
        term.isEmpty
            ? models
            : models
                .where(
                  (model) =>
                      _modelName(model).toLowerCase().contains(term) ||
                      (model.beneficiary ?? '').toLowerCase().contains(term) ||
                      (model.notes ?? '').toLowerCase().contains(term),
                )
                .toList(growable: false);

    final allChecked =
        visible.isNotEmpty &&
        visible.every((model) => _checkedModelSeqs.contains(model.seqNo));

    return _rowsViewport(
      count: visible.length,
      headers: const [
        '',
        'التسلسل',
        ' الموديل',
        'المستفيد',
        'فئة الخياط',
        'تعديل',
      ],
      headerOverrides: {
        0: _selectAllHeader(
          label: '',
          checked: allChecked,
          enabled: visible.isNotEmpty,
          onChanged: () {
            setState(() {
              if (allChecked) {
                for (final model in visible) {
                  _checkedModelSeqs.remove(model.seqNo);
                }
              } else {
                for (final model in visible) {
                  _checkedModelSeqs.add(model.seqNo);
                }
              }
            });
          },
        ),
      },
      flexes: const [0.5, 0.6, 0.9, 1.8, 0.7, 0.55],
      itemBuilder: (context, index) {
        final model = visible[index];
        final active = _selectedModelSeq == model.seqNo;

        // النقر على الصف يجعل الموديل نشطاً فيعرض مقاساته وأقمشته
        // Tapping the row makes the model active — its specs and fabrics show.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectModel(model.seqNo),
          child: Container(
            color: active ? AppColors.primary.withValues(alpha: 0.06) : null,
            child: _fitRow(
              flexes: const [0.5, 0.6, 0.9, 1.8, 0.7, 0.55],
              cells: [
                _rowCheckbox(
                  checked: _checkedModelSeqs.contains(model.seqNo),
                  enabled: true,
                  onChanged: () => _toggleModelSelection(model.seqNo),
                ),
                _cellText('${model.seqNo}'),
                _cellText(_modelName(model)),
                // المستفيد: القيمة أو الخانة فارغة
                // Beneficiary: the value or a blank cell.
                _cellText(model.beneficiary ?? ''),
                // فئة الخياط: تُعرض قيمتها إن وُجدت وتبقى فارغة إن لم توجد
                // Tailor grade: shown when present, blank when not.
                _cellText(model.specs.tipperType ?? ''),
                _editButton(
                  invoice,
                  'تعديل الموديل',
                  onPressed:
                      () => _openInvoiceEditor(invoice, modelSeq: model.seqNo),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────── جدول الطلبات/الأقمشة ───────────────────────

  Widget _fabricsPanel() {
    final model = _selectedModel;
    final name = model == null ? '' : _modelName(model);

    return Column(
      children: [
        _panelTitle(
          model == null
              ? 'الطلبات/الأقمشة — حدد موديلاً من جدول الموديلات'
              : 'الطلبات/الأقمشة — $name',
          actions: [
            _panelSearchToggle(_showFabricSearch, () {
              setState(() {
                _showFabricSearch = !_showFabricSearch;
                if (!_showFabricSearch) _fabricSearchCtrl.clear();
              });
            }),
            if (_snapshotLoading)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            PermissionGate(
              code: Perm.prodApprovalApprove,
              child: _panelActionButton(
                'اعتماد المحدد',
                Icons.check_rounded,
                _approving ? null : _approveSelectedPieces,
                busy: _approving,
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
            child: _fabricsBody(model),
          ),
        ),
        if (_showFabricSearch)
          _panelSearchBar(_fabricSearchCtrl, 'بحث عن قماش…'),
      ],
    );
  }

  Widget _fabricsBody(TailoringEditModel? model) {
    final invoice = _selectedInvoice;
    if (invoice == null) {
      return _panelEmpty('حدد فاتورة من الجدول لعرض أقمشتها');
    }

    if (model == null) {
      return _panelEmpty('حدد موديلاً من جدول الموديلات لعرض أقمشته');
    }

    if (_snapshotLoading && _snapshot == null) {
      return _panelLoading();
    }

    if (_snapshotError != null) {
      return _panelError(_snapshotError!);
    }

    final pieces =
        _status == 'unapproved'
            ? model.pieces.where((p) => p.ordsdid == 0).toList(growable: false)
            : model.pieces;
    if (pieces.isEmpty) {
      return _panelEmpty('لا توجد أقمشة في هذا الموديل');
    }

    final term = _fabricSearchCtrl.text.trim().toLowerCase();
    final visible =
        term.isEmpty
            ? pieces
            : pieces
                .where(
                  (piece) =>
                      (piece.clothName ?? '').toLowerCase().contains(term) ||
                      (piece.styleName ?? '').toLowerCase().contains(term) ||
                      (piece.clothType ?? '').toLowerCase().contains(term),
                )
                .toList(growable: false);

    final allChecked =
        visible.isNotEmpty &&
        visible.every(
          (piece) =>
              piece.ohdid == null || _selectedPieceOhdids.contains(piece.ohdid),
        );

    final readOnly = _snapshot?.capability.isReadOnly ?? false;

    return _rowsViewport(
      count: visible.length,
      headers: const [
        '',
        'رقم الطلب الفرعي',
        'القماش',
        'العرض',
        'هنش',
        'يارده',
        'السعر',
        'جبزور',
        'خبنه',
        'رقم التطريز',
        'رقم الزرار',
        'تعديل',
      ],
      headerOverrides: {
        0: _selectAllHeader(
          label: '',
          checked: allChecked,
          enabled: visible.isNotEmpty,
          onChanged: () {
            setState(() {
              if (allChecked) {
                for (final piece in visible) {
                  final ohdid = piece.ohdid;
                  if (ohdid != null) {
                    _selectedPieceOhdids.remove(ohdid);
                  }
                }
              } else {
                for (final piece in visible) {
                  final ohdid = piece.ohdid;
                  if (ohdid != null) {
                    _selectedPieceOhdids.add(ohdid);
                  }
                }
              }
            });
          },
        ),
      },
      flexes: const [
        0.65,
        1.0,
        1.6,
        0.85,
        0.65,
        0.65,
        0.95,
        0.65,
        0.65,
        0.8,
        0.75,
        0.55,
      ],
      itemBuilder: (context, index) {
        final piece = visible[index];

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap:
              piece.ohdid == null
                  ? null
                  : () => _togglePieceSelection(piece.ohdid!),
          child: Container(
            color:
                piece.ohdid != null &&
                        _selectedPieceOhdids.contains(piece.ohdid)
                    ? AppColors.primary.withValues(alpha: 0.06)
                    : null,
            child: _fitRow(
              flexes: const [
                0.65,
                1.0,
                1.6,
                0.85,
                0.65,
                0.65,
                0.95,
                0.65,
                0.65,
                0.8,
                0.75,
                0.55,
              ],
              cells: [
                _rowCheckbox(
                  checked:
                      piece.ohdid != null &&
                      _selectedPieceOhdids.contains(piece.ohdid),
                  enabled: piece.ohdid != null,
                  onChanged:
                      piece.ohdid == null
                          ? () {}
                          : () => _togglePieceSelection(piece.ohdid!),
                ),
                _cellText(piece.ohdid == null ? '—' : '${piece.ohdid}'),
                _cellText(piece.clothName ?? '—'),
                _cellText(piece.clothType ?? '—'),
                _cellText(_numText(piece.hinsh)),
                _cellText(_numText(piece.yards)),
                _priceCell(piece, readOnly: readOnly),
                _flagCell(
                  _editMode
                      ? (_modelDrafts[_selectedModelSeq]
                              ?.pieces[piece.seqNo1]
                              ?.gabzorHand ??
                          piece.gabzorHand)
                      : piece.gabzorHand,
                  'جبزور يد',
                  enabled: _editMode && piece.seqNo1 > 0,
                  onChanged: () {
                    final pDraft =
                        _modelDrafts[_selectedModelSeq]?.pieces[piece.seqNo1];
                    if (pDraft == null) return;
                    setState(() => pDraft.gabzorHand = !pDraft.gabzorHand);
                  },
                ),
                _flagCell(
                  _editMode
                      ? (_modelDrafts[_selectedModelSeq]
                              ?.pieces[piece.seqNo1]
                              ?.habnaDuabl ??
                          piece.habnaDuabl)
                      : piece.habnaDuabl,
                  'خبنه دوبل',
                  enabled: _editMode && piece.seqNo1 > 0,
                  onChanged: () {
                    final pDraft =
                        _modelDrafts[_selectedModelSeq]?.pieces[piece.seqNo1];
                    if (pDraft == null) return;
                    setState(() => pDraft.habnaDuabl = !pDraft.habnaDuabl);
                  },
                ),
                _cellText(piece.tatryzNo == null ? '—' : '${piece.tatryzNo}'),
                _cellText(
                  (piece.buttonNo ?? '').trim().isEmpty ? '—' : piece.buttonNo!,
                ),
                _editButton(
                  invoice,
                  'تعديل القماش',
                  onPressed:
                      () =>
                          _openInvoiceEditor(invoice, pieceSeq1: piece.seqNo1),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// حقل السعر داخل الصف — نفس نوع حقل السعر في واجهة التعديل (رقمي)، والقراءة
  /// فقط عندما تقرر اللقطة أن الفاتورة للقراءة فقط أو للقطع الجديدة غير المحفوظة.
  /// The row's price field — the edit form's own numeric field type; read-only
  /// when the snapshot says the bill is read-only or the piece is not stored.
  Widget _priceCell(TailoringEditPiece piece, {required bool readOnly}) {
    final seq = piece.seqNo1;
    if (readOnly || seq <= 0) {
      return _cellText(tailoringNumberText(piece.price ?? 0));
    }

    final ctrl = _modelDrafts[_selectedModelSeq]?.pieces[seq]?.price;
    if (ctrl == null) {
      return _cellText(tailoringNumberText(piece.price ?? 0));
    }

    // عرض ثابت داخل الخلية: خلية الجدول تمر عبر FittedBox الذي لا يقيد العرض،
    // فـTextField يحتاج عرضاً محدداً صراحةً.
    // A fixed width inside the cell: the cell passes through a FittedBox which
    // provides unbounded width, so the TextField needs an explicit width.
    return SizedBox(
      width: 64,
      height: 22,
      child: TextField(
        controller: ctrl,
        enabled: true,
        maxLines: 1,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: TextStyle(fontSize: 9.5, color: AppColors.textPrimary),
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        onChanged: (_) => setState(() {}),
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
        ),
      ),
    );
  }

  /// خانة علم داخل الصف — القيمة أو شرطة، والنص كامل بلا اختصار
  /// A row's boolean cell — the value or a dash, text fully visible.
  Widget _flagCell(
    bool value,
    String tooltip, {
    bool enabled = false,
    VoidCallback? onChanged,
  }) {
    return Tooltip(
      message: tooltip,
      child: _rowCheckbox(
        checked: value,
        enabled: enabled,
        onChanged: onChanged ?? () {},
      ),
    );
  }

  // ─────────────────────── الشريط السفلي — التدقيق ───────────────────────

  /// الشريط السفلي — حقول التدقيق للفاتورة المحددة: الإنشاء في/بواسطة
  /// والتعديل في/بواسطة.
  /// The bottom strip — the selected invoice's audit fields: created on/by and
  /// updated on/by.
  Widget _auditStrip() {
    final audit = _selectedInvoice?.auditLabel ?? '';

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
          audit.isEmpty
              ? 'حدد فاتورة لعرض حقول التدقيق — الإنشاء في/بواسطة والتعديل في/بواسطة'
              : audit,
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

/// مسودة تعديل موديل واحد داخل واجهة الاعتماد.
class _InlineModelDraft {
  _InlineModelDraft({
    required this.beneficiary,
    required this.notes,
    required this.measurements,
    required this.specs,
    required this.pieces,
  });

  final TextEditingController beneficiary;
  final TextEditingController notes;
  final FocusNode notesFocus = FocusNode();
  final Map<String, TextEditingController> measurements;
  final Map<String, FocusNode> measureFocus = {
    for (var i = 1; i <= 12; i++) 'L$i': FocusNode(),
  };
  final Map<String, FocusNode> specFocus = {
    for (final k in const [
      'com_cabak_type',
      'neck_type',
      'pocket_or_without',
      'gabzor_type',
      'mobile_pocket',
      'button_type',
      'button_no',
      'pen_pocket',
      'hegazi_type',
      'tipper_type',
    ])
      k: FocusNode(),
  };
  final Map<String, String?> specs;
  final Map<int, _InlinePieceDraft> pieces;

  factory _InlineModelDraft.fromModel(TailoringEditModel model) {
    final measureCtrls = <String, TextEditingController>{};
    for (var i = 1; i <= 12; i++) {
      final key = 'L$i';
      final val =
          model.measurements[key] ?? model.measurements[key.toLowerCase()];
      measureCtrls[key] = TextEditingController(
        text: val == null ? '' : tailoringNumberText(val),
      );
    }

    final s = model.specs;
    final specsMap = <String, String?>{
      'com_cabak_type': s.comCabakType,
      'neck_type': s.neckType,
      'pocket_or_without': s.pocketOrWithout,
      'gabzor_type': s.gabzorType,
      'mobile_pocket': s.mobilePocket,
      'button_type': s.buttonType,
      'button_no': s.buttonNo,
      'pen_pocket': s.penPocket,
      'hegazi_type': s.hegaziType,
      'tipper_type': s.tipperType,
    };

    final pieceDrafts = <int, _InlinePieceDraft>{};
    for (final piece in model.pieces) {
      pieceDrafts[piece.seqNo1] = _InlinePieceDraft.fromPiece(piece);
    }

    return _InlineModelDraft(
      beneficiary: TextEditingController(text: model.beneficiary ?? ''),
      notes: TextEditingController(text: model.notes ?? ''),
      measurements: measureCtrls,
      specs: specsMap,
      pieces: pieceDrafts,
    );
  }

  TextEditingController? measureCtrl(String key) =>
      measurements[key.toUpperCase()];

  String? specValue(String key) => specs[key];

  String? get tipperType => specs['tipper_type'];

  void setSpec(String key, String? value) {
    specs[key] = value;
  }

  void dispose() {
    beneficiary.dispose();
    notes.dispose();
    notesFocus.dispose();
    for (final c in measurements.values) {
      c.dispose();
    }
    for (final f in measureFocus.values) {
      f.dispose();
    }
    for (final f in specFocus.values) {
      f.dispose();
    }
    for (final p in pieces.values) {
      p.dispose();
    }
  }
}

/// مسودة تعديل قطعة/قماش واحد داخل الموديل.
class _InlinePieceDraft {
  _InlinePieceDraft({
    required this.hinsh,
    required this.yards,
    required this.price,
    required this.gabzorHand,
    required this.habnaDuabl,
    this.clothType,
  });

  final TextEditingController hinsh;
  final TextEditingController yards;
  final TextEditingController price;
  bool gabzorHand;
  bool habnaDuabl;
  String? clothType;

  factory _InlinePieceDraft.fromPiece(TailoringEditPiece piece) {
    return _InlinePieceDraft(
      hinsh: TextEditingController(
        text: piece.hinsh == null ? '' : tailoringNumberText(piece.hinsh!),
      ),
      yards: TextEditingController(
        text: piece.yards == null ? '' : tailoringNumberText(piece.yards!),
      ),
      price: TextEditingController(
        text: piece.price == null ? '' : tailoringNumberText(piece.price!),
      ),
      gabzorHand: piece.gabzorHand,
      habnaDuabl: piece.habnaDuabl,
      clothType: piece.clothType,
    );
  }

  void dispose() {
    hinsh.dispose();
    yards.dispose();
    price.dispose();
  }
}
