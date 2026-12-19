// ignore_for_file: unnecessary_null_comparison

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_edit_models.dart';
import '../../data/models/tailoring_parse.dart';
import '../../data/repositories/tailoring_create_repository.dart';
import '../providers/tailoring_create_providers.dart';
import '../providers/tailoring_providers.dart';
import '../utils/cutting_bill_thermal_receipt_pdf_builder.dart';
import '../widgets/create/tailoring_centered_dialog.dart';
import '../widgets/tailoring_section_card.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../customers/presentation/screens/customer_statement_screen.dart';
import '../../../finance/data/models/finance_document_key.dart';
import '../../../finance/presentation/screens/entry_view_screen.dart';
import '../../../production_line/presentation/screens/approval/approval_pieces_dialog.dart';
import 'cutting_bill_view_screen.dart';

/// شاشة إنشاء فاتورة تفصيل — بيانات الطلب أولاً ثم العميل ثم الموديلات ثم المال،
/// وكل نوافذ الاختيار في منتصف الشاشة بمسافة فارغة أعلى وأسفل، وكل النصوص تظهر
/// كاملة بلا إخفاء مهما كان حجم الشاشة (متطلبات المستخدم الحرفية 2026-11-22).
/// The creation screen — order data first, then customer, models, money; every picker
/// window centred with empty margins, and every text fully visible at any size (the
/// user's literal requirements).
///
/// ── الأزرار الصغيرة تظهر بجانب عناوين الأقسام في نفس الصف، وقائمة الموديلات جدول
///    بأعمدته (رقم/نوع/مستفيد/فئة الخياط) مع تحديد وتعديل وحذف، وجدول الأقمشة بتسع
///    أعمدة كاملة بلا تمرير جانبي وسعر بيع قابل للتعديل.
/// ── Small buttons sit beside the section titles on the same row; the models are a
///    table (number/type/beneficiary/grade) with select/edit/delete; the fabrics are a
///    nine-column table, no horizontal scrolling, an editable sale price.
class CreateInvoiceScreen extends ConsumerStatefulWidget {
  final TailoringInvoiceMode mode;
  final CuttingBillKey? billKey;

  /// وضع مراجعة الاعتماد: يعرض زر «اعتماد» بجانب الحفظ، ويستخدم OHID لاختيار القطع.
  /// Approval-review mode: shows an approve button beside save and uses OHID for pieces.
  final bool approvalMode;
  final int? approvalOhid;

  /// نافذة مستضافة داخل مضيف الإنشاء المتعدد: تُستدعى بدل إغلاق المسار بعد الحفظ
  /// الناجح — تُغلق جلسة هذه النافذة في المضيف فقط وتبقى النوافذ الأخرى كما هي.
  /// Hosted inside the multi-window creation host: called instead of closing the
  /// route after a successful save — closes only this window's session in the host.
  final VoidCallback? onSessionFinished;

  /// رفع علم التعديلات غير المحفوظة للمضيف — يظهر نقطة تحذير في الشريط الجانبي.
  /// Raises the unsaved-changes flag to the host — a warning dot in the sidebar.
  final ValueChanged<bool>? onDirtyChanged;

  /// اسم العميل بعد تطبيقه — لتسمية النافذة في الشريط الجانبي للمضيف.
  /// The customer name once applied — names the window in the host's sidebar.
  final ValueChanged<String>? onCustomerNamed;

  /// طلب قفل حفظ حصري من المضيف / request an exclusive save lock from the host.
  final bool Function()? onSaveRequested;

  /// تحرير قفل الحفظ بعد اكتمال الطلب / release the save lock when the request completes.
  final VoidCallback? onSaveFinished;

  /// هل النافذة مستضافة داخل مضيف متعدد النوافذ؟
  /// Is this window hosted inside the multi-window host?
  bool get isHosted => onSessionFinished != null;

  const CreateInvoiceScreen({
    super.key,
    this.mode = TailoringInvoiceMode.create,
    this.billKey,
    this.approvalMode = false,
    this.approvalOhid,
    this.onSessionFinished,
    this.onDirtyChanged,
    this.onCustomerNamed,
    this.onSaveRequested,
    this.onSaveFinished,
  });

