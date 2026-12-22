// ignore_for_file: unnecessary_null_comparison
part of 'create_invoice_screen.dart';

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
