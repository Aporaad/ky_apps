// ignore_for_file: unnecessary_null_comparison

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_parse.dart';
import '../../data/repositories/tailoring_create_repository.dart';
import '../providers/tailoring_create_providers.dart';
import '../widgets/create/tailoring_centered_dialog.dart';
import '../widgets/tailoring_section_card.dart';
import '../../../customers/presentation/screens/customer_statement_screen.dart';
import '../../../finance/data/models/finance_document_key.dart';
import '../../../finance/presentation/screens/entry_view_screen.dart';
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
  const CreateInvoiceScreen({super.key});

  @override
  ConsumerState<CreateInvoiceScreen> createState() =>
      _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen> {
  final CancelToken _cancel = CancelToken();

  // ── العميل / the customer ──
  TailoringCustomerOption? _customer;
  String? _newCustomerName;

  /// هاتف الفاتورة — قابل للتعديل يدوياً بعد الالتقاق التلقائي.
  /// The bill phone — editable by hand after the automatic capture.
  final TextEditingController _phoneCtl = TextEditingController();

  /// عنوان الفاتورة — يُحفظ في SALES_BILL.ADDRESS (قابل للتعديل بعد الالتقاط التلقائي).
  /// The bill address — saved to SALES_BILL.ADDRESS (editable after the automatic capture).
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
  bool _custKnown = false;
  int? _creditAccount = 41210001;

  /// حساب العربون — يأتي من صندوق المستخدم أو الصندوق الرئيسي في المرجع.
  /// The deposit account — from the user's cash box or the main one in the reference.
  int? _depositAccount;

  bool _saving = false;
  String? _error;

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

  /// إجمالي المسودة — للعرض فقط؛ الخادم يعيد الحساب / the draft total — display only.
  double get _total => _models.fold(0, (sum, m) => sum + m.total);

  /// عدد القطع / the piece count.
  int get _piecesCount => _models.fold(0, (sum, m) => sum + m.pieces.length);

  /// المتبقي المعروض / the displayed remaining.
  double get _remaining => _total - _paidValue;

  double get _paidValue => double.tryParse(_paid.text.trim()) ?? 0;

  @override
  void initState() {
    super.initState();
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
      _focusOf('address'),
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
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final reference = await repo.fetchReference(cancelToken: _cancel);
      final numbers = await repo.fetchNextNumbers(cancelToken: _cancel);

      if (!mounted) return;

      setState(() {
        _reference = reference;
        _numbers = numbers;
        // حساب العربون الافتراضي من APP_USERS.CASH_ACC_NO أو الصندوق الرئيسي
        // The default deposit account from APP_USERS.CASH_ACC_NO or the main cash box.
        _depositAccount =
            reference.defaultCashAccount ?? _depositAccount ?? 12110001;
        _details.text =
            numbers.manualBillNo == null
                ? ''
                : 'عليكم فاتورة تفصيل آجلة رقم ${numbers.manualBillNo}';
      });
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.displayMessage);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _error = 'تعذّر جلب مرجع الإنشاء');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // العميل: النافذتان المنفصلتان والهاتف التلقائي
  // The customer: two separate windows and the automatic phone step.
  // ─────────────────────────────────────────────────────────────────────────

  /// نافذة اختيار عميل موجد — البحث + مربع «ربط بجاري العاملين» الصغير في الشريط العلوي.
  /// The pick-existing window — search plus the small worker-link checkbox in the top bar.
  Future<void> _openCustomerPicker() async {
    await showTailoringCenteredDialog<void>(
      context: context,
      title: 'اختيار عميل',
      icon: Icons.person_search_rounded,
      titleExtra: _workerLinkCheckbox(),
      builder:
          (_) => _CustomerSearchListBody(
            repo: ref.read(tailoringCreateRepositoryProvider),
            cancelToken: _cancel,
            onCustomerPicked: _applyCustomer,
          ),
    );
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
          });
        } else {
          setState(() {
            _workerType = 'employee';
            _worker = null;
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
  /// The separate new-customer window — the name and the phone only.
  Future<void> _openNewCustomer() async {
    final pick = await showTailoringCenteredDialog<TailoringCustomerPick>(
      context: context,
      title: 'عميل جديد',
      icon: Icons.person_add_alt_rounded,
      maxWidth: 420,
      builder: (_) => _NewCustomerBody(),
    );

    if (!mounted || pick == null) return;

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
      return;
    }

    final customer = pick.customer!;

    setState(() {
      _customer = customer;
      _newCustomerName = null;
      _phoneCtl.clear();
      // العنوان يُلتقط من ملف العميل ويبقى قابلاً للتعديل — يُحفظ في SALES_BILL.ADDRESS
      // The address is captured from the customer's file and stays editable — saved to
      // SALES_BILL.ADDRESS.
      // _addressCtl.text = customer.address ?? '';
    });

    if (customer.stopped) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('العميل موقوف — لا يمكن إصدار فاتورة له'),
          backgroundColor: AppColors.error,
        ),
      );
    }

    await _choosePhoneAutomatically(customer);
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
  int _modelSeqPreview(int index) => (_numbers?.nextShapeSeq ?? 1) + index;

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : null,
      ),
    );
  }

  /// لا موديل بلا عميل — تحقق قبل فتح نافذة الموديل (طلب المستخدم الحرفي).
  /// No model without a customer — checked before the model window opens (literal request).
  bool _ensureCustomerForModel() {
    final hasCustomer =
        _customer != null ||
        (_newCustomerName?.trim().isNotEmpty ?? false);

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
    if (_models.length >= (_reference?.maxModels ?? 100)) {
      _toast('الحد الأقصى ${_reference?.maxModels ?? 100} موديلات للفاتورة');
      return;
    }

    if (!_ensureCustomerForModel()) return;

    await _openModelEditor(isNew: true);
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
      title:
          isNew
              ? 'موديل جديد'
              : 'تعديل الموديل رقم ${_modelSeqPreview(at)}',
      icon: Icons.checkroom_rounded,
      maxWidth: 640,
      maxHeightFactor: 0.9,
      // «تأجيل الطلبات» و«مقاسات سابقة» — زران صغيران في الشريط العلوي للنافذة
      // "Postpone orders" and "previous measurements" — two small title-bar buttons.
      titleExtra: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: deferredFlag,
            builder: (_, on, _) => on
                ? FilledButton(
                    onPressed: () =>
                        editorKey.currentState?.setDeferred(false),
                    style: _smallTitleButtonStyle,
                    child: Text('تأجيل الطلبات', style: TextStyle(fontSize: 11)),
                  )
                : OutlinedButton(
                    onPressed: () => editorKey.currentState?.setDeferred(true),
                    style: _smallTitleButtonStyle,
                    child: Text('تأجيل الطلبات', style: TextStyle(fontSize: 11)),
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
      working.dispose();
      return;
    }

    // موديل «جبزور يد» يفرض العلم على كل أقمشته — بما فيها القديمة (طلب المستخدم الحرفي)
    // A "gabzor hand" model enforces the flag on every fabric, old ones included.
    if (working.gabzorHand) {
      for (var i = 0; i < working.pieces.length; i++) {
        working.pieces[i] = working.pieces[i].copyWith(gabzorHand: true);
      }
    }

    final oldPieces = existing?.pieces.toList() ?? const <TailoringPieceDraft>[];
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
    });

    if (inputsChanged && working.pieces.isNotEmpty) {
      await _requotePieces(working, oldPieces);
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

        final updated = old.withQuote(quote);
        model.pieces[i] = updated;
        _piecePriceControllers[old.localId]?.text = tailoringNumber(
          updated.price,
        );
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

    setState(() {});
    _toast('أُعيد حساب الاستهلاك والتكلفة والسعر لـ $changed قطعة تابعة للموديل');
  }

  void _removeModel(int index) {
    final model = _models[index];

    setState(() {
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
    });
  }

  /// «مقاسات سابقة» — موديل **جديد** يحمل مقاسات ومواصفات موديل سابق للعميل: يفتح
  /// محرراً على نسخة جديدة، فلا يستبدل الموديل الذي أُنشئ للتو ولا أي موديل قائم.
  /// "Previous measurements" — a **new** model carrying a previous model's measurements
  /// and specs: it opens the editor on a fresh copy, replacing neither a just-created
  /// model nor any existing one.
  Future<void> _openPreviousModels() async {
    if (!_ensureCustomerForModel()) return;

    // المقاسات السابقة تُجلب لعميل موجود فعلاً — الاسم الجديد لم يُنشأ بعد.
    // Previous measurements belong to an existing customer — a new name is not created yet.
    if (_customer == null) {
      _toast('اختر عميلاً موجوداً لجلب مقاساته السابقة', error: true);
      return;
    }

    if (_models.length >= (_reference?.maxModels ?? 100)) {
      _toast('الحد الأقصى ${_reference?.maxModels ?? 100} موديلات للفاتورة');
      return;
    }

    try {
      final models = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModels(_customer!.custNo, cancelToken: _cancel);

      if (!mounted) return;

      if (models.isEmpty) {
        _toast('لا مقاسات سابقة لهذا العميل');
        return;
      }

      final listKey = GlobalKey<_PreviousModelsBodyState>();

      final picked =
          await showTailoringCenteredDialog<TailoringPreviousModelRef>(
            context: context,
            title: 'المقاسات السابقة — ${_customer!.label}',
            icon: Icons.history_rounded,
            maxWidth: 620,
            bottomBar: _PreviousModelsBottomBar(bodyKey: listKey),
            builder: (_) => _PreviousModelsBody(
              key: listKey,
              models: models,
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
              custNo: _customer!.custNo,
            ),
          );

      if (!mounted || picked == null) return;

      final detail = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModel(
            // صاحب الموديل المختار — قد يكون من «كل المقاسات» لعميل آخر
            // The picked model's owner — "all measurements" may cross customers.
            picked.custNo ?? _customer!.custNo,
            picked.billNo!,
            picked.year!,
            picked.seqNo!,
            cancelToken: _cancel,
          );

      if (!mounted) return;

      final seed = TailoringModelDraft(family: detail.family)
        ..loadFromPrevious(detail, _reference!);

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
    // لا قماش بلا مقاسات إلزامية صحيحة وبلا مواصفات كاملة (طلب المستخدم الحرفي).
    // No fabric without valid mandatory measurements and complete specs (literal request).
    // الموديل المؤجَّل يتجاوز فحص الحقول الإلزامية / a deferred model skips it.
    final measureError = model.deferred
        ? model.measurementsBoundsError(_measureLabel)
        : model.measurementsError(_measureLabel);

    if (measureError != null) {
      _toast(
        'موديل ${_modelSeqPreview(_models.indexOf(model))}: $measureError',
        error: true,
      );
      return;
    }

    final missing = model.deferred
        ? const <String>[]
        : model.specs.missingRequired();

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
    var fabric = await showTailoringCenteredDialog<TailoringFabricOption>(
      context: context,
      title: 'الخطوة 1: اختيار القماش الرئيسي',
      icon: Icons.palette_rounded,
      maxWidth: 620,
      builder:
          (_) => _FabricMainPickerBody(
            repo: ref.read(tailoringCreateRepositoryProvider),
            cancelToken: _cancel,
          ),
    );

    if (!mounted || fabric == null) return;

    // الخطوة 2: الفرعيات والأعلام — مع زر رجوع للخطوة 1، والإضافة تحسب تلقائياً،
    // ورقم الطلب الفرعي (OHDID) في الشريط السفلي.
    // Step 2: variants and flags — with a back arrow to step 1; adding computes
    // automatically; the sub-order number (OHDID) sits in the bottom bar.
    while (fabric != null) {
      if (!mounted) return;
      final stepFabric = fabric;
      final detailKey = GlobalKey<_FabricDetailBodyState>();

      final piece = await showTailoringCenteredDialog<TailoringPieceDraft>(
        context: context,
        title: 'الخطوة 2:اختيار قماش فرعي',
        icon: Icons.palette_rounded,
        maxWidth: 620,
        maxHeightFactor: 0.9,
        onBack: () {
          if (!mounted) return;
          Navigator.of(context).pop();
        },
        bottomBar: _FabricBottomBar(detailKey: detailKey),
        builder:
            (_) => _FabricDetailBody(
              key: detailKey,
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
              reference: _reference!,
              model: model,
              fabric: stepFabric,
            ),
      );

      if (!mounted) return;

      if (piece != null) {
        setState(() => model.pieces.add(piece));
        return;
      }

      // رجوع بلا إضافة — تعود للخطوة 1 بجلب القائمة من جديد
      // Back without adding — step 1 opens again.
      fabric = await showTailoringCenteredDialog<TailoringFabricOption>(
        context: context,
        title: 'الخطوة 1: القماش الرئيسي',
        icon: Icons.palette_rounded,
        maxWidth: 620,
        builder:
            (_) => _FabricMainPickerBody(
              repo: ref.read(tailoringCreateRepositoryProvider),
              cancelToken: _cancel,
            ),
      );
    }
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

    // العنوان المكتوب في حقل الفاتورة أو عنوان ملف العميل — يُحفظ في SALES_BILL.ADDRESS
    // The typed bill address or the customer file's — saved to SALES_BILL.ADDRESS.
    // final address =
    //     _addressCtl.text.trim().isNotEmpty
    //         ? _addressCtl.text.trim()
    //         : (_customer?.address ?? '');

    return {
      'customer': {
        if (_customer != null) ...{
          'mode': 'existing',
          'cust_no': _customer!.custNo,
          // الهاتف يُحفظ في SALES_BILL.TEL_NO1 (طلب المستخدم الحرفي)
          // The phone is saved to SALES_BILL.TEL_NO1 (the user's literal request).
          if (phone != null) 'phone': phone,
          // if (address.trim().isNotEmpty) 'address': address.trim(),
        } else ...{
          'mode': 'new',
          'name': _newCustomerName?.trim() ?? '',
          if (phone != null) 'phone': phone,
          // if (address.trim().isNotEmpty) 'address': address.trim(),
        },
        if (_workerType != null && _worker?.no != null) ...{
          'worker_type': _workerType,
          'worker_no': _worker!.no,
        },
      },
      'header': {
        'bill_kind': 1,
        if (_refNo.text.trim().isNotEmpty) 'ref_no': _refNo.text.trim(),
        'permanent_cust': _permanent,
        'urgent': _urgent,
        // التاريخ والوقت نصاً في مقدمة ملاحظة المستعجل — لا حقول لهما
        // The date and time as text at the head of the urgent note — no columns exist.
        if (_givingNotePayload() != null) 'giving_note': _givingNotePayload(),
        'measurements_by': _measurementsBy.text.trim(),
        if (_details.text.trim().isNotEmpty) 'details': _details.text.trim(),
      },
      'models': [
        for (final m in _models) ...[
          {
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
        if (_paidValue > 0)
          'cash_account':
              _depositAccount ?? _reference?.defaultCashAccount ?? 12110001,
        if (_voucherNo.text.trim().isNotEmpty)
          'transfer_no': _voucherNo.text.trim(),
      },
    };
  }

  /// تسمية مقياس للرسائل: «الطول (L1)» / a measure's message label.
  String _measureLabel(String key) {
    final upper = key.toUpperCase();
    final label = _reference?.labelFor(upper) ?? upper;

    return '$label ($upper)';
  }

  String? _validationError() {
    if (_customer == null &&
        (_newCustomerName == null || _newCustomerName!.trim().isEmpty)) {
      return 'اختر عميلاً أو أنشئ عميلاً جديداً';
    }

    if (_models.isEmpty) {
      return 'أضف موديلاً واحداً على الأقل من زر «موديل جديد»';
    }

    for (var i = 0; i < _models.length; i++) {
      final m = _models[i];
      final label = 'موديل ${_modelSeqPreview(i)}';

      if (m.family == null) return '$label: اختر نوع الموديل';

      // المقاسات الإلزامية وحدودها الحرفية / the mandatory measurements and bounds.
      // الموديل المؤجَّل يُحفظ بلا الحقول الإلزامية / a deferred model skips them.
      final measureError = m.deferred
          ? m.measurementsBoundsError(_measureLabel)
          : m.measurementsError(_measureLabel);
      if (measureError != null) return '$label: $measureError';

      // المواصفات الإلزامية / the mandatory specs.
      final missing = m.deferred
          ? const <String>[]
          : m.specs.missingRequired();
      if (missing.isNotEmpty) {
        return '$label: المواصفات الإلزامية الناقصة: ${missing.join('، ')}';
      }

      if (m.pieces.isEmpty) return '$label: أضف قطعة واحدة على الأقل';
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

    if (_paidValue == 0 && !_custKnown && _workerType == null) {
      return 'عربون صفر يتطلب «عميل معروف» أو ربط بجاري العاملين';
    }

    if (_urgent && _givingAt == null) {
      return 'موعد الاستلام (تاريخ ووقت) مطلوب عند الاستعجال';
    }

    return null;
  }

  Future<void> _save() async {
    if (_saving) return;

    final error = _validationError();

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final result = await ref
          .read(tailoringCreateRepositoryProvider)
          .saveBill(_buildPayload(), cancelToken: _cancel);

      if (!mounted) return;

      await _showSuccess(result);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.displayMessage),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 5),
        ),
      );
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذّر حفظ الفاتورة — أعد المحاولة'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _showSuccess(TailoringCreateResult result) async {
    final auth = ref.read(authNotifierProvider);
    final canView = auth.can(Perm.tailoringView) || auth.isAdmin;
    final canEntry = auth.can(Perm.journalView) || auth.isAdmin;
    final entryNo = result.entryNo;

    final action = await showTailoringCenteredDialog<_SuccessAction>(
      context: context,
      title: 'تم إنشاء الفاتورة بنجاح',
      icon: Icons.check_circle_rounded,
      iconColor: AppColors.success,
      // زرا «عرض القيد» و«عرض الفاتورة» جنباً إلى جنب في الشريط السفلي
      // The "view entry" and "view bill" buttons side by side in the bottom bar.
      bottomBar: Builder(
        builder:
            (dialogContext) => Row(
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
                    onPressed: () => Navigator.of(dialogContext).pop(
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
      ),
      builder: (_) => _SuccessBody(result: result),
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
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    minScaleFactor: 0.85,
    maxScaleFactor: 1.0,
    child: _buildScreen(context),
  );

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

    return Scaffold(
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
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      scrolledUnderElevation: 2,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      titleSpacing: 0,
      title: Row(
        children: [
          Icon(
            Icons.add_circle_outline_rounded,
            color: AppColors.success,
            size: 21,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إضافة فاتورة تفصيل',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  _numbers == null
                      ? 'جارٍ تجهيز الأرقام…'
                      : 'فاتورة ${_numbers!.billNo ?? '—'} · دفتر ${_numbers!.manualBillNo ?? '—'} · طلب ${_numbers!.ohidPreview ?? '—'}',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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
          _lockedChip('الفئة: عادية'),
          SizedBox(width: 6),
          _lockedChip('النوع: آجل'),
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
                  decoration: _inputDecoration('عليكم فاتورة تفصيل آجلة رقم …'),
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
                  onEditingComplete: () => _chainComplete('measurementsBy'),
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
      () => _givingAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      ),
    );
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
            onPressed: _openNewCustomer,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('عميل جديد', style: TextStyle(fontSize: 11)),
          ),
          SizedBox(width: 6),
          FilledButton(
            onPressed: _openCustomerPicker,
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
                          maxLength: 15,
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
                              borderSide: BorderSide(color: AppColors.primary),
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
                          text: _customer?.accBalance == null
                              ? '—'
                              : _customer!.accBalance! > 0
                                  ? 'عليه ${_customer!.balanceLabel} '
                                  : '${_customer!.balanceLabel} ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: (_customer?.accBalance ?? 0) > 0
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
            // الصف الثالث: عنوان الفاتورة — يُحفظ في SALES_BILL.ADDRESS (طلب المستخدم الحرفي)
            // Row three: the bill address — saved to SALES_BILL.ADDRESS (literal request).
            // Row(
            //   crossAxisAlignment: CrossAxisAlignment.center,
            //   children: [
            //     Text(
            //       'العنوان: ',
            //       style: TextStyle(
            //         fontSize: 12.5,
            //         color: AppColors.textMuted,
            //       ),
            //     ),
            //     Expanded(
            //       child: TextField(
            //         controller: _addressCtl,
            //         focusNode: _focusOf('address'),
            //         textInputAction: TextInputAction.next,
            //         onEditingComplete: () => _chainComplete('address'),
            //         maxLength: 120,
            //         style: TextStyle(
            //           fontSize: 13,
            //           fontWeight: FontWeight.bold,
            //           color: AppColors.textPrimary,
            //         ),
            //         decoration: InputDecoration(
            //           hintText: '—',
            //           hintStyle: TextStyle(
            //             fontSize: 12,
            //             color: AppColors.textMuted,
            //           ),
            //           counterText: '',
            //           isDense: true,
            //           contentPadding: EdgeInsets.symmetric(
            //             horizontal: 8,
            //             vertical: 6,
            //           ),
            //           enabledBorder: UnderlineInputBorder(
            //             borderSide: BorderSide(color: AppColors.border),
            //           ),
            //           focusedBorder: UnderlineInputBorder(
            //             borderSide: BorderSide(color: AppColors.primary),
            //           ),
            //         ),
            //       ),
            //     ),
            //   ],
            // ),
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
            onPressed: _openPreviousModels,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('مقاسات سابقة', style: TextStyle(fontSize: 11)),
          ),
          SizedBox(width: 6),
          FilledButton(
            onPressed: _addModel,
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
              SizedBox(width: 64),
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
                        ? AppColors.primary.withValues(alpha: 0.06)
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
                    width: 64,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _openModelEditor(index: i),
                          child: Icon(
                            Icons.edit_rounded,
                            size: 16,
                            color:
                                i == _selectedModel
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                          ),
                        ),
                        SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _removeModel(i),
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
        onPressed: () => _addPiece(model),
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
              SizedBox(width: 36),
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
              'لا قماش بعد — أضف قطعة واحدة على الأقل للحفظ',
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
              onEditingComplete: () => _focusNextNode(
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
                model.pieces[index] = model.pieces[index].copyWith(price: p);
              },
            ),
          ),
          ),
          SizedBox(
            width: 36,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _editPiece(model, index),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => setState(() => model.pieces.removeAt(index)),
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
      () => TextEditingController(text: tailoringNumber(piece.price)),
    );
  }

  /// نافذة تعديل قماش — الأعلام والسعر ورقم الطلب الفرعي (OHDID)، والحذف متاح منها.
  /// The fabric edit window — the flags, the price and the sub-order number (OHDID), with
  /// delete.
  Future<void> _editPiece(TailoringModelDraft model, int index) async {
    final piece = model.pieces[index];
    final editKey = GlobalKey<_FabricEditBodyState>();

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
                onPressed: () {
                  Navigator.of(context).pop();
                  setState(() => model.pieces.removeAt(index));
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
                onPressed: () => Navigator.of(
                  context,
                ).pop(editKey.currentState?.edited() ?? piece),
                icon: Icon(Icons.check_rounded, size: 17),
                label: Text('حفظ التعديل'),
              ),
            ),
          ],
        ),
      ),
      builder: (_) => _FabricEditBody(key: editKey, piece: piece),
    );

    if (!mounted || updated == null) return;

    setState(() {
      model.pieces[index] = updated;
      _piecePriceControllers[piece.localId]?.text = tailoringNumber(
        updated.price,
      );
    });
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
          SizedBox(height: 8),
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
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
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
                        for (final a in _reference?.creditAccounts ?? const [])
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
                ],
              ),
            ),
            SizedBox(width: 10),
            FilledButton.icon(
              // آخر محطة في سلسلة التنقل — زر حفظ الفاتورة / the chain's last stop.
              focusNode: _saveFocus,
              onPressed: _saving ? null : _save,
              icon:
                  _saving
                      ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : Icon(Icons.save_rounded, size: 17),
              label: Text('حفظ الفاتورة', style: TextStyle(fontSize: 12.5)),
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
/// The separate new-customer body — the name and the phone only.
class _NewCustomerBody extends StatefulWidget {
  const _NewCustomerBody();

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

/// جسم قائمة بحث العملاء — التفاصيل الكاملة لكل عميل بلا إخفاء.
/// The customer search list — every customer's full details, nothing hidden.
class _CustomerSearchListBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final ValueChanged<TailoringCustomerPick> onCustomerPicked;

  const _CustomerSearchListBody({
    required this.repo,
    required this.cancelToken,
    required this.onCustomerPicked,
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
  int _searchVersion = 0;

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
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_results.isEmpty)
          Text(
            'لا نتائج — استخدم زر «عميل جديد» لإنشاء عميل',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          )
        else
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
                    if (c.tel1 != null)
                      Text(
                        'الهاتف: ${c.tel1}',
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
class _SpecAutocompleteField extends StatefulWidget {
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

  const _SpecAutocompleteField({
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
  State<_SpecAutocompleteField> createState() => _SpecAutocompleteFieldState();
}

class _SpecAutocompleteFieldState extends State<_SpecAutocompleteField> {
  late final TextEditingController _controller;
  String? _lastPushed;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _displayOf(widget.value));
    _lastPushed = widget.value;
  }

  @override
  void didUpdateWidget(covariant _SpecAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);

    // مزامنة التغيير الخارجي (اقتراحات النوع) مع النص المعروض دون مقاطعة الكتابة
    // Sync external changes (type suggestions) without interrupting active typing.
    if (widget.value != _lastPushed && !widget.focusNode.hasFocus) {
      _controller.text = _displayOf(widget.value);
      _lastPushed = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
    var next = down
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

              // كتابة الاسم كاملاً تختاره مباشرة؛ النص غير المطابق يُرجع لآخر اختيار صحيح
              // Typing an exact name selects it; unmatched text reverts to the last pick.
              final exact = widget.options.where((o) => o.value == t).toList();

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
        onPressed: () => widget.editorKey.currentState?.submit(),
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
  late TailoringGradeOption _grade;
  final Map<TailoringModelDraft, TextEditingController> _beneficiary = {};
  final Map<TailoringModelDraft, TextEditingController> _notes = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonsNum = {};

  /// عقد تركيز حقول النافذة — سلسلة Enter/Tab من أول حقل حتى زر الحفظ.
  /// The window fields' focus nodes — the Enter/Tab chain from the first field to save.
  final Map<String, FocusNode> _focus = {};

  /// إظهار أخطاء الحقول الإلزامية بعد محاولة الحفظ / reveal the mandatory-field errors.
  bool _showErrors = false;

  FocusNode _focusOf(String key) => _focus.putIfAbsent(
    key,
    () => FocusNode(),
  );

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
    final measureError = _deferred
        ? _model.measurementsBoundsError(
            (key) => widget.reference.labelFor(key.toUpperCase()),
          )
        : _model.measurementsError(
            (key) => widget.reference.labelFor(key.toUpperCase()),
          );
    final missing = _deferred ? const <String>[] : _model.specs.missingRequired();

    if (measureError != null || missing.isNotEmpty) {
      setState(() => _showErrors = true);

      showTailoringDialogMessage(
        context,
        measureError ??
            'المواصفات الإلزامية الناقصة: ${missing.join('، ')}',
      );
      return;
    }

    _model.deferred = _deferred;
    Navigator.of(context).pop(true);
  }

  @override
  void initState() {
    super.initState();
    // الفئة الافتراضية: الأولى من قائمة المستخدم (1-A) أو ما يطابق عائلة الموديل
    // The default grade: the first of the user's list (1-A), or the one matching the
    // model family.
    final familyGrade = tailoringFamilyGrade(
      widget.model.family,
      widget.reference,
    );
    _grade =
        tailoringGrades.where((g) => g.label == familyGrade).firstOrNull ??
        tailoringGrades.first;
    if (widget.model.tailorGrade.isEmpty) {
      widget.model.tailorGrade = _grade.display;
    }

    // حرف الفئة يُرسل مع المواصفات ليُخزَّن في TIPPER_TYPE كما في النظام القديم
    // The grade letter rides with the specs into TIPPER_TYPE, as the legacy does.
    widget.model.specs.tipperType = _grade.label;

    // اقتراحات النوع الافتراضية تكمل المواصفات الفارغة عند فتح النافذة كما في النموذج
    // القديم (DEFAULT_REQUESTS) — والمختار يدوياً لا يُمس.
    // The type's default suggestions fill the blank specs on open like the legacy form;
    // a manual pick is never touched.
    widget.model.specs.applySuggestion(
      widget.reference.suggestionFor(widget.model.family ?? 1),
    );
  }

  /// «مقاسات سابقة» من داخل محرر الموديل — نافذة الاختيار ثم تحميل ما اختير في
  /// الموديل المفتوح نفسه. إن كان للموديل مستفيد تُعرض مقاسات ذلك المستفيد لا العميل.
  /// "Previous measurements" inside the model editor — the picker, then the pick loads
  /// into the open model itself. With a beneficiary set, his models show, not the customer's.
  Future<void> openPreviousMeasurements() async {
    final beneficiary = _beneficiaryCtrl().text.trim();
    final byBeneficiary = beneficiary.isNotEmpty;
    final custNo = widget.custNo ?? 0;

    if (!byBeneficiary && custNo <= 0) {
      showTailoringDialogMessage(context, 'اختر العميل أولاً لجلب مقاساته السابقة');
      return;
    }

    try {
      final repo = widget.repo;
      final models = await repo.fetchPreviousModels(
        custNo,
        beneficiary: byBeneficiary ? beneficiary : null,
        cancelToken: widget.cancelToken,
      );

      if (!mounted) return;

      if (models.isEmpty) {
        showTailoringDialogMessage(
          context,
          byBeneficiary ? 'لا مقاسات سابقة لهذا المستفيد' : 'لا مقاسات سابقة لهذا العميل',
        );
        return;
      }

      final listKey = GlobalKey<_PreviousModelsBodyState>();

      final picked = await showTailoringCenteredDialog<TailoringPreviousModelRef>(
        context: context,
        title: byBeneficiary ? 'المقاسات السابقة — $beneficiary' : 'المقاسات السابقة',
        icon: Icons.history_rounded,
        maxWidth: 620,
        bottomBar: _PreviousModelsBottomBar(bodyKey: listKey),
        builder: (_) => _PreviousModelsBody(
          key: listKey,
          models: models,
          repo: repo,
          cancelToken: widget.cancelToken,
          custNo: 0,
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
      loadPrevious(detail);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      showTailoringDialogMessage(context, e.displayMessage);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      showTailoringDialogMessage(context, 'تعذّر جلب المقاسات السابقة');
    }
  }

  /// تحميل موديل سابق في الموديل المفتوح: النوع والفئة والمقاسات والمواصفات.
  /// المستفيد المكتوب لا يُستبدل إن كان موجوداً، وكذلك الملاحظة.
  /// Loading a previous model into the open one: type, grade, measurements and specs.
  /// A typed beneficiary and a typed note are kept.
  void loadPrevious(TailoringPreviousModelDetail d) {
    final typedBeneficiary = _beneficiaryCtrl().text.trim();
    final typedNotes = _notesCtrl().text;

    _model.loadFromPrevious(d, widget.reference);

    if (typedBeneficiary.isNotEmpty) _model.beneficiary = typedBeneficiary;
    if (typedNotes.trim().isNotEmpty) _model.notes = typedNotes;

    _beneficiaryCtrl().text = _model.beneficiary;
    _notesCtrl().text = _model.notes;

    final gradeLetter =
        _model.specs.tipperType ??
        tailoringFamilyGrade(_model.family, widget.reference);

    _grade =
        tailoringGrades.where((g) => g.label == gradeLetter).firstOrNull ??
        tailoringGrades.first;
    _model.tailorGrade = _grade.display;
    _model.specs.tipperType = _grade.label;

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
    if (widget.custNo == null || widget.custNo! <= 0) {
      showTailoringDialogMessage(context, 'اختر العميل أولاً لجلب مستفيده');
      return;
    }

    final picked = await showTailoringCenteredDialog<String>(
      context: context,
      title: 'المستفيدون',
      icon: Icons.people_outline_rounded,
      builder:
          (_) => _BeneficiariesBody(
            repo: widget.repo,
            cancelToken: widget.cancelToken,
            custNo: widget.custNo!,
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
                        _model.family = v;
                        _model.specs.applySuggestion(
                          widget.reference.suggestionFor(v ?? 1),
                        );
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
                  DropdownButtonFormField<TailoringGradeOption>(
                    value: _grade,
                    isExpanded: true,
                    isDense: true,
                    focusNode: _focusOf('grade'),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                    ),
                    decoration: _dec(),
                    // قائمة الفئات الصحيحة الوحيدة كما حددها المستخدم حرفياً
                    // The only correct grade list, exactly as the user defined.
                    items: [
                      for (final g in tailoringGrades)
                        DropdownMenuItem(
                          value: g,
                          child: Text(
                            g.display,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _grade = v ?? tailoringGrades.first;
                        _model.tailorGrade = _grade.display;
                        _model.specs.tipperType = _grade.label;
                        _model.family = tailoringComposeFamily(
                          _model.family,
                          _grade,
                          widget.reference,
                        );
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
          20 +
              TailoringMeasurementsDraft.fields
                  .indexOf(field)
                  .toDouble(),
        TextField(
          controller: _model.measurements.controllers[field],
          focusNode: _focusOf(field),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?$')),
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
          _SpecAutocompleteField(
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
            // «رقم الزر» انتقل إلى نافذة القماش — فهو لكل قماش لا لكل موديل.
            // "Button No" moved to the fabric window — it is per fabric, not per model.
            const SizedBox(width: 8),
            const Spacer(),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specField(
                'com_cabak_type',
                'نوع الكم',
                () => _model.specs.comCabakType,
                (v) => _model.specs.comCabakType = v,
                required: true,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: specField(
                'neck_type',
                'نوع الرقبة',
                () => _model.specs.neckType,
                (v) => _model.specs.neckType = v,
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
                'pocket_or_without',
                'الجيب الجانبي',
                () => _model.specs.pocketOrWithout,
                (v) => _model.specs.pocketOrWithout = v,
                required: true,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: specField(
                'gabzor_type',
                'نوع الجبزور',
                () => _model.specs.gabzorType,
                (v) => _model.specs.gabzorType = v,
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
                'mobile_pocket',
                'جيب الصدر',
                () => _model.specs.mobilePocket,
                (v) => _model.specs.mobilePocket = v,
                required: true,
              ),
            ),
            // «جيب قلم» حُذف نهائياً بقرار المستخدم — يبقى الصف بحقل واحد.
            // "Pen pocket" is deleted for good per the user — the row keeps one field.
            const SizedBox(width: 8),
            const Spacer(),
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

  /// العميل صاحب القائمة — والصفر يعني «بلا عميل» (قائمة مستفيد عبر كل العملاء).
  /// The list's customer — zero means "no customer" (a beneficiary's list across all).
  final int custNo;

  const _PreviousModelsBody({
    super.key,
    required this.models,
    required this.repo,
    required this.cancelToken,
    this.custNo = 0,
  });

  @override
  State<_PreviousModelsBody> createState() => _PreviousModelsBodyState();
}

class _PreviousModelsBodyState extends State<_PreviousModelsBody> {
  final TextEditingController _search = TextEditingController();

  /// نبضة إعادة بناء للشريط السفلي الثابت — يُقرأ عبره حالة القائمة.
  /// A rebuild pulse for the fixed bottom bar — it reads the list state through it.
  final ValueNotifier<int> tick = ValueNotifier<int>(0);

  late List<TailoringPreviousModelRef> _models = widget.models;
  late List<TailoringPreviousModelRef> _filtered = widget.models;
  bool _all = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    tick.dispose();
    super.dispose();
  }

  /// تسمية النطاق المعروض / the shown scope's caption.
  String get scopeLabel =>
      _all ? 'كل مقاسات النظام' : 'مقاسات هذا العميل';

  /// «كل المقاسات» متاح دائماً، والعودة لمقاسات العميل تتطلب عميلاً محدداً.
  /// "All measurements" is always available; returning to the customer's needs one.
  bool get canToggleScope =>
      !_loading && (_all ? widget.custNo > 0 : true);

  void _applySearch(String query) {
    final q = query.trim().toLowerCase();

    setState(() {
      _filtered =
          q.isEmpty
              ? _models
              : _models
                  .where(
                    (m) =>
                        (m.typeName ?? '').toLowerCase().contains(q) ||
                        (m.beneficiary ?? '').toLowerCase().contains(q) ||
                        (m.custName ?? '').toLowerCase().contains(q) ||
                        '${m.billNo}'.contains(q) ||
                        '${m.manualBillNo}'.contains(q),
                  )
                  .toList();
    });
    tick.value++;
  }

  /// التبديل بين مقاسات العميل وكل مقاسات النظام لكل العملاء والمستفيدين.
  /// Switch between the customer's models and every model in the system.
  Future<void> toggleScope() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    tick.value++;

    final all = !_all;

    try {
      final models = await widget.repo.fetchPreviousModels(
        widget.custNo,
        all: all,
        cancelToken: widget.cancelToken,
      );

      if (!mounted) return;
      setState(() {
        _models = models;
        _all = all;
        _loading = false;
      });
      _applySearch(_search.text);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.displayMessage;
        _loading = false;
      });
      tick.value++;
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
      setState(() {
        _error = 'تعذّر جلب كل المقاسات';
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
          style: TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: _all
                ? 'ابحث بالنوع أو المستفيد أو العميل أو رقم الفاتورة'
                : 'ابحث بالنوع أو المستفيد أو رقم الفاتورة',
            hintStyle: TextStyle(fontSize: 12),
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
          ),
          onChanged: _applySearch,
        ),
        SizedBox(height: 8),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(fontSize: 12.5, color: AppColors.error),
          )
        else if (_loading)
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
          for (final m in _filtered)
            InkWell(
              onTap: () => Navigator.of(context).pop(m),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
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
                      'المستفيد: ${m.beneficiary ?? '—'}',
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
                child: body._loading
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : null,
              ),
              SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: body.canToggleScope ? body.toggleScope : null,
                style: _smallTitleButtonStyle,
                icon: Icon(Icons.public_outlined, size: 15),
                // بعد «كل المقاسات» يعود الزر إلى مقاسات العميل إن وُجد عميل
                // After "all", the button returns to the customer's when there is one.
                label: Text(
                  body._all ? 'مقاسات العميل' : 'كل المقاسات',
                  style: TextStyle(fontSize: 11),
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
    Future.microtask(_load);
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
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
          _all ? 'كل مستفيدي النظام' : 'مستفيدو هذا العميل',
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
        if (!_all)
          OutlinedButton.icon(
            onPressed: () => _load(all: true),
            icon: Icon(Icons.groups_rounded, size: 17),
            label: Text('كل المستفيدين', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

/// جسم نافذة نجاح الحفظ / the save-success body.
class _SuccessBody extends StatelessWidget {
  final TailoringCreateResult result;

  const _SuccessBody({required this.result});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TailoringDialogRow(
          label: 'رقم الفاتورة',
          value: '${result.billNo}/${result.year}',
        ),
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

  const _FabricDetailBody({
    super.key,
    required this.repo,
    required this.cancelToken,
    required this.reference,
    required this.model,
    required this.fabric,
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

  /// «رقم الزر» لكل قماش على حدة — يُمهَّد من آخر قطعة في الموديل إن وُجدت.
  /// The per-fabric "button number" — seeded from the model's last piece, if any.
  late final TextEditingController _buttonNo = TextEditingController(
    text: widget.model.pieces.isNotEmpty
        ? (widget.model.pieces.last.buttonNo ?? '')
        : '',
  );
  final TextEditingController _manualPrice = TextEditingController();

  /// إشعار الشريط السفلي بتغير الاقتباس كي يتحدث رقم الطلب الفرعي وزر الإضافة.
  /// Notifies the bottom bar so the OHDID number and the add button refresh.
  final ValueNotifier<TailoringClothQuote?> quoteNotifier =
      ValueNotifier<TailoringClothQuote?>(null);

  @override
  void initState() {
    super.initState();
    // قطعة جديدة ترث «جبزور يد» من موديلها تلقائياً (طلب المستخدم الحرفي)
    // A new piece inherits its model's "gabzor hand" flag automatically (literal request).
    _gabzorHand = widget.model.gabzorHand;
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
      });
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
    // بلا الطول والعرض لا اقتباس — السعر يُدخل يدوياً (الموديل المؤجَّل)
    // Without the length and width there is no quote — the price is manual (deferred).
    if (!m.hasCoreMeasurements) return;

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
        if (quote.defaultPrice != null) {
          _manualPrice.text = tailoringNumber(quote.defaultPrice);
        }
      });
      quoteNotifier.value = quote;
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
  /// The bottom-bar add: validate then close the window with the ready piece.
  void confirmAndPop() {
    final variant = _variant;

    if (variant == null) {
      showTailoringDialogMessage(context, 'اختر القماش الفرعي أولاً');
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
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'السعر (إلزامي — الحساب الآلي غير متاح)',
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
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'السعر (إلزامي — يُدخل يدوياً للموديل المؤجَّل)',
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

  const _FabricBottomBar({required this.detailKey});

  @override
  Widget build(BuildContext context) {
    final state = detailKey.currentState;

    // يستمع للاقتباس عبر الـnotifier كي يتحدث رقم الطلب الفرعي وزر الإضافة فوراً
    // Listens to the quote notifier so the OHDID number and the add button refresh.
    return ValueListenableBuilder<TailoringClothQuote?>(
      valueListenable: state?.quoteNotifier ?? ValueNotifier(null),
      builder: (context, quote, _) {
        final hasVariant = state?._variant != null;
        final ohdid = quote?.ohdidPreview;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // رقم الطلب الفرعي كما يظهر من MULTI_CLOTHS.OHDID — معاينة تقديرية من الخادم
            // The sub-order number from MULTI_CLOTHS.OHDID — a server-side estimate.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'رقم الطلب الفرعي: ',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
                Expanded(
                  child: Text(
                    ohdid == null ? 'يُخصص عند الحفظ' : '$ohdid',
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
              icon: Icon(Icons.add_circle_outline_rounded, size: 18),
              label: Text('إضافة القطعة'),
            ),
          ],
        );
      },
    );
  }
}

/// جسم نافذة تعديل قماش — الأعلام والسعر فقط (القماش ثابت).
/// The fabric edit body — the flags and the price (the fabric itself is fixed).
class _FabricEditBody extends StatefulWidget {
  final TailoringPieceDraft piece;

  const _FabricEditBody({super.key, required this.piece});

  @override
  State<_FabricEditBody> createState() => _FabricEditBodyState();
}

class _FabricEditBodyState extends State<_FabricEditBody> {
  late bool _gabzorHand = widget.piece.gabzorHand;
  late bool _tatryzIn = widget.piece.tatryzIn;
  late bool _habnaDuabl = widget.piece.habnaDuabl;
  late final TextEditingController _tatryzNo = TextEditingController(
    text: widget.piece.tatryzNo?.toString() ?? '',
  );
  late final TextEditingController _price = TextEditingController(
    text: tailoringNumber(widget.piece.price),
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

  /// القطعة بعد تعديل الأعلام والسعر — هي التي تُعتمد في الجدول، لا النسخة الأصلية.
  /// The piece after the flags and price edits — it replaces the original in the table.
  TailoringPieceDraft edited() => widget.piece.copyWith(
    gabzorHand: _gabzorHand,
    tatryzIn: _tatryzIn,
    tatryzNo: _tatryzIn ? int.tryParse(_tatryzNo.text.trim()) : null,
    clearTatryzNo: !_tatryzIn,
    // الفراغ يمسح الرقم / blank clears the number.
    buttonNo: _buttonNo.text.trim(),
    habnaDuabl: _habnaDuabl,
    price: double.tryParse(_price.text.trim()) ?? widget.piece.price,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // رقم الطلب الفرعي (OHDID) كما يعيده اقتياس الخادم عند إضافة القطعة
        // The sub-order number (OHDID) as the server's quote returned it when added.
        _infoLine(
          'رقم الطلب الفرعي',
          widget.piece.ohdidPreview?.toString() ?? 'يُخصص عند الحفظ',
        ),
        _infoLine('القماش الفرعي', '${widget.piece.sanfDno}'),
            _infoLine(
              'الاستهلاك',
              '${tailoringNumber(widget.piece.hinsh1) != null ? '${tailoringNumber(widget.piece.hinsh1)} دبل هنش · ' : ''}'
                  '${tailoringNumber(widget.piece.hinsh)} هنش · '
                  '${tailoringNumber(widget.piece.yards, decimals: 2)} ياردة'
                  '${widget.piece.sharkh != null ? ' · ${widget.piece.sharkh}' : ''}',
            ),
            _infoLine(
              'عرض القماش',
              tailoringWidthDisplay(widget.piece.clothType),
            ),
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
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'^\d{0,7}(\.\d{0,2})?$'),
                ),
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