  @override
  ConsumerState<CreateInvoiceScreen> createState() =>
      _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen> {
  final CancelToken _cancel = CancelToken();

  /// معرّف طلب مستقر (UUID v4) لكل فاتورة منطقية — يبقى ثابتاً عبر كل محاولات الحفظ
  /// ويُمنع به تكرار الفاتورة عند انقطاع الشبكة أو إعادة الإرسال.
  /// Stable per-bill UUID v4 idempotency key — kept across all save retries so a
  /// network drop or resend can never create a duplicate bill.
  late final String _clientRequestId = generateTailoringClientRequestId();

  /// هل تعرّضت آخر محاولة حفظ لخطأ شبكة غامض (انقطاع/مهلة)؟
  /// عند true يتحول زر الحفظ إلى «التحقق من الحفظ» ولا يُسمح بإعادة الحفظ قبل جواب نقطة الحالة.
  /// Whether the last save attempt hit an ambiguous network error (drop/timeout).
  /// When true, the save button switches to "Verify save" until the status endpoint answers.
  bool _ambiguousSave = false;
  bool _checkingStatus = false;

  // ── العميل / the customer ──
  TailoringCustomerOption? _customer;
  String? _newCustomerName;

  /// هاتف الفاتورة — قابل للتعديل يدوياً بعد الالتقاق التلقائي.
  /// The bill phone — editable by hand after the automatic capture.
  final TextEditingController _phoneCtl = TextEditingController();

  /// عنوان الفاتورة — يبقى في حمولة الإنشاء فقط، ولا يظهر أو يُرسل من واجهة التعديل.
  /// The bill address — kept in the creation payload only, never shown or sent by the edit UI.
  final TextEditingController _addressCtl = TextEditingController();
  String? _workerType;
  TailoringWorkerOption? _worker;

  // ── بيانات الطلب / the order data ──
  final TextEditingController _refNo = TextEditingController();
  final TextEditingController _details = TextEditingController();
  final TextEditingController _givingNote = TextEditingController();

  /// الساعة المختارة من منتقي الوقت — تُحوَّل لساعات عشرية في الحمولة.
  /// The picked time-of-day — converted to decimal hours in the payload.
  /// تاريخ ووقت الاستلام مدمجان في حقل واحد — يُكتبان نصاً في مقدمة ملاحظة
  /// المستعجل ولا يُحفظان في أي عمود (طلب المستخدم الحرفي).
  /// The merged delivery date+time — written as text at the head of the urgent note and
  /// never stored in any column (the user's literal request).
  DateTime? _givingAt;

  /// \«اخذ المقاسات\» — يُكتب في SALES_BILL.VOUCHER_NO بقيمة افتراضية \«محمد السريحي\».
  /// Taken measurements — written to SALES_BILL.VOUCHER_NO, defaulting to the name.
  final TextEditingController _measurementsBy = TextEditingController(
    text: 'محمد السريحي',
  );
  bool _permanent = false;
  bool _urgent = false;

  // ── الموديلات / the models ──
  /// لا موديل عند الفتح — يُنشئ المستخدم الموديل بنفسه من «موديل جديد» ولا يُعتمد
  /// إلا بالنقر على «حفظ الموديل» داخل النافذة (طلب المستخدم الحرفي).
  /// No model on open — the user creates it from "new model", and it is adopted only
  /// by "save model" inside the window (the user's literal request).
  final List<TailoringModelDraft> _models = [];
  int _selectedModel = 0;

  // ── سلسلة التنقل بين الحقول / the field-navigation chain ──
  /// زر الحفظ — آخر محطة في السلسلة: Enter/Tab في آخر حقل ينقل التركيز إليه.
  /// The save button — the chain's last stop: Enter/Tab on the last field focuses it.
  final FocusNode _saveFocus = FocusNode();

  /// عقد تركيز الحقول الثابتة باسمها / the fixed fields' focus nodes by name.
  final Map<String, FocusNode> _fieldFocus = {};

  /// عقد تركيز أسعار القطع بحسب القطعة / the piece-price focus nodes by piece.
  final Map<int, FocusNode> _piecePriceFocus = {};

  FocusNode _focusOf(String key) => _fieldFocus.putIfAbsent(key, FocusNode.new);

  // ── المال / the money ──
  final TextEditingController _paid = TextEditingController(text: '0');
  final TextEditingController _voucherNo = TextEditingController();
  final TextEditingController _transferThrough = TextEditingController();
  final TextEditingController _manualNo = TextEditingController();
  final TextEditingController _date = TextEditingController();
  final TextEditingController _lineDiscount = TextEditingController(text: '0');
  final TextEditingController _discount = TextEditingController(text: '0');
  final TextEditingController _discountRate = TextEditingController(text: '0');
  final TextEditingController _totalCtl = TextEditingController(text: '0');
  final TextEditingController _curPrice = TextEditingController(text: '1');
  final TextEditingController _curPrice1 = TextEditingController(text: '1');
  final int _curNo = 1;
  final int _curNo1 = 1;
  final int _select1 = 1;
  int _billKind = 1;
  bool _custKnown = false;
  bool _syncingTotal = false;
  int? _creditAccount = 41210001;

  /// حساب العربون — يأتي من صندوق المستخدم أو الصندوق الرئيسي في المرجع.
  /// The deposit account — from the user's cash box or the main one in the reference.
  int? _depositAccount;

  bool _saving = false;
  bool _dirty = false;
  bool _allowPop = false;
  bool _financialOnly = false;
  bool _suppressDirty = false;
  String? _error;

  TailoringEditSnapshot? _editSnapshot;
  TailoringCreateReference? _reference;
  TailoringNextNumbers? _numbers;

  /// الموديل المختار أو null إذا لم يُنشأ بعد / the selected model, or null before any.
  TailoringModelDraft? get _model =>
      _models.isEmpty ? null : _models[_selectedModel];

  /// هل حساب العربون المختار من المحافظ/البنوك؟ اختيار بنك يُظهر رقم الحوالة.
  /// Is the chosen deposit account a wallet/bank one? Picking a bank reveals the
  /// transfer-number field.
  bool get _depositIsBank {
    final banks = _reference?.bankAccounts ?? const [];
    return banks.any((a) => a.accNo == _depositAccount);
  }

  bool get _isEdit => widget.mode == TailoringInvoiceMode.edit;
  bool get _isStopped => _billKind == 2;
  bool get _serverLocksContent =>
      _editSnapshot?.capability.locksContent ?? false;
  bool get _contentLocked => _serverLocksContent || _financialOnly;
  bool get _isReadOnly => _editSnapshot?.capability.isReadOnly ?? false;

  /// لا اعتماد لفاتورة موقوفة/ملغية/معلقة — الفئة العادية وحدها قابلة للاعتماد.
  /// Only a normal bill (kind 1) is approvable; stopped/cancelled/pending are not.
  bool get _canApprove => _billKind == 1;

  /// إجمالي الأقمشة قبل الخصم / gross fabric total before discount.
  double get _gross => _models.fold(0, (sum, m) => sum + m.total);

  /// إجمالي المسودة — للعرض فقط؛ الخادم يعيد الحساب / the draft total — display only.
  double get _totalValue => _gross - _lineDiscountValue - _headerDiscountValue;

  double get _total {
    final typed = _isEdit ? double.tryParse(_totalCtl.text.trim()) : null;
    return typed != null && _gross <= 0 ? typed : _totalValue;
  }

  /// عدد القطع / the piece count.
  int get _piecesCount => _models.fold(0, (sum, m) => sum + m.pieces.length);

  /// المتبقي المعروض / the displayed remaining.
  double get _remaining => _total - _paidValue;

  double get _paidValue => double.tryParse(_paid.text.trim()) ?? 0;
  double get _lineDiscountValue =>
      double.tryParse(_lineDiscount.text.trim()) ?? 0;
  double get _headerDiscountValue {
    final rate = double.tryParse(_discountRate.text.trim()) ?? 0;
    return rate > 0
        ? _gross * rate / 100
        : (double.tryParse(_discount.text.trim()) ?? 0);
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _phoneCtl,
      _addressCtl,
      _refNo,
      _details,
      _givingNote,
      _measurementsBy,
      _paid,
      _voucherNo,
      _transferThrough,
      _manualNo,
      _date,
      _lineDiscount,
      _discount,
      _discountRate,
      _totalCtl,
      _curPrice,
      _curPrice1,
    ]) {
      controller.addListener(_markDirty);
    }
    for (final controller in [_lineDiscount, _discount, _discountRate]) {
      controller.addListener(_syncTotalDisplay);
    }
    Future.microtask(_bootstrap);
  }

  @override
  void dispose() {
    _cancel.cancel();
    _refNo.dispose();
    _details.dispose();
    _givingNote.dispose();
    _measurementsBy.dispose();
    _phoneCtl.dispose();
    _addressCtl.dispose();
    _paid.dispose();
    _voucherNo.dispose();
    _transferThrough.dispose();
    _manualNo.dispose();
    _date.dispose();
    _lineDiscount.dispose();
    _discount.dispose();
    _discountRate.dispose();
    _totalCtl.dispose();
    _curPrice.dispose();
    _curPrice1.dispose();
    for (final n in _fieldFocus.values) {
      n.dispose();
    }
    for (final n in _piecePriceFocus.values) {
      n.dispose();
    }
    for (final c in _piecePriceControllers.values) {
      c.dispose();
    }
    _saveFocus.dispose();
    for (final m in _models) {
      m.dispose();
    }
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // التنقل بين الحقول: Enter/Tab ينقل إلى الحقل التالي حتى زر الحفظ
  // Field navigation: Enter/Tab moves to the next field, up to the save button.
  // ─────────────────────────────────────────────────────────────────────────

  /// سلسلة الحقول بترتيبها المرئي — تُبنى عند كل انتقال لتتبع الحقول الشرطية
  /// (الاستعجال، الحوالة البنكية، أسعار القطع).
  /// The fields' chain in visual order — built on every move so it follows the
  /// conditional fields (urgent, bank transfer, piece prices).
  List<FocusNode> _currentChain() {
    final selected = _model;

    return [
      _focusOf('refNo'),
      if (_urgent) _focusOf('givingNote'),
      _focusOf('details'),
      _focusOf('measurementsBy'),
      _focusOf('phone'),
      if (selected != null)
        for (final p in selected.pieces)
          _piecePriceFocus.putIfAbsent(p.localId, FocusNode.new),
      _focusOf('paid'),
      _focusOf('creditAccount'),
      if (_depositIsBank) _focusOf('voucherNo'),
    ];
  }

  /// الانتقال إلى الحقل التالي في السلسلة — ومن آخر حقل إلى زر الحفظ.
  /// Move to the next field in the chain — and from the last field to the save button.
  void _focusNextNode(FocusNode node) {
    final chain = _currentChain();
    final index = chain.indexOf(node);

    if (index >= 0 && index < chain.length - 1) {
      chain[index + 1].requestFocus();
      return;
    }

    // آخر حقل — التركيز ينتقل إلى زر الحفظ / the last field hands focus to the save button.
    FocusScope.of(context).unfocus();
    _saveFocus.requestFocus();
  }

  /// الانتقال من حقل ثابت باسمه / move on from a named fixed field.
  void _focusNext(String key) => _focusNextNode(_focusOf(key));

  /// خصائص التنقل الموحدة لكل حقل نصي في النموذج: Enter/Tab = الحقل التالي.
  /// The shared navigation props for every form text field: Enter/Tab = next field.
  void _chainComplete(String key) => _focusNext(key);

  Future<void> _bootstrap() async {
    try {
      // كتابة التحميل الآلي (البيان الافتراضي وغيره) لا تعدّيلاً من المستخدم —
      // مكتومة كي لا يظهر تنبيه الخروج فور فتح الواجهة.
      // The load-time auto writes (the default narration and friends) are not user
      // edits — suppressed so the exit prompt never fires on a freshly opened screen.
      _suppressDirty = true;
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final reference =
          widget.isHosted
              ? await ref.read(tailoringCreateReferenceProvider.future)
              : await repo.fetchReference(cancelToken: _cancel);

      if (_isEdit) {
        final key = widget.billKey;
        if (key == null) {
          throw const TailoringCreateException('هوية الفاتورة غير متوفرة');
        }
        final snapshot = await repo.fetchEditSnapshot(
          key.billNo,
          key.year,
          cancelToken: _cancel,
        );
        if (!mounted) return;
        setState(() {
          _reference = reference;
          _applyEditSnapshot(snapshot);
        });
        return;
      }

      final numbers = await repo.fetchNextNumbers(cancelToken: _cancel);
      if (!mounted) return;
      setState(() {
        _reference = reference;
        _numbers = numbers;
        _depositAccount =
            reference.defaultCashAccount ?? _depositAccount ?? 12110001;
        _details.text =
            numbers.manualBillNo == null
                ? ''
                : 'عليكم فاتورة تفصيل آجلة رقم ${numbers.manualBillNo}';
      });
      _suppressDirty = false;

      // عند فتح واجهة الإنشاء يوضع المؤشر تلقائياً في حقل «رقم المرجع»
      // (طلب المستخدم الحرفي).
      // On opening the creation screen the caret lands in the reference-number
      // field automatically (literal request).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isEdit) _focusOf('refNo').requestFocus();
      });
    } on TailoringCreateException catch (e) {
      _suppressDirty = false;
      if (!mounted) return;
      setState(() => _error = e.displayMessage);
    } on DioException catch (e) {
      _suppressDirty = false;
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _error = 'تعذّر جلب بيانات الفاتورة');
    }
  }

  void _applyEditSnapshot(TailoringEditSnapshot snapshot) {
    _suppressDirty = true;
    _syncingTotal = true;
    _editSnapshot = snapshot;
    _financialOnly = false;
    _customer = snapshot.customer;
    _newCustomerName = null;
    _phoneCtl.text = snapshot.header.telNo1 ?? '';
    _refNo.text = snapshot.header.refNo ?? '';
    _details.text = snapshot.header.details ?? '';
    _measurementsBy.text = snapshot.header.measurementsBy ?? '';
    _permanent = snapshot.header.permanentCust;
    _urgent = snapshot.header.urgent;
    _paid.text = tailoringNumberText(snapshot.finance.paid);
    _custKnown = snapshot.header.custKnown;
    _creditAccount = snapshot.finance.accNo1;
    _depositAccount = snapshot.finance.accNo2;
    _voucherNo.text = snapshot.finance.transferNo ?? '';
    _manualNo.text = snapshot.identity.manualBillNo?.toString() ?? '';
    _date.text = snapshot.identity.date ?? '';
    _lineDiscount.text = tailoringNumberText(snapshot.finance.lineDiscount);
    _discount.text = tailoringNumberText(snapshot.finance.discount);
    _discountRate.text = tailoringNumberText(snapshot.finance.discountRate);
    _totalCtl.text = tailoringNumberText(snapshot.finance.total);
    _billKind = snapshot.identity.billKind ?? 1;
    final worker = snapshot.worker;
    if (worker != null) {
      _workerType = worker['worker_type']?.toString();
      _worker = TailoringWorkerOption(
        type: _workerType ?? '',
        no: tailoringInt(worker, 'worker_no'),
        name: tailoringText(worker, 'worker_name'),
        accNo: tailoringInt(worker, 'acc_no'),
      );
    } else {
      _workerType = null;
      _worker = null;
    }
    final note = snapshot.header.givingIn ?? '';
    final match = RegExp(
      r'^(\d{2}/\d{2}/\d{4}) (\d{2}:\d{2})(?: - (.*))?$',
    ).firstMatch(note);
    if (match != null) {
      final date = match.group(1)!.split('/');
      final time = match.group(2)!.split(':');
      _givingAt = DateTime(
        int.parse(date[2]),
        int.parse(date[1]),
        int.parse(date[0]),
        int.parse(time[0]),
        int.parse(time[1]),
      );
      _givingNote.text = match.group(3) ?? '';
    } else {
      _givingAt = null;
      _givingNote.text = note;
    }
    for (final model in _models) {
      model.dispose();
    }
    for (final controller in _piecePriceControllers.values) {
      controller.dispose();
    }
    for (final node in _piecePriceFocus.values) {
      node.dispose();
    }
    _piecePriceControllers.clear();
    _piecePriceFocus.clear();
    _models
      ..clear()
      ..addAll(snapshot.models.map((model) => model.toDraft()));
    _selectedModel = _models.isEmpty ? 0 : 0;
    _numbers = TailoringNextNumbers(
      billNo: snapshot.identity.billNo,
      manualBillNo: snapshot.identity.manualBillNo,
      year: snapshot.identity.year,
      ohidPreview: snapshot.identity.ohid,
      nextShapeSeq: _models.isEmpty ? 1 : (_models.first.serverSeqNo ?? 1),
    );
    _setDirty(false);
    _suppressDirty = false;
    _syncingTotal = false;
  }

  /// ضبط علم التعديل مع رفعه للمضيف — نقطة واحدة لكل تغيّر في العلم.
  /// Sets the dirty flag and raises it to the host — the single point for every flag change.
  void _setDirty(bool value) {
    if (_dirty == value) return;
    _dirty = value;
    widget.onDirtyChanged?.call(value);
  }

  void _markDirty() {
    // الواجهتان معاً — الإنشاء والتعديل: أي إدخال يمنع الخروج المباشر ويُظهر تنبيه
    // التأكيد (طلب المستخدم الحرفي).
    // Both screens — create and edit: any input blocks immediate exit and raises the
    // confirmation prompt (literal request).
    if (_suppressDirty || _dirty) return;
    _setDirty(true);
    if (mounted) setState(() {});
  }

  /// مزامنة حقل الإجمالي مع الأسعار والخصومات المحسوبة.
  /// Keep the editable total aligned with calculated prices and discounts.
  void _syncTotalDisplay() {
    if (_syncingTotal || !_isEdit || _gross <= 0) return;
    _syncingTotal = true;
    _totalCtl.text = tailoringNumberText(_totalValue);
    _syncingTotal = false;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // العميل: النافذتان المنفصلتان والهاتف التلقائي
  // The customer: two separate windows and the automatic phone step.
  // ─────────────────────────────────────────────────────────────────────────

  /// نافذة اختيار عميل موجد — البحث (بالهاتف أيضاً) + مربع «ربط بجاري العاملين»
  /// وزر «عميل جديد» الصغيران في الشريط العلوي.
  /// The pick-existing window — search (by phone too) plus the small worker-link
  /// checkbox and the small "new customer" button in the top bar.
  bool _customerPickerOpen = false;

  Future<void> _openCustomerPicker() async {
    if (_customerPickerOpen) return;
    _customerPickerOpen = true;
    final searchKey = GlobalKey<_CustomerSearchListBodyState>();
    final repo = ref.read(tailoringCreateRepositoryProvider);

    try {
      await showTailoringCenteredDialog<void>(
        context: context,
        title: 'اختيار عميل',
        icon: Icons.person_search_rounded,
        titleExtra: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _workerLinkCheckbox(),
            SizedBox(width: 6),
            OutlinedButton.icon(
              // زر «عميل جديد» بحجم صغير في الشريط العلوي لنافذة اختيار العميل —
              // يفتح نموذج إنشاء عميل جديد ويحمل ما كُتب في البحث إلى اسم العميل
              // (طلب المستخدم الحرفي).
              // The small "new customer" button in the picker's top bar — opens the
              // new-customer form, carrying the typed search into the name field
              // (literal request).
              onPressed:
                  () => _openNewCustomer(
                    prefillName: searchKey.currentState?.currentQuery ?? '',
                    closePicker: true,
                  ),
              icon: Icon(Icons.person_add_alt_rounded, size: 13),
              label: Text('عميل جديد', style: TextStyle(fontSize: 11)),
              style: _smallTitleButtonStyle,
            ),
          ],
        ),
        builder:
            (_) => _CustomerSearchListBody(
              key: searchKey,
              repo: repo,
              cancelToken: _cancel,
              onCustomerPicked: _applyCustomer,
              onCreateRequested:
                  (name) =>
                      _openNewCustomer(prefillName: name, closePicker: false),
            ),
      );
    } finally {
      _customerPickerOpen = false;
    }
  }

  /// Enter/Tab/التالي بعد «اخذ المقاسات»: بلا عميل محدد تُفتح نافذة اختيار العميل،
  /// وبعميل محدد ينتقل التركيز إلى حقل العربون مباشرة (طلب المستخدم الحرفي).
  /// Enter/Tab/Next after "taken measurements": with no customer chosen the picker
  /// opens; with one chosen focus jumps straight to the deposit field (literal).
  Future<void> _openCustomerFromMeasurements() async {
    FocusScope.of(context).unfocus();

    final hasCustomer =
        _customer != null || (_newCustomerName?.trim().isNotEmpty ?? false);

    if (hasCustomer) {
      _focusOf('paid').requestFocus();
      return;
    }

    await _openCustomerPicker();
  }

  /// مربع «ربط بجاري العاملين» بحجم صغير للشريط العلوي للنافذة.
  /// The small worker-link checkbox for the window's top bar.
  Widget _workerLinkCheckbox() {
    final linked = _workerType != null;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        if (linked) {
          setState(() {
            _workerType = null;
            _worker = null;
            _markDirty();
          });
        } else {
          setState(() {
            _workerType = 'employee';
            _worker = null;
            _markDirty();
          });
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              linked
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 16,
              color: linked ? AppColors.success : AppColors.textMuted,
            ),
            SizedBox(width: 5),
            Text(
              'ربط بجاري العاملين',
              style: TextStyle(
                fontSize: 11,
                color: linked ? AppColors.success : AppColors.textMuted,
                fontWeight: linked ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// نافذة «عميل جديد» المنفصلة — الاسم ورقم الهاتف فقط.
  /// [prefillName] يحمل اسماً معداً (اسم البحث) إلى خانه الاسم تلقائياً،
  /// و[closePicker] يغلق نافذة اختيار العميل بعد الإنشاء إن كانت مفتوحة.
  /// The separate new-customer window — the name and the phone only.
  /// [prefillName] carries a preloaded name (the search text) into the name field;
  /// [closePicker] closes the open customer picker after creating.
  Future<void> _openNewCustomer({
    String? prefillName,
    bool closePicker = false,
  }) async {
    final pick = await showTailoringCenteredDialog<TailoringCustomerPick>(
      context: context,
      title: 'عميل جديد',
      icon: Icons.person_add_alt_rounded,
      maxWidth: 420,
      builder: (_) => _NewCustomerBody(prefillName: prefillName),
    );

    if (!mounted || pick == null) return;

    if (closePicker && Navigator.of(context).canPop()) {
      // نافذة الاختيار مفتوحة فوق الشاشة — تُغلق قبل تطبيق العميل الجديد
      // The picker sits above the screen — closed before applying the new customer.
      Navigator.of(context).pop();
    }

    if (!mounted) return;
    await _applyCustomer(pick);
  }

  /// تطبيق العميل ثم سؤال الهاتف تلقائياً عند تعدد الأرقام.
  /// Apply the picked customer, then ask for the phone automatically when several exist.
  Future<void> _applyCustomer(TailoringCustomerPick pick) async {
    if (!mounted) return;

    if (pick.isNew) {
      setState(() {
        _customer = null;
        _newCustomerName = pick.newName;
        _phoneCtl.text = pick.newPhone ?? '';
        _addressCtl.clear();
        _workerType = null;
        _worker = null;
      });

      // تسمية نافذة المضيف باسم العميل الجديد.
      // Naming the host window after the new customer.
      final newName = pick.newName;
      if (newName != null && newName.isNotEmpty) {
        widget.onCustomerNamed?.call(newName);
      }

      // بعد إنشاء العميل الجديد وحفظه يُفتح نافذة «موديل جديد» تلقائياً
      // (طلب المستخدم الحرفي).
      // After saving a new customer, the "new model" window opens automatically
      // (literal request).
      await _addModel();
      return;
    }

    final customer = pick.customer!;

    setState(() {
      _customer = customer;
      _newCustomerName = null;
      _phoneCtl.clear();
    });

    // تسمية نافذة المضيف باسم العميل المختار.
    // Naming the host window after the picked customer.
    final named = customer.custName;
    if (named != null && named.isNotEmpty) {
      widget.onCustomerNamed?.call(named);
    }

    if (customer.stopped) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('العميل موقوف — لا يمكن إصدار فاتورة له'),
          backgroundColor: AppColors.error,
        ),
      );
    }

    await _choosePhoneAutomatically(customer);

    // بعد اختيار عميل من نافذة الاختيار يُفتح نافذة «موديل جديد» تلقائياً كما بعد
    // إنشاء عميل جديد (طلب المستخدم الحرفي).
    // Picking a customer from the picker opens the "new model" window automatically,
    // exactly as after creating a new customer (literal request).
    await _addModel();
  }

  /// اختيار العامل المرتبط من جاري العاملين.
  /// Pick the worker linked from the employee ledger.
  Future<void> _openWorkerPicker() async {
    if (_contentLocked) return;
    final type = _workerType ?? 'employee';
    try {
      final workers = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchWorkers(cancelToken: _cancel);
      final options = workers[type] ?? const <TailoringWorkerOption>[];
      if (!mounted) return;
      if (options.isEmpty) {
        _toast('لا يوجد عمال متاحون في هذا القسم');
        return;
      }
      final picked = await showTailoringCenteredDialog<TailoringWorkerOption>(
        context: context,
        title: 'اختيار عامل من جاري العاملين',
        icon: Icons.badge_rounded,
        maxWidth: 520,
        builder:
            (_) => ListView.separated(
              shrinkWrap: true,
              itemCount: options.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final worker = options[index];
                return ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: Text(worker.label),
                  subtitle: Text(
                    '${worker.typeLabel} · حساب ${worker.accNo ?? '—'}',
                  ),
                  onTap: () => Navigator.of(context).pop(worker),
                );
              },
            ),
      );
      if (!mounted || picked == null) return;
      setState(() {
        _worker = picked;
        _workerType = picked.type;
        _markDirty();
      });
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      _toast(e.displayMessage, error: true);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      _toast('تعذّر جلب جاري العاملين', error: true);
    }
  }

  /// فتح كشف حساب العميل الموجود (القالب الموجود مسبقاً) عند النقر على رقمه.
  /// Open the existing customer-statement screen when the number is tapped.
  void _openCustomerStatement() {
    final customer = _customer;

    if (customer == null) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => CustomerStatementScreen(
              custNo: customer.custNo,
              custName: customer.custName,
              accNo: customer.accNo,
            ),
      ),
    );
  }

  /// أكثر من رقم ⇒ نافذة اختيار؛ رقم واحد ⇒ يُعتمد مباشرة؛ لا أرقام ⇒ يبقى فارغاً.
  /// Several numbers ⇒ a picker window; one ⇒ adopted directly; none ⇒ empty.
  Future<void> _choosePhoneAutomatically(
    TailoringCustomerOption customer,
  ) async {
    List<String> phones;

    try {
      phones = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPhones(customer.custNo, cancelToken: _cancel);
    } on TailoringCreateException {
      if (!mounted) return;
      phones = [
        if (customer.tel1 != null && customer.tel1!.trim().isNotEmpty)
          customer.tel1!,
      ];
    } on DioException {
      if (!mounted) return;
      phones = [
        if (customer.tel1 != null && customer.tel1!.trim().isNotEmpty)
          customer.tel1!,
      ];
    }

    if (!mounted) return;

    if (phones.length > 1) {
      final chosen = await showTailoringCenteredDialog<String>(
        context: context,
        title: 'اختر رقم هاتف الفاتورة',
        icon: Icons.phone_in_talk_rounded,
        builder: (_) => _PhonesListBody(phones: phones),
      );

      if (!mounted) return;

      setState(() => _phoneCtl.text = chosen ?? '');
      return;
    }

    setState(() => _phoneCtl.text = phones.isEmpty ? '' : phones.first);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الموديلات: الجدول والمحرر والمقاسات السابقة
  // The models: the table, the editor and the previous measurements.
  // ─────────────────────────────────────────────────────────────────────────

  /// تغليف حقل بترتيب تنقل صريح — Tab يسير على السلسلة نفسها التي يسير عليها Enter.
  /// Wrap a field in an explicit traversal order — Tab follows the same chain as Enter.
  Widget _ordered(double order, Widget child) =>
      FocusTraversalOrder(order: NumericFocusOrder(order), child: child);

  /// رقم الموديل المعروض = معاينة SALES_DETAILES_SHAPES.SEQ_NO (طلب المستخدم الحرفي).
  /// The displayed model number = the SEQ_NO preview (literal user request).
  int _modelSeqPreview(int index) =>
      _models[index].serverSeqNo ?? (_numbers?.nextShapeSeq ?? 1) + index;

  /// رقم الطلب (OHID) الحقيقي للفاتورة — المعاينة في الإنشاء ومعرّف الفاتورة في التعديل.
  /// The bill's OHID — the preview in creation, the snapshot's id in edit.
  int? get _ohidBase =>
      _isEdit ? _editSnapshot?.identity.ohid : _numbers?.ohidPreview;

  /// عدد القطع الكلي في الفاتورة عبر كل الموديلات / total pieces across all models.
  int get _totalPiecesCount =>
      _models.fold(0, (sum, m) => sum + m.pieces.length);

  /// ترتيب القطعة داخل الفاتورة عبر كل الموديلات — يبدأ من 1.
  /// The piece's order across all models — one-based.
  int _pieceOrderInBill(TailoringModelDraft model, int index) {
    var order = 0;
    for (final m in _models) {
      if (identical(m, model)) break;
      order += m.pieces.length;
    }
    return order + index + 1;
  }

  /// رقم الطلب الفرعي بصيغة النظام القديم `ohid#تسلسل القماش` — كي لا يظهر عشوائياً
  /// (طلب المستخدم الحرفي).
  /// The sub-order number in the legacy `ohid#fabric sequence` format — never random
  /// (literal request).
  String? _ohdidText({int? pieceOrder}) {
    final ohid = _ohidBase;
    final order = pieceOrder;

    if (ohid == null || order == null) return null;
    return '$ohid#$order';
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    showTailoringDialogMessage(context, message);
  }

  /// لا موديل بلا عميل — تحقق قبل فتح نافذة الموديل (طلب المستخدم الحرفي).
  /// No model without a customer — checked before the model window opens (literal request).
  bool _ensureCustomerForModel() {
    final hasCustomer =
        _customer != null || (_newCustomerName?.trim().isNotEmpty ?? false);

    if (!hasCustomer) {
      _toast('اختر العميل أولاً قبل إنشاء موديل', error: true);
    }

    return hasCustomer;
  }

  /// Enter في حقل الهاتف يفتح نافذة «موديل جديد» مباشرة (طلب المستخدم الحرفي).
  /// Enter on the phone field opens the "new model" window directly (literal request).
  Future<void> _openModelFromPhone() async {
    FocusScope.of(context).unfocus();
    await _addModel();
  }

  /// «موديل جديد» — يفتح النافذة على نسخة عمل فارغة؛ لا شيء يُضاف للفاتورة إلا بالنقر
  /// على «حفظ الموديل»، والخروج من النافذة بلا حفظ لا ينشئ شيئاً.
  /// "New model" — opens the window on a blank working copy; nothing joins the bill
  /// except through "save model", and leaving without saving creates nothing.
  Future<void> _addModel() async {
    if (_contentLocked) return;
    if (_models.length >= (_reference?.maxModels ?? 100)) {
      _toast('الحد الأقصى ${_reference?.maxModels ?? 100} موديلات للفاتورة');
      return;
    }

    if (!_ensureCustomerForModel()) return;

    await _openModelEditor(isNew: true);
  }

  /// «تكرار الموديل» — يفتح نافذة موديل جديد محمّلة ببيانات الموديل المنسوخ
  /// (النوع والفئة والمستفيد والمقاسات والمواصفات والأعلام) بهوية جديدة، بلا
  /// أقمشة الموديل السابق (طلب المستخدم الحرفي).
  /// "Duplicate model" — opens a new-model window loaded with the copied model's data
  /// (type, grade, beneficiary, measurements, specs, flags) under a fresh identity,
  /// without the previous model's fabrics (literal request).
  Future<void> _duplicateModel(int index) async {
    if (_contentLocked) return;
    if (_models.length >= (_reference?.maxModels ?? 100)) {
      _toast('الحد الأقصى ${_reference?.maxModels ?? 100} موديلات للفاتورة');
      return;
    }

    if (!_ensureCustomerForModel()) return;

    final copy =
        _models[index].copyForEdit()
          // هوية جديدة كلياً — النسخة موديل جديد لا تعديل للأصل
          // A wholly fresh identity — the copy is a new model, not an edit of the original.
          ..serverSeqNo = null
          ..serverOhdId = null
          // لا تُنسخ أقمشة الموديل السابق (طلب المستخدم الحرفي)
          // The previous model's fabrics are never copied (literal request).
          ..pieces.clear();

    await _openModelEditor(seed: copy, isNew: true);
  }

  /// محرر الموديل داخل نافذة وسطية — يعمل دائماً على نسخة عمل مستقلة:
  /// • «حفظ الموديل» يتحقق من المقاسات الإلزامية وحدودها ومن المواصفات الإلزامية ثم
  ///   يعتمد النسخة.
  /// • الإغلاق أو الخروج بلا حفظ يهمل النسخة بالكامل — لا يُنشأ ولا يُعدّل أي موديل.
  /// • تعديل المقاسات أو المواصفات يعيد حساب استهلاك وتكلفة وسعر أقمشة الموديل.
  /// The model editor in a centred window — always on an independent working copy:
  /// • "save model" validates the mandatory measurements and their bounds and the
  ///   mandatory specs, then adopts the copy.
  /// • closing or leaving without saving discards the copy — no model is created/edited.
  /// • editing measurements or specs recomputes the model fabrics' consumption, cost
  ///   and price.
  Future<void> _openModelEditor({
    bool isNew = false,
    int? index,
    TailoringModelDraft? seed,
  }) async {
    if (_contentLocked) return;
    final at = index ?? _selectedModel;
    final working =
        seed ??
        (isNew ? TailoringModelDraft(family: 1) : _models[at].copyForEdit());
    final existing = isNew ? null : _models[at];
    final editorKey = GlobalKey<_ModelEditorBodyState>();
    final barKey = GlobalKey<_SaveModelBarState>();
    final deferredFlag = ValueNotifier<bool>(working.deferred);

    final saved = await showTailoringCenteredDialog<bool>(
      context: context,
      title: isNew ? 'موديل جديد' : 'تعديل الموديل رقم ${_modelSeqPreview(at)}',
      icon: Icons.checkroom_rounded,
      maxWidth: 640,
      maxHeightFactor: 0.9,
      // «تأجيل الطلبات» مربع تحديد صغير و«مقاسات سابقة» زر صغير في الشريط العلوي
      // "Postpone orders" is a small checkbox; "previous measurements" a small button.
      titleExtra: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: deferredFlag,
            builder:
                (_, on, _) => InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => editorKey.currentState?.setDeferred(!on),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          on
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 17,
                          color: on ? AppColors.success : AppColors.textMuted,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'تأجيل الطلبات',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: on ? AppColors.success : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
          SizedBox(width: 6),
          OutlinedButton(
            onPressed: () => editorKey.currentState?.openPreviousMeasurements(),
            style: _smallTitleButtonStyle,
            child: Text('مقاسات سابقة', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
      bottomBar: _SaveModelBar(key: barKey, editorKey: editorKey),
      builder:
          (_) => FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: _ModelEditorBody(
              key: editorKey,
              model: working,
              reference: _reference!,
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
              custNo: _customer?.custNo,
              deferred: deferredFlag,
              onChainEnd: () => barKey.currentState?.focus(),
            ),
          ),
    );

    deferredFlag.dispose();

    if (!mounted) return;

    // خروج بلا حفظ — النسخة تُهمل ولا يُنشأ الموديل / left without saving — discarded.
    if (saved != true) {
      Future.delayed(const Duration(milliseconds: 250), working.dispose);
      return;
    }

    // موديل «جبزور يد» يفرض العلم على كل أقمشته — بما فيها القديمة (طلب المستخدم الحرفي)
    // A "gabzor hand" model enforces the flag on every fabric, old ones included.
    if (working.gabzorHand) {
      for (var i = 0; i < working.pieces.length; i++) {
        working.pieces[i] = working.pieces[i].copyWith(gabzorHand: true);
      }
    }

    final oldPieces =
        existing?.pieces.toList() ?? const <TailoringPieceDraft>[];
    final inputsChanged =
        existing != null && existing.quoteKey != working.quoteKey;

    setState(() {
      if (existing == null) {
        _models.add(working);
        _selectedModel = _models.length - 1;
      } else {
        _models[_models.indexOf(existing)] = working;
        _selectedModel = _models.indexOf(working);
        existing.dispose();
      }
      _syncTotalDisplay();
    });

    _markDirty();
    if (inputsChanged && working.pieces.isNotEmpty) {
      await _requotePieces(working, oldPieces);
    }

    // بعد حفظ الموديل: الموديل الجديد يُنقل تلقائياً إلى نافذة إضافة قماش، والموديل
    // المعدَّل يُنقل إلى حقل العربون (طلب المستخدم الحرفي).
    // After saving a model: a new one flows into the add-fabric window, an edited one
    // flows to the deposit field (literal request).
    if (!mounted) return;
    if (isNew) {
      await _addPiece(working);
    } else {
      FocusScope.of(context).unfocus();
      _focusOf('paid').requestFocus();
    }
  }

  /// إعادة اقتباس أقمشة الموديل بعد تعديل المقاسات/المواصفات — الاستهلاك والتكلفة
  /// والتسعير من الخادم، والسعر اليدوي الذي عدّله المستخدم يبقى كما هو.
  /// Re-quote the model's fabrics after a measurements/specs edit — consumption, cost
  /// and pricing from the server; a price the user overrode by hand stays.
  Future<void> _requotePieces(
    TailoringModelDraft model,
    List<TailoringPieceDraft> before,
  ) async {
    final repo = ref.read(tailoringCreateRepositoryProvider);
    var changed = 0;

    for (var i = 0; i < model.pieces.length && i < before.length; i++) {
      final old = before[i];

      try {
        final quote = await repo.quotePiece(
          model.quotePayloadFor(old),
          cancelToken: _cancel,
        );

        if (!mounted) return;

        final updated = old.withQuote(quote, preservePrice: _isEdit);
        model.pieces[i] = updated;
        if (!_isEdit) {
          _piecePriceControllers[old.localId]?.text = tailoringNumberText(
            updated.price,
          );
        }
        changed++;
      } on TailoringCreateException catch (e) {
        if (!mounted) return;
        _toast(
          'تعذّر إعادة حساب ${old.clothName}: ${e.displayMessage}',
          error: true,
        );
      } on DioException catch (e) {
        if (!mounted || CancelToken.isCancel(e)) return;
        _toast('تعذّر إعادة حساب ${old.clothName}', error: true);
      }
    }

    if (!mounted || changed == 0) return;

    setState(_syncTotalDisplay);
    _toast(
      'أُعيد حساب الاستهلاك والتكلفة والسعر لـ $changed قطعة تابعة للموديل',
    );
  }

  Future<void> _removeModel(int index) async {
    if (_contentLocked) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('حذف الموديل'),
            content: const Text(
              'سيُحذف الموديل وكل أقمشته عند حفظ الفاتورة. هل تريد المتابعة؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('حذف'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    final model = _models[index];

    setState(() {
      _markDirty();
      for (final p in model.pieces) {
        _piecePriceFocus.remove(p.localId)?.dispose();
        _piecePriceControllers.remove(p.localId)?.dispose();
      }
      model.dispose();
      _models.removeAt(index);

      // الحفاظ على المحدد على نفس الموديل بعد الحذف / keep the selection on the same model.
      if (_selectedModel > index) {
        _selectedModel--;
      } else if (_selectedModel >= _models.length) {
        _selectedModel = _models.isEmpty ? 0 : _models.length - 1;
      }
      _syncTotalDisplay();
    });
  }

  /// تركيز سعر البيع لقطعة في جدول أقمشة موديل — يحدد الموديل أولاً إن لم يكن محدداً.
  /// Focus a piece's sale price in its model's table — the model is selected first.
  void _focusPiecePrice(TailoringModelDraft model, TailoringPieceDraft piece) {
    final index = _models.indexOf(model);
    if (index >= 0 && index != _selectedModel) {
      setState(() => _selectedModel = index);
    }
    _piecePriceFocus.putIfAbsent(piece.localId, FocusNode.new).requestFocus();
  }

  /// «مقاسات سابقة» — موديل **جديد** يحمل مقاسات ومواصفات موديل سابق للعميل: يفتح
  /// محرراً على نسخة جديدة، فلا يستبدل الموديل الذي أُنشئ للتو ولا أي موديل قائم.
  /// "Previous measurements" — a **new** model carrying a previous model's measurements
  /// and specs: it opens the editor on a fresh copy, replacing neither a just-created
  /// model nor any existing one.
  Future<void> _openPreviousModels() async {
    if (_contentLocked) return;
    if (!_ensureCustomerForModel()) return;

    // عميل جديد لم يُنشأ بعد: المقاسات السابقة تُعرض لكل عملاء ومستفيدي النظام
    // لأن للعميل الجديد لا مقاسات سابقة (طلب المستخدم الحرفي).
    // A not-yet-created customer: previous measurements show every customer and
    // beneficiary in the system — a brand-new customer has none of his own (literal).
    final isNewCustomer = _customer == null;
    final custNo = _customer?.custNo ?? 0;

    if (_models.length >= (_reference?.maxModels ?? 100)) {
      _toast('الحد الأقصى ${_reference?.maxModels ?? 100} موديلات للفاتورة');
      return;
    }

    try {
      final initialPage = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModelsPage(
            custNo,
            all: isNewCustomer,
            page: 1,
            limit: 30,
            cancelToken: _cancel,
          );
      final models = initialPage.items;

      if (!mounted) return;

      if (models.isEmpty && !isNewCustomer) {
        _toast('لا مقاسات سابقة لهذا العميل');
        return;
      }

      final listKey = GlobalKey<_PreviousModelsBodyState>();

      final picked = await showTailoringCenteredDialog<
        TailoringPreviousModelRef
      >(
        context: context,
        title:
            'المقاسات السابقة — ${_customer?.label ?? _newCustomerName ?? ''}',
        icon: Icons.history_rounded,
        maxWidth: 620,
        bottomBar: _PreviousModelsBottomBar(bodyKey: listKey),
        builder:
            (_) => _PreviousModelsBody(
              key: listKey,
              models: models,
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
              custNo: custNo,
              initialAll: isNewCustomer,
              initialHasMore: initialPage.hasMore,
            ),
      );

      if (!mounted || picked == null) return;

      final detail = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModel(
            // صاحب الموديل المختار — قد يكون من «كل المقاسات» لعميل آخر
            // The picked model's owner — "all measurements" may cross customers.
            picked.custNo ?? custNo,
            picked.billNo!,
            picked.year!,
            picked.seqNo!,
            cancelToken: _cancel,
          );

      if (!mounted) return;

      final seed =
          TailoringModelDraft(family: detail.family)
            ..loadFromPrevious(detail, _reference!)
            // الاسم المعروض في القائمة يُحمَّل في حقل المستفيد (طلب المستخدم الحرفي)
            // للمستفيد الآخر يُحفظ اسمه؛ وللعميل نفسه تبقى خانة المستفيد فارغة
            ..beneficiary =
                (detail.beneficiary ?? picked.beneficiary ?? '').trim();

      // موديل جديد من مقاسات سابقة — لا يستبدل أي موديل قائم (طلب المستخدم الحرفي)
      // A new model from previous measurements — it replaces no existing model.
      await _openModelEditor(seed: seed, isNew: true);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      _toast(e.displayMessage, error: true);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      _toast('تعذّر جلب المقاسات السابقة', error: true);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الأقمشة: نافذتا خطوة والجدول الرئيسي
  // The fabrics: the two step windows and the main table.
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _addPiece(TailoringModelDraft model) async {
    if (_contentLocked) return;
    // لا قماش بلا مقاسات إلزامية صحيحة وبلا مواصفات كاملة (طلب المستخدم الحرفي).
    // No fabric without valid mandatory measurements and complete specs (literal request).
    // الموديل المؤجَّل يتجاوز فحص الحقول الإلزامية / a deferred model skips it.
    final measureError =
        model.deferred
            ? model.measurementsBoundsError(_measureLabel)
            : model.measurementsError(_measureLabel);

    if (measureError != null) {
      _toast(
        'موديل ${_modelSeqPreview(_models.indexOf(model))}: $measureError',
        error: true,
      );
      return;
    }

    final missing =
        model.deferred ? const <String>[] : model.specs.missingRequired();

    if (missing.isNotEmpty) {
      _toast(
        'موديل ${_modelSeqPreview(_models.indexOf(model))}: المواصفات الإلزامية الناقصة: '
        '${missing.join('، ')}',
        error: true,
      );
      return;
    }

    // الخطوة 1: الأصناف الرئيسية فقط (المجموعة 101 على الخادم)
    // Step 1: main fabrics only (type 101 served by the server).
    final piece = await _pickFabric(
      model,
      step1Title: 'الخطوة 1: اختيار القماش الرئيسي',
      backTitle: 'الخطوة 1: القماش الرئيسي',
      confirmLabel: 'إضافة القطعة',
      // رقم الطلب الفرعي بصيغة ohid#تسلسل القماش — القطعة التالية في الترتيب
      // The sub-order number as ohid#fabric sequence — the next piece order.
      ohdidText: _ohdidText(pieceOrder: _totalPiecesCount + 1),
    );

    if (!mounted || piece == null) return;

    setState(() {
      model.pieces.add(piece);
      _markDirty();
      _syncTotalDisplay();
    });
    // بعد حفظ قماش جديد ينتقل الإدخال إلى حقل سعر البيع التابع للقماش المحفوظ
    // (طلب المستخدم الحرفي).
    // After saving a new fabric, input moves to the saved fabric's sale-price
    // field (literal request).
    FocusScope.of(context).unfocus();
    _focusPiecePrice(model, piece);
  }

  /// نافذتا اختيار القماش — الرئيسي ثم الفرعي مع زر رجوع للخطوة 1، والإضافة تحسب
  /// تلقائياً، ورقم الطلب الفرعي (OHDID) في الشريط السفلي. تُرجع القطعة المختارة
  /// أو null عند الإلغاء. تُستخدم لإضافة قماش ولكي يُختار القماش البديل في نافذة
  /// «تعديل القماش».
  /// The two fabric windows — the main then the variant, with a back arrow to step 1;
  /// adding computes automatically and the sub-order number (OHDID) sits in the
  /// bottom bar. Returns the picked piece or null on cancel. Used to add a fabric and
  /// to pick the replacement fabric in the "edit fabric" window.
  Future<TailoringPieceDraft?> _pickFabric(
    TailoringModelDraft model, {
    required String step1Title,
    required String backTitle,
    required String confirmLabel,
    required String? ohdidText,
  }) async {
    var fabric = await showTailoringCenteredDialog<TailoringFabricOption>(
      context: context,
      title: step1Title,
      icon: Icons.palette_rounded,
      maxWidth: 620,
      builder:
          (_) => _FabricMainPickerBody(
            repo: ref.read(tailoringCreateRepositoryProvider),
            cancelToken: _cancel,
          ),
    );

    if (!mounted || fabric == null) return null;

    while (fabric != null) {
      if (!mounted) return null;
      final stepFabric = fabric;
      final detailKey = GlobalKey<_FabricDetailBodyState>();

      final piece = await showTailoringCenteredDialog<TailoringPieceDraft>(
        context: context,
        title: 'الخطوة 2: اختيار قماش فرعي',
        icon: Icons.palette_rounded,
        maxWidth: 620,
        maxHeightFactor: 0.9,
        onBack: () {
          if (!mounted) return;
          Navigator.of(context).pop();
        },
        bottomBar: _FabricBottomBar(
          detailKey: detailKey,
          confirmLabel: confirmLabel,
        ),
        builder:
            (_) => _FabricDetailBody(
              key: detailKey,
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
              reference: _reference!,
              model: model,
              fabric: stepFabric,
              ohdidText: ohdidText,
            ),
      );

      if (!mounted) return null;
      if (piece != null) return piece;

      // رجوع بلا إضافة — تعود للخطوة 1 بجلب القائمة من جديد
      // Back without adding — step 1 opens again.
      fabric = await showTailoringCenteredDialog<TailoringFabricOption>(
        context: context,
        title: backTitle,
        icon: Icons.palette_rounded,
        maxWidth: 620,
        builder:
            (_) => _FabricMainPickerBody(
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
            ),
      );
    }

    return null;
  }

  /// «تكرار القماش» — ينسخ القماش بكامل تفاصيله ويضيفه فوراً بلا نافذة إضافة،
  /// بمعرّفات فريدة جديدة (معرّف محلي جديد، وبلا معرّف Oracle — قطعة جديدة تُدرج
  /// عند الحفظ، ورقم الطلب الفرعي يُركَّب عند الحفظ كما يحدث لأي قماش جديد)
  /// (طلب المستخدم الحرفي).
  /// "Duplicate fabric" — copies the fabric with its full details and adds it
  /// immediately without the add-fabric window, with fresh unique identifiers
  /// (a new local id, no Oracle id — a brand-new piece inserted at save, and the
  /// sub-order number composed at save like any new fabric) (literal request).
  Future<void> _duplicatePiece(TailoringModelDraft model, int index) async {
    if (_contentLocked) return;
    final piece = model.pieces[index];

    // نسخة كاملة من القماش بمعرّفات جديدة: localId يُتولَّد تلقائياً عند إغفاله،
    // وserverSeqNo1 = null يجعلها قطعة جديدة تُدرج عند الحفظ لا تحديثاً لصف محفوظ.
    // A full fabric copy with fresh ids: localId auto-generates when omitted, and
    // serverSeqNo1 = null makes it a brand-new piece inserted at save, not an
    // update of a stored row.
    final newPiece = TailoringPieceDraft(
      serverSeqNo1: null,
      sanfNo: piece.sanfNo,
      sanfDno: piece.sanfDno,
      clothName: piece.clothName,
      clothType: piece.clothType,
      colorNo: piece.colorNo,
      colorText: piece.colorText,
      gabzorHand: piece.gabzorHand,
      tatryzIn: piece.tatryzIn,
      tatryzNo: piece.tatryzNo,
      buttonNo: piece.buttonNo,
      habnaDuabl: piece.habnaDuabl,
      hinsh: piece.hinsh,
      yards: piece.yards,
      hinsh1: piece.hinsh1,
      sharkh: piece.sharkh,
      price: piece.price,
      fromStore: piece.fromStore,
      sanfCost: piece.sanfCost,
      stkCost: piece.stkCost,
      available: piece.available,
      defaultPrice: piece.defaultPrice,
    );

    setState(() {
      model.pieces.add(newPiece);
      _markDirty();
      _syncTotalDisplay();
    });
    // قماش مكرر = قماش جديد — الإدخال ينتقل إلى سعر بيعه (طلب المستخدم الحرفي)
    // A duplicated fabric is a new one — input moves to its price (literal request).
    FocusScope.of(context).unfocus();
    _focusPiecePrice(model, newPiece);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الحفظ / the save
  // ─────────────────────────────────────────────────────────────────────────

  Map<String, dynamic> _buildPayload() {
    final phone =
        _phoneCtl.text.trim().isNotEmpty
            ? _phoneCtl.text.trim()
            : (_customer?.tel1 != null && _customer!.tel1!.trim().isNotEmpty
                ? _customer!.tel1!.trim()
                : null);

    return {
      if (_isEdit) 'expected_revision': _editSnapshot?.revision ?? '',
      'customer': {
        if (!_isStopped ||
            _customer != null ||
            (_newCustomerName?.trim().isNotEmpty ?? false))
          if (_customer != null) ...{
            'mode': 'existing',
            'cust_no': _customer!.custNo,
            // الهاتف يُحفظ في رأس الفاتورة، والعنوان يبقى خاصاً بالإنشاء فقط.
            // Phone is stored on the bill header; address remains creation-only.
            if (phone != null) 'phone': phone,
            if (!_isEdit) 'address': _addressCtl.text.trim(),
          } else ...{
            'mode': 'new',
            'name': _newCustomerName?.trim() ?? '',
            if (phone != null) 'phone': phone,
            if (!_isEdit) 'address': _addressCtl.text.trim(),
          },
        if (_workerType != null && _worker?.no != null) ...{
          'worker_type': _workerType,
          'worker_no': _worker!.no,
        },
      },
      'header': {
        'bill_kind': _billKind,
        if (_isEdit) 'manual_bill_no': int.tryParse(_manualNo.text.trim()),
        if (_isEdit) 'date': _date.text.trim(),
        'ref_no': _refNo.text.trim(),
        'permanent_cust': _permanent,
        'urgent': _urgent,
        // التاريخ والوقت نصاً في مقدمة ملاحظة المستعجل — لا حقول لهما
        // The date and time as text at the head of the urgent note — no columns exist.
        'giving_note': _givingNotePayload(),
        'measurements_by': _measurementsBy.text.trim(),
        'details': _details.text.trim(),
      },
      'models': [
        for (final m in _models) ...[
          {
            if (m.serverSeqNo != null) 'seq_no': m.serverSeqNo,
            'shape_style_no': m.family ?? 1,
            if (m.beneficiary.trim().isNotEmpty)
              'beneficiary': m.beneficiary.trim(),
            if (m.notes.trim().isNotEmpty) 'notes': m.notes.trim(),
            'gabzor_hand': m.gabzorHand,
            'deferred': m.deferred,
            'measurements': m.toMeasurementsJson(),
            'specs': m.specs.toJson(),
            'pieces': [for (final p in m.pieces) p.toJson()],
          },
        ],
      ],
      'finance': {
        'paid': _paidValue,
        'cust_known': _custKnown,
        'credit_account': _creditAccount ?? 41210001,
        // حساب العربون يُرسل دائماً مهما كانت حالة الدفع — صفر العربون لا يعني إهمال
        // الحساب المختار (طلب المستخدم الحرفي 2026-11-30).
        // The deposit account is always sent regardless of payment state — a zero
        // deposit does not discard the chosen account (literal request 2026-11-30).
        'cash_account':
            _depositAccount ?? _reference?.defaultCashAccount ?? 12110001,
        'transfer_no': _voucherNo.text.trim(),
        if (!_isEdit) ...{
          'transfer_through': _transferThrough.text.trim(),
          'discount': _headerDiscountValue,
          'discount_rate': double.tryParse(_discountRate.text.trim()) ?? 0,
          'line_discount': _lineDiscountValue,
          'cur_no': _curNo,
          'cur_price': double.tryParse(_curPrice.text.trim()) ?? 1,
          'cur_no1': _curNo1,
          'cur_price1': double.tryParse(_curPrice1.text.trim()) ?? 1,
          'select1': _select1,
        },
      },
    };
  }

  Map<String, dynamic> _buildFinancialPayload() => {
    'expected_revision': _editSnapshot?.revision ?? '',
    'header': {
      'bill_kind': _billKind,
      'ref_no': _refNo.text.trim(),
      'details': _details.text.trim(),
      'permanent_cust': _permanent,
      'urgent': _urgent,
      'giving_note': _givingNotePayload(),
      'measurements_by': _measurementsBy.text.trim(),
    },
    'customer': {'phone': _phoneCtl.text.trim()},
    'finance': {
      'paid': _paidValue,
      'cust_known': _custKnown,
      'transfer_no': _voucherNo.text.trim(),
      'acc_no1': _creditAccount ?? 41210001,
      // حساب العربون يبقى جزءاً من بيانات الفاتورة حتى عندما يكون المبلغ صفراً.
      // Keep the selected deposit account on the bill even when the amount is zero.
      'acc_no2': _depositAccount ?? _reference?.defaultCashAccount ?? 12110001,
    },
    'piece_prices': [
      for (final model in _models)
        for (final piece in model.pieces)
          if (piece.serverSeqNo1 != null)
            {'seq_no1': piece.serverSeqNo1, 'price': piece.price},
    ],
  };

  /// تسمية مقياس للرسائل: «الطول (L1)» / a measure's message label.
  String _measureLabel(String key) {
    final upper = key.toUpperCase();
    final label = _reference?.labelFor(upper) ?? upper;

    return '$label ($upper)';
  }

  String? _validationError() {
    if (_isEdit && _editSnapshot == null) {
      return 'لم تُحمّل بيانات الفاتورة بعد';
    }
    if (_isReadOnly) {
      return 'هذه الفاتورة متاحة للقراءة فقط';
    }

    // الموقوفة تُحفظ دون إلزام الحقول التشغيلية / stopped bills skip operational required fields.
    if (_isStopped) return null;

    if (!_contentLocked &&
        _customer == null &&
        (_newCustomerName == null || _newCustomerName!.trim().isEmpty)) {
      return 'اختر عميلاً أو أنشئ عميلاً جديداً';
    }

    if (!_contentLocked &&
        _models.isEmpty &&
        (!_isEdit || _editSnapshot!.models.isNotEmpty)) {
      return 'أضف موديلاً واحداً على الأقل من زر «موديل جديد»';
    }

    if (!_contentLocked && _workerType != null && _worker?.no == null) {
      return 'اختر العامل المرتبط من جاري العاملين';
    }

    final phone = _phoneCtl.text.trim();
    if (phone.isNotEmpty &&
        !RegExp(r'^(77|78|73|71|70)\d{7}$').hasMatch(phone)) {
      return 'رقم الهاتف يجب أن يتكون من 9 أرقام ويبدأ بـ 77 أو 78 أو 73 أو 71 أو 70';
    }

    if (_isEdit) {
      if (int.tryParse(_manualNo.text.trim()) == null) {
        return 'الرقم اليدوي مطلوب';
      }
      if (DateTime.tryParse(_date.text.trim()) == null) {
        return 'تاريخ الفاتورة مطلوب';
      }
    }

    for (var i = 0; i < _models.length; i++) {
      final m = _models[i];
      final label = 'موديل ${_modelSeqPreview(i)}';

      if (!_contentLocked && m.family == null) {
        return '$label: اختر نوع الموديل';
      }

      if (!_contentLocked) {
        // الحفظ النهائي للفاتورة يفرض الحقول الإلزامية كاملة على كل موديل —
        // «تأجيل الطلبات» يريح حفظ الموديل والقماش فقط ولا يمتد لحفظ الفاتورة
        // (طلب المستخدم الحرفي).
        // The bill's final save enforces the full mandatory fields on every model —
        // "postpone orders" relaxes saving the model and the fabric only, never the
        // bill itself (literal request).
        final measureError = m.measurementsError(_measureLabel);
        if (measureError != null) return '$label: $measureError';

        final missing = m.specs.missingRequired();
        if (missing.isNotEmpty) {
          return '$label: المواصفات الإلزامية الناقصة: ${missing.join('، ')}';
        }
      }

      final original =
          _isEdit
              ? _editSnapshot?.models
                  .where((model) => model.seqNo == m.serverSeqNo)
                  .firstOrNull
              : null;
      // الحفظ النهائي للفاتورة يفرض قماشاً مسعّراً لكل موديل — «تأجيل الطلبات»
      // لا يعفي منه (طلب المستخدم الحرفي).
      // The bill's final save requires a priced fabric for every model — "postpone
      // orders" never exempts it (literal request).
      if (!_contentLocked &&
          m.pieces.isEmpty &&
          (!_isEdit ||
              m.serverSeqNo == null ||
              original?.pieces.isNotEmpty == true)) {
        return '$label: أضف قطعة واحدة على الأقل';
      }
      for (var j = 0; j < m.pieces.length; j++) {
        if (m.pieces[j].price <= 0) {
          return '$label: سعر القطعة ${j + 1} يجب أن يكون أكبر من صفر';
        }
      }
    }

    if (_paidValue < 0) return 'العربون لا يمكن أن يكون سالباً';

    if (_paidValue > 0 && _depositAccount == null) {
      return 'حساب العربون مطلوب عند وجود عربون';
    }

    // بلا عربون وبلا «عميل معروف» وبلا ربط عامل يُسمح بالحفظ — الفاتورة تُحفظ
    // معلقة (BILLS_KINDS=4) بدل المنع (طلب المستخدم الحرفي).
    // Saving with no deposit, no known customer and no worker link is allowed — the
    // bill saves suspended (BILLS_KINDS=4) instead of being blocked (literal).

    if (_gross > 0 && _lineDiscountValue + _headerDiscountValue > _gross) {
      return 'الخصم أكبر من إجمالي الأقمشة';
    }
    // موعد الاستلام غير إجباري حتى مع الاستعجال (طلب المستخدم الحرفي)
    // The delivery date-time is never mandatory, even with urgency (literal).
    return null;
  }

  Future<void> _save() async {
    if (_saving || _checkingStatus) return;

    // بعد خطأ شبكة غامض يمنع إعادة الحفظ حتى تعود نقطة الحالة بجواب قاطع
    // After an ambiguous network error, resending is blocked until the status check answers.
    if (!_isEdit && _ambiguousSave) {
      await _verifySaveStatus();
      return;
    }

    final error = _validationError();

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
      return;
    }

    // واجهة التعديل تعرض ملخصاً تفصيلياً، وواجهة الإنشاء تعرض نافذة تأكيد الحفظ
    // قبل أي كتابة (طلب المستخدم الحرفي).
    // The edit screen shows its detailed summary; the creation screen shows a save
    // confirmation window before any write (literal request).
    if (_isEdit) {
      if (!await _confirmEditSummary()) return;
    } else if (!await _confirmCreateSave()) {
      return;
    }

    var acquiredSaveLock = false;
    if (!_isEdit && widget.onSaveRequested != null) {
      acquiredSaveLock = widget.onSaveRequested!();
      if (!acquiredSaveLock) return;
    }

    setState(() => _saving = true);

    try {
      final repo = ref.read(tailoringCreateRepositoryProvider);
      if (_isEdit) {
        final key = widget.billKey!;
        final snapshot =
            _contentLocked
                ? await repo.patchBillFinancial(
                  key.billNo,
                  key.year,
                  _buildFinancialPayload(),
                  cancelToken: _cancel,
                )
                : await repo.updateBillFull(
                  key.billNo,
                  key.year,
                  _buildPayload(),
                  cancelToken: _cancel,
                );
        if (!mounted) return;
        setState(() {
          _applyEditSnapshot(snapshot);
          _saving = false;
        });
        ref.invalidate(cuttingBillDetailProvider(key));
        ref.invalidate(cuttingBillsListProvider);
        ref.invalidate(tailoringEditBillsListProvider);
        await _showEditSuccess(snapshot);
        return;
      }

      // تحديث تقدير الأرقام لهذه النافذة قبل الحفظ للعرض فقط؛ الخادم/زناد Oracle
      // وحدهما يحددان الرقم الفعلي، ولا تدخل هذه المعاينة في حمولة الحفظ.
      // Refresh this window's number preview before saving for display only; the server/
      // Oracle trigger alone determines the real number, and this preview is not payload.
      try {
        final latestNumbers = await repo.fetchNextNumbers(cancelToken: _cancel);
        if (!mounted) return;
        setState(() => _numbers = latestNumbers);
      } on TailoringCreateException {
        // جلب تقدير العرض اختياري ولا يمنع الحفظ / Preview fetch is optional; do not block saving.
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) return;
        // تجاهل فشل تقدير العرض، مع الاستمرار بالحفظ / Ignore preview errors and continue saving.
      }

      final result = await repo.saveBill(
        _buildPayload(),
        clientRequestId: _clientRequestId,
        cancelToken: _cancel,
      );
      if (!mounted) return;
      setState(() => _ambiguousSave = false);
      await _showSuccess(result);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (!_isEdit && e.isAmbiguousNetworkError) {
          _ambiguousSave = true;
        }
      });
      if (_isEdit && e.statusCode == 409) {
        final refresh = await showDialog<bool>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: const Text('تعذّر حفظ التعديل'),
                content: Text(e.displayMessage),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('إغلاق'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text('تحديث البيانات'),
                  ),
                ],
              ),
        );
        if (refresh == true && mounted) {
          setState(() => _error = null);
          await _bootstrap();
        }
        return;
      }
      _toast(e.displayMessage, error: true);
    } on DioException catch (e) {
      if (!mounted) return;
      if (CancelToken.isCancel(e)) {
        setState(() => _saving = false);
        return;
      }
      setState(() {
        _saving = false;
        if (!_isEdit) _ambiguousSave = true;
      });
      _toast(
        'انقطع الاتصال أثناء الحفظ — قد تكون الفاتورة محفوظة. اضغط على «حفظ الفاتورة» للتحقق والمتابعة.',
        error: true,
      );
    } finally {
      if (acquiredSaveLock) widget.onSaveFinished?.call();
    }
  }

  /// التحقق القاطع من حالة الحفظ بعد انقطاع الشبكة عبر نقطة الحالة في الخادم.
  /// Authoritative save-status check after a network drop via the server status endpoint.
  Future<void> _verifySaveStatus({bool proceedIfNotSaved = false}) async {
    if (_checkingStatus || _saving) return;
    setState(() => _checkingStatus = true);

    try {
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final status = await repo.checkBillSaveStatus(
        _clientRequestId,
        cancelToken: _cancel,
      );
      if (!mounted) return;

      if (status.committed && status.result != null) {
        setState(() {
          _checkingStatus = false;
          _ambiguousSave = false;
        });
        await _showSuccess(status.result!);
        return;
      }

      setState(() {
        _checkingStatus = false;
        _ambiguousSave = false;
      });
      if (proceedIfNotSaved) {
        await _save();
        return;
      }
      _toast(
        'تأكّد عدم حفظ الفاتورة بعد — يمكنك الضغط على «حفظ الفاتورة» الآن بأمان.',
      );
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() => _checkingStatus = false);
      _toast(e.displayMessage, error: true);
    } on DioException catch (e) {
      if (!mounted) return;
      if (CancelToken.isCancel(e)) {
        setState(() => _checkingStatus = false);
        return;
      }
      setState(() => _checkingStatus = false);
      _toast(
        'تعذّر التحقق من حالة الحفظ حالياً — تحقّق من الاتصال ثم أعد المحاولة.',
        error: true,
      );
    }
  }

  /// نافذة تأكيد الحفظ لواجهة الإنشاء — ملخص الفاتورة قبل الكتابة.
  /// The creation screen's save-confirmation window — a bill summary before writing.
  Future<bool> _confirmCreateSave() async {
    final lines = [
      'الإجمالي: ${tailoringNumber(_total)}',
      'الموديلات: ${_models.length} · القطع: $_piecesCount',
      'العربون: ${tailoringNumber(_paidValue)}',
      'المتبقي: ${tailoringNumber(_remaining.abs())}${_remaining < 0 ? ' (رصيد مقدم)' : ''}',
      if (_paidValue == 0 && !_custKnown && _workerType == null)
        'سيتم حفظ الفاتورة بحالة معلقة',
    ];

    return await showDialog<bool>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: const Text('تأكيد حفظ الفاتورة'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(line),
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('مراجعة'),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    icon: const Icon(Icons.save_rounded, size: 16),
                    label: const Text('حفظ الفاتورة'),
                  ),
                ],
              ),
        ) ??
        false;
  }

  /// ملخص ما سيُحفظ: الإضافات والحذف والتعديلات قبل أي طلب كتابة.
  /// Pre-write summary of additions, removals and edits before any save request.
  Future<bool> _confirmEditSummary() async {
    final snapshot = _editSnapshot!;
    final oldModels = {for (final model in snapshot.models) model.seqNo: model};
    final currentModels = {
      for (final model in _models)
        if (model.serverSeqNo != null) model.serverSeqNo!: model,
    };
    final addedModels =
        _models.where((model) => model.serverSeqNo == null).length;
    final removedModels =
        oldModels.keys.where((seq) => !currentModels.containsKey(seq)).length;
    var changedModels = 0;
    for (final entry in currentModels.entries) {
      final old = oldModels[entry.key];
      final model = entry.value;
      if (old == null ||
          old.family != model.family ||
          old.beneficiary != model.beneficiary ||
          old.notes != model.notes ||
          old.gabzorHand != model.gabzorHand ||
          jsonEncode(old.measurements) !=
              jsonEncode(model.toMeasurementsJson()) ||
          old.specs.buttonType != model.specs.buttonType ||
          old.specs.buttonNo != model.specs.buttonNo ||
          old.specs.hegaziType != model.specs.hegaziType ||
          old.specs.tipperType != model.specs.tipperType) {
        changedModels++;
      }
    }
    final oldPieces = {
      for (final model in snapshot.models)
        for (final piece in model.pieces) piece.seqNo1: piece,
    };
    final currentPieces = {
      for (final model in _models)
        for (final piece in model.pieces)
          if (piece.serverSeqNo1 != null) piece.serverSeqNo1!: piece,
    };
    final addedPieces = _models.fold<int>(
      0,
      (sum, model) =>
          sum +
          model.pieces.where((piece) => piece.serverSeqNo1 == null).length,
    );
    final removedPieces =
        oldPieces.keys.where((seq) => !currentPieces.containsKey(seq)).length;
    var changedPieces = 0;
    for (final entry in currentPieces.entries) {
      final old = oldPieces[entry.key];
      final piece = entry.value;
      if (old == null ||
          old.price != piece.price ||
          old.sanfNo != piece.sanfNo ||
          old.sanfDno != piece.sanfDno ||
          old.clothName != piece.clothName ||
          old.clothType != piece.clothType ||
          old.fromStore != piece.fromStore ||
          old.gabzorHand != piece.gabzorHand ||
          old.tatryzIn != piece.tatryzIn ||
          old.habnaDuabl != piece.habnaDuabl) {
        changedPieces++;
      }
    }
    final finance = _buildFinancialPayload()['finance'] as Map<String, dynamic>;
    final financeChanged =
        finance['paid'] != snapshot.finance.paid ||
        finance['cust_known'] != snapshot.header.custKnown ||
        finance['acc_no1'] != snapshot.finance.accNo1 ||
        finance['acc_no2'] != snapshot.finance.accNo2 ||
        finance['transfer_no'] != snapshot.finance.transferNo ||
        changedPieces > 0;
    final lines = [
      if (!_contentLocked)
        'الموديلات: مضاف $addedModels · محذوف $removedModels · معدّل $changedModels',
      if (!_contentLocked)
        'الأقمشة: مضاف $addedPieces · محذوف $removedPieces · معدّل $changedPieces',
      'الحقول المالية: ${financeChanged ? 'توجد تغييرات' : 'لا توجد تغييرات'}',
      'الإجمالي المحسوب: ${tailoringNumber(_total)}',
    ];
    return await showDialog<bool>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: const Text('ملخص التعديل قبل الحفظ'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(line),
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('مراجعة'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text('حفظ'),
                  ),
                ],
              ),
        ) ??
        false;
  }

  /// هل يملك المستخدم صلاحية طباعة سندات التفصيل؟
  /// May the user print tailoring bills?
  bool _canThermalPrint() {
    final auth = ref.read(authNotifierProvider);
    return auth.can(Perm.tailoringPrint) || auth.isAdmin;
  }

  /// بيانات سند الكاشير من حالة النموذج الحالية + أرقام الفاتورة المحفوظة.
  /// The cashier receipt data from the current form state + the saved bill numbers.
  ThermalReceiptData _thermalReceiptData({
    required int billNo,
    required int year,
    int? manualBillNo,
    required double total,
  }) {
    final letterhead = ReportLetterheadInfo.fromConfig(
      ref.read(appConfigNotifierProvider).config,
    );
    final typedManual = int.tryParse(_manualNo.text.trim());
    return ThermalReceiptData.fromDraft(
      letterhead: letterhead,
      billNo: billNo,
      year: year,
      manualBillNo: manualBillNo ?? typedManual,
      billKind: _billKind,
      customerName: (_customer?.custName ?? _newCustomerName ?? '').trim(),
      models: _models,
      modelLabel: (model) => _familyLabel(model.family),
      total: total,
      employeeName: ref.read(authNotifierProvider).user?.displayName,
    );
  }

  /// طباعة سند الكاشير من نافذة النجاح — لا تغلق النافذة، والفشل يظهر برسالة فقط.
  /// Print the cashier receipt from the success window — never closes the window;
  /// failure only shows a message.
  Future<void> _printSuccessThermal(
    ThermalPaperSize size, {
    required int billNo,
    required int year,
    int? manualBillNo,
    required double total,
  }) async {
    try {
      final data = _thermalReceiptData(
        billNo: billNo,
        year: year,
        manualBillNo: manualBillNo,
        total: total,
      );
      await printCuttingBillThermalReceipt(data: data, size: size);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّرت الطباعة — تحقّق من إعدادات الطابعة')),
      );
    }
  }

  Future<void> _showEditSuccess(TailoringEditSnapshot snapshot) async {
    final auth = ref.read(authNotifierProvider);
    final canView = auth.can(Perm.tailoringView) || auth.isAdmin;
    final canEntry = auth.can(Perm.journalView) || auth.isAdmin;
    final canPrint = _canThermalPrint();
    final action = await showTailoringCenteredDialog<_SuccessAction>(
      context: context,
      title: 'تم حفظ التعديلات بنجاح',
      icon: Icons.check_circle_rounded,
      iconColor: AppColors.success,
      bottomBar: Builder(
        builder:
            (dialogContext) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        canEntry && snapshot.identity.entryNo != null
                            ? () => Navigator.of(
                              dialogContext,
                            ).pop(_SuccessAction.entry)
                            : null,
                    icon: const Icon(Icons.receipt_long_rounded, size: 17),
                    label: const Text(
                      'عرض القيد',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        () => Navigator.of(dialogContext).pop(
                          canView ? _SuccessAction.bill : _SuccessAction.done,
                        ),
                    icon: Icon(
                      canView ? Icons.visibility_rounded : Icons.done_rounded,
                      size: 17,
                    ),
                    label: Text(
                      canView ? 'عرض الفاتورة' : 'تم',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ],
                ),
                if (canPrint) ...[
                  const SizedBox(height: 8),
                  _SuccessThermalPrintBar(
                    onPrint:
                        (size) => _printSuccessThermal(
                          size,
                          billNo: snapshot.identity.billNo,
                          year: snapshot.identity.year,
                          manualBillNo: snapshot.identity.manualBillNo,
                          total: snapshot.finance.total,
                        ),
                  ),
                ],
              ],
            ),
      ),
      builder:
          (_) => _SuccessBody(
            showManualNumber: false,
            result: TailoringCreateResult(
              billNo: snapshot.identity.billNo,
              year: snapshot.identity.year,
              manualBillNo: snapshot.identity.manualBillNo,
              ohid: snapshot.identity.ohid,
              entryNo: snapshot.identity.entryNo,
              total: snapshot.finance.total,
              paid: snapshot.finance.paid,
              remaining: snapshot.finance.remaining,
              piecesCount: snapshot.piecesCount,
              customerCreated: false,
            ),
          ),
    );
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (action == _SuccessAction.bill && canView) {
      navigator.pop();
      navigator.push(
        MaterialPageRoute(
          builder:
              (_) => CuttingBillViewScreen(
                billKey: CuttingBillKey(
                  billNo: snapshot.identity.billNo,
                  year: snapshot.identity.year,
                ),
              ),
        ),
      );
      return;
    }
    if (action == _SuccessAction.entry &&
        canEntry &&
        snapshot.identity.entryNo != null) {
      navigator.pop();
      navigator.push(
        MaterialPageRoute(
          builder:
              (_) => EntryViewScreen(
                entryKey: (
                  status: EntryStatus.posted,
                  entryNo: snapshot.identity.entryNo!,
                ),
              ),
        ),
      );
      return;
    }
    navigator.pop();
  }

  Future<void> _showSuccess(TailoringCreateResult result) async {
    final auth = ref.read(authNotifierProvider);
    final canView = auth.can(Perm.tailoringView) || auth.isAdmin;
    final canEntry = auth.can(Perm.journalView) || auth.isAdmin;
    final canPrint = _canThermalPrint();
    final entryNo = result.entryNo;

    final action = await showTailoringCenteredDialog<_SuccessAction>(
      context: context,
      title:
          result.duplicate
              ? 'هذه الفاتورة محفوظة مسبقاً برقم ${result.manualBillNo ?? result.billNo}'
              : 'تم إنشاء الفاتورة بنجاح',
      icon: Icons.check_circle_rounded,
      iconColor: AppColors.success,
      // زرا «عرض القيد» و«عرض الفاتورة» جنباً إلى جنب في الشريط السفلي
      // The "view entry" and "view bill" buttons side by side in the bottom bar.
      bottomBar: Builder(
        builder:
            (dialogContext) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        canEntry && entryNo != null
                            ? () => Navigator.of(
                              dialogContext,
                            ).pop(_SuccessAction.entry)
                            : null,
                    icon: Icon(Icons.receipt_long_rounded, size: 17),
                    label: Text('عرض القيد', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        () => Navigator.of(dialogContext).pop(
                          canView ? _SuccessAction.bill : _SuccessAction.done,
                        ),
                    icon: Icon(
                      canView ? Icons.visibility_rounded : Icons.done_rounded,
                      size: 17,
                    ),
                    label: Text(
                      canView ? 'عرض الفاتورة' : 'تم',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ],
                ),
                if (canPrint) ...[
                  const SizedBox(height: 8),
                  _SuccessThermalPrintBar(
                    onPrint:
                        (size) => _printSuccessThermal(
                          size,
                          billNo: result.billNo,
                          year: result.year,
                          manualBillNo: result.manualBillNo,
                          total: result.total,
                        ),
                  ),
                ],
              ],
            ),
      ),
      builder: (_) => _SuccessBody(result: result),
    );

    if (!mounted) return;

    final navigator = Navigator.of(context);

    // المضيف المتعدد: النافذة المستضافة لا تُغلق المسار بل جلستها في المضيف؛
    // شاشة العرض تُدفع فوق المضيف قبل إغلاق الجلسة لتبقى مرئية بعد الخروج.
    // The multi-window host: a hosted window closes its session, not the route; the
    // view screen is pushed above the host before the session closes so it stays visible.
    if (widget.onSessionFinished != null) {
      final finish = widget.onSessionFinished!;
      if (action == _SuccessAction.bill && canView) {
        navigator.push(
          MaterialPageRoute(
            builder:
                (_) => CuttingBillViewScreen(
                  billKey: CuttingBillKey(
                    billNo: result.billNo,
                    year: result.year,
                  ),
                ),
          ),
        );
        finish();
        return;
      }
      if (action == _SuccessAction.entry && canEntry && entryNo != null) {
        navigator.push(
          MaterialPageRoute(
            builder:
                (_) => EntryViewScreen(
                  entryKey: (status: EntryStatus.posted, entryNo: entryNo),
                ),
          ),
        );
        finish();
        return;
      }
      finish();
      return;
    }

    if (action == _SuccessAction.bill && canView) {
      navigator.pop();
      navigator.push(
        MaterialPageRoute(
          builder:
              (_) => CuttingBillViewScreen(
                billKey: CuttingBillKey(
                  billNo: result.billNo,
                  year: result.year,
                ),
              ),
        ),
      );
      return;
    }

    if (action == _SuccessAction.entry && canEntry && entryNo != null) {
      navigator.pop();
      navigator.push(
        MaterialPageRoute(
          builder:
              (_) => EntryViewScreen(
                entryKey: (status: EntryStatus.posted, entryNo: entryNo),
              ),
        ),
      );
      return;
    }

    navigator.pop(result.billNo);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // البناء — بيانات الطلب أولاً ثم العميل ثم الموديلات ثم المال
  // The build — order data first, then customer, models, money.
  // ─────────────────────────────────────────────────────────────────────────

  /// واجهة كثيفة الحقول: لا تتضخم نصوصها بنمط الخط الكبير فتنقسم إلى أسطر وتُقصّ
  /// A dense form: its texts never inflate with the large-font mode and wrap or clip.
  @override
  Widget build(BuildContext context) {
    // يبقى المرجع المشترك حياً طوال وجود نوافذ المضيف، بينما تجلب كل نافذة أرقامها وحدها.
    // Keep the shared reference alive while host windows exist; each window fetches its own numbers.
    if (widget.isHosted) ref.watch(tailoringCreateReferenceProvider);
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.0,
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    if (_error != null && _reference == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: AppColors.error,
                size: 44,
              ),
              SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
                ),
              ),
              SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() => _error = null);
                  _bootstrap();
                },
                icon: Icon(Icons.refresh_rounded, size: 18),
                label: Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      // المضيف المتعدد يملك حارس الرجوع نفسه — النافذة المستضافة لا تعترض المسار
      // حتى لا يتداخل الحارسان على نفس المسار.
      // The multi-window host owns the back guard — a hosted window must not fight
      // over the same route's pop disposition.
      canPop: widget.isHosted || !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _dirty && !widget.isHosted) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(),
        body:
            _reference == null
                ? const Center(child: CircularProgressIndicator())
                // مجموعة تنقل مرتبة: Tab يسير على ترتيب الحقول الصريح نفسه
                // An ordered traversal group: Tab follows the same explicit field order.
                : FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // if (_isEdit) ...[
                        //   _buildCapabilityBanner(),
                        //   SizedBox(height: 12),
                        // ],
                        _buildHeaderCard(),
                        SizedBox(height: 12),
                        _buildCustomerCard(),
                        SizedBox(height: 12),
                        _buildModelsSection(),
                        SizedBox(height: 12),
                        _buildFabricsSection(),
                        SizedBox(height: 12),
                        _buildFinanceCard(),
                      ],
                    ),
                  ),
                ),
        bottomNavigationBar: _buildSummaryBar(),
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('تغييرات غير محفوظة'),
            content: const Text('هل تريد الخروج دون حفظ التعديلات؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('متابعة التعديل'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('خروج'),
              ),
            ],
          ),
    );
    if (leave != true || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  // Widget _buildCapabilityBanner() {
  //   final snapshot = _editSnapshot;
  //   if (snapshot == null) return const SizedBox.shrink();
  //   final full = !_serverLocksContent && !_financialOnly;
  //   final color = full ? AppColors.success : AppColors.info;
  //   final reason = snapshot.capability.reasons
  //       .map(
  //         (value) =>
  //             value == 'cutting_handover_reached'
  //                 ? 'وصلت الفاتورة إلى «تسليم للقص»'
  //                 : value,
  //       )
  //       .join('، ');

  //   return Container(
  //     padding: const EdgeInsets.all(12),
  //     decoration: BoxDecoration(
  //       color: color.withValues(alpha: 0.08),
  //       borderRadius: BorderRadius.circular(10),
  //       border: Border.all(color: color.withValues(alpha: 0.35)),
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         Text(
  //           full
  //               ? 'تعديل كامل — قبل «تسليم للقص»'
  //               : 'تعديل مالي وآمن — المحتوى مقفل',
  //           style: TextStyle(
  //             fontSize: 13,
  //             fontWeight: FontWeight.bold,
  //             color: color,
  //           ),
  //         ),
  //         if (reason.isNotEmpty) ...[
  //           const SizedBox(height: 4),
  //           Text(
  //             reason,
  //             style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
  //           ),
  //         ],
  //         if (_isEdit && !_serverLocksContent) ...[
  //           const SizedBox(height: 8),
  //           Align(
  //             alignment: AlignmentDirectional.centerStart,
  //             child: OutlinedButton.icon(
  //               onPressed:
  //                   () => setState(() => _financialOnly = !_financialOnly),
  //               icon: Icon(
  //                 _financialOnly
  //                     ? Icons.lock_open_rounded
  //                     : Icons.lock_outline_rounded,
  //                 size: 16,
  //               ),
  //               label: Text(
  //                 _financialOnly ? 'العودة للتعديل الكامل' : 'تعديل مالي فقط',
  //                 style: const TextStyle(fontSize: 11.5),
  //               ),
  //             ),
  //           ),
  //         ],
  //       ],
  //     ),
  //   );
  // }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      scrolledUnderElevation: 2,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: _confirmExit,
      ),
      actions: [
        if (!_isReadOnly && !widget.approvalMode)
          PopupMenuButton<int>(
            tooltip: 'فئة الفاتورة',
            onSelected:
                (kind) => setState(() {
                  _billKind = kind;
                  _markDirty();
                }),
            itemBuilder:
                (context) =>
                    _billKind == 3
                        ? [_billKindItem(3, 'ملغية')]
                        : [
                          _billKindItem(1, 'عادية'),
                          _billKindItem(2, 'موقفة'),
                          if (_isEdit) _billKindItem(3, 'ملغية'),
                          _billKindItem(4, 'معلقة'),
                        ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.category_outlined,
                    size: 22,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _billKindLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 20),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
      ],
      titleSpacing: 0,
      title: Row(
        children: [
          Icon(
            widget.approvalMode
                ? Icons.fact_check_outlined
                : _isEdit
                ? Icons.edit_note_rounded
                : Icons.add_circle_outline_rounded,
            color: _isEdit ? AppColors.info : AppColors.success,
            size: 21,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      widget.approvalMode
                          ? 'مراجعة واعتماد فاتورة'
                          : _isEdit
                          ? 'تعديل فاتورة تفصيل'
                          : 'إضافة فاتورة تفصيل',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (_isEdit) ...[
                      _lockedChip(
                        'يدوي ${_manualNo.text.trim().isEmpty ? '—' : _manualNo.text.trim()}',
                      ),
                      _lockedChip(
                        'طلب ${_editSnapshot?.identity.ohid?.toString() ?? '—'}',
                      ),
                      _lockedChip(
                        '${_editSnapshot?.identity.billNo}/${_editSnapshot?.identity.year}',
                      ),
                    ],
                  ],
                ),
                Text(
                  widget.approvalMode
                      ? 'راجع التفاصيل وعدّلها ثم اعتمد القطع'
                      : _isEdit
                      ? (_contentLocked
                          ? 'تعديل مالي وآمن — المحتوى مقفل بعد «تسليم للقص»'
                          : 'تعديل كامل — قبل «تسليم للقص»')
                      : (_numbers == null
                          ? 'جارٍ تجهيز الأرقام…'
                          : 'فاتورة ${_numbers!.billNo ?? '—'} · دفتر ${_numbers!.manualBillNo ?? '—'} · طلب ${_numbers!.ohidPreview ?? '—'}'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<int> _billKindItem(int value, String label) =>
      PopupMenuItem<int>(
        value: value,
        child: Row(
          children: [
            if (_billKind == value) const Icon(Icons.check, size: 22),
            if (_billKind == value) const SizedBox(width: 11),
            Text('$value - $label'),
          ],
        ),
      );

  // ── قسم بيانات الطلب — الأول / the order-data section — first ──

  Widget _buildHeaderCard() {
    return TailoringSectionCard(
      title: 'بيانات الطلب',
      icon: Icons.receipt_long_rounded,
      accent: AppColors.accent,
      // الفئة والنوع بجانب عنوان القسم في نفس الصف (طلب المستخدم الحرفي)
      // The kind and type beside the section title on the same row (literal request).
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // _lockedChip('الفئة: $_billKindLabel'),
          // SizedBox(width: 6),
          _lockedChip('النوع: آجل'),
          SizedBox(width: 5),
          if (_isEdit) ...[
            _lockedChip(_date.text.trim().isEmpty ? '—' : _date.text.trim()),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الثلاثة معاً في صف واحد: المرجع + زبون مميز + مستعجل
          // All three on one row: reference + permanent + urgent.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 2,
                child: _ordered(
                  10,
                  TextField(
                    controller: _refNo,
                    focusNode: _focusOf('refNo'),
                    textInputAction: TextInputAction.next,
                    onEditingComplete: () => _chainComplete('refNo'),
                    // كيبورد أرقام لحقل رقم المرجع (طلب المستخدم الحرفي)
                    // A numeric keyboard for the reference number (literal request).
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9\p{P}\p{S}]', unicode: true),
                      ),
                    ],
                    maxLength: 20,
                    style: TextStyle(fontSize: 12),
                    decoration: _inputDecoration('رقم المرجع'),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _chipToggle(
                  label: 'زبون مميز',
                  value: _permanent,
                  onChanged: (v) => setState(() => _permanent = v),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _chipToggle(
                  label: 'مستعجل',
                  value: _urgent,
                  onChanged: (v) => setState(() => _urgent = v),
                ),
              ),
            ],
          ),
          if (_urgent) ...[
            SizedBox(height: 8),
            // حقول المستعجل الثلاثة في سطر واحد: الموعد + الساعة (منتقي وقت) + الملاحظة
            // The three urgent fields on one line: date + time picker + note.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 5,
                  // حقل واحد يجمع التاريخ والوقت (طلب المستخدم الحرفي)
                  // One field merging the date and the time (the user's literal request).
                  child: OutlinedButton.icon(
                    onPressed: _pickGivingDate,
                    icon: Icon(Icons.event_available_rounded, size: 14),
                    label: Text(
                      _givingStamp() ?? 'موعد الاستلام',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  flex: 7,
                  child: _ordered(
                    15,
                    TextField(
                      controller: _givingNote,
                      focusNode: _focusOf('givingNote'),
                      textInputAction: TextInputAction.next,
                      onEditingComplete: () => _chainComplete('givingNote'),
                      maxLength: 72,
                      style: TextStyle(fontSize: 12),
                      decoration: _inputDecoration('ملاحظة الاستعجال'),
                    ),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 8),
          // البيان و«اخذ المقاسات» بجانب بعضهما في نفس السطر — «اخذ المقاسات»
          // يُكتب في SALES_BILL.VOUCHER_NO بقيمة افتراضية «محمد السريحي»
          // (طلب المستخدم الحرفي 2026-11-22).
          // The narration and "taken measurements" side by side — the latter writes
          // SALES_BILL.VOUCHER_NO with the default «محمد السريحي» (literal request).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: _ordered(
                  20,
                  TextField(
                    controller: _details,
                    focusNode: _focusOf('details'),
                    textInputAction: TextInputAction.next,
                    onEditingComplete: () => _chainComplete('details'),
                    maxLength: 180,
                    style: TextStyle(fontSize: 13),
                    decoration: _inputDecoration(
                      'عليكم فاتورة تفصيل آجلة رقم …',
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: _ordered(
                  25,
                  TextField(
                    controller: _measurementsBy,
                    focusNode: _focusOf('measurementsBy'),
                    textInputAction: TextInputAction.next,
                    // Enter/Tab/التالي بعد «اخذ المقاسات» يفتح نافذة اختيار العميل
                    // (طلب المستخدم الحرفي).
                    // Enter/Tab/Next after "taken measurements" opens the customer
                    // picker (literal request).
                    onEditingComplete: _openCustomerFromMeasurements,
                    maxLength: 20,
                    style: TextStyle(fontSize: 13),
                    decoration: _inputDecoration('اخذ المقاسات'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// منتقي موعد الاستلام: تاريخ ثم وقت، والنتيجة حقل واحد
  /// The delivery-date picker: a date then a time, producing a single field.
  Future<void> _pickGivingDate() async {
    final now = DateTime.now();
    final base = _givingAt ?? now.add(const Duration(days: 0));

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'موعد الاستلام — التاريخ',
      cancelText: 'إلغاء',
      confirmText: 'الوقت',
    );

    if (!mounted || pickedDate == null) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      helpText: 'موعد الاستلام — الوقت',
      cancelText: 'إلغاء',
      confirmText: 'اعتماد',
    );

    if (!mounted || pickedTime == null) return;

    setState(
      () =>
          _givingAt = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          ),
    );

    // بعد اعتماد التاريخ والوقت ينتقل التركيز تلقائياً إلى ملاحظة الاستعجال
    // (طلب المستخدم الحرفي).
    // After adopting the date and time, focus moves automatically to the urgent
    // note (literal request).
    if (mounted) {
      FocusScope.of(context).unfocus();
      _focusOf('givingNote').requestFocus();
    }
  }

  /// نص تاريخ ووقت الاستلام أو null / the merged date-time text, or null.
  String? _givingStamp() {
    final at = _givingAt;

    if (at == null) return null;

    final day = at.day.toString().padLeft(2, '0');
    final month = at.month.toString().padLeft(2, '0');
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');

    return '$day/$month/${at.year} $hour:$minute';
  }

  /// ملاحظة المستعجل كاملة: التاريخ والوقت نصاً في المقدمة ثم الملاحظة
  /// The complete urgent note: the date-time text first, then the note.
  String? _givingNotePayload() {
    final parts = <String>[
      if (_givingStamp() != null) _givingStamp()!,
      if (_givingNote.text.trim().isNotEmpty) _givingNote.text.trim(),
    ];

    return parts.isEmpty ? null : parts.join(' - ');
  }

  Widget _lockedChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
      ),
    );
  }

  // ── قسم العميل — الثاني / the customer section — second ──

  Widget _buildCustomerCard() {
    final hasCustomer = _customer != null || _newCustomerName != null;

    return TailoringSectionCard(
      title: 'العميل',
      icon: Icons.person_rounded,
      accent: AppColors.accent,
      // الزراران صغيران بجانب عنوان القسم في نفس الصف (طلب المستخدم الحرفي)
      // The two small buttons beside the section title on the same row (literal request).
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: _contentLocked ? null : _openNewCustomer,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('عميل جديد', style: TextStyle(fontSize: 11)),
          ),
          SizedBox(width: 6),
          FilledButton(
            onPressed: _contentLocked ? null : _openCustomerPicker,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('اختيار', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_workerType != null) ...[
            InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: _contentLocked ? null : _openWorkerPicker,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.badge_rounded, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'العامل المرتبط: ${_worker?.label ?? 'اختر عاملاً'}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down_rounded),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (!hasCustomer)
            Text(
              'اختر عميلاً موجداً، أو أنشئ عميلاً جديداً من الزرين أعلاه',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            )
          else ...[
            // الصف الأول: اسم العميل (يلتف كاملاً) | رقم العميل (قابل للنقر لكشف الحساب)
            // — كل خلية Text.rich واحد فلا تنكسر التسمية عن القيمة مهما ضاق السطر.
            // Row one: the name (wraps fully) | the clickable number — each cell is one
            // flowing Text.rich so the label never separates from its value.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text: 'اسم العميل: ',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        TextSpan(
                          text: _customer?.label ?? _newCustomerName ?? '—',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child:
                      _customer != null
                          ? InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: _openCustomerStatement,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                      text: 'رقم العميل: ',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '${_customer!.custNo}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                    const WidgetSpan(child: SizedBox(width: 4)),
                                    WidgetSpan(
                                      child: Icon(
                                        Icons.receipt_long_rounded,
                                        size: 14,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          : Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(
                                  text: 'رقم العميل: ',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                TextSpan(
                                  text: '_',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                ),
              ],
            ),
            // الصف الثاني: الهاتف (قابل للتعديل) | الرصيد المالي — خليتا Text.rich/حقل
            // بفليكس متوازن مع محتواهما فلا تنكسر التسميات.
            // Row two: the editable phone | the balance — balanced flexes matching
            // content so the labels never break.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 4,
                  child: Row(
                    children: [
                      Text(
                        'الهاتف: ',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Expanded(
                        child: _ordered(
                          30,
                          TextField(
                            controller: _phoneCtl,
                            focusNode: _focusOf('phone'),
                            textInputAction: TextInputAction.next,
                            // Enter في الهاتف يفتح نافذة موديل جديد (طلب المستخدم الحرفي)
                            // Enter on the phone opens the new-model window (literal request).
                            onEditingComplete: _openModelFromPhone,
                            maxLength: 9,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: '—',
                              hintStyle: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                              counterText: '',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(color: AppColors.border),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text: 'الرصيد المالي: ',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        TextSpan(
                          text:
                              _customer?.accBalance == null
                                  ? '—'
                                  : _customer!.accBalance! > 0
                                  ? 'عليه ${_customer!.balanceLabel} '
                                  : '${_customer!.balanceLabel} ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color:
                                (_customer?.accBalance ?? 0) > 0
                                    ? AppColors.error
                                    : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_customer?.stopped ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'العميل موقوف — لا يمكن إصدار فاتورة له',
                  style: TextStyle(fontSize: 11.5, color: AppColors.error),
                ),
              ),
            if (_worker != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'ربط جاري العاملين: ${_worker!.label} — حساب ${_worker!.accNo}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.info,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ── قسم الموديلات — الجدول / the models section — the table ──

  Widget _buildModelsSection() {
    return TailoringSectionCard(
      title: 'الموديلات',
      icon: Icons.checkroom_rounded,
      accent: AppColors.accent,
      // الزراران صغيران بجانب عنوان القسم في نفس الصف (طلب المستخدم الحرفي)
      // The two small buttons beside the section title on the same row (literal request).
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: _contentLocked ? null : _openPreviousModels,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('مقاسات سابقة', style: TextStyle(fontSize: 11)),
          ),
          SizedBox(width: 6),
          FilledButton(
            onPressed: _contentLocked ? null : _addModel,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('موديل جديد', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
      child: _buildModelsTable(),
    );
  }

  /// جدول الموديلات: (رقم الموديل | نوع الموديل | المستفيد | فئة الخياط) مع تحديد
  /// وتعديل وحذف — كل النصوص كاملة بلا إخفاء.
  /// The models table: (number | type | beneficiary | tailor grade) with select, edit
  /// and delete — every text fully visible.
  Widget _buildModelsTable() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              _headerCell('التسلسل', flex: 2),
              _headerCell('نوع الموديل', flex: 2),
              _headerCell('المستفيد', flex: 4),
              _headerCell('فئة الخياط', flex: 2),
              SizedBox(width: 92),
            ],
          ),
        ),
        for (var i = 0; i < _models.length; i++)
          // النقر على الصف يحدد الموديل فيصير جدول أقمشته هو المعروض
          // Tapping the row selects the model, switching the fabrics table to it.
          InkWell(
            onTap: () => setState(() => _selectedModel = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color:
                    i == _selectedModel
                        ? AppColors.primary.withValues(alpha: .36)
                        : Colors.white,
                border: Border(
                  left: BorderSide(color: AppColors.border),
                  right: BorderSide(color: AppColors.border),
                  bottom: BorderSide(color: AppColors.border),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _dataCell('${_modelSeqPreview(i)}', flex: 2),
                  _dataCell(_familyLabel(_models[i].family), flex: 2),
                  _dataCell(
                    _models[i].beneficiary.trim().isEmpty
                        ? 'العميل'
                        : _models[i].beneficiary,
                    flex: 4,
                  ),
                  _dataCell(_models[i].tailorGrade, flex: 2),
                  SizedBox(
                    width: 92,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap:
                              _contentLocked
                                  ? null
                                  : () => _openModelEditor(index: i),
                          child: Icon(
                            Icons.edit_rounded,
                            size: 16,
                            color:
                                i == _selectedModel
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                          ),
                        ),
                        SizedBox(width: 7),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap:
                              _contentLocked ? null : () => _duplicateModel(i),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: AppColors.accent,
                          ),
                        ),
                        SizedBox(width: 7),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: _contentLocked ? null : () => _removeModel(i),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        // لا موديل عند فتح الشاشة — يُنشئه المستخدم بنفسه (طلب المستخدم الحرفي)
        // No model on open — the user creates it (the user's literal request).
        if (_models.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(9),
              ),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'لا موديلات بعد — أنشئ الموديل من زر «موديل جديد» أو اجلبه من «مقاسات سابقة»',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ),
      ],
    );
  }

  Widget _headerCell(String label, {int flex = 1}) {
    // رأس ثابت لا يتكسر إلى صفوف: النص يتقلص ليتسع بدل الالتفاف
    // A fixed header that never breaks into rows: the label shrinks to fit.
    return Expanded(
      flex: flex,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _dataCell(String text, {int flex = 1}) {
    return Expanded(
      flex: flex,
      // سطر واحد دائمًا: النص يتقلص ليتسع بدل الالتفاف إلى سطرين
      // Always one line: the text shrinks to fit instead of wrapping to two lines.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          text,
          style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  String _familyLabel(int? family) {
    for (final f in _reference?.families ?? const []) {
      if (f.value == family) return f.label2;
    }
    return 'موديل $family';
  }

  /// قسم أقمشة الموديل المختار — رقم الموديل في العنوان وزر الإضافة الصغير في نفس الصف.
  /// The selected-model fabrics section — the model number in the title and the small add
  /// button on the same row.
  Widget _buildFabricsSection() {
    final model = _model;

    if (model == null) {
      return TailoringSectionCard(
        title: 'الأقمشة',
        icon: Icons.palette_rounded,
        accent: AppColors.accent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'لا موديل بعد — أنشئ موديلاً أولاً لتُضاف أقمشته هنا',
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
        ),
      );
    }

    return TailoringSectionCard(
      // عنوان القسم يحمل رقم الموديل المختار بدل النص العام (طلب المستخدم الحرفي)
      // The section title carries the selected model's number instead of the generic text.
      title:
          'أقمشة الموديل ${_modelSeqPreview(_selectedModel)} '
          '(${model.pieces.length} قطعة)',
      icon: Icons.palette_rounded,
      accent: AppColors.accent,
      trailing: FilledButton(
        onPressed: _contentLocked ? null : () => _addPiece(model),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('إضافة قماش', style: TextStyle(fontSize: 11)),
      ),
      child: _buildFabricsTable(model),
    );
  }

  /// جدول أقمشة الموديل المختار — تسع أعمدة كاملة بلا تمرير جانبي.
  /// The selected model's fabrics table — nine full columns, no horizontal scrolling.
  Widget _buildFabricsTable(TailoringModelDraft model) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // شريط الرأس سطر واحد ثابت: التسع أعمدة بـ FittedBox مع فواصل عمودية
        // The single-line fixed header: nine FittedBox columns with vertical dividers.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              _headerCell('رقم القماش', flex: 3),
              _colDivider(),
              _headerCell('اسم القماش ', flex: 6),
              _colDivider(),
              _headerCell('العرض', flex: 2),
              _colDivider(),
              // _headerCell('اللون', flex: 3),
              // _colDivider(),
              // model.specs.hinsh1 != null ? _headerCell('دبل هنش', flex: 2) : SizedBox.shrink(),
              // _colDivider(),
              _headerCell('ياردة', flex: 2),
              _colDivider(),
              _headerCell('هنش', flex: 2),
              _colDivider(),
              // _headerCell('شرخ', flex: 2),
              // _colDivider(),
              _headerCell('سعر البيع', flex: 3),
              SizedBox(width: 60),
            ],
          ),
        ),
        if (model.pieces.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(9),
              ),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'لا قماش بعد — أضف قطعة واحدة على الأقل للحفظ، أو فعّل «تأجيل الطلبات» للموديل',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          )
        else
          for (var i = 0; i < model.pieces.length; i++) _fabricRow(model, i),
      ],
    );
  }

  /// فاصل عمودي رفيع بين أعمدة الجدول / a thin vertical divider between columns.
  Widget _colDivider() {
    return Container(
      width: 1,
      height: 16,
      color: AppColors.border,
      margin: const EdgeInsets.symmetric(horizontal: 2),
    );
  }

  /// خلية بيانات مُقيَّدة بـ FittedBox: النص كامل يتقلص ليضمن السطر الواحد بلا إخفاء.
  /// A data cell constrained by FittedBox: the full text scales to guarantee the
  /// single line, never hidden.
  Widget _fabricCell(String text, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppColors.border, width: 0.5)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            text,
            style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  /// صف قماش بسطر واحد: التسع أعمدة كلها ظاهرة بالتساوي مع زر التعديل والحذف.
  /// A single-line fabric row: all nine columns evenly visible with edit/delete.
  Widget _fabricRow(TailoringModelDraft model, int index) {
    final piece = model.pieces[index];
    final priceCtrl = _piecePriceController(piece);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _fabricCell('${piece.sanfDno}', flex: 3),
          _fabricCell(piece.clothName, flex: 6),
          _fabricCell(piece.clothType, flex: 2),
          // _fabricCell(piece.colorText ?? '—', flex: 3),
          // piece.hinsh1 != null ? _fabricCell(tailoringNumber(piece.hinsh1, decimals: 1), flex: 2) : SizedBox.shrink(),
          _fabricCell(tailoringNumber(piece.yards, decimals: 2), flex: 2),
          _fabricCell(tailoringNumber(piece.hinsh, decimals: 1), flex: 2),
          Expanded(
            flex: 3,
            child: _ordered(
              32 + index * 0.01,
              TextField(
                controller: priceCtrl,
                // سعر القطعة محطة في سلسلة التنقل بين الحقول / the piece price is a chain stop.
                focusNode: _piecePriceFocus.putIfAbsent(
                  piece.localId,
                  FocusNode.new,
                ),
                textInputAction: TextInputAction.next,
                onEditingComplete:
                    () => _focusNextNode(
                      _piecePriceFocus[piece.localId] ?? _focusOf('paid'),
                    ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,7}(\.\d{0,2})?$'),
                  ),
                ],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 5,
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                ),
                onChanged: (v) {
                  final p = double.tryParse(v.trim()) ?? 0;
                  setState(() {
                    model.pieces[index] = model.pieces[index].copyWith(
                      price: p,
                    );
                    _markDirty();
                    _syncTotalDisplay();
                  });
                },
              ),
            ),
          ),
          SizedBox(
            width: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: _contentLocked ? null : () => _editPiece(model, index),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 5),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap:
                      _contentLocked
                          ? null
                          : () => _duplicatePiece(model, index),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 14,
                    color: AppColors.accent,
                  ),
                ),
                SizedBox(width: 5),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap:
                      _contentLocked ? null : () => _removePiece(model, index),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 14,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  final Map<int, TextEditingController> _piecePriceControllers = {};

  TextEditingController _piecePriceController(TailoringPieceDraft piece) {
    return _piecePriceControllers.putIfAbsent(
      piece.localId,
      () => TextEditingController(text: tailoringNumberText(piece.price)),
    );
  }

  /// حذف قطعة بعد التأكيد وتحرير متحكماتها وتركيزها.
  /// Remove a piece after confirmation and dispose its controllers and focus node.
  Future<void> _removePiece(
    TailoringModelDraft model,
    int index, {
    bool confirm = true,
  }) async {
    if (_contentLocked || index < 0 || index >= model.pieces.length) return;
    if (confirm) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('حذف القماش'),
              content: const Text(
                'سيُحذف القماش عند حفظ الفاتورة. هل تريد المتابعة؟',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('حذف'),
                ),
              ],
            ),
      );
      if (confirmed != true || !mounted) return;
    }
    final piece = model.pieces[index];
    setState(() {
      model.pieces.removeAt(index);
      _piecePriceFocus.remove(piece.localId)?.dispose();
      _piecePriceControllers.remove(piece.localId)?.dispose();
      _markDirty();
      _syncTotalDisplay();
    });
  }

  /// نافذة تعديل قماش — الأعلام والسعر ورقم الطلب الفرعي (OHDID)، مع تغيير القماش
  /// في مكانه أثناء التعديل الكامل فقط، والحذف متاح منها.
  /// The fabric edit window — flags, price and sub-order number (OHDID), with in-place
  /// fabric replacement in full-edit mode only, and delete.
  Future<void> _editPiece(TailoringModelDraft model, int index) async {
    if (_contentLocked) return;
    final piece = model.pieces[index];
    final editKey = GlobalKey<_FabricEditBodyState>();
    final ohdidText =
        _ohdidText(pieceOrder: _pieceOrderInBill(model, index)) ??
        piece.ohdidPreview?.toString();

    final updated = await showTailoringCenteredDialog<TailoringPieceDraft>(
      context: context,
      title: 'تعديل القماش — ${piece.clothName}',
      icon: Icons.edit_rounded,
      maxWidth: 480,
      bottomBar: SizedBox(
        width: double.infinity,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder:
                        (dialogContext) => AlertDialog(
                          title: const Text('حذف القماش'),
                          content: const Text(
                            'سيُحذف القماش عند حفظ الفاتورة. هل تريد المتابعة؟',
                          ),
                          actions: [
                            TextButton(
                              onPressed:
                                  () => Navigator.of(dialogContext).pop(false),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              onPressed:
                                  () => Navigator.of(dialogContext).pop(true),
                              child: const Text('حذف'),
                            ),
                          ],
                        ),
                  );
                  if (confirmed != true || !mounted) return;
                  Navigator.of(context).pop();
                  await _removePiece(model, index, confirm: false);
                },
                icon: Icon(Icons.delete_outline_rounded, size: 17),
                label: Text('حذف القماش'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                ),
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                // تُعاد القطعة بعدّل قيمها الحقيقية لا نسختها الأصلية
                // The piece returns with its real edited values, not the original copy.
                onPressed:
                    () => Navigator.of(
                      context,
                    ).pop(editKey.currentState?.edited() ?? piece),
                icon: Icon(Icons.check_rounded, size: 17),
                label: Text('حفظ التعديل'),
              ),
            ),
          ],
        ),
      ),
      builder:
          (_) => _FabricEditBody(
            key: editKey,
            piece: piece,
            // رقم الطلب الفرعي بصيغة ohid#تسلسل القماش كما في النظام القديم
            // The sub-order number in the legacy ohid#fabric-sequence format.
            ohdidText: ohdidText,
            // لا يظهر الزر إلا في تعديل فاتورة قائمة قبل مرحلة القص؛ الإنشاء لا يغيّر
            // قطعة محفوظة، والوضع المالي المقفل لا يعدّل هوية القماش.
            // Shown only while editing an existing bill before cutting; creation has no
            // stored piece to replace, and locked financial mode cannot change fabric identity.
            pickFabric:
                _isEdit
                    ? () => _pickFabric(
                      model,
                      step1Title: 'تغيير القماش الرئيسي',
                      backTitle: 'تغيير القماش الرئيسي',
                      confirmLabel: 'تغيير القماش',
                      ohdidText: ohdidText,
                    )
                    : null,
          ),
    );

    if (!mounted || updated == null) return;

    setState(() {
      model.pieces[index] = updated;
      _markDirty();
      _piecePriceControllers[piece.localId]?.text = tailoringNumberText(
        updated.price,
      );
      _syncTotalDisplay();
    });

    // بعد تعديل قماش (لا إضافة) ينتقل الإدخال إلى حقل العربون لا سعر البيع
    // (طلب المستخدم الحرفي).
    // After editing (not adding) a fabric, input moves to the deposit field, not the
    // price (literal request).
    FocusScope.of(context).unfocus();
    _focusOf('paid').requestFocus();
  }

  // ── قسم المال / the money section ──

  Widget _buildFinanceCard() {
    return TailoringSectionCard(
      title: 'المال',
      icon: Icons.payments_rounded,
      accent: AppColors.accent,
      // «عميل معروف» مربع صغير بجانب عنوان القسم في نفس الصف (طلب المستخدم الحرفي)
      // The known-customer checkbox beside the section title (literal request).
      trailing: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _custKnown = !_custKnown),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _custKnown
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 16,
                color: _custKnown ? AppColors.success : AppColors.textMuted,
              ),
              SizedBox(width: 5),
              Text(
                'عميل معروف',
                style: TextStyle(
                  fontSize: 11,
                  color: _custKnown ? AppColors.success : AppColors.textMuted,
                  fontWeight: _custKnown ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _statBox('الإجمالي', tailoringNumber(_total))),
              SizedBox(width: 8),
              Expanded(child: _statBox('القطع', '$_piecesCount')),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 50,
                child: Text(
                  'العربون',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                child: _ordered(
                  40,
                  TextField(
                    controller: _paid,
                    focusNode: _focusOf('paid'),
                    textInputAction: TextInputAction.next,
                    onEditingComplete: () => _chainComplete('paid'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d{0,7}(\.\d{0,2})?$'),
                      ),
                    ],
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    decoration: _inputDecoration('0'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _statBox(
                  _remaining < 0 ? 'رصيد مقدم' : 'المتبقي',
                  tailoringNumber(_remaining.abs()),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          // «حساب دائن | حساب العربون» في نفس السطر (طلب المستخدم الحرفي)
          // Credit account | deposit account on the same row (literal request).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('حساب دائن'),
                    _ordered(
                      50,
                      DropdownButtonFormField<int>(
                        value: _creditAccount,
                        isExpanded: true,
                        focusNode: _focusOf('creditAccount'),
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                        decoration: _inputDecoration(null),
                        items: [
                          for (final a
                              in _reference?.creditAccounts ?? const [])
                            DropdownMenuItem(
                              value: a.accNo,
                              child: Text(
                                a.label,
                                overflow: TextOverflow.visible,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _creditAccount = v),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              // حساب العربون: حقل قراءة يفتح نافذة وسطية قابلة للبحث بالصناديق والبنوك
              // The deposit account: a read-only field opening a centred searchable
              // window with the cash boxes and the bank/wallet accounts.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('حساب العربون'),
                    InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: _openDepositPicker,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _depositLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 20,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // اختيار حساب بنك (محافظ/صرافة) يُظهر رقم الحوالة البنكية
          // Picking a bank (wallet/exchange) account reveals the bank transfer number.
          if (_depositIsBank) ...[
            SizedBox(height: 8),
            _ordered(
              60,
              TextField(
                controller: _voucherNo,
                focusNode: _focusOf('voucherNo'),
                textInputAction: TextInputAction.next,
                onEditingComplete: () => _chainComplete('voucherNo'),
                maxLength: 15,
                style: TextStyle(fontSize: 13),
                decoration: _inputDecoration('رقم الحوالة البنكية'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String get _billKindLabel => switch (_billKind) {
    1 => '1-عادية',
    2 => '2-موقفة',
    3 => '3-ملغية',
    4 => '4-معلقة',
    _ => '—',
  };

  /// تسمية حساب العربون المختار / the selected deposit account's label.
  String get _depositLabel {
    final accounts = [
      ...?_reference?.cashAccounts,
      ...?_reference?.bankAccounts,
    ];
    for (final a in accounts) {
      if (a.accNo == _depositAccount) return a.label;
    }
    return _depositAccount == null ? '—' : 'حساب $_depositAccount';
  }

  /// نافذة اختيار حساب العربون — وسط الشاشة، قابلة للبحث، بالصناديق والبنوك معاً.
  /// The deposit-account picker — centred, searchable, with cash and bank groups.
  Future<void> _openDepositPicker() async {
    final picked = await showTailoringCenteredDialog<int>(
      context: context,
      title: 'اختيار حساب العربون',
      icon: Icons.account_balance_rounded,
      builder:
          (_) => _DepositAccountBody(
            cashAccounts: _reference?.cashAccounts ?? const [],
            bankAccounts: _reference?.bankAccounts ?? const [],
            current: _depositAccount,
          ),
    );

    if (!mounted || picked == null) return;

    setState(() => _depositAccount = picked);
  }

  Widget _statBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          Spacer(),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── شريط الملخص / the summary bar ──

  /// اعتماد الفاتورة بعد المراجعة: حفظ أي تعديل، ثم اختيار القطع وتأكيد الاعتماد.
  /// Approve after review: persist edits, then pick the pieces and confirm.
  Future<void> _approve() async {
    if (_saving) return;

    final ohid = widget.approvalOhid;

    if (ohid == null) {
      _toast('رقم الطلب غير متوفر للمراجعة', error: true);
      return;
    }

    if (_dirty) {
      final saved = await _persistBeforeApproval();
      if (!saved || !mounted) return;
    }

    final approved = await showApprovalPiecesDialog(
      context,
      ohid: ohid,
      billNo: widget.billKey?.billNo,
    );

    if (approved == true && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop(true);
    }
  }

  /// حفظ التعديلات قبل الاعتماد بلا نافذة نجاح — نجاح الاعتماد هو الإشعار.
  /// Save edits before approving without the success dialog — the approval is the signal.
  Future<bool> _persistBeforeApproval() async {
    final error = _validationError();

    if (error != null) {
      _toast(error, error: true);
      return false;
    }

    setState(() => _saving = true);

    try {
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final key = widget.billKey!;
      final snapshot =
          _contentLocked
              ? await repo.patchBillFinancial(
                key.billNo,
                key.year,
                _buildFinancialPayload(),
                cancelToken: _cancel,
              )
              : await repo.updateBillFull(
                key.billNo,
                key.year,
                _buildPayload(),
                cancelToken: _cancel,
              );

      if (!mounted) return false;

      setState(() {
        _applyEditSnapshot(snapshot);
        _setDirty(false);
        _saving = false;
      });
      ref.invalidate(cuttingBillDetailProvider(key));
      ref.invalidate(cuttingBillsListProvider);
      ref.invalidate(tailoringEditBillsListProvider);
      return true;
    } on TailoringCreateException catch (e) {
      if (!mounted) return false;
      setState(() => _saving = false);
      _toast(e.displayMessage, error: true);
      return false;
    } on DioException catch (e) {
      if (!mounted) return false;
      setState(() => _saving = false);
      if (!CancelToken.isCancel(e)) {
        _toast('تعذّر حفظ التعديلات قبل الاعتماد', error: true);
      }
      return false;
    } catch (_) {
      if (!mounted) return false;
      setState(() => _saving = false);
      _toast('تعذّر حفظ التعديلات قبل الاعتماد', error: true);
      return false;
    }
  }

  Widget _buildSummaryBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'الإجمالي ${tailoringNumber(_total)} · القطع $_piecesCount',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    _remaining < 0
                        ? 'رصيد مقدم ${tailoringNumber(_remaining.abs())}'
                        : 'المتبقي ${tailoringNumber(_remaining)}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (widget.approvalMode && !_canApprove)
                    Text(
                      'الفاتورة $_billKindLabel — غير قابلة للاعتماد',
                      style: TextStyle(fontSize: 10, color: AppColors.error),
                    ),
                ],
              ),
            ),
            SizedBox(width: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                if (widget.approvalMode)
                  PermissionGate(
                    code: Perm.prodApprovalApprove,
                    child: FilledButton.icon(
                      onPressed: _saving || !_canApprove ? null : _approve,
                      icon: const Icon(Icons.fact_check_outlined, size: 17),
                      label: const Text(
                        'اعتماد',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ),
                FilledButton.icon(
                  // آخر محطة في سلسلة التنقل — زر حفظ الفاتورة / the chain's last stop.
                  focusNode: _saveFocus,
                  onPressed:
                      (_saving || _checkingStatus || _isReadOnly)
                          ? null
                          : (_ambiguousSave && !_isEdit)
                          ? () => _verifySaveStatus(proceedIfNotSaved: true)
                          : _save,
                  icon:
                      (_saving || _checkingStatus)
                          ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Icon(Icons.save_rounded, size: 17),
                  label: Text(
                    _isReadOnly
                        ? 'قراءة فقط'
                        : _isEdit
                        ? (_contentLocked
                            ? 'حفظ التعديلات المالية والآمنة'
                            : 'حفظ التعديلات')
                        : _checkingStatus
                        ? 'جارٍ التحقق...'
                        : 'حفظ الفاتورة',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── عناصر مشتركة / shared builders ──

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: AppColors.textMuted,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String? hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppColors.primary),
      ),
    );
  }

  Widget _chipToggle({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color:
              value ? AppColors.success.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color:
                value
                    ? AppColors.success.withValues(alpha: 0.5)
                    : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              value
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 16,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: value ? AppColors.success : AppColors.textMuted,
                  fontWeight: value ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// نوافذ الإنشاء / the creation dialogs
// ═══════════════════════════════════════════════════════════════════════════

/// نتيجة نافذة العميل الجديد / the new-customer result.
class TailoringCustomerPick {
  final TailoringCustomerOption? customer;
  final bool isNew;
  final String? newName;
  final String? newPhone;

  const TailoringCustomerPick._({
    this.customer,
    required this.isNew,
    this.newName,
    this.newPhone,
  });

  factory TailoringCustomerPick.existing(TailoringCustomerOption customer) =>
      TailoringCustomerPick._(customer: customer, isNew: false);

  factory TailoringCustomerPick.newCustomer(String name, String? phone) =>
      TailoringCustomerPick._(isNew: true, newName: name, newPhone: phone);
}

/// جسم نافذة «عميل جديد» المنفصلة — الاسم ورقم الهاتف فقط.
/// [prefillName] يُحمَّل في خانه اسم العميل تلقائياً (اسم البحث عند الإنشاء من
/// نافذة اختيار العميل بلا نتائج).
/// The separate new-customer body — the name and the phone only.
/// [prefillName] loads into the name field automatically (the search text when
/// creating from a no-results picker search).
class _NewCustomerBody extends StatefulWidget {
  final String? prefillName;

  const _NewCustomerBody({this.prefillName});

  @override
  State<_NewCustomerBody> createState() => _NewCustomerBodyState();
}

class _NewCustomerBodyState extends State<_NewCustomerBody> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();

  /// سلسلة التنقل: الاسم ثم الهاتف ثم زر الإنشاء / name, phone, then the button.
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _saveFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // اسم العميل المعدّ من نافذة الاختيار يُحمَّل تلقائياً (طلب المستخدم الحرفي)
    // The name carried from the picker loads automatically (literal request).
    _name.text = widget.prefillName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _saveFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          focusNode: _nameFocus,
          textInputAction: TextInputAction.next,
          onEditingComplete: () => _phoneFocus.requestFocus(),
          maxLength: 150,
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: 'اسم العميل الجديد',
            labelStyle: TextStyle(fontSize: 12),
            counterText: '',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: 10),
        TextField(
          controller: _phone,
          focusNode: _phoneFocus,
          textInputAction: TextInputAction.next,
          onEditingComplete: () => _saveFocus.requestFocus(),
          maxLength: 15,
          keyboardType: TextInputType.phone,
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: 'رقم الهاتف',
            labelStyle: TextStyle(fontSize: 12),
            counterText: '',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: 12),
        FilledButton.icon(
          focusNode: _saveFocus,
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              showTailoringDialogMessage(context, 'اسم العميل مطلوب');
              return;
            }
            Navigator.of(
              context,
            ).pop(TailoringCustomerPick.newCustomer(name, _phone.text.trim()));
          },
          icon: Icon(Icons.check_rounded, size: 17),
          label: Text('إنشاء العميل'),
        ),
        SizedBox(height: 6),
        Text(
          'الاسم فريد في النظام — إذا وُجد عميل بنفس الاسم سيُرفض الحفظ مع عرض بياناته.',
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// جسم قائمة بحث العملاء — التفاصيل الكاملة لكل عميل بلا إخفاء، والهاتف دائماً
/// ظاهراً ضمن البطاقة، وعند عدم ظهور نتائج تظهر مساحة «إنشاء العميل»
/// (طلب المستخدم الحرفي).
/// The customer search list — every customer's full details, nothing hidden, the phone
/// always shown on the card, and when no results match a "create the customer" area
/// appears (literal request).
class _CustomerSearchListBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final ValueChanged<TailoringCustomerPick> onCustomerPicked;

  /// استدعاء عند النقر على «إنشاء العميل» بعد بحث بلا نتائج — يحمل نص البحث.
  /// Invoked when "create the customer" is tapped after an empty search — carries
  /// the typed text.
  final ValueChanged<String> onCreateRequested;

  const _CustomerSearchListBody({
    super.key,
    required this.repo,
    required this.cancelToken,
    required this.onCustomerPicked,
    required this.onCreateRequested,
  });

  @override
  State<_CustomerSearchListBody> createState() =>
      _CustomerSearchListBodyState();
}

class _CustomerSearchListBodyState extends State<_CustomerSearchListBody> {
  final TextEditingController _search = TextEditingController();
  final CancelToken _cancel = CancelToken();
  List<TailoringCustomerOption> _results = [];
  bool _loading = false;
  String? _error;
  int _searchVersion = 0;

  /// نص البحث الحالي — يقرؤه زر «عميل جديد» في الشريط العلوي.
  /// The current search text — read by the top bar's "new customer" button.
  String get currentQuery => _search.text.trim();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _run(''));
  }

  @override
  void dispose() {
    _cancel.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(String query) async {
    final version = ++_searchVersion;
    setState(() => _loading = true);

    try {
      final results = await widget.repo.searchCustomers(
        query,
        cancelToken: _cancel,
      );
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _results = results;
        _loading = false;
        _error = null;
      });
    } on TailoringCreateException catch (e) {
      // المستودع يحوّل مهلة/فشل الشبكة إلى استثناء إنشاء — بلا هذا المعالج يفلت
      // الاستثناء وينهار التطبيق عند فتح نافذة العملاء (المشكلة المرصودة).
      // The repository turns a timeout/network failure into a create exception —
      // without this handler it escaped and crashed the customer picker.
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _loading = false;
        _error = e.displayMessage;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e) || version != _searchVersion) {
        return;
      }
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) {
            if (_results.isNotEmpty) {
              FocusScope.of(context).nextFocus();
            }
          },
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'ابحث بالاسم أو الهاتف أو الرقم',
            hintStyle: TextStyle(fontSize: 12),
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
          ),
          onChanged: (v) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (!mounted) return;
              if (_search.text.trim() == v.trim()) _run(v.trim());
            });
          },
        ),
        SizedBox(height: 8),
        if (_error != null) ...[
          Text(
            _error!,
            style: TextStyle(fontSize: 12.5, color: AppColors.error),
          ),
          SizedBox(height: 8),
        ],
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_results.isEmpty) ...[
          Text(
            currentQuery.isEmpty
                ? 'لا عملاء — استخدم زر «عميل جديد» لإنشاء عميل'
                : 'لا نتائج مطابقة لـ «$currentQuery»',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          SizedBox(height: 8),
          // مساحة «إنشاء العميل» عند بحث بلا نتائج — النقر يفتح نموذج إنشاء عميل
          // ويحمل اسم البحث إلى خانه الاسم تلقائياً (طلب المستخدم الحرفي).
          // The "create the customer" area after an empty search — tapping opens the
          // new-customer form with the searched name loaded automatically (literal).
          if (currentQuery.isNotEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                Navigator.of(context).pop();
                widget.onCreateRequested(currentQuery);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_add_alt_rounded,
                      size: 17,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'إنشاء العميل «$currentQuery»',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ] else
          for (final c in _results)
            InkWell(
              onTap: () {
                Navigator.of(context).pop();
                widget.onCustomerPicked(TailoringCustomerPick.existing(c));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // التفاصيل الكاملة — كل بيانات العميل بلا إخفاء
                    // Full details — everything about the customer, nothing hidden.
                    Text(
                      c.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'رقم العميل: ${c.custNo}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                    // رقم هاتف العميل دائماً ظاهر ضمن بطاقة العميل (طلب المستخدم الحرفي)
                    // The customer's phone always shown on the card (literal request).
                    Text(
                      'الهاتف: ${c.tel1 ?? '—'}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (c.accBalance != null)
                      Text(
                        'الرصيد المالي: ${c.balanceLabel} ريال',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    if (c.stopped)
                      Text(
                        'موقوف — لا يمكن إصدار فاتورة له',
                        style: TextStyle(fontSize: 11, color: AppColors.error),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

/// جسم نافذة اختيار الهاتف / the phone-choice body.
class _PhonesListBody extends StatelessWidget {
  final List<String> phones;

  const _PhonesListBody({required this.phones});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'للعميل أكثر من رقم — اختر رقم هذه الفاتورة',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        SizedBox(height: 8),
        for (final phone in phones)
          ListTile(
            dense: true,
            leading: Icon(Icons.phone_rounded, size: 18),
            title: Text(phone, style: TextStyle(fontSize: 13)),
            onTap: () => Navigator.of(context).pop(phone),
          ),
      ],
    );
  }
}

/// جسم محرر الموديل — النوع وفئة الخياط والمقاسات والمواصفات، حقلان على الأقل بالسطر.
/// The model editor body — type, tailor grade, measurements and specs, at least two
/// fields per row.
/// حقل مواصفة بإكمال تلقائي قابل للكتابة والبحث — الكتابة تُفلتر الخيارات فوراً،
/// والاسم المعروض يحمل معرف النوع (PRODID) بجانبه كما طلب المستخدم.
/// A spec field with type-to-search autocomplete — typing filters the options
/// instantly, and each option displays its PRODID beside the name (user request).
class SpecAutocompleteField extends StatefulWidget {
  final List<TailoringSpecOption> options;
  final String? value;
  final ValueChanged<String?> onSelected;
  final bool required;

  /// عقد التركيز المشترك مع سلسلة تنقل النافذة / the shared chain focus node.
  final FocusNode focusNode;

  /// Enter يسلّم التركيز إلى الحقل التالي / Enter hands focus to the next field.
  final VoidCallback? onNext;

  /// خطأ الحقل الإلزامي (يُعرض بعد محاولة الحفظ) / the mandatory-field error.
  final String? errorText;

  const SpecAutocompleteField({
    super.key,
    required this.options,
    required this.value,
    required this.onSelected,
    required this.required,
    required this.focusNode,
    this.onNext,
    this.errorText,
  });

  @override
  State<SpecAutocompleteField> createState() => SpecAutocompleteFieldState();
}

class SpecAutocompleteFieldState extends State<SpecAutocompleteField> {
  late final TextEditingController _controller;
  String? _lastPushed;

  /// كتم الإثبات أثناء تعديل النص من داخل الإثبات نفسه — كل تخصيص للنص أو
  /// التحديد يُطلق إشعاراً جديداً، وبلا الكتم يدخل المستمع في تكرار لانهائي
  /// (Stack Overflow مرصود عند تحميل مقاس سابق).
  /// Suppress the commit while the commit itself edits the text — every text or
  /// selection assignment re-notifies, and unsuppressed the listener recurses to a
  /// stack overflow (observed loading a previous model).
  bool _suppressCommit = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _displayOf(widget.value));
    _lastPushed = widget.value;

    // إثبات فوري: كلما تطابق نص الحقل حرفياً مع خيار (قيمته أو معرّفه المعروض)
    // اعتُمدت القيمة فوراً — يمنع بقاء المواصفة فارغة عند اختيارها بزر انتر من
    // الاقتراحات ثم حفظ الموديل (طلب المستخدم الحرفي)، وإفراغ الحقل يُصفّر القيمة.
    // Live commit: whenever the field's text exactly matches an option (its value or
    // displayed id) the value is pushed at once — an Enter-picked suggestion can no
    // longer save as an empty spec (literal request); clearing the field clears it.
    _controller.addListener(_commitExactMatch);

    // إثبات النص المكتوب عند فقدان التركيز: كتابة الاسم كاملاً بلا اختيار من القائمة
    // كانت تُترك بلا اعتماد فتبدو الخانة ممتلئة والمواصفة فارغة فعلاً — إصلاح خطأ
    // «المواصفات الإلزامية الناقصة» رغم تعبئتها (طلب المستخدم الحرفي).
    // Commit the typed text on focus loss: typing a full name without picking from the
    // list used to leave the spec unset — the field looked filled while the value was
    // empty, the source of the "mandatory specs missing" error (literal request).
    widget.focusNode.addListener(_commitOnUnfocus);
  }

  @override
  void didUpdateWidget(covariant SpecAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);

    // مزامنة التغيير الخارجي (اقتراحات النوع أو تحميل مقاس سابق) مع النص المعروض —
    // مكتوماً وبلا إشعار للأب: الأب هو مصدر القيمة أصلاً فلا يحتاج إشعاراً، والإشعار
    // أثناء البناء يستدعي setState في طور البناء وينهار (المشكلة المرصودة عند اختيار
    // مقاس سابق).
    // Sync external changes (type suggestions or a loaded previous model) into the
    // displayed text — suppressed and without notifying the parent: the parent IS the
    // value's source so it needs no callback, and a push during build would call
    // setState mid-build and crash (observed when picking a previous model).
    if (widget.value != _lastPushed && !widget.focusNode.hasFocus) {
      _suppressCommit = true;
      _controller.text = _displayOf(widget.value);
      _suppressCommit = false;
      _lastPushed = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_commitExactMatch);
    widget.focusNode.removeListener(_commitOnUnfocus);
    _controller.dispose();
    super.dispose();
  }

  /// إثبات فوري للتطابق الحرفي بين نص الحقل وقيمة خيار — بلا انتظار فقدان التركيز.
  /// Live commit of an exact text/value match — no waiting for a focus loss.
  void _commitExactMatch() {
    // إشعار من عملية تخصيص داخل الإثبات نفسه — يُتجاهل فوراً
    // A notification from an assignment inside the commit itself — ignored at once.
    if (_suppressCommit) return;

    final t = _controller.text.trim();

    if (t.isEmpty) {
      if (_lastPushed != null && !widget.focusNode.hasFocus) _push(null);
      return;
    }

    for (final o in widget.options) {
      if (o.value == t || o.display == t) {
        if (_lastPushed != o.value) {
          // النص والتحدد يُخصصان مكتومين — النص المطابق أصلاً لا يُمس إطلاقاً
          // Text and selection are assigned suppressed; already-matching text is
          // never touched.
          _suppressCommit = true;
          if (_controller.text != o.display) {
            _controller.text = o.display;
          }
          if (o.display.length != _controller.selection.extentOffset) {
            _controller.selection = TextSelection.collapsed(
              offset: _controller.text.length,
            );
          }
          _suppressCommit = false;
          _push(o.value);
        }
        return;
      }
    }
  }

  /// عند فقدان التركيز: نص مطابق لخيار (قيمته أو معرّفه المعروض) يُعتمد، والنص
  /// غير المطابق يعود لآخر قيمة معتمدة كي لا تبدو الخانة ممتلئة وهي فارغة.
  /// On focus loss: text matching an option (its value or displayed id) is committed;
  /// unmatched text reverts to the last committed value so the field never looks
  /// filled while empty.
  void _commitOnUnfocus() {
    if (widget.focusNode.hasFocus) return;

    final t = _controller.text.trim();

    if (t.isEmpty) {
      if (_lastPushed != null) _push(null);
      return;
    }

    final exact = widget.options.where((o) => o.value == t || o.display == t);

    if (exact.isNotEmpty) {
      _controller.text = exact.first.display;
      _push(exact.first.value);
      return;
    }

    // النص غير المطابق يُرجع لآخر اختيار صحيح / unmatched text reverts to the last pick.
    _controller.text = _displayOf(_lastPushed);
  }

  String _displayOf(String? value) {
    if (value == null || value.isEmpty) return '';
    for (final o in widget.options) {
      if (o.value == value) return o.display;
    }
    return value;
  }

  void _push(String? value) {
    _lastPushed = value;
    widget.onSelected(value);
  }

  /// الخيارات المطابقة للنص الحالي / the options matching the current text.
  List<TailoringSpecOption> _filtered() {
    final q = _controller.text.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return widget.options
        .where((o) => o.display.toLowerCase().contains(q))
        .toList();
  }

  /// التنقل بين الخيارات بسهم أعلى/أسفل: الخيار التالي أو السابق يُعتمد فوراً
  /// (طلب المستخدم الحرفي: التنقل بين الخيارات بالأسهم أعلى وأسفل).
  /// Cycle the options with the up/down arrows, adopting the next/previous one
  /// immediately (the user's literal request).
  KeyEventResult _onArrowKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final down = key == LogicalKeyboardKey.arrowDown;
    final up = key == LogicalKeyboardKey.arrowUp;

    if (!down && !up) return KeyEventResult.ignored;

    final options = _filtered();

    if (options.isEmpty) return KeyEventResult.ignored;

    final current = options.indexWhere((o) => o.value == _lastPushed);
    var next =
        down
            ? (current < 0 ? 0 : current + 1)
            : (current <= 0 ? options.length - 1 : current - 1);

    if (next >= options.length) next = 0;
    if (next < 0) next = options.length - 1;

    final option = options[next];
    _controller.text = option.display;
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    _push(option.value);

    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<TailoringSpecOption>(
      textEditingController: _controller,
      focusNode: widget.focusNode,
      displayStringForOption: (o) => o.display,
      optionsBuilder: (TextEditingValue v) {
        final q = v.text.trim().toLowerCase();
        if (q.isEmpty) return widget.options;
        return widget.options.where((o) => o.display.toLowerCase().contains(q));
      },
      onSelected: (o) {
        _controller.text = o.display;
        _push(o.value);
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
        return Focus(
          // سلسلة الأسهم قبل اختصارات الإكمال التلقائي / arrows before the autocomplete keys.
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onArrowKey,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.next,
            // منع الانتقال الافتراضي قبل onSubmitted حتى لا يُتخطى حقل في السلسلة
            // Block the default traversal before onSubmitted so no field is skipped.
            onEditingComplete: () {},
            // النقر على حقل فيه قيمة يحدد محتواها كاملاً — الحذف يمسح الخيار كله
            // وتظهر كل الخيارات فوراً (طلب المستخدم الحرفي).
            // Tapping a filled field selects all of it — one delete clears the whole
            // option and every option shows at once (literal request).
            onTap: () {
              controller.selection = TextSelection(
                baseOffset: 0,
                extentOffset: controller.text.length,
              );
            },
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText:
                  widget.required ? 'اكتب للبحث…' : 'اكتب للبحث (اختياري)',
              hintStyle: TextStyle(fontSize: 11, color: AppColors.textMuted),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              errorText: widget.errorText,
              errorStyle: TextStyle(fontSize: 9.5, height: 1.1),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(color: AppColors.primary),
              ),
              suffixIcon:
                  controller.text.isEmpty
                      ? const Icon(
                        Icons.search_rounded,
                        size: 15,
                        color: AppColors.textMuted,
                      )
                      : null,
            ),
            onSubmitted: (text) {
              onSubmit();
              final t = text.trim();

              // كتابة الاسم كاملاً تختاره مباشرة (قيمته أو نصه المعروض بمعرفه)؛
              // النص غير المطابق يُرجع لآخر اختيار صحيح
              // Typing an exact name selects it (its value or its displayed id);
              // unmatched text reverts to the last pick.
              final exact =
                  widget.options
                      .where((o) => o.value == t || o.display == t)
                      .toList();

              if (t.isEmpty) {
                _push(null);
              } else if (exact.isNotEmpty) {
                _push(exact.first.value);
                controller.text = exact.first.display;
              } else {
                controller.text = _displayOf(_lastPushed);
              }

              // Enter = الحقل التالي في سلسلة النافذة / Enter = the next field in the chain.
              widget.onNext?.call();
            },
          ),
        );
      },
      optionsViewBuilder: (context, onOptionSelected, options) {
        return Align(
          alignment: Alignment.topRight,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(9),
            color: Colors.white,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190, maxWidth: 280),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final o = options.elementAt(index);
                  return InkWell(
                    onTap: () => onOptionSelected(o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        o.display,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// جسم نافذة اختيار حساب العربون — بحث + الصناديق النقدية والحسابات البنكية معاً
/// بتفاصيل كاملة بلا إخفاء.
/// The deposit-picker body — search plus the cash boxes and bank accounts with full
/// details, nothing hidden.
class _DepositAccountBody extends StatelessWidget {
  final List<TailoringAccountOption> cashAccounts;
  final List<TailoringAccountOption> bankAccounts;
  final int? current;

  const _DepositAccountBody({
    required this.cashAccounts,
    required this.bankAccounts,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    final queryCtrl = TextEditingController();

    return StatefulBuilder(
      builder: (context, setState) {
        final q = queryCtrl.text.trim().toLowerCase();
        final cash =
            cashAccounts
                .where((a) => q.isEmpty || a.label.toLowerCase().contains(q))
                .toList();
        final banks =
            bankAccounts
                .where((a) => q.isEmpty || a.label.toLowerCase().contains(q))
                .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: queryCtrl,
              autofocus: true,
              textInputAction: TextInputAction.next,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'ابحث باسم الصندوق أو الحساب البنكي',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            if (cash.isEmpty && banks.isEmpty)
              const Text(
                'لا حسابات مطابقة',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              )
            else ...[
              if (cash.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '— الصناديق النقدية —',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                for (final a in cash)
                  _accountTile(context, a, 'الصندوق النقدي'),
              ],
              if (banks.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: Text(
                    '— الحسابات البنكية والمحافظ —',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                for (final a in banks)
                  _accountTile(context, a, 'حساب بنكي / محفظة'),
              ],
            ],
          ],
        );
      },
    );
  }

  Widget _accountTile(
    BuildContext context,
    TailoringAccountOption a,
    String kind,
  ) {
    final selected = a.accNo == current;

    return InkWell(
      onTap: () => Navigator.of(context).pop(a.accNo),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.06) : null,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              a.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: selected ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            Text(
              'رقم الحساب: ${a.accNo} · $kind',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// نمط الزر الصغير في الشريط العلوي لنافذة الموديل / a small title-bar button style.
final ButtonStyle _smallTitleButtonStyle = OutlinedButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  minimumSize: Size.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  visualDensity: VisualDensity.compact,
);

/// شريط «حفظ الموديل» الثابت أسفل نافذة الموديل — يملك عقدة تركيزه الخاصة به
/// (تٌنشأ وتُحرّر مع النافذة) فيكون آخر محطة في سلسلة Enter/Tab.
/// The fixed "save model" bar under the model window — it owns its focus node (created
/// and disposed with the window) so it is the chain's last stop.
class _SaveModelBar extends StatefulWidget {
  final GlobalKey<_ModelEditorBodyState> editorKey;

  const _SaveModelBar({super.key, required this.editorKey});

  @override
  State<_SaveModelBar> createState() => _SaveModelBarState();
}

class _SaveModelBarState extends State<_SaveModelBar> {
  final FocusNode _focus = FocusNode();

  /// تركيز زر الحفظ — يُطلبه آخر حقل في النافذة / focus the save button.
  void focus() => _focus.requestFocus();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        focusNode: _focus,
        // إلغاء التركيز قبل الحفظ يُثبت أي نص مواصفة مكتوب بلا اختيار من القائمة،
        // كي لا يُرفض الموديل بمواصفات تبدو ممتلئة وهي فارغة (طلب المستخدم الحرفي).
        // Blurring before saving commits any typed-but-unpicked spec text so a model
        // is never rejected for specs that look filled but are empty (literal).
        onPressed: () {
          FocusManager.instance.primaryFocus?.unfocus();
          widget.editorKey.currentState?.submit();
        },
        icon: Icon(Icons.check_rounded, size: 17),
        label: Text('حفظ الموديل'),
      ),
    );
  }
}

class _ModelEditorBody extends StatefulWidget {
  final TailoringModelDraft model;
  final TailoringCreateReference reference;
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final int? custNo;

  /// علم «تأجيل الطلبات» — مشترك مع زر الشريط العلوي كي يعكس حالته.
  /// The "postpone orders" flag — shared with the title-bar button so it reflects it.
  final ValueNotifier<bool> deferred;

  /// زر «حفظ الموديل» — آخر محطة في سلسلة التنقل داخل النافذة.
  /// The "save model" button — the window chain's last stop.
  final VoidCallback onChainEnd;

  const _ModelEditorBody({
    super.key,
    required this.model,
    required this.reference,
    required this.repo,
    required this.cancelToken,
    required this.custNo,
    required this.deferred,
    required this.onChainEnd,
  });

  @override
  State<_ModelEditorBody> createState() => _ModelEditorBodyState();
}

class _ModelEditorBodyState extends State<_ModelEditorBody> {
  TailoringGradeOption? _grade;
  final Map<TailoringModelDraft, TextEditingController> _beneficiary = {};
  final Map<TailoringModelDraft, TextEditingController> _notes = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonsNum = {};

  /// عقد تركيز حقول النافذة — سلسلة Enter/Tab من أول حقل حتى زر الحفظ.
  /// The window fields' focus nodes — the Enter/Tab chain from the first field to save.
  final Map<String, FocusNode> _focus = {};

  /// إظهار أخطاء الحقول الإلزامية بعد محاولة الحفظ / reveal the mandatory-field errors.
  bool _showErrors = false;

  FocusNode _focusOf(String key) => _focus.putIfAbsent(key, () => FocusNode());

  /// تغليف حقل بترتيب تنقل صريح داخل النافذة / an explicit in-window traversal order.
  Widget _ordered(double order, Widget child) =>
      FocusTraversalOrder(order: NumericFocusOrder(order), child: child);

  /// ترتيب حقول المواصفات كما تُعرض / the spec fields in their visual order.
  static const _specOrder = [
    'button_type',
    'com_cabak_type',
    'neck_type',
    'pocket_or_without',
    'gabzor_type',
    'mobile_pocket',
  ];

  /// قيمة مواصفة بمعرفها / a spec value by its key.
  String? _specValue(String key) {
    switch (key) {
      case 'button_type':
        return _model.specs.buttonType;
      case 'com_cabak_type':
        return _model.specs.comCabakType;
      case 'neck_type':
        return _model.specs.neckType;
      case 'pocket_or_without':
        return _model.specs.pocketOrWithout;
      case 'gabzor_type':
        return _model.specs.gabzorType;
      case 'mobile_pocket':
        return _model.specs.mobilePocket;
      default:
        return null;
    }
  }

  /// سلسلة التنقل داخل النافذة بترتيبها المرئي: المستفيد ثم المقاسات ثم المواصفات ثم
  /// الملاحظة ثم زر حفظ الموديل.
  /// The window chain in visual order: beneficiary, measurements, specs, notes, then save.
  List<FocusNode> _chain() => [
    _focusOf('beneficiary'),
    for (final f in TailoringMeasurementsDraft.fields) _focusOf(f),
    for (final s in _specOrder) _focusOf(s),
    _focusOf('notes'),
  ];

  /// الانتقال من حقل إلى التالي — وآخر حقل يسلّم التركيز إلى زر الحفظ.
  /// Move to the next field — the last one hands focus to the save button.
  void _next(String key) {
    final chain = _chain();
    final index = chain.indexOf(_focusOf(key));

    if (index < 0) {
      widget.onChainEnd();
      return;
    }

    if (index + 1 < chain.length) {
      chain[index + 1].requestFocus();
      return;
    }

    widget.onChainEnd();
  }

  /// «تأجيل الطلبات»: تشغيله يسمح بحفظ الموديل بلا المقاسات والمواصفات الإلزامية،
  /// وحدود المقاسات تبقى فارسة على ما كُتب فقط.
  /// "Postpone orders": on, the model saves without the mandatory measurements and
  /// specs; the bounds still apply to whatever was typed.
  bool get _deferred => widget.deferred.value;

  void setDeferred(bool value) {
    widget.deferred.value = value;
    setState(() => _showErrors = false);
  }

  /// خطأ حقل مقياس: الإلزامي الناقص يُظهر بعد محاولة الحفظ، والخارج عن الحدود فوراً.
  /// A measure's error: a missing mandatory one shows after a save attempt, an
  /// out-of-bounds value immediately.
  String? _measureErrorText(String field) {
    final value = _model.measurements.valueOf(field);

    if (value == null) {
      final mandatory = field == 'l1' || field == 'l5';
      return mandatory && _showErrors ? 'مطلوب' : null;
    }

    return tailoringMeasureError(field, value);
  }

  /// خطأ حقل مواصفة إلزامية (يُظهر بعد محاولة الحفظ فقط).
  /// A mandatory spec's error — revealed only after a save attempt.
  String? _specErrorText(String key) {
    if (!_showErrors) return null;
    if (!TailoringSpecsDraft.requiredFields.containsKey(key)) return null;

    final value = _specValue(key)?.trim() ?? '';

    return value.isEmpty ? 'مطلوب' : null;
  }

  /// «حفظ الموديل»: التحقق من المقاسات الإلزامية وحدودها ومن المواصفات الإلزامية، ثم
  /// إغلاق النافذة باعتماد النسخة — ولا يُعتمد شيء عند الإغلاق بأي طريق آخر.
  /// "Save model": validate the mandatory measurements and their bounds and the mandatory
  /// specs, then close adopting the copy — any other close adopts nothing.
  void submit() {
    // الموديل المؤجَّل يتجاوز الإلزامي / a deferred model skips the mandatory checks.
    final measureError =
        _deferred
            ? _model.measurementsBoundsError(
              (key) => widget.reference.labelFor(key.toUpperCase()),
            )
            : _model.measurementsError(
              (key) => widget.reference.labelFor(key.toUpperCase()),
            );
    final missing =
        _deferred ? const <String>[] : _model.specs.missingRequired();

    if (measureError != null || missing.isNotEmpty) {
      setState(() => _showErrors = true);

      showTailoringDialogMessage(
        context,
        measureError ?? 'المواصفات الإلزامية الناقصة: ${missing.join('، ')}',
      );
      return;
    }

    _model.deferred = _deferred;
    Navigator.of(context).pop(true);
  }

  @override
  void initState() {
    super.initState();
    // لا تُعيَّن فئة افتراضية — تبقى فارغة حتى يختارها المستخدم صراحةً.
    // No default grade is assigned — it stays empty until explicitly chosen.
    final existingGrade =
        widget.model.specs.tipperType?.trim().isNotEmpty == true
            ? widget.model.specs.tipperType!.trim()
            : widget.model.tailorGrade.trim();
    if (existingGrade.isNotEmpty) {
      _grade =
          tailoringGrades
              .where(
                (g) => g.label == existingGrade || g.display == existingGrade,
              )
              .firstOrNull;
    }

    // حرف الفئة يُرسل مع المواصفات ليُخزَّن في TIPPER_TYPE كما في النظام القديم
    // The grade letter rides with the specs into TIPPER_TYPE, as the legacy does.
    // widget.model.specs.tipperType = _grade.label;

    // بلا تعبئة تلقائية للمواصفات — يملؤها المستخدم بنفسه (طلب المستخدم الحرفي)
    // No automatic spec fill — the user fills them himself (literal request).

    // فتح نافذة الموديل يوجه المؤشر تلقائياً إلى حقل «المستفيد» (طلب المستخدم الحرفي).
    // Opening the model window lands the caret in the beneficiary field automatically
    // (literal request).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusOf('beneficiary').requestFocus();
    });
  }

  /// «مقاسات سابقة» من داخل محرر الموديل — نافذة الاختيار ثم تحميل ما اختير في
  /// الموديل المفتوح نفسه. مع مستفيد مكتوب تُفتح النافذة والبحث محمّل باسمه
  /// حتى لو لم يوجد مستفيد بهذا الاسم، ولعميل جديد تُعرض مقاسات كل النظام.
  /// "Previous measurements" inside the model editor — the picker, then the pick loads
  /// into the open model itself. With a typed beneficiary the window opens with that
  /// name preloaded in the search even when no such beneficiary exists; for a new
  /// customer the whole system's measurements show.
  Future<void> openPreviousMeasurements() async {
    final beneficiary = _beneficiaryCtrl().text.trim();
    final byBeneficiary = beneficiary.isNotEmpty;
    final custNo = widget.custNo ?? 0;

    try {
      final repo = widget.repo;
      var initialPage = await repo.fetchPreviousModelsPage(
        custNo,
        beneficiary: byBeneficiary ? beneficiary : null,
        all: !byBeneficiary && custNo <= 0,
        page: 1,
        limit: 30,
        cancelToken: widget.cancelToken,
      );
      var models = initialPage.items;
      var initialAll = !byBeneficiary && custNo <= 0;

      if (!mounted) return;

      // بلا نتائج للمستفيد المكتوب (أو للعميل) تُفتح النافذة رغم ذلك والبحث
      // محمّل بالاسم — كي لا تُحجب المقاسات السابقة إطلاقاً (طلب المستخدم الحرفي).
      // No results for the typed beneficiary (or the customer): the window still opens
      // with the name preloaded in the search — previous measurements are never blocked
      // (literal request).
      String? initialSearch;
      if (models.isEmpty && byBeneficiary) {
        initialPage = await repo.fetchPreviousModelsPage(
          custNo,
          all: custNo <= 0,
          page: 1,
          limit: 30,
          cancelToken: widget.cancelToken,
        );
        if (!mounted) return;
        models = initialPage.items;
        initialAll = custNo <= 0;
        initialSearch = beneficiary;
      } else if (models.isEmpty && !byBeneficiary && custNo > 0) {
        showTailoringDialogMessage(context, 'لا مقاسات سابقة لهذا العميل');
        return;
      }

      final listKey = GlobalKey<_PreviousModelsBodyState>();

      final picked =
          await showTailoringCenteredDialog<TailoringPreviousModelRef>(
            context: context,
            title:
                byBeneficiary
                    ? 'المقاسات السابقة — $beneficiary'
                    : 'المقاسات السابقة',
            icon: Icons.history_rounded,
            maxWidth: 620,
            bottomBar: _PreviousModelsBottomBar(bodyKey: listKey),
            builder:
                (_) => _PreviousModelsBody(
                  key: listKey,
                  models: models,
                  repo: repo,
                  cancelToken: widget.cancelToken,
                  custNo: custNo,
                  initialSearch: initialSearch,
                  initialAll: initialAll,
                  initialHasMore: initialPage.hasMore,
                ),
          );

      if (!mounted || picked == null) return;

      final detail = await repo.fetchPreviousModel(
        picked.custNo ?? custNo,
        picked.billNo!,
        picked.year!,
        picked.seqNo!,
        cancelToken: widget.cancelToken,
      );

      if (!mounted) return;
      // الاسم المعروض في القائمة (المستفيد أو العميل) هو ما يظهر في حقل المستفيد
      // The name the list displayed (beneficiary or customer) is what the field gets.
      loadPrevious(detail, fallbackBeneficiary: picked.beneficiary);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      showTailoringDialogMessage(context, e.displayMessage);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      showTailoringDialogMessage(context, 'تعذّر جلب المقاسات السابقة');
    }
  }

  /// تحميل موديل سابق في الموديل المفتوح: النوع والفئة والمقاسات والمواصفات.
  /// [fallbackBeneficiary] يحمل الاسم المعروض في القائمة (اسم المستفيد أو العميل)
  /// كي يُحمَّل في الحقل حتى حين يعيد التفصيل المستفيد فارغاً.
  /// Loading a previous model into the open one: type, grade, measurements and specs.
  /// [fallbackBeneficiary] carries the name shown in the list (the beneficiary's or
  /// the customer's) so the field always loads it even when the detail returns a
  /// blank beneficiary.
  void loadPrevious(
    TailoringPreviousModelDetail d, {
    String? fallbackBeneficiary,
  }) {
    final typedNotes = _notesCtrl().text;

    _model.loadFromPrevious(d, widget.reference);

    // اسم المستفيد يُحمَّل من المقاس السابق المختار إلى حقل المستفيد دائماً —
    // من بيانات التفصيل، وإلا الاسم المعروض في القائمة نفسها (طلب المستخدم الحرفي).
    // The beneficiary's name always lands in the field from the picked model — from
    // the detail's data, else the very name the list displayed (literal request).
    _model.beneficiary = (d.beneficiary ?? fallbackBeneficiary ?? '').trim();
    if (typedNotes.trim().isNotEmpty) _model.notes = typedNotes;

    _beneficiaryCtrl().text = _model.beneficiary;
    _notesCtrl().text = _model.notes;

    final gradeLetter =
        _model.specs.tipperType ??
        tailoringFamilyGrade(_model.family, widget.reference);

    _grade =
        tailoringGrades.where((g) => g.label == gradeLetter).firstOrNull ??
        tailoringGrades.first;
    _model.tailorGrade = _grade?.display ?? '';
    _model.specs.tipperType = _grade?.label;

    setState(() => _showErrors = false);
  }

  TailoringModelDraft get _model => widget.model;

  @override
  void dispose() {
    for (final c in _beneficiary.values) {
      c.dispose();
    }
    for (final c in _notes.values) {
      c.dispose();
    }
    for (final c in _buttonsNum.values) {
      c.dispose();
    }
    for (final n in _focus.values) {
      n.dispose();
    }
    super.dispose();
  }

  TextEditingController _beneficiaryCtrl() => _beneficiary.putIfAbsent(
    _model,
    () => TextEditingController(text: _model.beneficiary),
  );

  TextEditingController _notesCtrl() => _notes.putIfAbsent(
    _model,
    () => TextEditingController(text: _model.notes),
  );

  Future<void> _openBeneficiaries() async {
    // عميل جديد بلا مستفيدين: تُعرض قائمة كل مستفيدي النظام (طلب المستخدم الحرفي)
    // A new customer has no beneficiaries: the whole system's list shows (literal).
    final custNo = widget.custNo ?? 0;

    final picked = await showTailoringCenteredDialog<String>(
      context: context,
      title: 'المستفيدون',
      icon: Icons.people_outline_rounded,
      builder:
          (_) => _BeneficiariesBody(
            repo: widget.repo,
            cancelToken: widget.cancelToken,
            custNo: custNo,
          ),
    );

    if (!mounted || picked == null) return;

    setState(() {
      _beneficiaryCtrl().text = picked;
      _model.beneficiary = picked;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // الصف الأول: نوع الموديل + فئة الخياط — حقلان في سطر واحد
        // Row one: the model type + the tailor grade — two fields on one row.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('نوع الموديل'),
                  _ordered(
                    5,
                    DropdownButtonFormField<int>(
                      value: _model.family,
                      isExpanded: true,
                      focusNode: _focusOf('family'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                      ),
                      decoration: _dec(),
                      items: [
                        for (final f in widget.reference.families)
                          DropdownMenuItem(
                            value: f.value,
                            child: Text(f.label2),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          // تغيير النوع لا يملأ المواصفات تلقائياً (طلب المستخدم الحرفي)
                          // Changing the type never auto-fills the specs (literal request).
                          _model.family = v;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('فئة الخياط'),
                  _ordered(
                    6,
                    DropdownButtonFormField<TailoringGradeOption?>(
                      value: _grade,
                      isExpanded: true,
                      isDense: true,
                      focusNode: _focusOf('grade'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                      ),
                      decoration: _dec(),
                      // قائمة الفئات الصحيحة الوحيدة كما حددها المستخدم حرفياً + خيار «بدون»
                      // The only correct grade list, plus "بدون" to clear selection.
                      items: [
                        const DropdownMenuItem<TailoringGradeOption?>(
                          value: null,
                          child: Text(
                            'بدون',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        for (final g in tailoringGrades)
                          DropdownMenuItem<TailoringGradeOption?>(
                            value: g,
                            child: Text(
                              g.display,
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _grade = v;
                          _model.tailorGrade = v?.display ?? '';
                          _model.specs.tipperType = v?.label;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        // الصف الثاني: المستفيد (مرن) + جبزور يد (يتقلص) + زر المستفيدين (ثابت)
        // — التوزيع المرن يمنع تجاوز المساحة على أي عرض نافذة.
        // Row two: the beneficiary (flexible) + the shrinking gabzor toggle + the fixed
        // beneficiaries button — flexible distribution prevents any width overflow.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 6,
              child: _ordered(
                10,
                TextField(
                  controller: _beneficiaryCtrl(),
                  focusNode: _focusOf('beneficiary'),
                  textInputAction: TextInputAction.next,
                  onEditingComplete: () => _next('beneficiary'),
                  maxLength: 100,
                  style: TextStyle(fontSize: 13),
                  decoration: _dec('المستفيد (اختياري)'),
                  onChanged: (v) => _model.beneficiary = v,
                ),
              ),
            ),
            SizedBox(width: 8),
            // الزر بعرضه الطبيعي خارج أي Flex — لا ينحشر ولا يتجاوز مهما ضاقت النافذة
            // The toggle keeps its intrinsic width outside any flex — no squeeze, no
            // overflow however narrow the window.
            _chipToggle(
              label: 'جبزور يد',
              value: _model.gabzorHand,
              onChanged: (v) {
                setState(() {
                  _model.gabzorHand = v;
                  // كل أقمشة الموديل تتبع علم «جبزور يد» — بما فيها المضافة سابقاً
                  // Every model fabric follows the "gabzor hand" flag, including old ones.
                  for (var i = 0; i < _model.pieces.length; i++) {
                    _model.pieces[i] = _model.pieces[i].copyWith(gabzorHand: v);
                  }
                });
              },
            ),
            SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _openBeneficiaries,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.people_outline_rounded,
                  size: 19,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        _label('المقاسات — الطول والعرض إلزاميان'),
        _buildMeasurementsGrid(),
        SizedBox(height: 8),
        _label('المواصفات'),
        _buildSpecsPanel(),
        SizedBox(height: 8),
        _ordered(
          60,
          TextField(
            controller: _notesCtrl(),
            focusNode: _focusOf('notes'),
            textInputAction: TextInputAction.next,
            onEditingComplete: () => _next('notes'),
            maxLength: 150,
            style: TextStyle(fontSize: 13),
            decoration: _dec('ملاحظة الموديل (اختيارية)'),
            onChanged: (v) => _model.notes = v,
          ),
        ),
      ],
    );
  }

  Widget _buildMeasurementsGrid() {
    final slots = const [
      'l1',
      'l2',
      'l3',
      'l4',
      'l5',
      'l6',
      'l7',
      'l8',
      'l9',
      'l10',
    ];

    // حقلان على الأقل في كل سطر — الصفوف تتكيف مع عرض النافذة
    // At least two fields per row — the rows adapt to the window width.
    return Column(
      children: [
        for (var row = 0; row < slots.length; row += 4)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = row; col < row + 4 && col < slots.length; col++)
                  Expanded(child: _measureField(slots[col])),
                if (slots.length - row == 1) Spacer(flex: 1),
              ],
            ),
          ),
      ],
    );
  }

  Widget _measureField(String field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              widget.reference.labelFor(field.toUpperCase()),
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
            if (field == 'l1' || field == 'l5')
              Text(
                ' *',
                style: TextStyle(color: AppColors.error, fontSize: 10.5),
              ),
          ],
        ),
        SizedBox(height: 3),
        _ordered(
          20 + TailoringMeasurementsDraft.fields.indexOf(field).toDouble(),
          TextField(
            controller: _model.measurements.controllers[field],
            focusNode: _focusOf(field),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(r'^\d{0,3}(\.\d{0,2})?$'),
              ),
            ],
            style: TextStyle(fontSize: 13),
            decoration: _dec(null, _measureErrorText(field)),
            onChanged: (value) {
              // التحقق الفوري من حدود المقياس المعتمدة / live bounds validation.
              setState(() {});
            },
            onEditingComplete: () {
              if (field == 'l10') {
                setState(() {
                  _model.measurements.applyDefaults(
                    widget.reference.defaultMeasurements,
                  );
                });
              }

              // Enter/Tab = الحقل التالي في السلسلة / the next field in the chain.
              _next(field);
            },
            onTap: () {
              if (field == 'l10') {
                setState(() {
                  _model.measurements.applyDefaults(
                    widget.reference.defaultMeasurements,
                  );
                });
              }
            },
            textInputAction: TextInputAction.next,
          ),
        ),
      ],
    );
  }

  Widget _buildSpecsPanel() {
    Widget specField(
      String key,
      String label,
      String? Function() getter,
      void Function(String?) setter, {
      bool required = false,
    }) {
      final options =
          widget.reference.specs[key] ?? const <TailoringSpecOption>[];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
              if (required)
                Text(
                  ' *',
                  style: TextStyle(color: AppColors.error, fontSize: 10.5),
                ),
            ],
          ),
          SizedBox(height: 3),
          _ordered(
            40 + _specOrder.indexOf(key).toDouble(),
            SpecAutocompleteField(
              key: ValueKey('spec-$key'),
              options: options,
              value: getter(),
              focusNode: _focusOf(key),
              onSelected: (v) {
                setState(() => setter(v));
              },
              onNext: () => _next(key),
              required: required,
              errorText: _specErrorText(key),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specField(
                'button_type',
                'نوع الأزرار',
                () => _model.specs.buttonType,
                (v) => _model.specs.buttonType = v,
                required: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: specField(
                'com_cabak_type',
                'نوع الكم',
                () => _model.specs.comCabakType,
                (v) => _model.specs.comCabakType = v,
                required: true,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specField(
                'neck_type',
                'نوع الرقبة',
                () => _model.specs.neckType,
                (v) => _model.specs.neckType = v,
                required: true,
              ),
            ),
            SizedBox(height: 8),
            Expanded(
              child: specField(
                'pocket_or_without',
                'الجيب الجانبي',
                () => _model.specs.pocketOrWithout,
                (v) => _model.specs.pocketOrWithout = v,
                required: true,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specField(
                'gabzor_type',
                'نوع الجبزور',
                () => _model.specs.gabzorType,
                (v) => _model.specs.gabzorType = v,
                required: true,
              ),
            ),
            SizedBox(height: 8),
            Expanded(
              child: specField(
                'mobile_pocket',
                'جيب الصدر',
                () => _model.specs.mobilePocket,
                (v) => _model.specs.mobilePocket = v,
                required: true,
              ),
            ),
            // «جيب قلم» حُذف نهائياً بقرار المستخدم — يبقى الصف بحقل واحد.
            // "Pen pocket" is deleted for good per the user — the row keeps one field.
          ],
        ),
      ],
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: AppColors.textMuted,
        ),
      ),
    );
  }

  InputDecoration _dec([String? hint, String? errorText]) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
      errorText: errorText,
      errorStyle: TextStyle(fontSize: 9.5, height: 1.1),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppColors.primary),
      ),
    );
  }

  Widget _chipToggle({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color:
              value ? AppColors.success.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color:
                value
                    ? AppColors.success.withValues(alpha: 0.5)
                    : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              value
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 16,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: value ? AppColors.success : AppColors.textMuted,
                fontWeight: value ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// جسم نافذة المقاسات السابقة — بحث + تفاصيل كاملة لكل عنصر بلا إخفاء.
/// The previous-models body — a search plus every item's full details, nothing hidden.
class _PreviousModelsBody extends StatefulWidget {
  final List<TailoringPreviousModelRef> models;
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final bool initialAll;
  final bool initialHasMore;

  /// العميل صاحب القائمة — والصفر يعني «بلا عميل» (قائمة مستفيد عبر كل العملاء).
  /// The list's customer — zero means "no customer" (a beneficiary's list across all).
  final int custNo;

  /// نص بحث معدّ مسبقاً — اسم المستفيد المكتوب يُحمَّل في البحث تلقائياً
  /// حتى لو لم يوجد مستفيد بهذا الاسم (طلب المستخدم الحرفي).
  /// A preloaded search text — the typed beneficiary's name lands in the search box
  /// even when no such beneficiary exists (literal request).
  final String? initialSearch;

  const _PreviousModelsBody({
    super.key,
    required this.models,
    required this.repo,
    required this.cancelToken,
    this.initialAll = false,
    this.initialHasMore = false,
    this.custNo = 0,
    this.initialSearch,
  });

  @override
  State<_PreviousModelsBody> createState() => _PreviousModelsBodyState();
}

class _PreviousModelsBodyState extends State<_PreviousModelsBody> {
  final TextEditingController _search = TextEditingController();
  CancelToken _cancel = CancelToken();

  /// نبضة إعادة بناء للشريط السفلي الثابت — يُقرأ عبره حالة القائمة.
  /// A rebuild pulse for the fixed bottom bar — it reads the list state through it.
  final ValueNotifier<int> tick = ValueNotifier<int>(0);

  late List<TailoringPreviousModelRef> _models = widget.models;
  late List<TailoringPreviousModelRef> _filtered = widget.models;
  late bool _all = widget.initialAll;
  bool _loading = false;
  bool _hasMore = false;
  int _page = 1;
  int _searchVersion = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _hasMore = widget.initialHasMore;
    // اسم المستفيد المكتوب يُحمَّل في البحث تلقائياً (طلب المستخدم الحرفي)
    // The typed beneficiary's name lands in the search automatically (literal).
    _search.text = widget.initialSearch ?? '';
    if (widget.initialSearch != null && widget.initialSearch!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applySearch(widget.initialSearch!);
      });
    }
  }

  @override
  void dispose() {
    _cancel.cancel();
    _search.dispose();
    tick.dispose();
    super.dispose();
  }

  void _cancelActiveRequest() {
    if (!_cancel.isCancelled) _cancel.cancel();
    _cancel = CancelToken();
  }

  /// تسمية النطاق المعروض / the shown scope's caption.
  String get scopeLabel => _all ? 'كل مقاسات النظام' : 'مقاسات هذا العميل';

  /// «كل المقاسات» متاح دائماً، والعودة لمقاسات العميل تتطلب عميلاً محدداً.
  /// "All measurements" is always available; returning to the customer's needs one.
  bool get canToggleScope => !_loading && (_all ? widget.custNo > 0 : true);

  /// البحث في نافذة المقاسات السابقة — بحث حرفي عبر الخادم يمتد لكل عملاء
  /// ومستفيدي النظام كي يجد أي اسم مهما كان العميل المحدد بالفاتورة
  /// (طلب المستخدم الحرفي)، وإفراغ البحث يعيد قائمة النطاق الحالي.
  /// The previous-measurements search — a server sweep across every customer and
  /// beneficiary in the system so any name is found regardless of the bill's own
  /// customer (literal request); clearing the search restores the current scope's list.
  Future<void> _applySearch(String query) async {
    final q = query.trim();

    if (q.isEmpty) {
      if (!mounted) return;
      _searchVersion++;
      _cancelActiveRequest();
      setState(() {
        _filtered = _models;
        _error = null;
      });
      tick.value++;
      return;
    }

    final version = ++_searchVersion;
    _cancelActiveRequest();
    setState(() => _loading = true);

    try {
      // البحث دائماً على كل النظام بغض النظر عن مربع «كل المقاسات»
      // The search always spans the whole system regardless of the "all" checkbox.
      final page = await widget.repo.fetchPreviousModelsPage(
        widget.custNo,
        all: true,
        search: q,
        page: 1,
        limit: 30,
        cancelToken: _cancel,
      );
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _filtered = page.items;
        _page = page.page;
        _hasMore = page.hasMore;
        _loading = false;
        _error = null;
      });
    } on TailoringCreateException catch (e) {
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _loading = false;
        _error = e.displayMessage;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e) || version != _searchVersion) {
        return;
      }
      setState(() => _loading = false);
    }
    tick.value++;
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;

    final query = _search.text.trim();
    setState(() => _loading = true);
    tick.value++;

    try {
      final nextPage = await widget.repo.fetchPreviousModelsPage(
        widget.custNo,
        all: query.isNotEmpty || _all,
        search: query.isNotEmpty ? query : null,
        page: _page + 1,
        limit: 30,
        cancelToken: _cancel,
      );

      if (!mounted) return;
      setState(() {
        if (query.isNotEmpty) {
          _filtered = [..._filtered, ...nextPage.items];
        } else {
          _models = [..._models, ...nextPage.items];
          _filtered = _models;
        }
        _page = nextPage.page;
        _hasMore = nextPage.hasMore;
        _loading = false;
      });
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.displayMessage;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() {
        _error = 'تعذّر تحميل المزيد من المقاسات';
        _loading = false;
      });
    }
    tick.value++;
  }

  /// التبديل بين مقاسات العميل وكل مقاسات النظام لكل العملاء والمستفيدين.
  /// Switch between the customer's models and every model in the system.
  Future<void> toggleScope() async {
    final all = !_all;
    _cancelActiveRequest();
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = false;
    });
    tick.value++;

    try {
      final page = await widget.repo.fetchPreviousModelsPage(
        widget.custNo,
        all: all,
        page: 1,
        limit: 30,
        cancelToken: _cancel,
      );

      if (!mounted) return;
      setState(() {
        _models = page.items;
        _filtered = page.items;
        _all = all;
        _page = page.page;
        _hasMore = page.hasMore;
        _loading = false;
        _error = null;
      });
      tick.value++;
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.displayMessage;
        _loading = false;
      });
      tick.value++;
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        if (!CancelToken.isCancel(e)) {
          _error = 'تعذّر جلب المقاسات';
        }
        _loading = false;
      });
      tick.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) {
            if (_filtered.isNotEmpty) {
              FocusScope.of(context).nextFocus();
            }
          },
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText:
                _all
                    ? 'ابحث بالنوع أو المستفيد أو العميل أو الهاتف أو رقم الفاتورة'
                    : 'ابحث بالنوع أو المستفيد أو الهاتف أو رقم الفاتورة',
            hintStyle: TextStyle(fontSize: 12),
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
          ),
          onChanged: (v) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (!mounted) return;
              if (_search.text.trim() == v.trim()) _applySearch(v.trim());
            });
          },
        ),
        SizedBox(height: 8),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(fontSize: 12.5, color: AppColors.error),
          )
        else if (_loading && _filtered.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_filtered.isEmpty)
          Text(
            _models.isEmpty && _all
                ? 'لا مقاسات سابقة في النظام'
                : _models.isEmpty
                ? 'لا مقاسات سابقة'
                : 'لا نتائج مطابقة',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          )
        else
          // القائمة كسولة داخل ارتفاع محدود — 300 مقاس من «كل المقاسات» تُبنى
          // عند الحاجة لا دفعة واحدة، وهذا هو البطء المتبقي على الجهاز
          // (طلب المستخدم: سرعة العرض).
          // The list is lazy inside a bounded height — 300 "all measurements" rows
          // build on demand instead of all at once, the remaining on-device lag
          // (literal request: display speed).
          SizedBox(
            height: (_filtered.length * 96).clamp(120.0, 380.0).toDouble(),
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollEndNotification &&
                    notification.metrics.pixels >=
                        notification.metrics.maxScrollExtent - 120) {
                  _loadMore();
                }
                return false;
              },
              child: ListView.builder(
                itemCount: _filtered.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= _filtered.length) {
                    return InkWell(
                      onTap: _loadMore,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Center(
                          child:
                              _loading
                                  ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : Text(
                                    'اسحب أو اضغط لتحميل المزيد',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                        ),
                      ),
                    );
                  }
                  final m = _filtered[index];
                  return InkWell(
                    onTap: () => Navigator.of(context).pop(m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'النوع: ${m.typeName ?? '—'}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            // المقاس لمستفيد يعرض اسم المستفيد، والمقاس للعميل نفسه
                            // يعرض اسم العميل (طلب المستخدم الحرفي).
                            // A beneficiary's model shows the beneficiary's name; the
                            // customer's own model shows the customer's name (literal).
                            'المستفيد: ${m.beneficiary ?? m.custName ?? '—'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (_all)
                            Text(
                              'العميل: ${m.custName ?? '—'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          Text(
                            'فاتورة ${m.manualBillNo ?? m.billNo} (${m.year}) · '
                            '${m.piecesCount} قطعة · ${m.date ?? '—'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// الشريط السفلي الثابت لنافذة المقاسات السابقة — زر «كل المقاسات» الصغير.
/// The fixed bottom bar of the previous-measurements window — the small "all
/// measurements" button.
class _PreviousModelsBottomBar extends StatelessWidget {
  final GlobalKey<_PreviousModelsBodyState> bodyKey;

  const _PreviousModelsBottomBar({required this.bodyKey});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: bodyKey.currentState!.tick,
      builder: (context, _, _) {
        final body = bodyKey.currentState!;

        return SizedBox(
          width: double.infinity,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  body.scopeLabel,
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
              ),
              SizedBox(
                height: 18,
                width: 18,
                child:
                    body._loading
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : null,
              ),
              SizedBox(width: 8),
              // «كل المقاسات» زر تحديد checkbox — يمكن تحديده أو إلغاء تحديده
              // (طلب المستخدم الحرفي).
              // "All measurements" is a checkbox — checkable and un-checkable
              // (literal request).
              if (body.canToggleScope)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: body.toggleScope,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          body._all
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 16,
                          color:
                              body._all
                                  ? AppColors.success
                                  : AppColors.textMuted,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'كل المقاسات',
                          style: TextStyle(
                            fontSize: 11,
                            color:
                                body._all
                                    ? AppColors.success
                                    : AppColors.textMuted,
                            fontWeight:
                                body._all ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// جسم نافذة المستفيدين — بحث + تفاصيل كاملة + زر «كل المستفيدين» من النظام.
/// The beneficiaries body — a search, full details and the system-wide "all" load.
class _BeneficiariesBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final int custNo;

  const _BeneficiariesBody({
    required this.repo,
    required this.cancelToken,
    required this.custNo,
  });

  @override
  State<_BeneficiariesBody> createState() => _BeneficiariesBodyState();
}

class _BeneficiariesBodyState extends State<_BeneficiariesBody> {
  final TextEditingController _search = TextEditingController();
  List<String>? _names;
  String? _error;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    // عميل جديد (رقمه 0): تُحمَّل قائمة كل مستفيدي النظام مباشرة
    // A new customer (custNo 0): the system-wide list loads directly.
    Future.microtask(() => _load(all: widget.custNo <= 0));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool all = false}) async {
    try {
      final names = await widget.repo.fetchBeneficiaries(
        widget.custNo,
        all: all,
        cancelToken: widget.cancelToken,
      );
      if (!mounted) return;
      setState(() {
        _names = names;
        _all = all;
        _error = null;
      });
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.displayMessage);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _error = 'تعذّر جلب المستفيدين');
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final names =
        _names
            ?.where((n) => query.isEmpty || n.toLowerCase().contains(query))
            .toList();
    if (names != null && query.isNotEmpty) {
      names.sort((a, b) {
        final la = a.toLowerCase();
        final lb = b.toLowerCase();
        final aExact = la == query;
        final bExact = lb == query;
        if (aExact != bExact) return aExact ? -1 : 1;
        final aStarts = la.startsWith(query);
        final bStarts = lb.startsWith(query);
        if (aStarts != bStarts) return aStarts ? -1 : 1;
        final aIdx = la.indexOf(query);
        final bIdx = lb.indexOf(query);
        if (aIdx != bIdx) return aIdx.compareTo(bIdx);
        return la.compareTo(lb);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) {
            if (names != null && names.isNotEmpty) {
              FocusScope.of(context).nextFocus();
            }
          },
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'ابحث عن مستفيد',
            hintStyle: TextStyle(fontSize: 12),
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        SizedBox(height: 8),
        Text(
          _all || widget.custNo <= 0
              ? 'كل مستفيدي النظام'
              : 'مستفيدو هذا العميل',
          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        SizedBox(height: 6),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(fontSize: 12.5, color: AppColors.error),
          )
        else if (names == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          )
        else if (names.isEmpty)
          Text(
            'لا مستفيدين مطابقين',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: names.length,
              itemBuilder:
                  (context, index) => InkWell(
                    // النقر على المستفيد يختاره ويغلق النافذة (طلب المستخدم الحرفي:
                    // القائمة كانت غير قابلة للنقر).
                    // Tapping a beneficiary picks it and closes the window (literal request:
                    // the list used to be unclickable).
                    onTap: () => Navigator.of(context).pop(names[index]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 16,
                            color: AppColors.accent,
                          ),
                          SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              names[index],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ),
          ),
        SizedBox(height: 8),
        // «كل المستفيدين» زر تحديد checkbox — يمكن تحديده أو إلغاء تحديده للعودة
        // إلى مستفيدي العميل (طلب المستخدم الحرفي).
        // "All beneficiaries" is a checkbox — checkable and un-checkable back to the
        // customer's list (literal request).
        if (widget.custNo > 0)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _load(all: !_all),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _all
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 16,
                    color: _all ? AppColors.success : AppColors.textMuted,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'كل المستفيدين',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _all ? AppColors.success : AppColors.textMuted,
                      fontWeight: _all ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// جسم نافذة نجاح الحفظ / the save-success body.
class _SuccessBody extends StatelessWidget {
  final TailoringCreateResult result;
  final bool showManualNumber;

  const _SuccessBody({required this.result, this.showManualNumber = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TailoringDialogRow(
          label: 'رقم الفاتورة',
          value: '${result.billNo}/${result.year}',
        ),
        if (showManualNumber)
          TailoringDialogRow(
            label: 'الرقم اليدوي',
            value: result.manualBillNo?.toString() ?? '—',
          ),
        TailoringDialogRow(
          label: 'رقم الطلب (OHID)',
          value: result.ohid?.toString() ?? '—',
        ),
        TailoringDialogRow(
          label: 'رقم القيد',
          value: result.entryNo?.toString() ?? '—',
        ),
        TailoringDialogRow(
          label: 'الإجمالي',
          value: tailoringNumber(result.total),
        ),
        TailoringDialogRow(
          label: 'العربون',
          value: tailoringNumber(result.paid),
        ),
        TailoringDialogRow(
          label: result.remaining < 0 ? 'رصيد مقدم' : 'المتبقي',
          value: tailoringNumber(result.remaining.abs()),
        ),
      ],
    );
  }
}

/// إجراء نافذة النجاح / the success-window action.
enum _SuccessAction { bill, entry, done }

/// زر طباعة الكاشير داخل نافذة النجاح: زر رئيسي بمقاس 80مم الافتراضي وسهم لاختيار 58مم.
/// The cashier print control inside the success window: a primary button at the default
/// 80mm size and a small menu for the 58mm option.
class _SuccessThermalPrintBar extends StatefulWidget {
  final Future<void> Function(ThermalPaperSize size) onPrint;

  const _SuccessThermalPrintBar({required this.onPrint});

  @override
  State<_SuccessThermalPrintBar> createState() =>
      _SuccessThermalPrintBarState();
}

class _SuccessThermalPrintBarState extends State<_SuccessThermalPrintBar> {
  bool _printing = false;

  Future<void> _run(ThermalPaperSize size) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      await widget.onPrint(size);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed:
                _printing ? null : () => _run(kThermalReceiptDefaultSize),
            icon:
                _printing
                    ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.print_rounded, size: 17),
            label: const Text(
              'طباعة الكاشير',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
        ),
        const SizedBox(width: 6),
        PopupMenuButton<ThermalPaperSize>(
          enabled: !_printing,
          tooltip: 'مقاس ورق الكاشير',
          onSelected: _run,
          itemBuilder:
              (context) => [
                for (final size in ThermalPaperSize.values)
                  PopupMenuItem(
                    value: size,
                    child: Text('طباعة الكاشير — ${size.label}'),
                  ),
              ],
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.expand_more_rounded, size: 20),
          ),
        ),
      ],
    );
  }
}

