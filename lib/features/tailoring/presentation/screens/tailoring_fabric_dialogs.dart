// ignore_for_file: unnecessary_null_comparison
part of 'create_invoice_screen.dart';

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
  final ThermalPaperSize defaultSize;

  const _SuccessThermalPrintBar({
    required this.onPrint,
    this.defaultSize = kThermalReceiptDefaultSize,
  });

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
            onPressed: _printing ? null : () => _run(widget.defaultSize),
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
