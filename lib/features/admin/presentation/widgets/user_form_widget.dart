import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/permission_check.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/app_user_model.dart';
import '../../data/models/cash_box_model.dart';
import '../providers/cash_boxes_provider.dart';
import '../providers/custody_accounts_provider.dart';
import 'custody_accounts_picker.dart';
import '../providers/security_settings_provider.dart';
import 'cash_box_picker.dart';
import 'financial_account_picker.dart';
import 'permissions_picker_widget.dart';

/// نموذج إنشاء/تعديل مستخدم — نسخة واحدة للحالتين كما يفعل نموذج العميل
/// The create/edit user form — one implementation for both, as the customer form does.
///
/// النموذج يملك الحالة والتحقق ويسلّم حمولة جاهزة إلى `onSubmit`. السبب أن الخادم يعامل هذه
/// المفاتيح معاملة `sometimes`: ما لا يُرسل لا يُمسّ، فالتمييز بين «لم يتغيّر» و«تُرك فارغاً»
/// يجب أن يحدث حيث توجد الحقول وقيمها الأصلية، لا في شاشة لا ترى إلا النتيجة.
/// The form owns state and validation and hands a finished payload to onSubmit, because the API
/// treats these keys as `sometimes`: an unsent key is left untouched. Telling "unchanged" from
/// "cleared" must happen where the fields and their original values live, not in a screen that
/// only sees the outcome.
class UserFormWidget extends ConsumerStatefulWidget {
  /// null تعني إنشاء
  /// Null means create.
  final AppUserModel? existing;

  /// تعديل الذات: الخادم يرفض مفتاح النوع وراية الإدارة، فلا يُرسلا ولا يُعرضا
  /// Self-edit: the server refuses the type and admin-flag keys, so neither is sent nor offered.
  final bool isSelf;

  final Future<void> Function(Map<String, dynamic> payload) onSubmit;
  final void Function(String message) onValidationError;

  const UserFormWidget({
    required this.onSubmit,
    required this.onValidationError,
    this.existing,
    this.isSelf = false,
    super.key,
  });

  bool get isCreate => existing == null;

  @override
  ConsumerState<UserFormWidget> createState() => _UserFormWidgetState();
}