/// الخطوة 1: قائمة الأقمشة الرئيسية (المجموعة 101) — بحث واختيار بالتفاصيل الكاملة.
/// Step 1: the main fabrics list (type 101) — search and pick with full details.
class _FabricMainPickerBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;

  const _FabricMainPickerBody({required this.repo, required this.cancelToken});

  @override
  State<_FabricMainPickerBody> createState() => _FabricMainPickerBodyState();
}

class _FabricMainPickerBodyState extends State<_FabricMainPickerBody> {
  final TextEditingController _search = TextEditingController();
  int _searchVersion = 0;
  List<TailoringFabricOption> _fabrics = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _run(''));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(String query) async {
    final version = ++_searchVersion;
    setState(() => _loading = true);

    try {
      final results = await widget.repo.searchFabrics(
        query,
        cancelToken: widget.cancelToken,
      );
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _fabrics = results;
        _loading = false;
        _error = null;
      });
    } on TailoringCreateException catch (e) {
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _loading = false;
        _error = e.displayMessage;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e) || version != _searchVersion) {
        return;
      }
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) {
            if (_fabrics.isNotEmpty) {
              FocusScope.of(context).nextFocus();
            }
          },
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'ابحث باسم القماش',
            hintStyle: TextStyle(fontSize: 12),
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
          ),
          onChanged: (v) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (!mounted) return;
              if (_search.text.trim() == v.trim()) _run(v.trim());
            });
          },
        ),
        SizedBox(height: 8),
        if (_error != null)
          Text(_error!, style: TextStyle(fontSize: 12, color: AppColors.error))
        else if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_fabrics.isEmpty)
          Text(
            'لا أصناف قماش متوفرة (المجموعة 101) — تأكد من المخزون',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          )
        else
          for (final f in _fabrics)
            InkWell(
              onTap: () => Navigator.of(context).pop(f),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'متوفر ${tailoringNumber(f.available, decimals: 1)} ياردة'
                      '${f.category != null ? ' · الفئة: ${f.category}' : ''}'
                      '${f.partNo != null ? ' · رقم الصنف: ${f.partNo}' : ''}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

/// الخطوة 2: الفرعيات والأعلام — الاقتباس تلقائي عند اختيار الفرعي.
/// Step 2: variants and flags — the quote runs on variant selection.
class _FabricDetailBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final TailoringCreateReference reference;
  final TailoringModelDraft model;
  final TailoringFabricOption fabric;

  /// رقم الطلب الفرعي بصيغة `ohid#تسلسل القماش` — تُركَّبه الواجهة كي لا يظهر الرقم
  /// عشوائياً (طلب المستخدم الحرفي).
  /// The sub-order number as `ohid#fabric sequence` — composed by the UI so the number
  /// is never random (literal request).
  final String? ohdidText;

  /// قماش منسوخ («تكرار القماش») — بياناته تُحمَّل والقماش الفرعي يُختار تلقائياً.
  /// A copied fabric ("duplicate fabric") — its data loads and its variant is
  /// preselected.
  const _FabricDetailBody({
    super.key,
    required this.repo,
    required this.cancelToken,
    required this.reference,
    required this.model,
    required this.fabric,
    this.ohdidText,
  });

  @override
  State<_FabricDetailBody> createState() => _FabricDetailBodyState();
}

