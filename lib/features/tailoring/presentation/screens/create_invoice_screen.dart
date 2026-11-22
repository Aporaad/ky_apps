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
  String? _billPhone;
  String? _workerType;
  TailoringWorkerOption? _worker;

  // ── بيانات الطلب / the order data ──
  final TextEditingController _refNo = TextEditingController();
  final TextEditingController _details = TextEditingController();
  final TextEditingController _givingNote = TextEditingController();
  final TextEditingController _givingTime = TextEditingController();
  bool _permanent = false;
  bool _urgent = false;
  DateTime? _givingDate;

  // ── الموديلات / the models ──
  final List<TailoringModelDraft> _models = [TailoringModelDraft(family: 1)];
  int _selectedModel = 0;

  // ── المال / the money ──
  final TextEditingController _paid = TextEditingController(text: '0');
  final TextEditingController _voucherNo = TextEditingController();
  bool _custKnown = false;
  int? _creditAccount = 41210001;
  int? _depositAccount = 12110005;

  bool _saving = false;
  String? _error;

  TailoringCreateReference? _reference;
  TailoringNextNumbers? _numbers;

  TailoringModelDraft get _model => _models[_selectedModel];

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
    _givingTime.dispose();
    _paid.dispose();
    _voucherNo.dispose();
    for (final m in _models) {
      for (final c in m.measurements.controllers.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final repo = ref.read(tailoringCreateRepositoryProvider);
      final reference = await repo.fetchReference(cancelToken: _cancel);
      final numbers = await repo.fetchNextNumbers(cancelToken: _cancel);

      if (!mounted) return;

      setState(() {
        _reference = reference;
        _numbers = numbers;
        _details.text = numbers.manualBillNo == null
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
      builder: (_) => _CustomerSearchListBody(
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
        _billPhone = pick.newPhone;
        _workerType = null;
        _worker = null;
      });
      return;
    }

    final customer = pick.customer!;

    setState(() {
      _customer = customer;
      _newCustomerName = null;
      _billPhone = null;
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

  /// أكثر من رقم ⇒ نافذة اختيار؛ رقم واحد ⇒ يُعتمد مباشرة؛ لا أرقام ⇒ يبقى فارغاً.
  /// Several numbers ⇒ a picker window; one ⇒ adopted directly; none ⇒ empty.
  Future<void> _choosePhoneAutomatically(TailoringCustomerOption customer) async {
    List<String> phones;

    try {
      phones = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPhones(customer.custNo, cancelToken: _cancel);
    } on TailoringCreateException {
      if (!mounted) return;
      phones = [
        if (customer.tel1 != null && customer.tel1!.trim().isNotEmpty) customer.tel1!,
      ];
    } on DioException {
      if (!mounted) return;
      phones = [
        if (customer.tel1 != null && customer.tel1!.trim().isNotEmpty) customer.tel1!,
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

      setState(() => _billPhone = chosen);
      return;
    }

    setState(() => _billPhone = phones.isEmpty ? null : phones.first);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الموديلات: الجدول والمحرر والمقاسات السابقة
  // The models: the table, the editor and the previous measurements.
  // ─────────────────────────────────────────────────────────────────────────

  void _addModel() {
    if (_models.length >= (_reference?.maxModels ?? 20)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('الحد الأقصى ${_reference?.maxModels ?? 20} موديلات للفاتورة'),
        ),
      );
      return;
    }

    setState(() {
      _models.add(TailoringModelDraft(family: 1));
      _selectedModel = _models.length - 1;
    });
    _openModelEditor(_models.length - 1);
  }

  void _removeModel(int index) {
    if (_models.length <= 1) return;
    setState(() {
      for (final c in _models[index].measurements.controllers.values) {
        c.dispose();
      }
      _models.removeAt(index);
      if (_selectedModel >= _models.length) _selectedModel = _models.length - 1;
    });
  }

  /// محرر الموديل داخل نافذة وسطية — حقلان على الأقل في كل سطر، وزر الحفظ ثابت
  /// في الشريط السفلي لا يختفي.
  /// The model editor inside a centred window — at least two fields per row, and the
  /// save button fixed in the bottom bar, never scrolling away.
  Future<void> _openModelEditor(int index) async {
    setState(() => _selectedModel = index);

    await showTailoringCenteredDialog<void>(
      context: context,
      title: 'موديل ${index + 1}',
      icon: Icons.checkroom_rounded,
      maxWidth: 640,
      maxHeightFactor: 0.9,
      bottomBar: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.check_rounded, size: 17),
          label: Text('حفظ الموديل'),
        ),
      ),
      builder: (_) => _ModelEditorBody(
        model: _models[index],
        reference: _reference!,
        repo: ref.read(tailoringCreateRepositoryProvider),
        cancelToken: _cancel,
        custNo: _customer?.custNo,
        onChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );

    if (mounted) setState(() {});
  }

  Future<void> _openPreviousModels() async {
    if (_customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر العميل أولاً لجلب مقاساته السابقة')),
      );
      return;
    }

    try {
      final models = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModels(_customer!.custNo, cancelToken: _cancel);

      if (!mounted) return;

      if (models.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا مقاسات سابقة لهذا العميل')),
        );
        return;
      }

      final picked = await showTailoringCenteredDialog<TailoringPreviousModelRef>(
        context: context,
        title: 'المقاسات السابقة — ${_customer!.label}',
        icon: Icons.history_rounded,
        maxWidth: 620,
        builder: (_) => _PreviousModelsBody(models: models),
      );

      if (!mounted || picked == null) return;

      final detail = await ref
          .read(tailoringCreateRepositoryProvider)
          .fetchPreviousModel(
            _customer!.custNo,
            picked.billNo!,
            picked.year!,
            picked.seqNo!,
            cancelToken: _cancel,
          );

      if (!mounted) return;

      setState(() {
        _model.loadFromPrevious(detail, _reference!);
      });

      _openModelEditor(_selectedModel);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.displayMessage), backgroundColor: AppColors.error),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الأقمشة: نافذتا خطوة والجدول الرئيسي
  // The fabrics: the two step windows and the main table.
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _addPiece(TailoringModelDraft model) async {
    if (model.measurements.valueOf('l1') == null ||
        model.measurements.valueOf('l5') == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أدخل الطول (L1) والعرض (L5) في الموديل أولاً'),
          backgroundColor: AppColors.error,
        ),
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
      builder: (_) => _FabricMainPickerBody(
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
        builder: (_) => _FabricDetailBody(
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
        builder: (_) => _FabricMainPickerBody(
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
    final phone = _billPhone ??
        (_customer?.tel1 != null && _customer!.tel1!.trim().isNotEmpty
            ? _customer!.tel1!.trim()
            : null);

    return {
      'customer': {
        if (_customer != null) ...{
          'mode': 'existing',
          'cust_no': _customer!.custNo,
          if (phone != null) 'phone': phone,
        } else ...{
          'mode': 'new',
          'name': _newCustomerName?.trim() ?? '',
          if (_billPhone != null) 'phone': _billPhone,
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
        if (_givingDate != null) 'giving_date': _isoDate(_givingDate!),
        if (_givingTime.text.trim().isNotEmpty)
          'giving_time': double.tryParse(_givingTime.text.trim()),
        if (_givingNote.text.trim().isNotEmpty)
          'giving_note': _givingNote.text.trim(),
        if (_details.text.trim().isNotEmpty) 'details': _details.text.trim(),
      },
      'models': [
        for (final m in _models) ...[
          {
            'shape_style_no': m.family ?? 1,
            if (m.beneficiary.trim().isNotEmpty) 'beneficiary': m.beneficiary.trim(),
            if (m.notes.trim().isNotEmpty) 'notes': m.notes.trim(),
            'gabzor_hand': m.gabzorHand,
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
        if (_paidValue > 0) 'cash_account': _depositAccount ?? 12110005,
        if (_voucherNo.text.trim().isNotEmpty) 'voucher_no': _voucherNo.text.trim(),
      },
    };
  }

  String? _validationError() {
    if (_customer == null &&
        (_newCustomerName == null || _newCustomerName!.trim().isEmpty)) {
      return 'اختر عميلاً أو أنشئ عميلاً جديداً';
    }

    for (var i = 0; i < _models.length; i++) {
      final m = _models[i];
      final label = 'موديل ${i + 1}';

      if (m.family == null) return '$label: اختر نوع الموديل';
      if (m.measurements.valueOf('l1') == null) return '$label: الطول (L1) مطلوب';
      if (m.measurements.valueOf('l5') == null) return '$label: العرض (L5) مطلوب';
      if ((m.specs.buttonType ?? '').trim().isEmpty) {
        return '$label: نوع الأزرار مطلوب';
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

    if (_urgent && _givingDate == null) {
      return 'موعد الاستلام مطلوب عند الاستعجال';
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
    final canView = ref
            .read(authNotifierProvider.select((a) => a.can(Perm.tailoringView))) ||
        ref.read(authNotifierProvider.select((a) => a.isAdmin));

    final openView = await showTailoringCenteredDialog<bool>(
      context: context,
      title: 'تم إنشاء الفاتورة بنجاح',
      icon: Icons.check_circle_rounded,
      iconColor: AppColors.success,
      builder: (_) => _SuccessBody(result: result, canView: canView),
    );

    if (!mounted) return;

    final navigator = Navigator.of(context);

    if (openView == true && canView) {
      navigator.pop();
      navigator.push(
        MaterialPageRoute(
          builder: (_) => CuttingBillViewScreen(
            billKey: CuttingBillKey(billNo: result.billNo, year: result.year),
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

  @override
  Widget build(BuildContext context) {
    if (_error != null && _reference == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline_rounded,
                  color: AppColors.error, size: 44),
              SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, color: AppColors.textPrimary),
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
      body: _reference == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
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
          Icon(Icons.add_circle_outline_rounded, color: AppColors.success, size: 21),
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
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.textMuted),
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
                child: TextField(
                  controller: _refNo,
                  maxLength: 20,
                  style: TextStyle(fontSize: 12),
                  decoration: _inputDecoration('رقم المرجع'),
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
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    onPressed: _pickGivingDate,
                    icon: Icon(Icons.event_rounded, size: 11),
                    label: Text(
                      _givingDate == null
                          ? 'الموعد'
                          : _isoDate(_givingDate!),
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _givingTime,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(fontSize: 10),
                    decoration: _inputDecoration('الساعة'),
                  ),
                ),
                 SizedBox(height: 8),
                Expanded(
                  flex: 5,
                  child:TextField(
                    controller: _givingNote,
                    maxLength: 100,
                    style: TextStyle(fontSize: 13),
                    decoration: _inputDecoration('ملاحظة الاستعجال'),
                  ),
                ),
              ],
            ),
            
          ],
          SizedBox(height: 8),
          TextField(
            controller: _details,
            maxLength: 180,
            style: TextStyle(fontSize: 13),
            decoration: _inputDecoration('عليكم فاتورة تفصيل آجلة رقم …'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickGivingDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _givingDate ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (picked != null) setState(() => _givingDate = picked);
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
            // الصف الأول: اسم العميل | رقم العميل
            // Row one: the name | the customer number.
            _twoValueRow(
              leftLabel: 'اسم العميل',
              leftValue: _customer?.label ?? _newCustomerName ?? '—',
              rightLabel: 'رقم العميل',
              rightValue: _customer != null ? '${_customer!.custNo}' : 'جديد',
            ),
            // الصف الثاني: الهاتف | الرصيد المالي
            // Row two: the phone | the financial balance.
            _twoValueRow(
              leftLabel: 'الهاتف',
              leftValue: _billPhone ?? '—',
              rightLabel: 'الرصيد المالي',
              rightValue: _customer?.accBalance == null
                  ? '—'
                  : '${_customer!.balanceLabel} ريال',
            ),
            if (_customer?.stopped ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'العميل موقوف — لا يمكن إصدار فاتورة له',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.error),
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

  /// صف قيمتين متجاورتين — (تسمية: قيمة) على اليمين و(تسمية: قيمة) على اليسار.
  /// A two-value row — (label: value) on the right and (label: value) on the left.
  Widget _twoValueRow({
    required String leftLabel,
    required String leftValue,
    required String rightLabel,
    required String rightValue,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$leftLabel: ',
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.textMuted),
                ),
                Expanded(
                  child: Text(
                    leftValue,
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
          Expanded(
            flex: 4,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$rightLabel: ',
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.textMuted),
                ),
                Expanded(
                  child: Text(
                    rightValue,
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
              _headerCell('رقم الموديل', flex: 2),
              _headerCell('نوع الموديل', flex: 3),
              _headerCell('المستفيد', flex: 3),
              _headerCell('فئة الخياط', flex: 2),
              SizedBox(width: 64),
            ],
          ),
        ),
        for (var i = 0; i < _models.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: i == _selectedModel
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
                _dataCell('موديل ${i + 1}', flex: 2),
                _dataCell(_familyLabel(_models[i].family), flex: 3),
                _dataCell(
                  _models[i].beneficiary.trim().isEmpty
                      ? '—'
                      : _models[i].beneficiary,
                  flex: 3,
                ),
                _dataCell(_models[i].tailorGrade, flex: 2),
                SizedBox(
                  width: 64,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => _openModelEditor(i),
                        child: Icon(
                          Icons.edit_rounded,
                          size: 16,
                          color: i == _selectedModel
                              ? AppColors.primary
                              : AppColors.textMuted,
                        ),
                      ),
                      SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: _models.length > 1 ? () => _removeModel(i) : null,
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: _models.length > 1
                              ? AppColors.error
                              : AppColors.border,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
      ),
    );
  }

  String _familyLabel(int? family) {
    for (final f in _reference?.families ?? const []) {
      if (f.value == family) return f.label2;
    }
    return 'موديل $family';
  }

  /// قسم أقمشة الموديل المختار — العنوان وزر الإضافة الصغير في نفس الصف.
  /// The selected-model fabrics section — the title and the small add button on one row.
  Widget _buildFabricsSection() {
    final model = _model;

    return TailoringSectionCard(
      title: 'أقمشة الموديل المختار (${model.pieces.length} قطعة)',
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
        // شريط الرأس ثابت بسطرين متوازنين مع صفوف البيانات، ولا يتكسر مهما كان الحجم
        // The fixed two-line header aligned with the data rows, never breaking.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _headerCell('رقم القماش', flex: 4),
                  _headerCell('اسم القماش الفرعي', flex: 5),
                  _headerCell('اللون', flex: 3),
                  _headerCell('عرض القماش', flex: 3),
                ],
              ),
              Row(
                children: [
                  _headerCell('دبل هنش', flex: 2),
                  _headerCell('ياردة', flex: 2),
                  _headerCell('هنش', flex: 2),
                  _headerCell('شرخ', flex: 2),
                  _headerCell('سعر البيع', flex: 3),
                  SizedBox(width: 56),
                ],
              ),
            ],
          ),
        ),
        if (model.pieces.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(9)),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'لا قماش بعد — أضف قطعة واحدة على الأقل للحفظ',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          )
        else
          for (var i = 0; i < model.pieces.length; i++)
            _fabricRow(model, i),
      ],
    );
  }

  /// صف قماش بسطرين: (الرقم/الاسم/اللون/العرض) ثم (الاستهلاك/السعر) + التعديل والحذف.
  /// A two-line fabric row: (number/name/color/width) then (consumption/price) with
  /// edit and delete.
  Widget _fabricRow(TailoringModelDraft model, int index) {
    final piece = model.pieces[index];
    final warning = piece.availabilityWarningText;
    final priceCtrl = _piecePriceController(piece);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dataCell('${piece.sanfDno}', flex: 4),
              _dataCell(piece.clothName, flex: 5),
              _dataCell(piece.colorText ?? '—', flex: 3),
              _dataCell(tailoringWidthDisplay(piece.clothType), flex: 3),
            ],
          ),
          SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _dataCell(tailoringNumber(piece.hinsh1, decimals: 1), flex: 2),
              _dataCell(tailoringNumber(piece.yards, decimals: 2), flex: 2),
              _dataCell(tailoringNumber(piece.hinsh, decimals: 1), flex: 2),
              _dataCell(piece.sharkh ?? '—', flex: 2),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d{0,7}(\.\d{0,2})?$')),
                  ],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  decoration: _inputDecoration(null),
                  onChanged: (v) {
                    final p = double.tryParse(v.trim()) ?? 0;
                    model.pieces[index] =
                        model.pieces[index].copyWith(price: p);
                  },
                ),
              ),
              SizedBox(
                width: 56,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _editPiece(model, index),
                      child: Icon(Icons.edit_rounded,
                          size: 15, color: AppColors.primary),
                    ),
                    SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => setState(() => model.pieces.removeAt(index)),
                      child: Icon(Icons.delete_outline_rounded,
                          size: 15, color: AppColors.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (piece.sharkh != null || warning != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (piece.sharkh != null)
                    Text(
                      piece.sharkh!,
                      style: TextStyle(
                          fontSize: 10.5, color: AppColors.warning),
                    ),
                  if (warning != null) ...[
                    SizedBox(width: 6),
                    Icon(Icons.warning_amber_rounded,
                        size: 12, color: AppColors.warning),
                    Expanded(
                      child: Text(
                        warning,
                        style: TextStyle(
                            fontSize: 10.5, color: AppColors.warning),
                      ),
                    ),
                  ],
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

  /// نافذة تعديل قماش — الأعلام والسعر، والحذف متاح منها.
  /// The fabric edit window — the flags and the price, with delete.
  Future<void> _editPiece(TailoringModelDraft model, int index) async {
    final piece = model.pieces[index];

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
                onPressed: () => Navigator.of(context).pop(piece),
                icon: Icon(Icons.check_rounded, size: 17),
                label: Text('حفظ التعديل'),
              ),
            ),
          ],
        ),
      ),
      builder: (_) => _FabricEditBody(piece: piece),
    );

    if (!mounted || updated == null) return;

    setState(() {
      model.pieces[index] = updated;
      _piecePriceControllers[piece.localId]?.text =
          tailoringNumber(updated.price);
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
                width: 100,
                child: Text(
                  'العربون',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _paid,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d{0,7}(\.\d{0,2})?$')),
                  ],
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold),
                  decoration: _inputDecoration('0'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          _statBox(
            _remaining < 0 ? 'رصيد مقدم' : 'المتبقي',
            tailoringNumber(_remaining.abs()),
          ),
          SizedBox(height: 8),
          _fieldLabel('الحساب الدائن'),
          DropdownButtonFormField<int>(
            value: _creditAccount,
            isExpanded: true,
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            decoration: _inputDecoration(null),
            items: [
              for (final a in _reference?.creditAccounts ?? const [])
                DropdownMenuItem(
                    value: a.accNo,
                    child: Text(a.label, overflow: TextOverflow.visible)),
            ],
            onChanged: (v) => setState(() => _creditAccount = v),
          ),
          const SizedBox(height: 8),
          _fieldLabel('حساب العربون'),
          DropdownButtonFormField<int>(
            value: _depositAccount,
            isExpanded: true,
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            decoration: _inputDecoration(null),
            items: [
              if ((_reference?.cashAccounts ?? const []).isNotEmpty)
                const DropdownMenuItem(
                  enabled: false,
                  child: Text(
                    '— الصناديق النقدية —',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted),
                  ),
                ),
              for (final a in _reference?.cashAccounts ?? const [])
                DropdownMenuItem(
                    value: a.accNo,
                    child: Text(a.label, overflow: TextOverflow.visible)),
              if ((_reference?.bankAccounts ?? const []).isNotEmpty)
                const DropdownMenuItem(
                  enabled: false,
                  child: Text(
                    '— الحسابات البنكية والمحافظ —',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted),
                  ),
                ),
              for (final a in _reference?.bankAccounts ?? const [])
                DropdownMenuItem(
                    value: a.accNo,
                    child: Text(a.label, overflow: TextOverflow.visible)),
            ],
            onChanged: (v) => setState(() => _depositAccount = v),
          ),
          // اختيار حساب بنك (محافظ/صرافة) يُظهر رقم الحوالة البنكية
          // Picking a bank (wallet/exchange) account reveals the bank transfer number.
          if (_depositIsBank) ...[
            SizedBox(height: 8),
            TextField(
              controller: _voucherNo,
              maxLength: 20,
              style: TextStyle(fontSize: 13),
              decoration: _inputDecoration('رقم الحوالة'),
            ),
          ],
        ],
      ),
    );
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
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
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
                        fontSize: 10.5, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child:
                          CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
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
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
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
            color: value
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

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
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
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('اسم العميل مطلوب')),
              );
              return;
            }
            Navigator.of(context)
                .pop(TailoringCustomerPick.newCustomer(name, _phone.text.trim()));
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
      final results =
          await widget.repo.searchCustomers(query, cancelToken: _cancel);
      if (!mounted || version != _searchVersion) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e) || version != _searchVersion) return;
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: AppColors.border)),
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
                          fontSize: 11, color: AppColors.textMuted),
                    ),
                    if (c.tel1 != null)
                      Text(
                        'الهاتف: ${c.tel1}',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    if (c.accBalance != null)
                      Text(
                        'الرصيد المالي: ${c.balanceLabel} ريال',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    if (c.stopped)
                      Text(
                        'موقوف — لا يمكن إصدار فاتورة له',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.error),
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
class _ModelEditorBody extends StatefulWidget {
  final TailoringModelDraft model;
  final TailoringCreateReference reference;
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final int? custNo;
  final VoidCallback onChanged;

  const _ModelEditorBody({
    required this.model,
    required this.reference,
    required this.repo,
    required this.cancelToken,
    required this.custNo,
    required this.onChanged,
  });

  @override
  State<_ModelEditorBody> createState() => _ModelEditorBodyState();
}

class _ModelEditorBodyState extends State<_ModelEditorBody> {
  late TailoringGradeOption _grade;
  final Map<TailoringModelDraft, TextEditingController> _beneficiary = {};
  final Map<TailoringModelDraft, TextEditingController> _notes = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonNo = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonsNum = {};

  @override
  void initState() {
    super.initState();
    // الفئة الافتراضية: الأولى من قائمة المستخدم (1-A) أو ما يطابق عائلة الموديل
    // The default grade: the first of the user's list (1-A), or the one matching the
    // model family.
    final familyGrade =
        tailoringFamilyGrade(widget.model.family, widget.reference);
    _grade = tailoringGrades.where((g) => g.label == familyGrade).firstOrNull ??
        tailoringGrades.first;
    if (widget.model.tailorGrade.isEmpty) {
      widget.model.tailorGrade = _grade.display;
    }
  }

  TailoringModelDraft get _model => widget.model;

  TextEditingController _beneficiaryCtrl() => _beneficiary.putIfAbsent(
      _model, () => TextEditingController(text: _model.beneficiary));

  TextEditingController _notesCtrl() =>
      _notes.putIfAbsent(_model, () => TextEditingController(text: _model.notes));

  TextEditingController _buttonNoCtrl() => _buttonNo.putIfAbsent(
      _model, () => TextEditingController(text: _model.specs.buttonNo ?? ''));

  TextEditingController _buttonsNumCtrl() => _buttonsNum.putIfAbsent(
      _model,
      () => TextEditingController(
          text: _model.specs.buttonsNum?.toString() ?? ''));

  Future<void> _openBeneficiaries() async {
    if (widget.custNo == null || widget.custNo! <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر العميل أولاً لجلب مستفيده')),
      );
      return;
    }

    final picked = await showTailoringCenteredDialog<String>(
      context: context,
      title: 'المستفيدون',
      icon: Icons.people_outline_rounded,
      builder: (_) => _BeneficiariesBody(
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
                  DropdownButtonFormField<int>(
                    value: _model.family,
                    isExpanded: true,
                    style:
                        TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    decoration: _dec(),
                    items: [
                      for (final f in widget.reference.families)
                        DropdownMenuItem(
                            value: f.value, child: Text(f.label2)),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _model.family = v;
                        _model.specs.applySuggestion(
                            widget.reference.suggestionFor(v ?? 1));
                      });
                      widget.onChanged();
                    },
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
                  DropdownButtonFormField<TailoringGradeOption>(
                    value: _grade,
                    isExpanded: true,
                    isDense: true,
                    style:
                        TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    decoration: _dec(),
                    // قائمة الفئات الصحيحة الوحيدة كما حددها المستخدم حرفياً
                    // The only correct grade list, exactly as the user defined.
                    items: [
                      for (final g in tailoringGrades)
                        DropdownMenuItem(
                            value: g,
                            child: Text(g.display,
                                style: TextStyle(fontSize: 12.5))),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _grade = v ?? tailoringGrades.first;
                        _model.tailorGrade = _grade.display;
                        _model.family = tailoringComposeFamily(
                            _model.family, _grade, widget.reference);
                      });
                      widget.onChanged();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        // الصف الثاني: المستفيد + جبزور يد — حقلان في سطر واحد
        // Row two: the beneficiary + gabzor hand — two fields on one row.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _beneficiaryCtrl(),
                maxLength: 100,
                style: TextStyle(fontSize: 13),
                decoration: _dec('المستفيد (اختياري)'),
                onChanged: (v) => _model.beneficiary = v,
              ),
            ),
            SizedBox(width: 8),
            Flexible(
              child: _chipToggle(
                label: 'جبزور يد',
                value: _model.gabzorHand,
                onChanged: (v) {
                  setState(() => _model.gabzorHand = v);
                  widget.onChanged();
                },
              ),
            ),
            IconButton(
              tooltip: 'المستفيدون',
              icon: Icon(Icons.people_outline_rounded, size: 19),
              onPressed: _openBeneficiaries,
            ),
          ],
        ),
        SizedBox(height: 8),
        _label('المقاسات — الطول (L1) والعرض (L5) إلزاميان'),
        _buildMeasurementsGrid(),
        SizedBox(height: 8),
        _label('المواصفات'),
        _buildSpecsPanel(),
        SizedBox(height: 8),
        TextField(
          controller: _notesCtrl(),
          maxLength: 150,
          style: TextStyle(fontSize: 13),
          decoration: _dec('ملاحظة الموديل (اختيارية)'),
          onChanged: (v) => _model.notes = v,
        ),
      ],
    );
  }

  Widget _buildMeasurementsGrid() {
    final slots = const [
      'l1', 'l2', 'l5', 'l3', 'l6', 'l4', 'l7', 'l8', 'l9', 'l10',
    ];

    // حقلان على الأقل في كل سطر — الصفوف تتكيف مع عرض النافذة
    // At least two fields per row — the rows adapt to the window width.
    return Column(
      children: [
        for (var row = 0; row < slots.length; row += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = row; col < row + 2 && col < slots.length; col++)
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
        TextField(
          controller: _model.measurements.controllers[field],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?$')),
          ],
          style: TextStyle(fontSize: 13),
          decoration: _dec(null),
          onChanged: (value) {
            if (field == 'l1' || field == 'l5') {
              setState(() {
                _model.measurements
                    .applyDefaults(widget.reference.defaultMeasurements);
              });
              widget.onChanged();
            }
          },
        ),
      ],
    );
  }

  Widget _buildSpecsPanel() {
    Widget specDropdown(
      String key,
      String label,
      String? Function() getter,
      void Function(String?) setter, {
      bool required = false,
    }) {
      final options = widget.reference.specs[key] ?? const <TailoringSpecOption>[];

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
          DropdownButtonFormField<String>(
            value: getter() != null && options.any((o) => o.value == getter())
                ? getter()
                : null,
            isExpanded: true,
            isDense: true,
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            decoration: _dec(null),
            // رقم المجموعة بجانب الاسم كما طلب المستخدم
            // The group number beside the name as the user requested.
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o.value,
                  child: Text(
                    o.group == null ? o.value : '${o.value} (${o.group})',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
            ],
            onChanged: (v) {
              setState(() => setter(v));
              widget.onChanged();
            },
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
              child: specDropdown(
                'button_type',
                'نوع الأزرار',
                () => _model.specs.buttonType,
                (v) => _model.specs.buttonType = v,
                required: true,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _buttonNoCtrl(),
                style: TextStyle(fontSize: 13),
                decoration: _dec('رقم الزر'),
                onChanged: (v) => _model.specs.buttonNo = v,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _buttonsNumCtrl(),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(fontSize: 13),
                decoration: _dec('عدد الأزرار'),
                onChanged: (v) =>
                    _model.specs.buttonsNum = int.tryParse(v.trim()),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specDropdown(
                'com_cabak_type',
                'نوع الكم',
                () => _model.specs.comCabakType,
                (v) => _model.specs.comCabakType = v,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: specDropdown(
                'neck_type',
                'نوع الرقبة',
                () => _model.specs.neckType,
                (v) => _model.specs.neckType = v,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specDropdown(
                'pocket_or_without',
                'الجيب الجانبي',
                () => _model.specs.pocketOrWithout,
                (v) => _model.specs.pocketOrWithout = v,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: specDropdown(
                'gabzor_type',
                'نوع الجبزور',
                () => _model.specs.gabzorType,
                (v) => _model.specs.gabzorType = v,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: specDropdown(
                'mobile_pocket',
                'جيب الصدر',
                () => _model.specs.mobilePocket,
                (v) => _model.specs.mobilePocket = v,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: specDropdown(
                'pen_pocket',
                'جيب قلم',
                () => _model.specs.penPocket,
                (v) => _model.specs.penPocket = v,
              ),
            ),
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

  InputDecoration _dec([String? hint]) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
            color: value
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

  const _PreviousModelsBody({required this.models});

  @override
  State<_PreviousModelsBody> createState() => _PreviousModelsBodyState();
}

class _PreviousModelsBodyState extends State<_PreviousModelsBody> {
  final TextEditingController _search = TextEditingController();
  late List<TailoringPreviousModelRef> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.models;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _applySearch(String query) {
    final q = query.trim().toLowerCase();

    setState(() {
      _filtered = q.isEmpty
          ? widget.models
          : widget.models
              .where((m) =>
                  (m.typeName ?? '').toLowerCase().contains(q) ||
                  (m.beneficiary ?? '').toLowerCase().contains(q) ||
                  '${m.billNo}'.contains(q) ||
                  '${m.manualBillNo}'.contains(q))
              .toList();
    });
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
            hintText: 'ابحث بالنوع أو المستفيد أو رقم الفاتورة',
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
        if (_filtered.isEmpty)
          Text(
            'لا نتائج مطابقة',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          )
        else
          for (final m in _filtered)
            InkWell(
              onTap: () => Navigator.of(context).pop(m),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: AppColors.border)),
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
                          fontSize: 11.5, color: AppColors.textMuted),
                    ),
                    Text(
                      'فاتورة ${m.manualBillNo ?? m.billNo} (${m.year}) · '
                      '${m.piecesCount} قطعة · ${m.date ?? '—'}',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
      ],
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
    final names = _names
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
              itemBuilder: (context, index) => Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                      bottom: BorderSide(color: AppColors.border)),
                ),
                child: Text(
                  names[index],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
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
  final bool canView;

  const _SuccessBody({required this.result, required this.canView});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TailoringDialogRow(
            label: 'رقم الفاتورة', value: '${result.billNo}/${result.year}'),
        TailoringDialogRow(
            label: 'الرقم اليدوي', value: result.manualBillNo?.toString() ?? '—'),
        TailoringDialogRow(
            label: 'رقم الطلب (OHID)', value: result.ohid?.toString() ?? '—'),
        TailoringDialogRow(
            label: 'رقم القيد', value: result.entryNo?.toString() ?? '—'),
        TailoringDialogRow(
            label: 'الإجمالي', value: tailoringNumber(result.total)),
        TailoringDialogRow(label: 'العربون', value: tailoringNumber(result.paid)),
        TailoringDialogRow(
          label: result.remaining < 0 ? 'رصيد مقدم' : 'المتبقي',
          value: tailoringNumber(result.remaining.abs()),
        ),
        SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(canView),
          icon: Icon(
            canView ? Icons.visibility_rounded : Icons.done_rounded,
            size: 18,
          ),
          label: Text(canView ? 'عرض الفاتورة' : 'تم'),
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

  const _FabricMainPickerBody({
    required this.repo,
    required this.cancelToken,
  });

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
      final results = await widget.repo
          .searchFabrics(query, cancelToken: widget.cancelToken);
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
      if (!mounted || CancelToken.isCancel(e) || version != _searchVersion) return;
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
          Text(
            _error!,
            style: TextStyle(fontSize: 12, color: AppColors.error),
          )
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: AppColors.border)),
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
                          fontSize: 11, color: AppColors.textMuted),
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

  const _FabricDetailBody({super.key, required this.repo,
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
  final TextEditingController _manualPrice = TextEditingController();

  /// إشعار الشريط السفلي بتغير الاقتباس كي يتحدث رقم الطلب الفرعي وزر الإضافة.
  /// Notifies the bottom bar so the OHDID number and the add button refresh.
  final ValueNotifier<TailoringClothQuote?> quoteNotifier =
      ValueNotifier<TailoringClothQuote?>(null);

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadVariants);
  }

  @override
  void dispose() {
    quoteNotifier.dispose();
    _tatryzNo.dispose();
    _manualPrice.dispose();
    super.dispose();
  }

  Future<void> _loadVariants() async {
    try {
      final variants = await widget.repo
          .fetchFabricVariants(widget.fabric.sanfNo!, cancelToken: widget.cancelToken);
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
    final l1 = m.measurements.valueOf('l1');
    final l5 = m.measurements.valueOf('l5');

    if (l1 == null || l5 == null) return;

    setState(() => _quoting = true);

    try {
      final quote = await widget.repo.quotePiece({
        'shape_style_no': m.family ?? 1,
        'l1': l1,
        if (m.measurements.valueOf('l2') != null) 'l2': m.measurements.valueOf('l2'),
        if (m.measurements.valueOf('l3') != null) 'l3': m.measurements.valueOf('l3'),
        'l5': l5,
        if (m.measurements.valueOf('l8') != null) 'l8': m.measurements.valueOf('l8'),
        if (m.specs.comCabakType != null) 'com_cabak_type': m.specs.comCabakType,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.displayMessage), backgroundColor: AppColors.error),
      );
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
      tatryzNo: _tatryzIn && _tatryzNo.text.trim().isNotEmpty
          ? int.tryParse(_tatryzNo.text.trim())
          : null,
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
    );
  }

  /// الإضافة من الشريط السفلي: تحقق ثم إغلاق النافذة بالقطعة الجاهزة.
  /// The bottom-bar add: validate then close the window with the ready piece.
  void confirmAndPop() {
    final variant = _variant;

    if (variant == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر القماش الفرعي أولاً')),
      );
      return;
    }

    if (_quoting) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('جارٍ حساب الاستهلاك والسعر…')),
      );
      return;
    }

    final quote = _quote;
    final price =
        quote?.defaultPrice ?? double.tryParse(_manualPrice.text.trim()) ?? 0;

    if (price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(quote?.statusMessage ?? 'السعر مطلوب وأكبر من صفر'),
          backgroundColor: AppColors.error,
        ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: _variant?.sanfDno == v.sanfDno
                      ? AppColors.primary.withValues(alpha: 0.06)
                      : null,
                  border:
                      Border(bottom: BorderSide(color: AppColors.border)),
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
                          color: _variant?.sanfDno == v.sanfDno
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
                          fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
        Divider(height: 18),
        // العرض للعرض فقط بصيغة (عرضين/58) — يُجلب من تفاصيل القماش ولا يُختار
        // The width is read-only in the (عرضين/58) form — fetched, never picked.
        _infoLine('عرض القماش',
            _variant == null ? '—' : tailoringWidthDisplay(_variant!.displayWidth)),
        SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _flagChip('جبزور يد', _gabzorHand,
                (v) => setState(() => _gabzorHand = v))),
            SizedBox(width: 6),
            Expanded(child: _flagChip('خبنة دبل', _habnaDuabl,
                (v) => setState(() => _habnaDuabl = v))),
            SizedBox(width: 6),
            Expanded(child: _flagChip('تطريز', _tatryzIn,
                (v) => setState(() => _tatryzIn = v))),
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
                Icon(Icons.warning_amber_rounded,
                    size: 13, color: AppColors.warning),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    quote.availabilityWarning!,
                    style: TextStyle(
                        fontSize: 10.5, color: AppColors.warning),
                  ),
                ),
              ],
            ),
          if (needsManualPrice) ...[
            SizedBox(height: 6),
            TextField(
              controller: _manualPrice,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'السعر (إلزامي — الحساب الآلي غير متاح)',
                labelStyle: TextStyle(fontSize: 11),
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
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

  Widget _flagChip(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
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
            color: value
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
                  style:
                      TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
                Expanded(
                  child: Text(
                    ohdid == null
                        ? 'يُخصص من الخادم عند الحفظ (تقديري)'
                        : '$ohdid (تقديري — يُثبت عند الحفظ)',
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
                  hasVariant ? () => detailKey.currentState?.confirmAndPop() : null,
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

  const _FabricEditBody({required this.piece});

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

  @override
  void dispose() {
    _tatryzNo.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoLine('القماش الفرعي', '${widget.piece.sanfDno}'),
        _infoLine(
            'الاستهلاك',
            '${tailoringNumber(widget.piece.hinsh)} هنش · '
            '${tailoringNumber(widget.piece.yards, decimals: 2)} ياردة'),
        _infoLine('عرض القماش', tailoringWidthDisplay(widget.piece.clothType)),
        SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _flagChip('جبزور يد', _gabzorHand,
                (v) => setState(() => _gabzorHand = v))),
            SizedBox(width: 6),
            Expanded(child: _flagChip('خبنة دبل', _habnaDuabl,
                (v) => setState(() => _habnaDuabl = v))),
            SizedBox(width: 6),
            Expanded(child: _flagChip('تطريز', _tatryzIn,
                (v) => setState(() => _tatryzIn = v))),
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
        SizedBox(height: 8),
        TextField(
          controller: _price,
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

  Widget _flagChip(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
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
            color: value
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

/// تحويل تاريخ إلى YYYY-MM-DD / a date to YYYY-MM-DD.
String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