class _UserFormWidgetState extends ConsumerState<UserFormWidget>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// مبدّل التبويبين: «تفاصيل المستخدم» و«الصلاحيات». يبقى التبويبان في الشجرة
  /// (maintainState عبر Visibility) لأن حقول التفاصيل يجب أن تُتحقَّق حتى لو كان
  /// المستخدم على تبويب الصلاحيات عند الضغط على حفظ.
  /// The two-tab switcher. Both tabs stay mounted so the details validators still run while the
  /// permissions tab is open — otherwise a create could pass with empty required fields.
  late final TabController _tabs;
  final TextEditingController _nameEnCtrl = TextEditingController();
  final TextEditingController _nameArCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  final TextEditingController _branchCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  /// الصندوق الافتراضي (`CASH_ACC_NO`) — رقم واحد لا حقل نصّي: الاختيار من صناديق النظام وحدها
  /// The default cash box (`CASH_ACC_NO`) — one number, not a text field: chosen from the
  /// system's boxes only.
  int? _cashAccNo;

  /// اسم الصندوق لحظة الاختيار — عرض فوري قبل أن تصل قائمة الصناديق من الخادم
  /// The box name captured at pick time — instant display before the server list arrives.
  String? _cashAccName;
  // حقل الحساب المالي (ACC_NO): رقمه في المتحكّم، واسمه للعرض عند الاختيار من المنتقي.
  // Financial ledger account (ACC_NO): the number lives in the controller; the resolved
  // name is kept only for display after an in-session pick.
  final TextEditingController _finAccCtrl = TextEditingController();
  String? _finAccName;

  late int _userType;
  late bool _isActivated;
  late bool _isAdmin;
  late bool _allowBankAcc;
  /// مفتوح بdefault مغلق: التعديل لا يرسل كلمة مرور إلا لو صرّح المستخدم بتغييرها
  /// Off by default: an edit never sends a password unless the user opts in to changing it.
  bool _changePassword = false;

  /// المنح كما يحددها المنتقي: تُرسل مع نفس الطلب فينفذها الخادم في معاملة واحدة
  /// The picker's selection: sent with the same request, so the server applies it atomically.
  late Set<String> _selected;

  /// خط أساس المنح عند الفتح — بدونه صار كل حفظ يعيد كتابة منحاً لم يمسّها أحد
  /// The grant baseline at open: without it every save rewrote grants nobody touched.
  late final Set<String> _grantBaseline;

  /// عهود المستخدم من `BOX_USR` — مستقلة عن الصندوق الافتراضي والحساب المالي.
  /// User custody accounts from `BOX_USR`, independent of the default cash and ledger accounts.
  late Set<int> _custodyBoxNos;
  late final Set<int> _custodyBaseline;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final user = widget.existing;
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(_onTabChanged);
    _nameEnCtrl.text = user?.userNameEn ?? '';
    _nameArCtrl.text = user?.userNameAr ?? '';
    _branchCtrl.text = user?.branchNo?.toString() ?? '';
    _cashAccNo = user?.cashAccNo;
    _cashAccName = null;
    _finAccCtrl.text = user?.accNo?.toString() ?? '';
    _finAccName = null;
    _noteCtrl.text = user?.note ?? '';
    _userType = user?.userType ?? 1;
    _isActivated = user?.isActivated ?? true;
    _isAdmin = user?.isAdmin ?? false;
    _allowBankAcc = user?.allowBankAcc ?? false;
    _selected = {...?user?.grantedCodes};
    _grantBaseline = {...?user?.grantedCodes};
    _custodyBoxNos = {...?user?.custodyBoxNos};
    _custodyBaseline = {...?user?.custodyBoxNos};
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _nameEnCtrl.dispose();
    _nameArCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _branchCtrl.dispose();
    _noteCtrl.dispose();
    _finAccCtrl.dispose();
    super.dispose();
  }

  /// هل يُطلب إدخال كلمة مرور الآن؟ الإنشاء دائماً، والتعديل فقط عند تفعيل التغيير
  /// Is a password required right now? Always on create, on edit only when a change is requested.
  bool get _passwordRequired => widget.isCreate || _changePassword;

  /// يعيد الرسم عند تغيير التبويب ليُقلَب ظهور المحتويين
  /// Rebuilds on a tab change so the two bodies swap visibility.
  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // قرار الممنِح من نفس حالة المصادقة: من لا يملك `users.admin_flag_manage` لا يرى المفتاح،
    // ومن لا يملك صلاحية القسم لا يستطيع منحها — فلا 403 بعد عمل كامل
    // The grantor's own decisions come from the same auth state: without admin_flag_manage the
    // switch never appears, and an unheld code cannot be granted — no 403 after finished work.
    final grantor = ref.watch(
      authNotifierProvider.select((auth) => auth.permissions),
    );
    final grantorIsAdmin = ref.watch(
      authNotifierProvider.select((auth) => auth.isAdmin),
    );
    final canManageAdminFlag = canCode(
      granted: grantor,
      isAdmin: grantorIsAdmin,
      code: Perm.usersAdminFlagManage,
    );

    // منتقي الحساب المالي يقرأ لائحة CHART_ACC خلف `accounts.view`/`accounts.statement_financial`.
    // من لا يملك أيًّا منهما لا يُفتح له المنتقي (كان سيصطدم بـ 403 بعد تعبئة النموذج)،
    // بل يدخل الرقم يدويًا في حقل رقمي — الوظيفة لا تُفقد، بل ينخفض رفاهيتها.
    // The picker lists CHART_ACC behind accounts.view / accounts.statement_financial. A user
    // holding neither gets a numeric field instead of a sheet that would 403 after full form work.
    final canPickAccount =
        grantorIsAdmin ||
        canCode(
          granted: grantor,
          isAdmin: grantorIsAdmin,
          code: Perm.accountsView,
        ) ||
        canCode(
          granted: grantor,
          isAdmin: grantorIsAdmin,
          code: Perm.accountsStatementFinancial,
        );

    final minLength = _passwordMinLength();

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // منطقة التمرير وحدها: شريط الحفظ أسفلها ثابت ولا يخرج من الشاشة مع التمرير
          // The scroll area alone: the save bar below stays pinned and never scrolls away.
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FormTabs(controller: _tabs),
                  const SizedBox(height: 14),
                  // تبويب التفاصيل يبقى mount (maintainState) حتى تُتحقَّق حقوله ولو كان تبويب
                  // الصلاحيات هو المفتوح؛ فصله عن الشجرة كان سيسمح بإنشاء ببيانات ناقصة
                  // The details tab stays mounted so its validators still run while the permissions tab is
                  // open; detaching it would let a create slip through with required fields empty.
                  Visibility(
                    visible: _tabs.index == 0,
                    maintainState: true,
                    maintainInteractivity: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _FormSectionTitle(label: 'هوية الحساب'),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _nameEnCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'اسم المستخدم (انجليزي) *',
                            helperText: 'الاسم الذي يُسجَّل به الدخول',
                          ),
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (text.isEmpty) return 'اسم المستخدم مطلوب';
                            if (text.length < 2) return 'حرفان على الأقل';
                            if (text.length > 50) return 'لا يزيد على 50 محرفاً';

                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameArCtrl,
                          decoration: const InputDecoration(
                            labelText: 'الاسم بالعربية',
                            helperText: 'الاسم كما يظهر في القوائم',
                          ),
                          validator: (value) {
                            if ((value ?? '').trim().length > 120) {
                              return 'لا يزيد على 120 محرفاً';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        const _FormSectionTitle(label: 'الدخول'),
                        const SizedBox(height: 10),
                        if (!widget.isCreate)
                          SwitchListTile(
                            value: _changePassword,
                            onChanged: (value) => setState(() => _changePassword = value),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('تغيير كلمة المرور', style: TextStyle(fontSize: 14)),
                            subtitle: const Text(
                              'الكلمة الحالية تبقى كما هي إن لم تفعّل هذا',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                            activeColor: AppColors.primary,
                          ),
                        if (widget.isCreate || _changePassword) ..._passwordFields(minLength),
                        const SizedBox(height: 16),
                        const _FormSectionTitle(label: 'التصنيف والحالة'),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          value: _userType,
                          decoration: const InputDecoration(labelText: 'نوع الحساب'),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('موظف')),
                            DropdownMenuItem(value: 2, child: Text('عميل')),
                          ],
                          onChanged: widget.isSelf ? null : (value) =>
                              setState(() => _userType = value ?? 1),
                        ),
                        if (widget.isSelf) ...[
                          const SizedBox(height: 6),
                          const Text(
                            'لا يمكنك تعديل نوع حسابك: الخادم يرفضه لمنع التصعيد الذاتي',
                            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                        const SizedBox(height: 6),
                        SwitchListTile(
                          value: _isActivated,
                          onChanged: (value) => setState(() => _isActivated = value),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('الحساب مفعّل', style: TextStyle(fontSize: 14)),
                          subtitle: Text(
                            _isActivated
                                ? 'يستطيع الدخول واستخدام صلاحياته الممنوحة'
                                : 'لن يستطيع الدخول، وستُنهى جلساته الحالية',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                          activeColor: AppColors.success,
                        ),
                        if (canManageAdminFlag && !widget.isSelf) ...[
                          const SizedBox(height: 4),
                          PermissionGate(
                            code: Perm.usersAdminFlagManage,
                            child: SwitchListTile(
                              value: _isAdmin,
                              onChanged: (value) => setState(() => _isAdmin = value),
                              contentPadding: EdgeInsets.zero,
                              title: const Text('مدير النظام', style: TextStyle(fontSize: 14)),
                              subtitle: const Text(
                                'تجاوز كامل لجدول المنح (قرار D1). آخر مدير في النظام لا يمكن إسقاط صفته',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                              activeColor: AppColors.accent,
                            ),
                          ),
                        ] else if (widget.existing?.isAdmin == true && !widget.isSelf) ...[
                          const SizedBox(height: 4),
                          const _ReadOnlyNote(
                            text: 'هذا الحساب مدير نظام. لا تملك صلاحية تغيير صفة الإدارة فلم يُعرض المفتاح.',
                          ),
                        ],
                        const SizedBox(height: 16),
                        const _FormSectionTitle(label: 'بيانات إضافية'),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _branchCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'رقم الفرع'),
                          validator: _optionalInt('رقم الفرع يجب أن يكون رقماً غير سالب'),
                        ),
                        const SizedBox(height: 12),
                        _buildCashBoxField(),
                        const SizedBox(height: 12),
                        _buildFinancialAccountField(canPickAccount),
                        const SizedBox(height: 12),
                        _buildCustodyAccountsField(),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _noteCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'ملاحظة'),
                          validator: (value) {
                            if ((value ?? '').trim().length > 100) {
                              return 'الملاحظة لا تزيد على 100 محرف';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          value: _allowBankAcc,
                          onChanged: (value) => setState(() => _allowBankAcc = value),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('السماح بالحساب المصرفي', style: TextStyle(fontSize: 14)),
                          activeColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // تبويب الصلاحيات — منفصل عن التفاصيل كما طلبت الخطة، ويبقى mount ليتزامن
                  // المنتقي مع الحالة نفسها المستخدمة في بناء الحمولة
                  // The permissions tab is separate from the details as requested, and stays mounted so the
                  // picker keeps driving the very same selection the payload is built from.
                  Visibility(
                    visible: _tabs.index == 1,
                    maintainState: true,
                    maintainInteractivity: false,
                    child: PermissionsPickerWidget(
                      selected: _selected,
                      onToggle: _toggleCode,
                      onSetMany: _setMany,
                      grantorPermissions: grantor,
                      grantorIsAdmin: grantorIsAdmin,
                      disabled: _isAdmin,
                      hint: _isAdmin
                          ? 'مدير النظام يملك كل الصلاحيات تجاوزاً، فاختيار أدناه لا يغيّر شيئاً ولا يُرسل'
                          : 'اختر أفعال كل قسم حسب الحاجة. الأساسيات هي العرض والإضافة والتعديل والحذف.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          // شريط الحفظ خارج منطقة التمرير: ثابت أسفل الشاشة مهما طال النموذج
          // The save bar lives outside the scroll area: pinned at the bottom however long the form.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: _SubmitBar(
              submitting: _submitting,
              isCreate: widget.isCreate,
              grantsChanged: !_sameGrants,
              willSendGrants: !_isAdmin && !_sameGrants,
              onSubmit: _submit,
            ),
          ),
        ],
      ),
    );
  }

  /// حقل الصندوق النقدي الافتراضي: نافذة اختيار من صناديق النظام وحدها
  /// The default cash-box field: a picker over the system's boxes only.
  ///
  /// لا إدخال رقمي هنا: قيمةٌ مكتوبة بيد لا تضمن أن الحساب صندوق نقدي قائم، وقد تختار حساباً
  /// مخزنياً أو بنكياً فيُقيَّد المستخدم على حساب لا صندوق له. المصدر هو مسار الخادم المحروس
  /// بصلاحيات إدارة المستخدمين نفسه، فلا حاجة لصلاحية محاسبية.
  /// No free numeric entry: a hand-typed number proves nothing about the account being a live
  /// cash box — it could be a store or a bank. The source is the server route guarded by the
  /// user-administration codes themselves, so no accounting grant is needed.
  Widget _buildCashBoxField() {
    final boxes = ref.watch(cashBoxesProvider).asData?.value;

    CashBoxModel? selected;
    if (_cashAccNo != null && boxes != null) {
      for (final box in boxes) {
        if (box.accNo == _cashAccNo) {
          selected = box;
          break;
        }
      }
    }

    final label = selected?.label ??
        (_cashAccName != null
            ? '$_cashAccName ($_cashAccNo)'
            : (_cashAccNo == null ? null : 'حساب رقم $_cashAccNo'));

    // تحذير الرقم الموروث: المستخدم الحالي يحمل 12910217 وهو ليس صندوقاً، ولا يُمحى تلقائياً
    // The legacy-number warning: current rows can hold a non-box number, and it is never wiped
    // silently — the admin decides.
    final notInList = selected == null &&
        _cashAccNo != null &&
        (boxes?.isNotEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => showCashBoxPicker(
            context,
            selected: _cashAccNo,
            onSelected: (box) => setState(() {
              _cashAccNo = box?.accNo;
              _cashAccName = box?.accName;
            }),
          ),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'حساب الصندوق الافتراضي',
              helperText:
                  'اضغط لاختيار صندوق نقدي من صناديق النظام — غير الحساب المالي',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              suffixIcon: _cashAccNo != null
                  ? IconButton(
                      icon: const Icon(Icons.link_off, size: 18),
                      tooltip: 'إلغاء اختيار الصندوق',
                      onPressed: () => setState(() {
                        _cashAccNo = null;
                        _cashAccName = null;
                      }),
                    )
                  : const Icon(Icons.expand_more_rounded, size: 20),
            ),
            child: Text(
              label ?? 'لم يُحدَّد صندوق',
              style: TextStyle(
                fontSize: 14,
                color: label == null
                    ? AppColors.textMuted
                    : AppColors.textPrimary,
              ),
            ),
          ),
        ),
        if (notInList) ...[
          const SizedBox(height: 6),
          Text(
            'الرقم المحفوظ ($_cashAccNo) ليس ضمن صناديق النظام المعروضة؛ اختر صندوقاً ليُحدَّث.',
            style: const TextStyle(fontSize: 11, color: AppColors.warning),
          ),
        ],
      ],
    );
  }

  /// حقل الحساب المالي (ACC_NO): منتقي عند توفّر قراءة اللائحة، وإدخال رقمي عند غيابها.
  /// The financial-account field (ACC_NO): a picker when the chart list can be read,
  /// otherwise a plain numeric entry so the value is still settable.
  Widget _buildFinancialAccountField(bool canPick) {
    if (!canPick) {
      return TextFormField(
        controller: _finAccCtrl,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'الحساب المالي',
          helperText: 'رقم الحساب في شجرة الحسابات (ACC_NO)',
        ),
        validator: _optionalInt(
          'رقم الحساب المالي يجب أن يكون رقماً غير سالب',
        ),
      );
    }

    final number = int.tryParse(_finAccCtrl.text.trim());
    final label = _finAccName ??
        (number != null ? 'مرتبط بالحساب $number' : null);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showFinancialAccountPicker(
        context,
        onSelected: (acc) => setState(() {
          _finAccCtrl.text = acc.accNo.toString();
          _finAccName = acc.accName;
        }),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'الحساب المالي',
          helperText: 'اضغط لاختيار حساب مالي وربطه بالمستخدم',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          suffixIcon: number != null
              ? IconButton(
                  icon: const Icon(Icons.link_off, size: 18),
                  tooltip: 'إلغاء الربط',
                  onPressed: () => setState(() {
                    _finAccCtrl.clear();
                    _finAccName = null;
                  }),
                )
              : const Icon(Icons.expand_more_rounded, size: 20),
        ),
        child: Text(
          label ?? 'اضغط لاختيار الحساب المالي...',
          style: TextStyle(
            fontSize: 14,
            color: label == null ? AppColors.textMuted : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  /// حقل متعدد الاختيار يفتح نافذة وسطية ويعرض العدد والأسماء المختصرة.
  /// Multi-select field opening a centered dialog and showing a count plus short names.
  Widget _buildCustodyAccountsField() {
    final accounts = ref.watch(custodyAccountsProvider).asData?.value ?? const [];
    final names = _custodyBoxNos
        .map((number) {
          for (final account in accounts) {
            if (account.boxNo == number) return account.boxName;
          }

          return 'حساب $number';
        })
        .where((name) => name.trim().isNotEmpty)
        .take(3)
        .toList(growable: false);
    final summary = _custodyBoxNos.isEmpty
        ? '0 حساب محدد'
        : names.length < _custodyBoxNos.length
        ? '${names.join('، ')} +${_custodyBoxNos.length - names.length}'
        : names.join('، ');

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final selected = await showCustodyAccountsPicker(
          context,
          selected: _custodyBoxNos,
        );
        if (selected != null && mounted) {
          setState(() => _custodyBoxNos = selected);
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'حسابات العهد',
          helperText: 'اضغط لاختيار عهد متعددة للمستخدم',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          suffixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
        ),
        child: Text(
          summary,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: _custodyBoxNos.isEmpty
                ? AppColors.textMuted
                : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  /// حقلا كلمة المرور والتأكيد — لا تغيير ضمني في وضع التعديل
  /// Password and confirmation fields — never an implicit change in edit mode.
  List<Widget> _passwordFields(int minLength) {
    return [
      const SizedBox(height: 10),
      TextFormField(
        controller: _passwordCtrl,
        obscureText: true,
        decoration: InputDecoration(
          labelText: widget.isCreate ? 'كلمة المرور *' : 'كلمة المرور الجديدة *',
          helperText: 'لا أقل من $minLength محرفاً',
        ),
        validator: (value) {
          final text = value ?? '';
          if (text.isEmpty) return _passwordRequired ? 'كلمة المرور مطلوبة' : null;
          if (text.length < minLength) {
            return 'كلمة المرور أقصر من $minLength محرفاً';
          }
          if (text.length > 100) return 'كلمة المرور طويلة جداً';

          return null;
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _confirmCtrl,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور *'),
        validator: (value) {
          if (!_passwordRequired) return null;
          if ((value ?? '') != _passwordCtrl.text) {
            return 'التأكيد لا يطابق كلمة المرور';
          }

          return null;
        },
      ),
    ];
  }

  /// الحد الأدنى لكلمة المرور: يُقرأ من `settings.view` عند توفره، والأرضية 4 كحساب الخادم
  /// The password minimum: read from settings when visible, otherwise the server's own floor of 4.
  ///
  /// أرضية 4 لا منعٌ لكلمة صحيحة: `min_length` في المتحكم هو `max(4, الإعداد)`، فأي قراءة أقل
  /// من الإعداد تنتج رسالة 422 باسم الحد الحقيقي بدل أن تُحجب القيمة.
  /// Four never blocks a valid password: the controller uses max(4, setting), so a fallback below
  /// the real minimum only means the server's own 422 names the true bound.
  int _passwordMinLength() {
    for (final item in ref.watch(securitySettingsProvider).settings) {
      if (item.key == 'password_min_length') {
        final value = item.asInt;
        if (value != null && value >= 4) return value;
      }
    }

    return 4;
  }

  bool get _sameGrants =>
      _selected.length == _grantBaseline.length &&
      _selected.every(_grantBaseline.contains);

  bool get _sameCustody =>
      _custodyBoxNos.length == _custodyBaseline.length &&
      _custodyBoxNos.every(_custodyBaseline.contains);

  void _toggleCode(String code) => setState(() {
    if (_selected.contains(code)) {
      _selected.remove(code);
    } else {
      _selected.add(code);
    }
  });

  void _setMany(List<String> codes, bool select) => setState(() {
    for (final code in codes) {
      if (select) {
        _selected.add(code);
      } else {
        _selected.remove(code);
      }
    }
  });

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      // قد يفشل حقل في تبويب التفاصيل والمستخدم واقف على تبويب الصلاحيات: رجّعه للتفاصيل
      // ليُعاين الخطأ في الحقل نفسه بدل شريط خطأ أعلى جسم لا علاقة له بالحقول
      // A details field can fail while the user stands on the permissions tab, so return them to
      // the details tab to see the offending field rather than a banner over an unrelated body.
      _tabs.animateTo(0);
      widget.onValidationError('أكمل الحقول الناقصة أعلاه');

      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(_buildPayload());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// الحمولة بمفاتيح `snake_case` مطابقة لما يتحقق منه المتحكم فعلاً
  /// The payload keyed exactly as the controller validates it.
  ///
  /// في التعديل تُرسل المفاتيح المتغيّرة فقط، ومن بينها `permissions` فقط إن فُتح المنتقي أو
  /// غُيّر: إرسالها دائماً كان سيمسح منح مستخدمٍ لم يفتح القائمة أصلاً.
  /// In edit mode only changed keys go out — permissions included only when the selection really
  /// moved; always sending it would wipe the grants of a user whose picker never opened.
  Map<String, dynamic> _buildPayload() {
    final payload = <String, dynamic>{
      'user_name_en': _nameEnCtrl.text.trim(),
      'user_name_ar': _nameArCtrl.text.trim(),
      'note': _noteCtrl.text.trim(),
      'allow_bank_acc': _allowBankAcc ? 1 : 0,
      'is_activated': _isActivated ? 1 : 0,
    };

    final branch = _intOrNull(_branchCtrl.text);
    if (branch != null) payload['branch_no'] = branch;
    final finAcc = _intOrNull(_finAccCtrl.text);

    if (widget.isCreate) {
      payload['user_password'] = _passwordCtrl.text;
      payload['user_type'] = _userType;
      payload['is_admin'] = _isAdmin ? 1 : 0;
      if (_cashAccNo != null) payload['cash_acc_no'] = _cashAccNo;
      if (finAcc != null) payload['acc_no'] = finAcc;
      // المدير لا يحتاج منحاً: تجاوز الخادم يغطي كل شيء، ومجموعة منح فارغة أدق للمراجعة
      // An admin needs no grants: the server-side bypass covers everything, and an empty grant
      // row set is the honest audit state.
      payload['permissions'] = _isAdmin ? const <String>[] : _selected.toList();
      payload['custody_box_nos'] = _custodyBoxNos.toList();

      return payload;
    }

    final user = widget.existing!;

    // الصندوق يُرسل عند تغيّره فقط؛ وإرساله null يلغي الربط لأن الخادم يفرّق بين «لم يُرسل»
    // و«أُرسل فارغاً» عبر array_key_exists على عمود CASH_ACC_NO.
    // The box goes out only when it moved; sending null unlinks it, since the controller
    // distinguishes "not sent" from "sent empty" for the CASH_ACC_NO column.
    if (_cashAccNo != user.cashAccNo) payload['cash_acc_no'] = _cashAccNo;

    // الحساب المالي أُرسل عند تغيّره فقط؛ null يلغي الربط لأن الخادم يفرّق
    // بين «لم يُرسل» و«أُرسل فارغاً» عبر array_key_exists على عمود ACC_NO.
    // The financial account goes out only when it moved; sending null unlinks it, since the
    // controller distinguishes "not sent" from "sent empty" for the ACC_NO column.
    if (finAcc != user.accNo) payload['acc_no'] = finAcc;

    if (!_sameCustody) {
      payload['custody_box_nos'] = _custodyBoxNos.toList();
    }

    if (_changePassword && _passwordCtrl.text.isNotEmpty) {
      payload['user_password'] = _passwordCtrl.text;
    }
    if (!widget.isSelf && _userType != user.userType) {
      payload['user_type'] = _userType;
    }
    if (!widget.isSelf && _isAdmin != user.isAdmin) {
      payload['is_admin'] = _isAdmin ? 1 : 0;
    }
    if (!_isAdmin && !_sameGrants) {
      payload['permissions'] = _selected.toList();
    }

    return payload;
  }

  static int? _intOrNull(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;

    return int.tryParse(text);
  }

  FormFieldValidator<String> _optionalInt(String message) {
    return (value) {
      final text = (value ?? '').trim();
      if (text.isEmpty) return null;
      final parsed = int.tryParse(text);
      if (parsed == null || parsed < 0) return message;

      return null;
    };
  }
}

/// تبويبا النموذج: تفاصيل المستخدم والصلاحيات
/// The two form tabs: user details and permissions.
///
/// المؤشّر سفلي فقط لا علوي — تماشياً مع معيار إبقاء التبويب المحدَّد بلا خطّ علوي.
/// Bottom indicator only, matching the convention of no top indicator on the selected tab.
class _FormTabs extends StatelessWidget {
  final TabController controller;

  const _FormTabs({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: TabBar(
        controller: controller,
        // تبويبان نصّيان بلا ارتفاع مفروض: الأيقونة مع النص داخل Tab بارتفاع ثابت
        // كانت تتجاوز RenderFlex بأربعة بكسل عند تكبير الخط. النص وحده يتوسّع بحرية.
        // Text-only tabs, no fixed height: an icon stacked with text overflowed by ~4px at larger
        // text scales. Plain labels size themselves freely.
        isScrollable: false,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        indicatorWeight: 2.5,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 14),
        tabs: const [
          Tab(text: 'تفاصيل المستخدم'),
          Tab(text: 'الصلاحيات'),
        ],
      ),
    );
  }
}

/// عنوان قسم داخل النموذج
/// A section title inside the form.
class _FormSectionTitle extends StatelessWidget {
  final String label;

  const _FormSectionTitle({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 15,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// ملاحظة تشرح حقلاً لم يُعرض: صلاحيات محدودة لا خلل في الواجهة
/// A note for a field that was not offered: limited permissions, not a broken UI.
class _ReadOnlyNote extends StatelessWidget {
  final String text;

  const _ReadOnlyNote({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط الحفظ مع ملخص ما سيُرسل فعلياً
/// The save bar, stating what will actually be sent.
///
/// يُرسم داخل غلاف مثبّت أسفل الشاشة خارج منطقة التمرير، فلا يختفي زر الحفظ مع تمرير النموذج.
/// It is rendered inside the pinned shell at the bottom, outside the scroll area, so the save
/// button never scrolls out of reach.
class _SubmitBar extends StatelessWidget {
  final bool submitting;
  final bool isCreate;
  final bool grantsChanged;
  final bool willSendGrants;
  final VoidCallback onSubmit;

  const _SubmitBar({
    required this.submitting,
    required this.isCreate,
    required this.grantsChanged,
    required this.willSendGrants,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isCreate && !grantsChanged)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'لم تتغيّر الصلاحيات: لن يُرسل أي تعديل على المنح الحالية',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
        if (!isCreate && grantsChanged && !willSendGrants)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'الحساب مدير نظام: لن تُرسل قائمة المنح لأن التجاوز يغطي كل الأفعال',
              style: TextStyle(fontSize: 11, color: AppColors.warning),
            ),
          ),
        FilledButton.icon(
          onPressed: submitting ? null : onSubmit,
          icon: submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Icon(
                  isCreate
                      ? Icons.person_add_alt_1_rounded
                      : Icons.save_rounded,
                  size: 18,
                ),
          label: Text(
            isCreate ? 'إنشاء المستخدم' : 'حفظ التعديلات',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}