class _FabricDetailBodyState extends State<_FabricDetailBody> {
  List<TailoringFabricVariant>? _variants;
  TailoringFabricVariant? _variant;
  TailoringClothQuote? _quote;
  bool _quoting = false;
  bool _loadingVariants = true;
  bool _gabzorHand = false;
  bool _tatryzIn = false;
  bool _habnaDuabl = false;
  final TextEditingController _tatryzNo = TextEditingController();

  /// «رقم الزر» لكل قماش على حدة — يُنظَّف تلقائياً عند إضافة قماش جديد.
  /// The per-fabric "button number" — cleared automatically for a new fabric.
  late final TextEditingController _buttonNo = TextEditingController();
  final TextEditingController _manualPrice = TextEditingController();

  /// نبضة إعادة بناء الشريط السفلي — تُقرع عند اختيار الفرعي وعند اكتمال الاقتباس
  /// كي يتحدث رقم الطلب الفرعي وزر الإضافة حتى بلا اقتباس (الموديل المؤجَّل).
  /// A rebuild pulse for the bottom bar — ticked on variant pick and quote completion
  /// so the OHDID number and the add button refresh even without a quote (deferred).
  final ValueNotifier<int> quoteNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    // قطعة جديدة ترث «جبزور يد» من موديلها تلقائياً (طلب المستخدم الحرفي)
    // A new piece inherits its model's "gabzor hand" flag automatically (literal request).
    _gabzorHand = widget.model.gabzorHand;

