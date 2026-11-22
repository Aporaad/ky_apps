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

/// شاشة إنشاء فاتورة تفصيل — العميل أولاً ثم بيانات الطلب ثم الموديلات ثم المال،
/// وكل نوافذ الاختيار تظهر **في منتصف الشاشة** بمسافة فارغة أعلى وأسفل
/// (تصحيحات المستخدم 2026-11-21).
/// The creation screen — customer first, then order data, models, money; every picker
/// window appears **centred** with empty margins above and below (user corrections).
///
/// ── نموذج الموديل (النوع وفئة الخياط والمقاسات والمواصفات) يُحرَّر داخل نافذة وسطية
///    تفتح بالنقر على شريحة الموديل، والواجهة الرئيسية تعرض جدول أقمشة الموديل المختار.
/// ── The model form (type, tailor grade, measurements, specs) is edited inside a centred
///    window opened from the model chip; the main screen shows the selected model's fabrics
///    table.
///
/// ── عرض القماش يُجلب تلقائياً من تاريخ القماش للعرض فقط، ومصدر القماش حُذف نهائياً
///    (دائماً من المحل)، والاستهلاك والسعر يُحسبان تلقائياً عند الضغط على «إضافة».
/// ── The width is fetched from fabric history and shown read-only; the fabric source field
///    is gone (always from the shop); consumption and price compute automatically on add.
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

  // ── الترويسة / the header ──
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
  int? _cashAccount = 12110005;

  bool _saving = false;
  String? _error;

  TailoringCreateReference? _reference;
  TailoringNextNumbers? _numbers;

  TailoringModelDraft get _model => _models[_selectedModel];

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
    }    super.dispose();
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
  // العميل: الاختيار والهاتف والربط / the customer: pick, phone and the link
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _openCustomerPicker() async {
    await showTailoringCenteredDialog<TailoringCustomerPick>(
      context: context,
      title: 'اختيار العميل',
      icon: Icons.person_search_rounded,
      builder: (_) => _CustomerPickerBody(
        repo: ref.read(tailoringCreateRepositoryProvider),
        cancelToken: _cancel,
        currentCustomer: _customer,
        currentWorkerType: _workerType,
        onCustomerPicked: _applyCustomer,
        onWorkerChanged: (type, worker) {
          if (!mounted) return;
          setState(() {
            _workerType = type;
            _worker = worker;
          });
        },
      ),
    );
  }

  /// تطبيق العميل المختار ثم سؤال الهاتف تلقائياً عند تعدد الأرقام.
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

    // عميل موقوف: تحذير فوري — الخادم سيرفض الحفظ / a stopped customer: warn.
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

  /// أكثر من رقم ⇒ نافذة اختيار؛ رقم واحد ⇒ يُعتمد مباشرة؛ لا أرقام ⇒ هاتف الفاتورة فارغ.
  /// Several numbers ⇒ a picker window; one ⇒ adopted directly; none ⇒ the bill's phone
  /// stays empty.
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
  // الموديلات: المحرر والمقاسات السابقة والمستفيدون / models: editor and pickers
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

  /// محرر الموديل داخل نافذة وسطية — النوع وفئة الخياط والمقاسات والمواصفات.
  /// The model editor inside a centred window — type, tailor grade, measurements, specs.
  Future<void> _openModelEditor(int index) async {
    setState(() => _selectedModel = index);

    await showTailoringCenteredDialog<void>(
      context: context,
      title: 'موديل ${index + 1} — النوع والمقاسات والمواصفات',
      icon: Icons.checkroom_rounded,
      maxWidth: 620,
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

      // فتح محرر الموديل فوراً ليراجع ما حُمّل / open the editor right away for review.
      _openModelEditor(_selectedModel);
    } on TailoringCreateException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.displayMessage), backgroundColor: AppColors.error),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // الأقمشة: نافذتا خطوة والجدول الرئيسي / fabrics: two step windows and the table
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
    final fabric = await showTailoringCenteredDialog<TailoringFabricOption>(
      context: context,
      title: 'إضافة قماش — الخطوة 1: القماش الرئيسي',
      icon: Icons.palette_rounded,
      builder: (_) => _FabricMainPickerBody(
        repo: ref.read(tailoringCreateRepositoryProvider),
        cancelToken: _cancel,
      ),
    );

    if (!mounted || fabric == null) return;

    // الخطوة 2: الفرعيات والأعلام، والإضافة تحسب الاستهلاك والسعر تلقائياً
    // Step 2: variants and flags; adding computes consumption and price automatically.
    final piece = await showTailoringCenteredDialog<TailoringPieceDraft>(
      context: context,
      title: 'إضافة قماش — الخطوة 2: ${fabric.label}',
      icon: Icons.palette_rounded,
      maxWidth: 560,
      builder: (_) => _FabricDetailBody(
        repo: ref.read(tailoringCreateRepositoryProvider),
        cancelToken: _cancel,
        reference: _reference!,
        model: model,
        fabric: fabric,
      ),
    );

    if (!mounted || piece == null) return;

    setState(() {
      model.pieces.add(piece);
    });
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
        if (_paidValue > 0) 'cash_account': _cashAccount ?? 12110005,
        if (_voucherNo.text.trim().isNotEmpty) 'voucher_no': _voucherNo.text.trim(),
      },
    };
  }

  String? _validationError() {
    if (_customer == null &&
        (_newCustomerName == null || _newCustomerName!.trim().isEmpty)) {
      return 'اختر عميلاً أو أدخل اسم عميل جديد';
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

    if (_paidValue > 0 && _cashAccount == null) {
      return 'حساب الصندوق مطلوب عند وجود عربون';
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
          content: const Text('تعذّر حفظ الفاتورة — أعد المحاولة'),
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
  // البناء / the build — العميل أولاً ثم بيانات الطلب ثم الموديلات ثم المال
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
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.error, size: 44),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() => _error = null);
                  _bootstrap();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة المحاولة'),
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
                  _buildCustomerCard(),
                  const SizedBox(height: 12),
                  _buildHeaderCard(),
                  const SizedBox(height: 12),
                  _buildModelsSection(),
                  const SizedBox(height: 12),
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
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      titleSpacing: 0,
      title: Row(
        children: [
          Icon(Icons.add_circle_outline_rounded, color: AppColors.success, size: 21),
          const SizedBox(width: 9),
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
                      : 'فاتورة ${_numbers!.billNo ?? '—'} · دفتر ${_numbers!.manualBillNo ?? '—'} · طلب ${_numbers!.ohidPreview ?? '—'} (تقديري)',
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── قسم العميل / the customer section ──

  Widget _buildCustomerCard() {
    final hasCustomer = _customer != null || _newCustomerName != null;

    return TailoringSectionCard(
      title: 'العميل',
      icon: Icons.person_rounded,
      accent: AppColors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!hasCustomer)
            Text(
              'اختر عميلاً موجداً، أو أنشئ عميلاً جديداً من الأزرار أدناه',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            )
          else ...[
            _infoRow(
              'الاسم',
              _customer?.label ?? _newCustomerName ?? '—',
              bold: true,
            ),
            if (_customer != null)
              _infoRow('رقم العميل', '${_customer!.custNo}',
                  danger: _customer!.stopped),
            _infoRow('الهاتف', _billPhone ?? '—'),
            if (_worker != null)
              _infoRow('جاري العاملين', '${_worker!.label} — حساب ${_worker!.accNo}'),
            if (_customer?.stopped ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'العميل موقوف — لا يمكن إصدار فاتورة له',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.error),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _openCustomerPicker,
                icon: const Icon(Icons.person_search_rounded, size: 16),
                label: const Text('اختيار عميل', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                onPressed: _openCustomerPicker,
                icon: const Icon(Icons.person_add_alt_rounded, size: 16),
                label: const Text('عميل جديد', style: TextStyle(fontSize: 12)),
              ),
              if (_workerType != null)
                ActionChip(
                  avatar: const Icon(Icons.close_rounded, size: 15),
                  label: const Text('إزالة ربط العاملين',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () => setState(() {
                    _workerType = null;
                    _worker = null;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value,
      {bool bold = false, bool danger = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: danger ? AppColors.error : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── قسم بيانات الطلب / the order-data section ──

  Widget _buildHeaderCard() {
    return TailoringSectionCard(
      title: 'بيانات الطلب',
      icon: Icons.receipt_long_rounded,
      accent: AppColors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _lockedChip('الفئة: عادية')),
              const SizedBox(width: 8),
              Expanded(child: _lockedChip('النوع: آجل')),
            ],
          ),
          const SizedBox(height: 8),
          _fieldLabel('رقم المرجع'),
          TextField(
            controller: _refNo,
            maxLength: 20,
            style: const TextStyle(fontSize: 13),
            decoration: _inputDecoration('اختياري'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _chipToggle(
                  label: 'زبون مميز',
                  value: _permanent,
                  onChanged: (v) => setState(() => _permanent = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _chipToggle(
                  label: 'مستعجل',
                  value: _urgent,
                  onChanged: (v) => setState(() => _urgent = v),
                ),
              ),
            ],
          ),
          if (_urgent) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickGivingDate,
                    icon: const Icon(Icons.event_rounded, size: 16),
                    label: Text(
                      _givingDate == null
                          ? 'موعد الاستلام (إلزامي)'
                          : _isoDate(_givingDate!),
                      style: const TextStyle(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _givingTime,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 13),
                    decoration: _inputDecoration('الساعة'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _givingNote,
              maxLength: 100,
              style: const TextStyle(fontSize: 13),
              decoration: _inputDecoration('ملاحظة الاستعجال'),
            ),
          ],
          const SizedBox(height: 8),
          _fieldLabel('البيان'),
          TextField(
            controller: _details,
            maxLength: 180,
            style: const TextStyle(fontSize: 13),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
      ),
    );
  }

  // ── قسم الموديلات / the models section ──

  Widget _buildModelsSection() {
    return TailoringSectionCard(
      title: 'الموديلات',
      icon: Icons.checkroom_rounded,
      accent: AppColors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _openPreviousModels,
                icon: const Icon(Icons.history_rounded, size: 15),
                label: const Text('مقاسات سابقة', style: TextStyle(fontSize: 11.5)),
              ),
              const Spacer(),
              if (_models.length > 1)
                IconButton(
                  tooltip: 'حذف الموديل المختار',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.error,
                  ),
                  onPressed: () => _removeModel(_selectedModel),
                ),
              FilledButton.tonalIcon(
                onPressed: _addModel,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('موديل جديد', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _models.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final selected = index == _selectedModel;
                final m = _models[index];

                return ChoiceChip(
                  selected: selected,
                  label: Text(
                    'موديل ${index + 1}${m.family != null ? ' · ${_familyLabel(m.family)}' : ''}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selectedColor: AppColors.primary,
                  onSelected: (_) {
                    setState(() => _selectedModel = index);
                    // النقر على الشريحة يفتح محرر الموديل الوسطي
                    // Tapping the chip opens the centred model editor.
                    _openModelEditor(index);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          _buildFabricsTable(_model),
        ],
      ),
    );
  }

  String _familyLabel(int? family) {
    for (final f in _reference?.families ?? const []) {
      if (f.value == family) return f.label2;
    }
    return 'موديل $family';
  }

  /// جدول أقمشة الموديل المختار — كل تفاصيل القطع ظاهرة في الواجهة الرئيسية.
  /// The selected model's fabrics table — every piece's detail on the main screen.
  Widget _buildFabricsTable(TailoringModelDraft model) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Expanded(
                flex: 5,
                child: Text(
                  'القماش',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Text(
                  'العرض',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Text(
                  'هنش / ياردة',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  'السعر',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.left,
                ),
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
            child: const Text(
              'لا قماش بعد — أضف قطعة واحدة على الأقل للحفظ',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          )
        else
          for (var i = 0; i < model.pieces.length; i++)
            _fabricRow(model, i),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _addPiece(model),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
            label: const Text('إضافة قماش', style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
    );
  }

  Widget _fabricRow(TailoringModelDraft model, int index) {
    final piece = model.pieces[index];
    final warning = piece.availabilityWarningText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
          bottom: index == model.pieces.length - 1
              ? BorderSide(color: AppColors.border)
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Text(
                  piece.clothName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  piece.clothType,
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${tailoringNumber(piece.hinsh)} / ${tailoringNumber(piece.yards, decimals: 2)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        tailoringNumber(piece.price),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        setState(() => model.pieces.removeAt(index));
                      },
                      child: const Icon(Icons.delete_outline_rounded,
                          size: 16, color: AppColors.error),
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
                children: [
                  if (piece.sharkh != null)
                    Text(
                      piece.sharkh!,
                      style: const TextStyle(
                          fontSize: 10.5, color: AppColors.warning),
                    ),
                  if (warning != null) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.warning_amber_rounded,
                        size: 12, color: AppColors.warning),
                    Expanded(
                      child: Text(
                        warning,
                        style: const TextStyle(
                            fontSize: 10.5, color: AppColors.warning),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

  // ── قسم المال / the money section ──

  Widget _buildFinanceCard() {
    return TailoringSectionCard(
      title: 'المال',
      icon: Icons.payments_rounded,
      accent: AppColors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _statBox('الإجمالي', tailoringNumber(_total))),
              const SizedBox(width: 8),
              Expanded(child: _statBox('القطع', '$_piecesCount')),
            ],
          ),
          const SizedBox(height: 8),
          _chipToggle(
            label: 'عميل معروف (يسمح بعربون 0)',
            value: _custKnown,
            onChanged: (v) => setState(() => _custKnown = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 90,
                child: Text(
                  'العربون',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textMuted),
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
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold),
                  decoration: _inputDecoration('0'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _statBox(
            _remaining < 0 ? 'رصيد مقدم' : 'المتبقي',
            tailoringNumber(_remaining.abs()),
          ),
          const SizedBox(height: 8),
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
                    child: Text(a.label, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _creditAccount = v),
          ),
          const SizedBox(height: 8),
          if (_paidValue > 0) ...[
            _fieldLabel('صندوق العربون'),
            DropdownButtonFormField<int>(
              value: _cashAccount,
              isExpanded: true,
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              decoration: _inputDecoration(null),
              items: [
                for (final a in _reference?.cashAccounts ?? const [])
                  DropdownMenuItem(
                      value: a.accNo,
                      child: Text(a.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _cashAccount = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _voucherNo,
              maxLength: 20,
              style: const TextStyle(fontSize: 13),
              decoration: _inputDecoration('رقم الحوالة (إن دُفع بحوالة)'),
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
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _remaining < 0
                        ? 'رصيد مقدم ${tailoringNumber(_remaining.abs())}'
                        : 'المتبقي ${tailoringNumber(_remaining)}',
                    style: const TextStyle(
                        fontSize: 10.5, color: AppColors.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child:
                          CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded, size: 17),
              label: const Text('حفظ الفاتورة', style: TextStyle(fontSize: 12.5)),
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
        style: const TextStyle(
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
      hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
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
              size: 17,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: value ? AppColors.success : AppColors.textMuted,
                  fontWeight: value ? FontWeight.bold : FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

/// نتيجة نافذة اختيار العميل / the customer-pick result.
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

/// جسم نافذة اختيار العميل — البحث، العميل الجديد، وربط جاري العاملين داخلها.
/// The customer-pick body — search, new customer and the worker link, all inside.
class _CustomerPickerBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final TailoringCustomerOption? currentCustomer;
  final String? currentWorkerType;
  final ValueChanged<TailoringCustomerPick> onCustomerPicked;
  final void Function(String? type, TailoringWorkerOption? worker) onWorkerChanged;

  const _CustomerPickerBody({
    required this.repo,
    required this.cancelToken,
    required this.currentCustomer,
    required this.currentWorkerType,
    required this.onCustomerPicked,
    required this.onWorkerChanged,
  });

  @override
  State<_CustomerPickerBody> createState() => _CustomerPickerBodyState();
}

class _CustomerPickerBodyState extends State<_CustomerPickerBody> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _newName = TextEditingController();
  final TextEditingController _newPhone = TextEditingController();
  final CancelToken _cancel = CancelToken();

  List<TailoringCustomerOption> _results = [];
  bool _loading = false;
  bool _showNewForm = false;
  bool _showWorkerLink = false;
  bool _linkWorker = false;
  String? _workerType;
  List<TailoringWorkerOption>? _workerList;
  TailoringWorkerOption? _worker;
  int _searchVersion = 0;

  @override
  void initState() {
    super.initState();
    _workerType = widget.currentWorkerType;
    Future.microtask(() => _run(''));
  }

  @override
  void dispose() {
    _cancel.cancel();
    _search.dispose();
    _newName.dispose();
    _newPhone.dispose();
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

  Future<void> _loadWorkers() async {
    try {
      final workers = await widget.repo.fetchWorkers(cancelToken: _cancel);
      if (!mounted) return;
      setState(() => _workerList = [
            ...?workers['employees'],
            ...?workers['cutters'],
            ...?workers['tailors'],
          ]);
    } on DioException catch (e) {
      if (!mounted || CancelToken.isCancel(e)) return;
    }
  }

  void _commitWorker() {
    widget.onWorkerChanged(_linkWorker ? _workerType : null, _linkWorker ? _worker : null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          autofocus: true,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'ابحث بالاسم أو الهاتف أو الرقم',
            hintStyle: const TextStyle(fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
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
        const SizedBox(height: 8),
        SizedBox(
          height: 210,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _results.isEmpty
                  ? Center(
                      child: Text(
                        'لا نتائج — استخدم «عميل جديد» بالأسفل',
                        style: TextStyle(
                            fontSize: 12.5, color: AppColors.textMuted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final c = _results[index];
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            c.stopped
                                ? Icons.block_rounded
                                : Icons.person_rounded,
                            size: 19,
                            color:
                                c.stopped ? AppColors.error : AppColors.accent,
                          ),
                          title: Text(
                            c.label,
                            style: const TextStyle(fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            'رقم ${c.custNo}${c.tel1 != null ? ' · ${c.tel1}' : ''}',
                            style: const TextStyle(fontSize: 10.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            _commitWorker();
                            Navigator.of(context).pop();
                            widget.onCustomerPicked(
                                TailoringCustomerPick.existing(c));
                          },
                        );
                      },
                    ),
        ),
        const Divider(height: 20),
        // عميل جديد داخل نفس النافذة / new customer inside the same window.
        InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => setState(() => _showNewForm = !_showNewForm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  _showNewForm
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 7),
                Text(
                  'إضافة عميل جديد',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showNewForm) ...[
          TextField(
            controller: _newName,
            maxLength: 150,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'اسم العميل الجديد',
              labelStyle: TextStyle(fontSize: 12),
              counterText: '',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _newPhone,
            maxLength: 15,
            keyboardType: TextInputType.phone,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف (اختياري)',
              labelStyle: TextStyle(fontSize: 12),
              counterText: '',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: () {
              final name = _newName.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('الاسم مطلوب')),
                );
                return;
              }
              _commitWorker();
              Navigator.of(context).pop();
              widget.onCustomerPicked(
                TailoringCustomerPick.newCustomer(name, _newPhone.text.trim()),
              );
            },
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text('استخدام كعميل جديد'),
          ),
          const SizedBox(height: 6),
          Text(
            'الاسم فريد في النظام — إذا وُجد عميل بنفس الاسم سيُرفض الحفظ مع عرض بياناته.',
            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          ),
        ],
        const Divider(height: 20),
        // ربط جاري العاملين داخل نافذة الاختيار / the worker link inside the picker.
        InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            setState(() => _showWorkerLink = !_showWorkerLink);
            if (_showWorkerLink && _workerList == null) _loadWorkers();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  _showWorkerLink
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: AppColors.info,
                ),
                const SizedBox(width: 7),
                Text(
                  'ربط بجاري العاملين',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.info,
                  ),
                ),
                const Spacer(),
                if (_workerType != null)
                  Text(
                    'مربوط',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_showWorkerLink) ...[
          Row(
            children: [
              Expanded(
                child: _chipToggleSmall(
                  label: 'تفعيل الربط',
                  value: _linkWorker || _workerType != null,
                  onChanged: (v) {
                    setState(() => _linkWorker = v);
                    _commitWorker();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: _workerType,
                  isExpanded: true,
                  isDense: true,
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'نوع العامل',
                    labelStyle: TextStyle(fontSize: 11),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'employee',
                        child: Text('موظف', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: 'cutter',
                        child: Text('قصّاص', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: 'tailor',
                        child: Text('خياط', style: TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _workerType = v;
                      _worker = null;
                    });
                    _commitWorker();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_workerType != null)
            SizedBox(
              height: 130,
              child: _workerList == null
                  ? const Center(child: CircularProgressIndicator())
                  : _workerList!
                          .where((w) => w.type == _workerType)
                          .isEmpty
                      ? Center(
                          child: Text(
                            'لا عاملين من هذا النوع',
                            style: TextStyle(
                                fontSize: 11.5, color: AppColors.textMuted),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _workerList!
                              .where((w) => w.type == _workerType)
                              .length,
                          itemBuilder: (context, index) {
                            final list = _workerList!
                                .where((w) => w.type == _workerType)
                                .toList();
                            final w = list[index];
                            return RadioListTile<TailoringWorkerOption>(
                              dense: true,
                              value: w,
                              groupValue: _worker,
                              onChanged: (picked) {
                                setState(() => _worker = picked);
                                _commitWorker();
                              },
                              title: Text(
                                w.label,
                                style: const TextStyle(fontSize: 12.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: w.accNo == null
                                  ? const Text(
                                      'بلا حساب مالي',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.error),
                                    )
                                  : Text('حساب ${w.accNo}',
                                      style: const TextStyle(fontSize: 10)),
                            );
                          },
                        ),
            ),
        ],
      ],
    );
  }

  Widget _chipToggleSmall({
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
              size: 15,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: value ? AppColors.success : AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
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
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 8),
        for (final phone in phones)
          ListTile(
            dense: true,
            leading: const Icon(Icons.phone_rounded, size: 18),
            title: Text(phone, style: const TextStyle(fontSize: 13)),
            onTap: () => Navigator.of(context).pop(phone),
          ),
      ],
    );
  }
}

/// جسم محرر الموديل — النوع وفئة الخياط والمقاسات والمواصفات والمستفيد.
/// The model editor body — type, tailor grade, measurements, specs and beneficiary.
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
  late int? _baseFamily;
  late String _grade;
  final Map<TailoringModelDraft, TextEditingController> _beneficiary = {};
  final Map<TailoringModelDraft, TextEditingController> _notes = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonNo = {};
  final Map<TailoringModelDraft, TextEditingController> _buttonsNum = {};

  @override
  void initState() {
    super.initState();
    _baseFamily = _decomposeBase(widget.model.family);
    _grade = tailoringFamilyGrade(widget.model.family);
    widget.model.beneficiary = widget.model.beneficiary;
  }

  static int? _decomposeBase(int? family) {
    // العائلات ذات الفئات تعود لقطري (1) / graded families decompose to Qatari (1).
    if (family != null && tailoringFamilyGrade(family).isNotEmpty) return 1;
    return family ?? 1;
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
        const SnackBar(content: Text('اختر العميل أولاً لجلب مستفيديه')),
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
    final gradesEnabled = _baseFamily == 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('نوع الموديل'),
                  DropdownButtonFormField<int>(
                    value: _baseFamily,
                    isExpanded: true,
                    style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    decoration: _dec(),
                    items: [
                      for (final f in tailoringBaseFamilies(widget.reference))
                        DropdownMenuItem(
                            value: f.value,
                            child: Text(f.label2,
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _baseFamily = v;
                        if (v != 1) _grade = '';
                        _model.family = tailoringComposeFamily(v, _grade);
                        _model.specs.applySuggestion(
                            widget.reference.suggestionFor(_model.family ?? 1));
                      });
                      widget.onChanged();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'فئة الخياط',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value:
                        gradesEnabled && _grade.isNotEmpty ? _grade : null,
                    isExpanded: true,
                    isDense: true,
                    style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    decoration: _dec(gradesEnabled ? 'بدون فئة' : '—'),
                    items: [
                      const DropdownMenuItem(
                          value: null,
                          child: Text('بدون فئة', style: TextStyle(fontSize: 12))),
                      for (final g in tailoringGrades)
                        DropdownMenuItem(
                            value: g,
                            child: Text(g, style: TextStyle(fontSize: 12))),
                    ],
                    onChanged: gradesEnabled
                        ? (v) {
                            setState(() {
                              _grade = v ?? '';
                              _model.family =
                                  tailoringComposeFamily(_baseFamily, _grade);
                            });
                            widget.onChanged();
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _beneficiaryCtrl(),
                maxLength: 100,
                style: const TextStyle(fontSize: 13),
                decoration: _dec('المستفيد (اختياري)'),
                onChanged: (v) => _model.beneficiary = v,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'المستفيدون',
              icon: const Icon(Icons.people_outline_rounded, size: 19),
              onPressed: _openBeneficiaries,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _chipToggle(
          label: 'جبزور يد',
          value: _model.gabzorHand,
          onChanged: (v) {
            setState(() => _model.gabzorHand = v);
            widget.onChanged();
          },
        ),
        const SizedBox(height: 8),
        _label('المقاسات — الطول (L1) والعرض (L5) إلزاميان'),
        _buildMeasurementsGrid(),
        const SizedBox(height: 8),
        _label('المواصفات'),
        _buildSpecsPanel(),
        const SizedBox(height: 8),
        TextField(
          controller: _notesCtrl(),
          maxLength: 150,
          style: const TextStyle(fontSize: 13),
          decoration: _dec('ملاحظة الموديل (اختيارية)'),
          onChanged: (v) => _model.notes = v,
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.check_rounded, size: 17),
          label: const Text('حفظ الموديل'),
        ),
      ],
    );
  }

  Widget _buildMeasurementsGrid() {
    final slots = const ['l1', 'l5', 'l2', 'l3', 'l4', 'l6', 'l7', 'l8', 'l9', 'l10'];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final field in slots)
          SizedBox(
            width: 126,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.reference.labelFor(field.toUpperCase()),
                        style: TextStyle(
                            fontSize: 10.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (field == 'l1' || field == 'l5')
                      Text(
                        ' *',
                        style:
                            TextStyle(color: AppColors.error, fontSize: 10.5),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                TextField(
                  controller: _model.measurements.controllers[field],
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d{0,3}(\.\d{0,2})?$')),
                  ],
                  style: const TextStyle(fontSize: 13),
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
            ),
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
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (required)
                Text(
                  ' *',
                  style: TextStyle(color: AppColors.error, fontSize: 10.5),
                ),
            ],
          ),
          const SizedBox(height: 3),
          DropdownButtonFormField<String>(
            value: getter() != null && options.any((o) => o.value == getter())
                ? getter()
                : null,
            isExpanded: true,
            isDense: true,
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            decoration: _dec(null),
            // رقم المجموعة بجانب الاسم كما يطلب المستخدم / the group number beside the
            // name as requested.
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o.value,
                  child: Text(
                    o.group == null ? o.value : '${o.value} (${o.group})',
                    style: const TextStyle(fontSize: 11.5),
                    overflow: TextOverflow.ellipsis,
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

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        SizedBox(
          width: 180,
          child: specDropdown(
            'button_type',
            'نوع الأزرار',
            () => _model.specs.buttonType,
            (v) => _model.specs.buttonType = v,
            required: true,
          ),
        ),
        SizedBox(
          width: 120,
          child: TextField(
            controller: _buttonNoCtrl(),
            style: const TextStyle(fontSize: 13),
            decoration: _dec('رقم الزر'),
            onChanged: (v) => _model.specs.buttonNo = v,
          ),
        ),
        SizedBox(
          width: 100,
          child: TextField(
            controller: _buttonsNumCtrl(),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 13),
            decoration: _dec('عدد الأزرار'),
            onChanged: (v) =>
                _model.specs.buttonsNum = int.tryParse(v.trim()),
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'com_cabak_type',
            'نوع الكم',
            () => _model.specs.comCabakType,
            (v) => _model.specs.comCabakType = v,
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'neck_type',
            'نوع الرقبة',
            () => _model.specs.neckType,
            (v) => _model.specs.neckType = v,
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'pocket_or_without',
            'الجيب الجانبي',
            () => _model.specs.pocketOrWithout,
            (v) => _model.specs.pocketOrWithout = v,
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'gabzor_type',
            'نوع الجبزور',
            () => _model.specs.gabzorType,
            (v) => _model.specs.gabzorType = v,
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'mobile_pocket',
            'جيب الصدر',
            () => _model.specs.mobilePocket,
            (v) => _model.specs.mobilePocket = v,
          ),
        ),
        SizedBox(
          width: 190,
          child: specDropdown(
            'pen_pocket',
            'جيب قلم',
            () => _model.specs.penPocket,
            (v) => _model.specs.penPocket = v,
          ),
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
      hintStyle: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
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
              size: 17,
              color: value ? AppColors.success : AppColors.textMuted,
            ),
            const SizedBox(width: 7),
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

/// جسم نافذة المقاسات السابقة / the previous-models body.
class _PreviousModelsBody extends StatelessWidget {
  final List<TailoringPreviousModelRef> models;

  const _PreviousModelsBody({required this.models});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in models)
          ListTile(
            dense: true,
            leading: const Icon(Icons.history_rounded, size: 18),
            title: Text(
              m.label,
              style: const TextStyle(fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${m.piecesCount} قطعة · ${m.date ?? '—'}',
              style: const TextStyle(fontSize: 10.5),
            ),
            onTap: () => Navigator.of(context).pop(m),
          ),
      ],
    );
  }
}

/// جسم نافذة المستفيدين — مستفيدو العميل + زر «كل المستفيدين» من النظام.
/// The beneficiaries body — the customer's plus an "all beneficiaries" system-wide load.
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
  List<String>? _names;
  String? _error;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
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
    if (_error != null) {
      return Text(
        _error!,
        style: const TextStyle(fontSize: 12.5, color: AppColors.error),
      );
    }

    final names = _names;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _all ? 'كل مستفيدي النظام' : 'مستفيدو هذا العميل',
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        const SizedBox(height: 6),
        if (names == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          )
        else if (names.isEmpty)
          const Text(
            'لا مستفيدين مسجلين بعد',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          )
        else
          ...[
            SizedBox(
              height: 240,
              child: ListView.builder(
                itemCount: names.length,
                itemBuilder: (context, index) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.person_outline_rounded, size: 18),
                  title: Text(
                    names[index],
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(names[index]),
                ),
              ),
            ),
          ],
        const SizedBox(height: 8),
        if (!_all)
          OutlinedButton.icon(
            onPressed: () => _load(all: true),
            icon: const Icon(Icons.groups_rounded, size: 17),
            label: const Text('كل المستفيدين', style: TextStyle(fontSize: 12)),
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
        const SizedBox(height: 14),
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

/// الخطوة 1: قائمة الأقمشة الرئيسية (المجموعة 101) — بحث واختيار.
/// Step 1: the main fabrics list (type 101) — search and pick.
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
      final results =
          await widget.repo.searchFabrics(query, cancelToken: widget.cancelToken);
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
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'ابحث باسم القماش',
            hintStyle: const TextStyle(fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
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
        const SizedBox(height: 8),
        if (_error != null)
          Text(
            _error!,
            style: const TextStyle(fontSize: 12, color: AppColors.error),
          )
        else if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_fabrics.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'لا أصناف قماش متوفرة (المجموعة 101) — تأكد من المخزون',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          )
        else
          SizedBox(
            height: 260,
            child: ListView.builder(
              itemCount: _fabrics.length,
              itemBuilder: (context, index) {
                final f = _fabrics[index];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.palette_rounded, size: 17),
                  title: Text(
                    f.label,
                    style: const TextStyle(fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    'متوفر ${tailoringNumber(f.available, decimals: 1)} ياردة'
                    '${f.category != null ? ' · ${f.category}' : ''}',
                    style: const TextStyle(fontSize: 10.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(f),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// الخطوة 2: الفرعيات والأعلام — والإضافة تحسب الاستهلاك والسعر تلقائياً.
/// Step 2: variants and flags — adding computes consumption and price automatically.
class _FabricDetailBody extends StatefulWidget {
  final TailoringCreateRepository repo;
  final CancelToken cancelToken;
  final TailoringCreateReference reference;
  final TailoringModelDraft model;
  final TailoringFabricOption fabric;

  const _FabricDetailBody({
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
  final TextEditingController _manualPrice = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadVariants);
  }

  @override
  void dispose() {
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
        'cloth_type': variant.displayWidth,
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

  void _confirm() {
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
          content: Text(
            quote?.statusMessage ?? 'السعر مطلوب وأكبر من صفر',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      TailoringPieceDraft(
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
      ),
    );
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
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (_loadingVariants)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: CircularProgressIndicator(),
            ),
          )
        else if (variants == null || variants.isEmpty)
          const Text(
            'لا أصناف فرعية متوفرة لهذا القماش',
            style: TextStyle(fontSize: 12, color: AppColors.error),
          )
        else
          SizedBox(
            height: 170,
            child: ListView.builder(
              itemCount: variants.length,
              itemBuilder: (context, index) {
                final v = variants[index];
                final selected = _variant?.sanfDno == v.sanfDno;

                return ListTile(
                  dense: true,
                  selected: selected,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 18,
                    color: selected ? AppColors.primary : AppColors.textMuted,
                  ),
                  title: Text(
                    v.label,
                    style: const TextStyle(fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    'متوفر ${tailoringNumber(v.available, decimals: 1)} ياردة'
                    '${v.colorText != null ? ' · ${v.colorText}' : ''}',
                    style: const TextStyle(fontSize: 10.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    setState(() {
                      _variant = v;
                      _quote = null;
                    });
                    _runQuote();
                  },
                );
              },
            ),
          ),
        const Divider(height: 18),
        // العرض للعرض فقط — يُجلب من تفاصيل القماش ولا يُختار (طلب المستخدم).
        // The width is read-only — fetched from the fabric details, never picked.
        _infoLine('عرض القماش', _variant?.displayWidth ?? '—'),
        _infoLine('مصدر القماش', 'من المحل'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _flagChip('جبزور يد', _gabzorHand,
                (v) => setState(() => _gabzorHand = v))),
            const SizedBox(width: 6),
            Expanded(
                child: _flagChip('خبنة دبل', _habnaDuabl,
                    (v) => setState(() => _habnaDuabl = v))),
            const SizedBox(width: 6),
            Expanded(
                child: _flagChip('تطريز', _tatryzIn,
                    (v) => setState(() => _tatryzIn = v))),
          ],
        ),
        if (_tatryzIn) ...[
          const SizedBox(height: 6),
          TextField(
            controller: _tatryzNo,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'رقم التطريز',
              labelStyle: TextStyle(fontSize: 11),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (_quoting)
          const Row(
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
              style: const TextStyle(fontSize: 11.5, color: AppColors.warning),
            ),
          if (quote.availabilityWarning != null)
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 13, color: AppColors.warning),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    quote.availabilityWarning!,
                    style: const TextStyle(
                        fontSize: 10.5, color: AppColors.warning),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          if (needsManualPrice) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _manualPrice,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'السعر (إلزامي — الحساب الآلي غير متاح)',
                labelStyle: TextStyle(fontSize: 11),
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _variant == null ? null : _confirm,
          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
          label: const Text('إضافة القطعة'),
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
              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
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
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: value ? AppColors.success : AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
