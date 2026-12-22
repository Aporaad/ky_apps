// ignore_for_file: unnecessary_null_comparison
part of 'create_invoice_screen.dart';

/// اختيار المستخدم عند مغادرة واجهة الإنشاء وفيها تعديلات غير محفوظة.
/// The user's choice when leaving the creation screen with unsaved changes.
enum _ExitChoice { cancel, saveDraft, discard }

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

  /// يفتح محرر الموديل الأصلي وحده عند استدعاء الشاشة من اعتماد الإنتاج.
  /// Opens only the original model editor when launched from production approval.
  final int? approvalModelSeq;

  /// يفتح محرر القماش الأصلي وحده عند استدعاء الشاشة من اعتماد الإنتاج.
  /// Opens only the original fabric editor when launched from production approval.
  final int? approvalPieceSeq1;

  bool get isApprovalItemEdit =>
      approvalModelSeq != null || approvalPieceSeq1 != null;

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

  /// معرّف مسودة هذا النموذج — ثابت عبر الشاشة والاسترجاع، ويُولَّد إن غاب.
  /// This form's draft id — stable across the screen and the restore; generated if absent.
  final String? draftId;

  /// هل تسترجع هذه النافذة أجدد مسودة محفوظة عند الفتح؟ (النافذة الأولى في المضيف)
  /// Does this window restore the newest stored draft on open? (the host's first window)
  final bool restoreLatestDraft;

  /// هل النافذة مستضافة داخل مضيف متعدد النوافذ؟
  /// Is this window hosted inside the multi-window host?
  bool get isHosted => onSessionFinished != null;

  const CreateInvoiceScreen({
    super.key,
    this.mode = TailoringInvoiceMode.create,
    this.billKey,
    this.approvalMode = false,
    this.approvalOhid,
    this.approvalModelSeq,
    this.approvalPieceSeq1,
    this.onSessionFinished,
    this.onDirtyChanged,
    this.onCustomerNamed,
    this.onSaveRequested,
    this.onSaveFinished,
    this.draftId,
    this.restoreLatestDraft = false,
  });

  @override
  ConsumerState<CreateInvoiceScreen> createState() =>
      _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen>
    with WidgetsBindingObserver {
  final CancelToken _cancel = CancelToken();
  bool _approvalItemEditorStarted = false;
  bool _approvalItemSaveCompleted = false;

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

  /// حارس الطباعة التلقائية — يمنع إعادة الطباعة لنفس الفاتورة عند إعادة البناء
  /// Auto-print guard — prevents re-printing the same bill on rebuild.
  String? _lastAutoPrintedBillKey;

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

  // ── المسودة المحلية / the local draft ──
  /// معرّف المسودة — يُثبَّت من المضيف أو يُولَّد مرة واحدة لهذه الشاشة.
  /// The draft id — fixed by the host or generated once for this screen.
  late final String _draftId =
      widget.draftId ?? generateTailoringClientRequestId();
  final TailoringDraftStore _draftStore = TailoringDraftStore();

  /// مؤقّت الكتابة الهادئة — 1500ms بعد آخر إدخال (لا 300ms الخاصة بالبحث).
  /// The quiet write timer — 1500ms after the last input (not the 300ms search delay).
  Timer? _draftTimer;
  String? _draftSavedLabel;
  bool _draftRestored = false;

  /// انتهت حياة المسودة (حُفظت الفاتورة أو حُذفت صراحةً) — لا كتابة بعدها أبداً.
  /// The draft's life is over (bill saved or draft discarded explicitly) — never write again.
  bool _draftFinalized = false;

  /// الحفظ التلقائي للإنشاء وحده — واجهة التعديل والاعتماد خارج النطاق.
  /// Autosave for creation only — the edit and approval UIs are out of scope.
  bool get _draftEnabled =>
      !_isEdit && !widget.approvalMode && !widget.isApprovalItemEdit;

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
  bool get _custKnownPayload {
    if (ref.read(authNotifierProvider).can(Perm.tailoringKnownCustomer)) {
      return _custKnown;
    }
    // الإنشاء بلا منحة لا يحمل أي تمييز مستعاد من مسودة قديمة؛ في التعديل نحافظ
    // على القيمة المخزنة فقط ولا نسمح بتغييرها.
    // Without the grant, creation never carries a restored flag; editing preserves
    // only the stored value and cannot change it.
    return _isEdit ? (_editSnapshot?.header.custKnown ?? false) : false;
  }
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
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_bootstrap);
  }

  /// انطفاء الشاشة أو انقطاع التركيز أو قتل العملية ⇒ كتابة المسودة فوراً.
  /// Screen-off, focus loss or process kill ⇒ write the draft immediately.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_flushDraft());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    // التقاط المسودة قبل إفراغ المتحكمات — الكتابة تُكمل بعد الإفراغ.
    // لا كتابة إذا انتهت حياة المسودة (نجاح الحفظ) أو اختار المستخدم الخروج دون حفظ.
    // Capture the draft before the controllers are disposed — the write finishes after.
    // No write once the draft is finalized (save succeeded) or the user chose to discard it.
    if (_draftEnabled && _dirty && !_draftFinalized) unawaited(_writeDraft());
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

  /// إعادة المحاولة بعد فشل: تُبطل مرجع النوافذ المستضافة أولاً حتى لا يُقرأ الخطأ المخزّن
  /// Retry after a failure: invalidate the hosted reference first so the cached error is dropped
  Future<void> _retryBootstrap() async {
    if (widget.isHosted) ref.invalidate(tailoringCreateReferenceProvider);
    await _bootstrap();
  }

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
        _scheduleApprovalItemEditor();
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
      // استرجاع المسودة بعد جلب المرجع — خارج علم التعديل فلا يظهر تنبيه الخروج.
      // Restore the draft after the reference lands — outside the dirty flag so the
      // exit prompt never fires on a restored window.
      await _restoreDraftIfAny();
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

  void _scheduleApprovalItemEditor() {
    if (!widget.isApprovalItemEdit || _approvalItemEditorStarted) return;
    _approvalItemEditorStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openApprovalItemEditor());
    });
  }

  Future<void> _openApprovalItemEditor() async {
    final targetModelSeq = widget.approvalModelSeq;
    final targetPieceSeq1 = widget.approvalPieceSeq1;
    var modelIndex = -1;
    var pieceIndex = -1;

    if (targetModelSeq != null) {
      modelIndex = _models.indexWhere(
        (model) => model.serverSeqNo == targetModelSeq,
      );
    } else if (targetPieceSeq1 != null) {
      modelIndex = _models.indexWhere(
        (model) =>
            model.pieces.any((piece) => piece.serverSeqNo1 == targetPieceSeq1),
      );
      if (modelIndex >= 0) {
        pieceIndex = _models[modelIndex].pieces.indexWhere(
          (piece) => piece.serverSeqNo1 == targetPieceSeq1,
        );
      }
    }

    if (modelIndex < 0 ||
        (targetPieceSeq1 != null && pieceIndex < 0) ||
        _contentLocked) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر فتح محرر العنصر المطلوب')),
        );
        Navigator.of(context).pop(false);
      }
      return;
    }

    if (targetModelSeq != null) {
      await _openModelEditor(index: modelIndex);
    } else {
      await _editPiece(_models[modelIndex], pieceIndex);
    }
    if (!mounted) return;

    // المحرران الأصليان يطبّقان النسخة ويحدّثان حالة التعديل بعد ضغط «حفظ».
    // The original editors adopt their working copy and mark the form dirty on Save.
    if (_dirty) await _save();
    if (!mounted) return;
    if (!_approvalItemSaveCompleted) Navigator.of(context).pop(false);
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
    if (_suppressDirty) return;
    // كل إدخال — حتى بعد أول تعديل — يعيد تشغيل مؤقّت المسودة.
    // Every input — even after the first edit — restarts the draft timer.
    _scheduleDraftWrite();
    if (_dirty) return;
    _setDirty(true);
    if (mounted) setState(() {});
  }

  // ─────────────────────────────────────────────────────────────────────────
  // المسودة المحلية: الالتقاط والكتابة والاسترجاع والحذف
  // The local draft: capture, write, restore and delete.
  // ─────────────────────────────────────────────────────────────────────────

  /// إعادة ضبط مؤقّت الكتابة الهادئة / restart the quiet write timer.
  void _scheduleDraftWrite() {
    if (!_draftEnabled || _draftFinalized) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(
      const Duration(milliseconds: 1500),
      () => unawaited(_writeDraft()),
    );
  }

  /// كتابة المسودة إن كان للنموذج ما يستحق الحفظ.
  /// Write the draft when the form holds anything worth keeping.
  Future<void> _writeDraft() async {
    if (!_draftEnabled || _draftFinalized) return;
    final draft = _captureDraft();
    if (draft == null) return;

    final stored = await _draftStore.save(draft);
    if (!stored || !mounted) return;
    final at = draft.savedAt;
    setState(() {
      _draftSavedLabel =
          '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    });
  }

  /// كتابة فورية تتجاوز المؤقّت — عند تبديل النافذة أو الخروج أو انطفاء الشاشة.
  /// An immediate write that bypasses the timer — on window switch, exit or screen-off.
  Future<void> _flushDraft() async {
    if (!_draftEnabled || _draftFinalized) return;
    _draftTimer?.cancel();
    await _writeDraft();
  }

  /// حذف مسودة هذه النافذة وحدها / delete only this window's draft.
  Future<void> _discardDraft() async {
    // العلامة أولاً وبشكل متزامن — يمنع مؤقّتاً أو دورة حياة أو dispose من إعادة كتابتها.
    // The flag first and synchronously — stops a timer, lifecycle event or dispose from re-writing it.
    _draftFinalized = true;
    _draftTimer?.cancel();
    _draftTimer = null;
    await _draftStore.delete(_draftId);
    if (!mounted) return;
    setState(() {
      _draftSavedLabel = null;
      _draftRestored = false;
    });
  }

  /// التقاط المسودة من الحقول الحالية — نفس حقول الحمولة بلا أي تحقق اكتمال.
  /// Capture the draft from the current fields — the payload's fields, no completeness check.
  TailoringLocalDraft? _captureDraft() {
    final hasContent =
        _customer != null ||
        (_newCustomerName?.trim().isNotEmpty ?? false) ||
        _models.isNotEmpty ||
        _refNo.text.trim().isNotEmpty ||
        _phoneCtl.text.trim().isNotEmpty ||
        _details.text.trim().isNotEmpty ||
        _givingNote.text.trim().isNotEmpty ||
        _addressCtl.text.trim().isNotEmpty;
    if (!hasContent) return null;

    return TailoringLocalDraft(
      draftId: _draftId,
      savedAt: DateTime.now(),
      customerLabel:
          _customer?.custName ??
          ((_newCustomerName?.trim().isNotEmpty ?? false)
              ? _newCustomerName!.trim()
              : null),
      billKind: _billKind,
      selectedModel: _selectedModel,
      header: {
        'ref_no': _refNo.text,
        'details': _details.text,
        'giving_note': _givingNote.text,
        'giving_at': _givingAt?.toIso8601String(),
        'measurements_by': _measurementsBy.text,
        'permanent': _permanent,
        'urgent': _urgent,
      },
      customer: {
        'mode': _customer == null ? 'new' : 'existing',
        'option': _customer?.toJson(),
        'new_name': _newCustomerName,
        'phone': _phoneCtl.text,
        'address': _addressCtl.text,
        'worker_type': _workerType,
        'worker': _worker?.toJson(),
      },
      models: [for (final model in _models) tailoringModelDraftToJson(model)],
      finance: {
        'paid': _paid.text,
        'cust_known': _custKnown,
        'credit_account': _creditAccount,
        'deposit_account': _depositAccount,
        'voucher_no': _voucherNo.text,
        'transfer_through': _transferThrough.text,
        'line_discount': _lineDiscount.text,
        'discount': _discount.text,
        'discount_rate': _discountRate.text,
        'cur_price': _curPrice.text,
        'cur_price1': _curPrice1.text,
      },
      piecePrices: {
        for (final model in _models)
          for (final piece in model.pieces)
            piece.localId: piece.price,
      },
    );
  }

  /// استرجاع أجدد مسودة عند الفتح أو مسودة هذه النافذة، ثم تثبيت الملكية عليها.
  /// Restore the newest draft on open or this window's draft, then take ownership.
  Future<void> _restoreDraftIfAny() async {
    if (!_draftEnabled) return;

    TailoringLocalDraft? draft;
    try {
      if (widget.restoreLatestDraft) {
        draft = await _draftStore.readLatest();
        // المسودة المسترجعة تُنقل إلى مفتاح هذه النافذة كي يعرف المضيف مفتاحها.
        // The restored draft moves to this window's key so the host knows its key.
        if (draft != null && draft.draftId != _draftId) {
          await _draftStore.delete(draft.draftId);
        }
      } else if (widget.draftId != null) {
        draft = await _draftStore.read(_draftId);
      }
    } catch (_) {
      draft = null;
    }

    if (draft == null || !mounted) return;
    _applyDraft(draft);
    if (widget.restoreLatestDraft) unawaited(_writeDraft());
  }

  /// ملء الحقول من المسودة بلا إشعال علم التعديل (الاسترجاع ليس تعديلاً جديداً).
  /// Fill the fields from the draft without raising the dirty flag (restore is not a new edit).
  void _applyDraft(TailoringLocalDraft draft) {
    _suppressDirty = true;

    final header = draft.header;
    final customer = draft.customer;
    final finance = draft.finance;

    String textOf(Map<String, dynamic> json, String key) =>
        json[key]?.toString() ?? '';

    _billKind = draft.billKind;
    _refNo.text = textOf(header, 'ref_no');
    _details.text = textOf(header, 'details');
    _givingNote.text = textOf(header, 'giving_note');
    _givingAt = DateTime.tryParse(textOf(header, 'giving_at'));
    if (header['measurements_by'] != null) {
      _measurementsBy.text = textOf(header, 'measurements_by');
    }
    _permanent = header['permanent'] == true;
    _urgent = header['urgent'] == true;

    final option = customer['option'];
    _customer =
        option is Map
            ? TailoringCustomerOption.fromJson(
              Map<String, dynamic>.from(option),
            )
            : null;
    final newName = customer['new_name']?.toString();
    _newCustomerName = (_customer == null && (newName ?? '').isNotEmpty)
        ? newName
        : null;
    _phoneCtl.text = textOf(customer, 'phone');
    _addressCtl.text = textOf(customer, 'address');

    final worker = customer['worker'];
    _worker =
        worker is Map
            ? TailoringWorkerOption.fromDraftJson(
              Map<String, dynamic>.from(worker),
            )
            : null;
    _workerType = customer['worker_type']?.toString();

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
      ..addAll(draft.models.map(tailoringModelDraftFromJson));
    _selectedModel =
        _models.isEmpty
            ? 0
            : draft.selectedModel.clamp(0, _models.length - 1).toInt();

    _paid.text = textOf(finance, 'paid');
    _custKnown = finance['cust_known'] == true;
    _creditAccount =
        finance['credit_account'] is num
            ? (finance['credit_account'] as num).toInt()
            : int.tryParse('${finance['credit_account'] ?? ''}') ??
                _creditAccount;
    _depositAccount =
        finance['deposit_account'] is num
            ? (finance['deposit_account'] as num).toInt()
            : int.tryParse('${finance['deposit_account'] ?? ''}') ??
                _depositAccount;
    _voucherNo.text = textOf(finance, 'voucher_no');
    _transferThrough.text = textOf(finance, 'transfer_through');
    _lineDiscount.text = textOf(finance, 'line_discount');
    _discount.text = textOf(finance, 'discount');
    _discountRate.text = textOf(finance, 'discount_rate');
    _curPrice.text = textOf(finance, 'cur_price');
    _curPrice1.text = textOf(finance, 'cur_price1');

    _draftRestored = true;
    _setDirty(false);
    _suppressDirty = false;
    if (mounted) setState(() {});

    final named = _customer?.custName ?? _newCustomerName;
    if (named != null && named.isNotEmpty) {
      widget.onCustomerNamed?.call(named);
    }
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
      if (ref.read(authNotifierProvider).can(Perm.tailoringDepositManage)) {
        _focusOf('paid').requestFocus();
      }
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
      if (ref.read(authNotifierProvider).can(Perm.tailoringDepositManage)) {
        _focusOf('paid').requestFocus();
      }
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
        'cust_known': _custKnownPayload,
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
      'cust_known': _custKnownPayload,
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
        if (widget.isApprovalItemEdit) {
          _approvalItemSaveCompleted = true;
          Navigator.of(context).pop(true);
          return;
        }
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
      // الحفظ النهائي الناجح وحده يُنهي المسودة.
      // Only a successful final save ends the draft.
      await _discardDraft();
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
          await _retryBootstrap();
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
        await _discardDraft();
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
      // خانات العربون في الملخص تظهر فقط لمن يملك صلاحية إضافة العربون
      // Deposit lines in the summary show only with the add-deposit grant
      if (ref
          .read(authNotifierProvider)
          .can(Perm.tailoringDepositManage)) ...[
        'العربون: ${tailoringNumber(_paidValue)}',
        'المتبقي: ${tailoringNumber(_remaining.abs())}${_remaining < 0 ? ' (رصيد مقدم)' : ''}',
      ],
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
    return auth.can(Perm.tailoringCashierPrint);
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
        const SnackBar(
          content: Text('تعذّرت الطباعة — تحقّق من إعدادات الطابعة'),
        ),
      );
    }
  }

  /// الطباعة التلقائية لسند الكاشير بعد حفظ الفاتورة
  /// Auto-print the cashier receipt after the bill is saved.
  ///
  /// - المفتاح مفعّل + طابعة افتراضية ⇒ طباعة مباشرة (ESC/POS).
  /// - المفتاح مفعّل + لا طابعة ⇒ فتح نافذة الطباعة تلقائياً مع تلميح.
  /// - فشل الاتصال المباشر ⇒ رسالة سبب + فتح نافذة الطباعة البديلة.
  /// - المفتاح متوقف ⇒ لا شيء.
  /// No permission is checked here: the server already guarded the save itself.
  Future<void> _maybeAutoPrintThermal({
    required int billNo,
    required int year,
    int? manualBillNo,
    required double total,
  }) async {
    final key = '$billNo/$year';
    if (_lastAutoPrintedBillKey == key) return;

    final config = ref.read(appConfigNotifierProvider).config;
    if (!config.thermalAutoPrint) return;
    _lastAutoPrintedBillKey = key;

    final data = _thermalReceiptData(
      billNo: billNo,
      year: year,
      manualBillNo: manualBillNo,
      total: total,
    );
    final size = thermalPaperSizeFromValue(config.thermalPaperSize);
    final store = ThermalPrinterStore(ref.read(secureStorageProvider));
    final printer = await store.getDefaultPrinter();

    if (printer != null) {
      try {
        await ThermalPrintService.printReceipt(
          data: data,
          size: size,
          printer: printer,
        );
        return;
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تعذّرت الطباعة التلقائية: $error — سيُفتح بديل الطباعة',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        try {
          await printCuttingBillThermalReceipt(data: data, size: size);
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تعذّرت الطباعة — تحقّق من إعدادات الطابعة'),
            ),
          );
        }
        return;
      }
    }

    // مفتاح مفعّل بلا طابعة افتراضية: تلميح ثم نافذة الطباعة تلقائياً
    // Switch on with no default printer: hint, then open the system print dialog.
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'لم تُحدد طابعة افتراضية — اختر طابعة من إعدادات الفواتير والطباعة',
          ),
        ),
      );
    }
    try {
      await printCuttingBillThermalReceipt(data: data, size: size);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّرت الطباعة — تحقّق من إعدادات الطابعة'),
        ),
      );
    }
  }

  Future<void> _showEditSuccess(TailoringEditSnapshot snapshot) async {
    // تعديل الفاتورة لا يطبع سند الكاشير تلقائياً؛ الطباعة اليدوية متاحة لمن يملك
    // صلاحية طباعة الكاشير فقط.
    // Editing never auto-prints the cashier receipt; manual printing requires its grant.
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
                              canView
                                  ? _SuccessAction.bill
                                  : _SuccessAction.done,
                            ),
                        icon: Icon(
                          canView
                              ? Icons.visibility_rounded
                              : Icons.done_rounded,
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
                    defaultSize: thermalPaperSizeFromValue(
                      ref
                          .read(appConfigNotifierProvider)
                          .config
                          .thermalPaperSize,
                    ),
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
    // الطباعة التلقائية بعد الحفظ — بلا أي فحص صلاحية (فقرة 8 من الخطة)
    // Auto-print after save — no permission check (plan section 8).
    unawaited(
      _maybeAutoPrintThermal(
        billNo: result.billNo,
        year: result.year,
        manualBillNo: result.manualBillNo,
        total: result.total,
      ),
    );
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
                        label: Text(
                          'عرض القيد',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            () => Navigator.of(dialogContext).pop(
                              canView
                                  ? _SuccessAction.bill
                                  : _SuccessAction.done,
                            ),
                        icon: Icon(
                          canView
                              ? Icons.visibility_rounded
                              : Icons.done_rounded,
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
                    defaultSize: thermalPaperSizeFromValue(
                      ref
                          .read(appConfigNotifierProvider)
                          .config
                          .thermalPaperSize,
                    ),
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
    if (_error != null && (_reference == null || widget.isApprovalItemEdit)) {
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
                  _retryBootstrap();
                },
                icon: Icon(Icons.refresh_rounded, size: 18),
                label: Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.isApprovalItemEdit) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: const Center(child: Text('جاري تجهيز المحرر...')),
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
    // واجهة الإنشاء تعرض ثلاثة خيارات: متابعة، حفظ كمسودة والخروج، خروج دون حفظ.
    // واجهة التعديل تُبقي الحوار الثنائي كما هو (المسودة خارج نطاق التعديل).
    // Creation shows three choices: continue, save as draft and exit, exit without
    // saving. Edit keeps the two-button dialog (drafts are creation-only).
    if (_draftEnabled) {
      final choice = await showDialog<_ExitChoice>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('تغييرات غير محفوظة'),
              content: const Text('هل تريد الخروج دون حفظ التعديلات؟'),
              actions: [
                TextButton(
                  onPressed:
                      () => Navigator.of(dialogContext).pop(_ExitChoice.cancel),
                  child: const Text('متابعة التعديل'),
                ),
                TextButton(
                  onPressed:
                      () => Navigator.of(
                        dialogContext,
                      ).pop(_ExitChoice.discard),
                  child: const Text('خروج دون حفظ'),
                ),
                FilledButton(
                  onPressed:
                      () => Navigator.of(
                        dialogContext,
                      ).pop(_ExitChoice.saveDraft),
                  child: const Text('حفظ كمسودة والخروج'),
                ),
              ],
            ),
      );
      if (choice == null || choice == _ExitChoice.cancel || !mounted) return;
      if (choice == _ExitChoice.saveDraft) {
        await _flushDraft();
      } else {
        await _discardDraft();
      }
      if (!mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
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
    if (ref.read(authNotifierProvider).can(Perm.tailoringDepositManage)) {
      _focusOf('paid').requestFocus();
    }
  }

  // ── قسم المال / the money section ──

  Widget _buildFinanceCard() {
    // حقول العربون (العربون/المتبقي/حساب دائن/حساب العربون) تظهر فقط لمن يملك
    // صلاحية «إضافة عربون للفاتورة» — والحجب الحقيقي على الخادم لا هنا.
    // The deposit fields (deposit/remaining/credit/deposit account) show only with
    // the «add deposit» grant — the real block is server-side, not here.
    final canDeposit = ref.watch(
      authNotifierProvider.select((a) => a.can(Perm.tailoringDepositManage)),
    );
    final canMarkKnownCustomer = ref.watch(
      authNotifierProvider.select((a) => a.can(Perm.tailoringKnownCustomer)),
    );
    return TailoringSectionCard(
      title: 'المال',
      icon: Icons.payments_rounded,
      accent: AppColors.accent,
      // «عميل معروف» مربع صغير بجانب عنوان القسم في نفس الصف (طلب المستخدم الحرفي)
      // The known-customer checkbox beside the section title (literal request).
      trailing: canMarkKnownCustomer
          ? InkWell(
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
      )
          : null,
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
          if (canDeposit) ...[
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
                  if (_draftEnabled && _draftSavedLabel != null)
                    Text(
                      'مسودة محفوظة $_draftSavedLabel',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.success,
                      ),
                    ),
                  if (_draftEnabled && _draftRestored)
                    Text(
                      'استُعيدت مسودة — تحقق من الأرقام',
                      style: TextStyle(fontSize: 10, color: AppColors.info),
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

