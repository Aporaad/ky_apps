// ignore_for_file: unnecessary_null_comparison
part of 'create_invoice_screen.dart';

/// The save-model bar owns its focus node for the Enter/Tab navigation chain.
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
      // اسم المستفيد المكتوب يُحمَّل دائماً في خانة البحث تمييزاً للنتائج المطابقة
      // (طلب المستخدم الحرفي). إعادة البحث عبر الخادم تلزم فقط عند عرض قائمة
      // «كل المقاسات» البديلة.
      // The typed beneficiary's name always lands in the search box to highlight
      // matching results (literal request). Re-querying the server is needed only
      // when the fallback "all measurements" list is shown.
      var runInitialSearch = false;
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
        runInitialSearch = true;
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
                  initialSearch: byBeneficiary ? beneficiary : null,
                  runInitialSearch: runInitialSearch,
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
                          child: Text('بدون', style: TextStyle(fontSize: 12.5)),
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

  /// تشغيل البحث عبر الخادم عند الفتح — يلزم فقط عندما لا تكون القائمة
  /// المعروضة نتيجة بحث عن المستفيد أصلاً.
  /// Whether to run the server search on open — needed only when the shown list
  /// is not already the beneficiary search result.
  final bool runInitialSearch;

  const _PreviousModelsBody({
    super.key,
    required this.models,
    required this.repo,
    required this.cancelToken,
    this.initialAll = false,
    this.initialHasMore = false,
    this.custNo = 0,
    this.initialSearch,
    this.runInitialSearch = true,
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
    if (widget.runInitialSearch &&
        widget.initialSearch != null &&
        widget.initialSearch!.isNotEmpty) {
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

  /// تمييز نص البحث المطابق داخل بطاقة المقاس بلون غامق وخط عريض وتباين قوي
  /// (طلب المستخدم الحرفي).
  /// Highlights the matching search text inside a measurement card with a dark,
  /// bold, high-contrast style (literal request).
  Widget _highlightedText(String text, String query, TextStyle style) {
    final q = query.trim();
    if (q.isEmpty) return Text(text, style: style);

    final lowerText = text.toLowerCase();
    final lowerQuery = q.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;

    while (true) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index < 0) break;
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + q.length),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
            backgroundColor: AppColors.warning.withValues(alpha: 0.35),
          ),
        ),
      );
      start = index + q.length;
    }

    if (spans.isEmpty) return Text(text, style: style);
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    return Text.rich(TextSpan(style: style, children: spans));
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
                  final query = _search.text.trim();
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
                          _highlightedText(
                            'النوع: ${m.typeName ?? '—'}',
                            query,
                            TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          _highlightedText(
                            // المقاس لمستفيد يعرض اسم المستفيد، والمقاس للعميل نفسه
                            // يعرض اسم العميل (طلب المستخدم الحرفي).
                            // A beneficiary's model shows the beneficiary's name; the
                            // customer's own model shows the customer's name (literal).
                            'المستفيد: ${m.beneficiary ?? m.custName ?? '—'}',
                            query,
                            TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (_all)
                            _highlightedText(
                              'العميل: ${m.custName ?? '—'}',
                              query,
                              TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          Row(
                            children: [
                              _highlightedText(
                                'فاتورة ${m.manualBillNo ?? m.billNo} (${m.year}) · '
                                '${m.piecesCount} قطعة ',
                                query,
                                TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              _highlightedText(
                                '${m.date ?? '—'}',
                                query,
                                TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ],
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