    // «تكرار القماش»: بيانات القماش المنسوخ تُحمَّل فوراً — الأعلام والسعر ورقم الزر
    // "Duplicate fabric": the copied fabric's data loads at once — flags, price, button
    // number.
    Future.microtask(_loadVariants);
  }

  @override
  void dispose() {
    quoteNotifier.dispose();
    _tatryzNo.dispose();
    _buttonNo.dispose();
    _manualPrice.dispose();
    super.dispose();
  }

  Future<void> _loadVariants() async {
    try {
      final variants = await widget.repo.fetchFabricVariants(
        widget.fabric.sanfNo!,
        cancelToken: widget.cancelToken,
      );
      if (!mounted) return;

      setState(() {
        _variants = variants;
        _loadingVariants = false;
        _variant = null;
      });

      _runQuote();
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _loadingVariants = false);
    }
  }

  /// الاقتباس التلقائي فور اختيار الفرعي — بلا زر حساب.
  /// The quote runs automatically on variant selection — no calculate button.
  Future<void> _runQuote() async {
    final variant = _variant;

    if (variant == null) return;

    final m = widget.model;
    // الموديل المؤجَّل يُحفظ بلا احتساب تكلفة وتسعير إطلاقاً — حتى بمقاسات
    // (طلب المستخدم الحرفي)، وبلا طول وعرض لا اقتباس أصلاً.
    // A deferred model never runs cost calculation or pricing — even with
    // measurements (literal request); without length and width there is no quote
    // anyway.
    if (m.deferred || !m.hasCoreMeasurements) return;

    final l1 = m.measurements.valueOf('l1');
    final l5 = m.measurements.valueOf('l5');

    setState(() => _quoting = true);

    try {
      final quote = await widget.repo.quotePiece({
        'shape_style_no': m.family ?? 1,
        'l1': l1,
        if (m.measurements.valueOf('l2') != null)
          'l2': m.measurements.valueOf('l2'),
        if (m.measurements.valueOf('l3') != null)
          'l3': m.measurements.valueOf('l3'),
        'l5': l5,
        if (m.measurements.valueOf('l8') != null)
          'l8': m.measurements.valueOf('l8'),
        if (m.specs.comCabakType != null)
          'com_cabak_type': m.specs.comCabakType,
        if (m.specs.pocketOrWithout != null)
          'pocket_or_without': m.specs.pocketOrWithout,
        // العرض يُرسل بصيغته الأساسية (عرضين) بينما العرض المعروض (عرضين/58)
        // The raw width goes to the quote while the display shows (عرضين/58).
        'cloth_type': variant.displayWidth.split('/').first,
        'sanf_no': widget.fabric.sanfNo,
        'sanf_dno': variant.sanfDno,
        'from_store': 1,
        'qty': 1,
      }, cancelToken: widget.cancelToken);

      if (!mounted) return;

      setState(() {
        _quote = quote;
        _quoting = false;
        final defaultPrice = quote.defaultPrice;
        if (defaultPrice != null) {
          _manualPrice.text = tailoringNumberText(defaultPrice);
        }
      });
      quoteNotifier.value++;
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() {
        _quoting = false;
        _quote = null;
      });
      showTailoringDialogMessage(context, e.displayMessage);
    }
  }

  TailoringPieceDraft buildPiece() {
    final variant = _variant!;
    final quote = _quote;
    final price =
        quote?.defaultPrice ?? double.tryParse(_manualPrice.text.trim()) ?? 0;

    return TailoringPieceDraft(
      sanfNo: widget.fabric.sanfNo!,
      sanfDno: variant.sanfDno!,
      clothName: variant.label,
      clothType: variant.displayWidth,
      colorNo: variant.colorNo,
      colorText: variant.colorText,
      gabzorHand: _gabzorHand,
      tatryzIn: _tatryzIn,
      tatryzNo:
          _tatryzIn && _tatryzNo.text.trim().isNotEmpty
              ? int.tryParse(_tatryzNo.text.trim())
              : null,
      buttonNo: _buttonNo.text.trim(),
      habnaDuabl: _habnaDuabl,
      hinsh: quote?.hinsh,
      yards: quote?.yards,
      hinsh1: quote?.hinsh1,
      sharkh: quote?.sharkh,
      price: price,
      fromStore: 1,
      sanfCost: quote?.sanfCost,
      stkCost: quote?.stkCost,
      available: quote?.available,
      defaultPrice: quote?.defaultPrice,
      // رقم الطلب الفرعي المعاين يُحفظ مع القطعة ليظهر في نافذة التعديل
      // The previewed sub-order number is kept with the piece for the edit window.
      ohdidPreview: quote?.ohdidPreview,
    );
  }

  /// الإضافة من الشريط السفلي: تحقق ثم إغلاق النافذة بالقطعة الجاهزة.
  /// الموديل المؤجَّل يُسمح بحفظ قماشه بلا احتساب التكلفة والتسعير حتى لو كانت
  /// له مقاسات (طلب المستخدم الحرفي).
  /// The bottom-bar add: validate then close the window with the ready piece.
  /// A deferred model saves its fabric without any cost calculation or pricing,
  /// even when it has measurements (literal request).
  void confirmAndPop() {
    final variant = _variant;

    if (variant == null) {
      showTailoringDialogMessage(context, 'اختر القماش الفرعي أولاً');
      return;
    }

    if (widget.model.deferred) {
      // موديل مؤجَّل: لا حاجز اقتباس ولا شرط سعر — تُحفظ القطعة بسعرها المدخل
      // أو صفراً / A deferred model: no quote barrier, no price rule — the piece
      // saves with the typed price or zero.
      Navigator.of(context).pop(buildPiece());
      return;
    }

    if (_quoting) {
      showTailoringDialogMessage(
        context,
        'جارٍ حساب الاستهلاك والسعر…',
        error: false,
      );
      return;
    }

    final quote = _quote;
    final price =
        quote?.defaultPrice ?? double.tryParse(_manualPrice.text.trim()) ?? 0;

    if (price <= 0) {
      showTailoringDialogMessage(
        context,
        quote?.statusMessage ?? 'السعر مطلوب وأكبر من صفر',
      );
      return;
    }

    Navigator.of(context).pop(buildPiece());
  }

  @override
  Widget build(BuildContext context) {
    final variants = _variants;
    final quote = _quote;
    final needsManualPrice = quote != null && !quote.calculated;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'القماش الرئيسي: ${widget.fabric.label}',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 8),
        if (_loadingVariants)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: CircularProgressIndicator(),
            ),
          )
        else if (variants == null || variants.isEmpty)
          Text(
            'لا أصناف فرعية متوفرة لهذا القماش',
            style: TextStyle(fontSize: 12, color: AppColors.error),
          )
        else
          for (final v in variants)
            InkWell(
              onTap: () {
                setState(() {
                  _variant = v;
                  _quote = null;
                });
                // نبضة إعادة بناء للشريط السفلي فور اختيار الفرعي — كي يُفعَّل زر
                // «إضافة القطعة» حتى بلا اقتباس (الموديل المؤجَّل بلا مقاسات:
                // المشكلة المرصودة — الزر ظل معطلاً).
                // A rebuild pulse for the bottom bar the moment a variant is picked so
                // the add button enables even with no quote at all (a deferred model
                // without measurements — the observed stuck button).
                quoteNotifier.value++;
                _runQuote();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color:
                      _variant?.sanfDno == v.sanfDno
                          ? AppColors.primary.withValues(alpha: 0.06)
                          : null,
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _variant?.sanfDno == v.sanfDno
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 17,
                          color:
                              _variant?.sanfDno == v.sanfDno
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            v.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'متوفر ${tailoringNumber(v.available, decimals: 1)} ياردة'
                      '${v.colorText != null ? ' · اللون: ${v.colorText}' : ''}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        Divider(height: 18),
        // العرض للعرض فقط بصيغة (عرضين/58) — يُجلب من تفاصيل القماش ولا يُختار
        // The width is read-only in the (عرضين/58) form — fetched, never picked.
        _infoLine(
          'عرض القماش',
          _variant == null
              ? '—'
              : tailoringWidthDisplay(_variant!.displayWidth),
        ),
        SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _flagChip(
                'جبزور يد',
                _gabzorHand,
                (v) => setState(() => _gabzorHand = v),
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _flagChip(
                'خبنة دبل',
                _habnaDuabl,
                (v) => setState(() => _habnaDuabl = v),
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _flagChip(
                'تطريز',
                _tatryzIn,
                (v) => setState(() => _tatryzIn = v),
              ),
            ),
          ],
        ),
        if (_tatryzIn) ...[
          SizedBox(height: 6),
          TextField(
            controller: _tatryzNo,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: 'رقم التطريز',
              labelStyle: TextStyle(fontSize: 11),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
        SizedBox(height: 6),
        // «رقم الزر» هنا لا في الموديل — فهو تابع لكل قماش (كما في النظام القديم)
        // "Button number" lives here, not in the model — it belongs to each fabric.
        TextField(
          controller: _buttonNo,
          textInputAction: TextInputAction.next,
          // رقم الزر رقم صحيح في النظام القديم (MULTI_CLOTHS.BUTTONNO)
          // The button number is a whole number in the legacy (MULTI_CLOTHS.BUTTONNO).
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: 'رقم الزر (اختياري)',
            labelStyle: TextStyle(fontSize: 11),
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: 10),
        if (_quoting)
          Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Text(
                'جارٍ حساب الاستهلاك والسعر…',
                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
            ],
          )
        else if (quote != null) ...[
          _infoLine(
            'الاستهلاك',
            '${quote.hinsh1 != null ? '${tailoringNumber(quote.hinsh1)} دبل هنش · ' : ''}'
                '${tailoringNumber(quote.hinsh)} هنش · '
                '${tailoringNumber(quote.yards, decimals: 2)} ياردة'
                '${quote.sharkh != null ? ' · ${quote.sharkh}' : ''}',
          ),
          if (quote.pricingMessage != null && !quote.calculated)
            Text(
              quote.statusMessage,
              style: TextStyle(fontSize: 11.5, color: AppColors.warning),
            ),
          if (quote.availabilityWarning != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 13,
                  color: AppColors.warning,
                ),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    quote.availabilityWarning!,
                    style: TextStyle(fontSize: 10.5, color: AppColors.warning),
                  ),
                ),
              ],
            ),
          if (needsManualPrice) ...[
            SizedBox(height: 6),
            TextField(
              controller: _manualPrice,
              textInputAction: TextInputAction.next,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText:
                    widget.model.deferred
                        ? 'السعر (اختياري — موديل مؤجل يُحفظ بلا تسعير)'
                        : 'السعر (إلزامي — الحساب الآلي غير متاح)',
                labelStyle: TextStyle(fontSize: 11),
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ]
        // موديل مؤجَّل بلا طول وعرض: لا اقتباس، فالسعر إلزامي يدوياً
        // A deferred model without length and width: no quote, so the price is manual.
        else if (_variant != null && !widget.model.hasCoreMeasurements) ...[
          SizedBox(height: 6),
          TextField(
            controller: _manualPrice,
            textInputAction: TextInputAction.next,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText:
                  widget.model.deferred
                      ? 'السعر (اختياري — موديل مؤجل يُحفظ بلا تسعير)'
                      : 'السعر (إلزامي — يُدخل يدوياً للموديل المؤجَّل)',
              labelStyle: TextStyle(fontSize: 11),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _infoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _flagChip(String label, bool value, ValueChanged<bool> onChanged) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color:
              value ? AppColors.success.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color:
                value
                    ? AppColors.success.withValues(alpha: 0.5)
                    : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              value
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 15,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: value ? AppColors.success : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// الشريط السفلي الثابت لنافذة الخطوة 2 — رقم الطلب الفرعي (OHDID) وزر الإضافة.
/// The fixed bottom bar of step 2 — the sub-order number (OHDID) and the add button.
/// الشريط السفلي الثابت للخطوة 2 — رقم الطلب الفرعي (OHDID) وزر الإضافة الفعّال،
/// يقرأ حالة جسم النافذة عبر المفتاح المشترك.
/// The fixed step-2 bottom bar — the sub-order number (OHDID) and a working add
/// button, reading the body's state through the shared key.
class _FabricBottomBar extends StatelessWidget {
  final GlobalKey<_FabricDetailBodyState> detailKey;
  final String confirmLabel;

  const _FabricBottomBar({required this.detailKey, required this.confirmLabel});

  @override
  Widget build(BuildContext context) {
    final state = detailKey.currentState;

    // يستمع للاقتباس عبر الـnotifier كي يتحدث رقم الطلب الفرعي وزر الإضافة فوراً
    // Listens to the quote notifier so the OHDID number and the add button refresh.
    return ValueListenableBuilder<int>(
      valueListenable: state?.quoteNotifier ?? ValueNotifier(0),
      builder: (context, _, __) {
        final hasVariant = state?._variant != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // رقم الطلب الفرعي بصيغة `ohid#تسلسل القماش` كما تركّبه أوراكل عند
            // الحفظ — لا معاينة عشوائية من MAX(OHDID)+1 (طلب المستخدم الحرفي)
            // The sub-order number in the `ohid#fabric sequence` form exactly as
            // Oracle composes it at save — no random MAX(OHDID)+1 preview.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'رقم الطلب الفرعي: ',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
                Expanded(
                  child: Text(
                    state?.widget.ohdidText ?? 'يُخصص عند الحفظ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            FilledButton.icon(
              onPressed:
                  hasVariant
                      ? () => detailKey.currentState?.confirmAndPop()
                      : null,
              icon: Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }
}

/// جسم نافذة تعديل قماش — الأعلام والسعر، وتغيير القماش في مكانه عند السماح.
/// The fabric edit body — flags and price, with in-place fabric replacement when allowed.
class _FabricEditBody extends StatefulWidget {
  final TailoringPieceDraft piece;

  /// رقم الطلب الفرعي بصيغة `ohid#تسلسل القماش` — يُركَّب من رقم الطلب وترتيب القطعة
  /// في الفاتورة كي يطابق تنسيق الطلب الفرعي الحقيقي (طلب المستخدم الحرفي).
  /// The sub-order number as `ohid#fabric sequence` — composed from the order id and
  /// the piece's position to match the real sub-order format (literal request).
  final String? ohdidText;

  /// فتح نافذتي اختيار القماش؛ null يعني أن تغيير الهوية غير مسموح في هذا الوضع.
  /// Opens both fabric pickers; null means fabric identity changes are not allowed.
  final Future<TailoringPieceDraft?> Function()? pickFabric;

  const _FabricEditBody({
    super.key,
    required this.piece,
    this.ohdidText,
    this.pickFabric,
  });

  @override
  State<_FabricEditBody> createState() => _FabricEditBodyState();
}

class _FabricEditBodyState extends State<_FabricEditBody> {
  late TailoringPieceDraft _piece = widget.piece;
  bool _changingFabric = false;
  late bool _gabzorHand = widget.piece.gabzorHand;
  late bool _tatryzIn = widget.piece.tatryzIn;
  late bool _habnaDuabl = widget.piece.habnaDuabl;
  late final TextEditingController _tatryzNo = TextEditingController(
    text: widget.piece.tatryzNo?.toString() ?? '',
  );
  late final TextEditingController _price = TextEditingController(
    text: tailoringNumberText(widget.piece.price),
  );
  late final TextEditingController _buttonNo = TextEditingController(
    text: widget.piece.buttonNo ?? '',
  );

  @override
  void dispose() {
    _tatryzNo.dispose();
    _price.dispose();
    _buttonNo.dispose();
    super.dispose();
  }

  /// القطعة بعد تعديل الأعلام والسعر أو القماش — هي التي تُعتمد في الجدول.
  /// The piece after fabric, flags and price edits — the one adopted by the table.
  TailoringPieceDraft edited() => _piece.copyWith(
    gabzorHand: _gabzorHand,
    tatryzIn: _tatryzIn,
    tatryzNo: _tatryzIn ? int.tryParse(_tatryzNo.text.trim()) : null,
    clearTatryzNo: !_tatryzIn,
    // الفراغ يمسح الرقم / blank clears the number.
    buttonNo: _buttonNo.text.trim(),
    habnaDuabl: _habnaDuabl,
    price: double.tryParse(_price.text.trim()) ?? _piece.price,
  );

  /// استبدال القماش مع الاحتفاظ بالقطعة ومعرّفاتها؛ الإلغاء يتركها كما هي.
  /// Replace the fabric while keeping the piece and its ids; cancel leaves it unchanged.
  Future<void> _changeFabric() async {
    final pickFabric = widget.pickFabric;
    if (_changingFabric || pickFabric == null) return;

    setState(() => _changingFabric = true);
    try {
      final picked = await pickFabric();
      if (!mounted || picked == null) return;

      setState(() {
        _piece = _piece.withFabric(picked);
        _price.text = tailoringNumberText(_piece.price);
      });
    } finally {
      if (mounted) setState(() => _changingFabric = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // رقم الطلب الفرعي بصيغة `ohid#تسلسل القماش` — نفس الصيغة التي يخزنها النظام
        // القديم في MULTI_CLOTHS.OHDID (طلب المستخدم الحرفي)
        // The sub-order number in the `ohid#fabric sequence` form — the same one the
        // legacy stores in MULTI_CLOTHS.OHDID (literal request).
        _infoLine('رقم الطلب الفرعي', widget.ohdidText ?? 'يُخصص عند الحفظ'),
        _infoLine(
          'معرّف القطعة',
          _piece.serverSeqNo1?.toString() ?? 'يُخصص عند الحفظ',
        ),
        _infoLine('القماش الفرعي', '${_piece.clothName} · ${_piece.sanfDno}'),
        _infoLine(
          'الاستهلاك',
          '${tailoringNumber(_piece.hinsh1) != null ? '${tailoringNumber(_piece.hinsh1)} دبل هنش · ' : ''}'
              '${tailoringNumber(_piece.hinsh)} هنش · '
              '${tailoringNumber(_piece.yards, decimals: 2)} ياردة'
              '${_piece.sharkh != null ? ' · ${_piece.sharkh}' : ''}',
        ),
        _infoLine('عرض القماش', tailoringWidthDisplay(_piece.clothType)),
        if (widget.pickFabric != null) ...[
          SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _changingFabric ? null : _changeFabric,
            icon: Icon(Icons.swap_horiz_rounded, size: 18),
            label: Text(
              _changingFabric ? 'جارٍ اختيار القماش…' : 'تغيير القماش',
            ),
          ),
          Text(
            'يُحدَّث القماش داخل القطعة نفسها دون حذفها أو تغيير معرّفها ورقم طلبها.',
            style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          ),
        ],
        SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _flagChip(
                'جبزور يد',
                _gabzorHand,
                (v) => setState(() => _gabzorHand = v),
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _flagChip(
                'خبنة دبل',
                _habnaDuabl,
                (v) => setState(() => _habnaDuabl = v),
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _flagChip(
                'تطريز',
                _tatryzIn,
                (v) => setState(() => _tatryzIn = v),
              ),
            ),
          ],
        ),
        if (_tatryzIn) ...[
          SizedBox(height: 6),
          TextField(
            controller: _tatryzNo,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: 'رقم التطريز',
              labelStyle: TextStyle(fontSize: 11),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
        // «رقم الزر» لكل قماش على حدة / the per-fabric "button number".
        SizedBox(height: 6),
        TextField(
          controller: _buttonNo,
          textInputAction: TextInputAction.next,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            labelText: 'رقم الزر (اختياري)',
            labelStyle: TextStyle(fontSize: 11),
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: _price,
          textInputAction: TextInputAction.next,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,7}(\.\d{0,2})?$')),
          ],
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            labelText: 'سعر البيع',
            labelStyle: TextStyle(fontSize: 11),
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _infoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _flagChip(String label, bool value, ValueChanged<bool> onChanged) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color:
              value ? AppColors.success.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color:
                value
                    ? AppColors.success.withValues(alpha: 0.5)
                    : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              value
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 15,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: value ? AppColors.success : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
