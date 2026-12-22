# تحليل شاشات القص الثلاث وملفاتها المساعدة — lib/features/production_line

> تقرير بحثي لإعداد خطة نسخ مطابقة سلوكياً بواجهات الخياطين (TAILOR بدل CUTTER).
> أُعد من قراءة كاملة للملفات التالية بتاريخ 2026-12-19، دون تعديل أي كود:
>
> - `lib/features/production_line/presentation/screens/cutting_delivery_screen.dart` (2080 سطر)
> - `lib/features/production_line/presentation/screens/cutting_receipt_screen.dart` (2155 سطر)
> - `lib/features/production_line/presentation/screens/cutting_transfer_screen.dart` (1252 سطر)
> - `lib/features/production_line/presentation/widgets/cutter_picker_dialog.dart` (180 سطر)
> - `lib/features/production_line/presentation/widgets/transfer_reason_dialog.dart` (215 سطر)
> - `lib/features/production_line/presentation/screens/production_pieces_sheet.dart` (371 سطر)
> - `lib/features/production_line/presentation/widgets/production_widgets.dart` (507 سطر)
> - `lib/features/production_line/presentation/screens/production_section_screen.dart` (793 سطر) — نقاط التحويل إلى شاشات القص
> - `lib/features/production_line/presentation/screens/production_line_launcher_screen.dart` (140 سطر) — نقطة الدخول الأعلى
>
> كل ما يلي مقروء من الكود مباشرة (مُتحقَّق منه). ما لم أقرأه بنفسي (مثل ملفات الـ provider بالتفصيل السطري وملفات PDF builders) مذكور صراحةً في قسم «ما لم يُتحقق منه».

---

## 0. خريطة الاستدعاء والتنقل (نقاط الدخول)

```
EmployeeMainLayout (بوابة العاملين، drawer/التفصيل)
   └─> ProductionLineLauncherScreen  ('خط الإنتاج')
        initState → addPostFrameCallback → _openPicker()
        └─ showProductionSectionPicker()  (نافذة اختيار القسم)
             └─ pushReplacement:
                 section.id == 'approval'    → ApprovalWorkspaceScreen()
                 section.id == 'to_cut'      → ProductionSectionScreen(section)
                                                  ← build() يعيد التوجيه داخلياً إلى CuttingDeliveryScreen()
                 section.id == 'from_cut'    → ProductionSectionScreen(section)
                                                  ← build() يعيد التوجيه إلى CuttingReceiptScreen()
                 section.id == 'cut_transfer'→ ProductionSectionScreen(section)
                                                  ← build() يعيد التوجيه إلى CuttingTransferScreen()
                 غير ذلك                     → ProductionSectionScreen(section)
```

- **القالب العام `ProductionSectionScreen` هو المتحول**: أول أسطر في `build()` فيه
  ```dart
  if (section.id == 'approval') return const ApprovalWorkspaceScreen();
  if (section.id == 'to_cut') return const CuttingDeliveryScreen();
  if (section.id == 'from_cut') return const CuttingReceiptScreen();
  if (section.id == 'cut_transfer') return const CuttingTransferScreen();
  ```
  أي أن شاشات القص الثلاث **لا تُبنى عبر route ولا عبر constructor ببارامترات** — الكلاس بلا معاملات (`const CuttingDeliveryScreen({super.key})`) وكل إعداده داخلي. أي أن النسخة الجديدة للخياطين يمكن أن تُستبدل مكانها في نفس مفتاح القسم دون أي تغيير في التنقل.
- **التنقل بين المحطات**: كل شاشة من الثلاث تحمل `ProductionSectionExitMixin` وتستدعي `_openSectionPicker()` من `ProductionSectionsShortcut` (في الـ AppBar) ومن `ProductionSectionsBackGuard` (زر الرجوع):
  ```dart
  final result = await showProductionSectionPicker(context);
  if (result.exitToTailoring) { exitProductionSection(); return; }
  if (section.id == 'to_cut') return;  // نفس الشاشة
  Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ProductionSectionScreen(section: section)));
  ```
  ملاحظة: عند التحويل من شاشة قص مخصصة إلى محطة أخرى يمر عبر `ProductionSectionScreen(section:)` وليس مباشرة — والقالب بدوره يعيد التوجيه إن كانت الهدف قص.
- خارج هذه الشاشات الثلاث لا يوجد أي `Navigator.push` آخر يشير إليها (تحققت بالقراءة: الملفات المستوردة لها هي production_section_screen فقط، وأزرار الفاتورة داخل شاشة التحويل تفتح `CuttingBillViewScreen` من ميزة tailoring).

### ملف domain المرتبط (مُشار إليه، لم يُقرأ بالكامل)
`production_sections.dart` يعرّف `ProductionSection` (id/title/subtitle/viewCode/actionCode/actionLabel/needsWorker/filtersByWorker/needsDate/kind) و `ProductionSectionKind { approval, delivery, receipt, transfer, planned }` و `productionSections` و `exitProductionSection`/`canExitProduction` (من الـ mixin). شاشة القص المخصصة لا تقرأ `section` إطلاقاً — كل شيء hardcoded داخلياً.

---

## 1. CuttingDeliveryScreen — «التسليم إلى القص»

### الكلاس والبارامترات
- الكلاس: `CuttingDeliveryScreen extends ConsumerStatefulWidget` — **بلا بارامترات** (`const CuttingDeliveryScreen({super.key})`).
- الحالة: `_CuttingDeliveryScreenState` + mixin `ProductionSectionExitMixin<CuttingDeliveryScreen>`.
- لا يستخدم قسم domain، بل ثابت داخلي `section: 'to_cut'` في `_args`.

### الصفحة/الـ providers المستخدمة
- `productionListProvider(ProductionListArgs(...))` (family، autoDispose غالباً) — قائمة الفواتير. الـ args:
  ```dart
  ProductionListArgs(section: 'to_cut', status: _status, classification: _classification, sort: _sort)
  ```
  **لا يمرر workerNo** في هذه الشاشة (قائمة الفواتير عامة، غير مرشحة بالقصاص).
- `productionSummaryProvider` — يُعمل له `ref.invalidate` بعد كل عملية.
- `productionLineRepositoryProvider` — مستودع الشبكة (يُقرأ بـ `ref.read`، لا يُراقب).
- `tailoringRepositoryProvider` (من ميزة tailoring) — لجلب تفاصيل الفاتورة عند الطباعة.
- `authNotifierProvider` — للصلاحية واسم المستخدم للطباعة.
- `appConfigNotifierProvider` — ترويسة التقارير `ReportLetterheadInfo.fromConfig(...)`.
- بقية حالة القصاصين/الأقمشة الموزعة/أقمشة الفاتورة **State محلي داخل الـ State class وليس provider**:
  `_workers`, `_workersLoading`, `_workersError`, `_selectedCutterNo`, `_selectedCutterName`, `_distributed`, `_distributedLoading`, `_distributedError`, `_invoiceFabrics`, `_fabricsLoading`, `_selectedInvoice`, `_printing`, `_cancelToken`.

### دورة الحياة
- `initState()`: `Future.microtask(_loadWorkers)` + `_invoicesScroll.addListener(_invoicesOnScroll)`.
- `dispose()`: إلغاء `_cancelToken` (`'cutting-delivery-disposed'`)، وإتلاف كل المتحكمات (`_searchCtrl`, `_invoicesScroll`, `_cancelReasonCtrls.values`, ومتحكمات البحث المحلي الثلاثة).
- `_token`: `CancelToken` واحد كسول (`_cancelToken ??= CancelToken()`).
- لا `didUpdateWidget` ولا `ref.listen` — التحديث اليدوي عبر زر التحديث فقط.
- **التحميل التلقائي للصفحة التالية**: `_invoicesOnScroll` يحمّل `loadMore()` عندما يتبقى ≤ 60px من التمرير، بشروط `hasMore && !isLoadingMore && !isLoading`.

### التخطيط (بالترتيب)
```
Scaffold (AppColors.background)
├─ AppBar: عمود عنوان ('التسليم إلى القص' 15 bold / 'التقارير والطباعة والتسليم من الجداول' 10 muted)
│   actions: ProductionSectionsShortcut + IconButton tooltip 'تحديث'
├─ body: ProductionSectionsBackGuard(onBack: _openSectionPicker, canPop: canExitProduction)
│   └─ LayoutBuilder:
│        tight = MediaQuery.sizeOf.height < 4*96 + 3*6 + 100  (≈482)
│        ├─ tight ⇒ SingleChildScrollView: [شريط علوي، الألواح بارتفاع ثابت 96، شريط تدقيق سفلي]
│        └─ عادي ⇒ Column: [شريط علوي، Expanded(الألواح بنسب متساوية)، شريط تدقيق]
└─ الشريط العلوي _topBar: Row flexes [6,3,3,3]: بحث + الحالة + التصنيف + الترتيب
```
الألواح الأربعة بالترتيب (`_panels`): **قائمة القصاصين → الفواتير → أقمشة الفاتورة → الأقمشة الموزعة**، بينها `SizedBox(height: 6)`.

### البحث والفرز والفلاتر
- **مهلة debounce: لا توجد في هذه الشاشات** — `onChanged` ينادي `productionListProvider.notifier.search(value)` مباشرة؛ الـ debounce 300ms موجود داخل الـ Notifier نفسه (وفق قواعد المشروع، لم أقرأ ملف الـ provider للتحقق — انظر «ما لم يُتحقق منه»).
- فلاتر dropdown (داخل الشاشة، تُمرر للخادم):
  - الحالة `_statusOptions`: `all: 'الكل'`, `approved: 'معتمدة'`, `stopped: 'موقفة'`, `cancelled: 'ملغية'`, `pending: 'معلقة'` — الافتراضي `'approved'`.
  - التصنيف `_classificationOptions`: `all: 'الكل'`, `detail: 'تفصيل'`, `ready: 'جاهز'`, `urgent: 'المستعجل'` — الافتراضي `'all'`. (تعليق الكود: التصنيف من مجموعة حساب العميل المالي: 6 = جاهز، 5 أو الفارغة = تفصيل).
  - الترتيب `_sortOptions`: `asc: 'تصاعدي'`, `desc: 'تنازلي'` — الافتراضي `'asc'`.
- `_setFilter` يفرّغ البحث الرئيسي ثم `load()`.
- **بحث محلي لكل لوحة** (فوري بلا شبكة): أزرار أيقونة بحث تُظهر شريطاً `(في القصاصين: _cutterSearchCtrl 'بحث عن قصاص…')`, `(أقمشة الفاتورة: _fabricSearchCtrl 'بحث عن قماش…')`, `(الموزعة: _distributedSearchCtrl 'بحث عن قماش موزع…')`. تصفية بالاحتواء: القصاصين `worker.name.contains(term)`؛ الأقمشة على clothName/styleName/beneficiaryName (lowercase)؛ الموزعة على clothName/styleName/custName و`'${fabric.ohdid}'.contains`.

### حالات العرض الأربع (داخل كل لوحة، دوال `_panelLoading/_panelError/_panelEmpty`)
- تحميل: `CircularProgressIndicator` 18×18 strokeWidth 2 (لو الفاتائر: فقط إذا `state.isLoading && state.items.isEmpty`).
- خطأ: نص بخط 11 `AppColors.error` (للفواتير: `state.error` فقط عندما لا عناصر).
- فراغ: نص 11.5 `textMuted` — نصوص الفراغ:
  - القصاصين: `'لا يوجد قصاصون'`
  - الفواتير: `'لا توجد فواتير بهذه الحالة'`
  - أقمشة الفاتورة بلا فاتورة: `'لم تُحدَّد فاتورة بعد'` / فارغة: `'لا توجد أقمشة في هذه الفاتورة'`
  - الموزعة بلا قصاص: `'لم يُحدَّد قصاص بعد'` / فارغة: `'لا توجد أقمشة موزعة لهذا القصاص'`
- نجاح: جدول `_rowsViewport` — رأس ثابت `_fitHeader` + `ListView.builder` بارتفاع سطر متكيف `(maxHeight/5).clamp(22.0, 30.0)` (`_kVisibleRows=5`, `_kRowHeight=30`)، صف `_fitRow` بـ `Row(textDirection: TextDirection.rtl)` وأعمدة `Expanded(flex: (flexes[i]*100).round())`، كل خلية عبر `_fitCell` = `FittedBox(BoxFit.scaleDown)`.

### الحقول المعروضة
- **جدول الفواتير** (رؤوس literal): `''(تحديد), 'رقم الفاتورة', 'اسم العميل', 'التاريخ', 'العدد', 'مستعجل', 'الطباعة', 'تاريخ الطباعة', 'المستخدم'` — flexes `[0.7, 1.2, 2.2, 1.1, 0.7, 0.9, 0.9, 1.2, 1.1]`. القيم: `manualBillNo ?? billNo`, `custName` (فارغ ⇒ '—'), `dateTxt`, `pieces`, خلية `_urgentCell` ('مستعجل' بأحمر أو '—'), `_printedChip` ('نعم' أخضر / 'لا' رمادي), `printedAt`, `printedBy`. خانة التحديد مفعّلة **للفواتير غير المطبوعة فقط**، وعندها flexes كما فوق. النقر على الصف يختار الفاتورة لعرض أقمشتها (لا لتحديدها).
- **أقمشة الفاتورة**: رؤوس `''(تحديد), 'رقم الطلب الفرعي', 'الموديل', 'اسم القماش', 'اللون', 'الطول', 'العرض', 'العدد', 'المستفيد'` — flexes `[0.7, 1.1, 1.2, 1.8, 1.0, 0.7, 0.7, 0.7, 1.3]`. القيم من `ProductionPiece`: `ohdid`, `styleName`, `clothName`, `colorLabel`, `_numText(l1)`, `_numText(l5)`, `qty`, `beneficiaryName`.
- **الأقمشة الموزعة** (`ProductionDistributedFabric` من `fetchDistributedFabrics`): رؤوس `'Ohdid', 'الموديل', 'الطول', 'العرض', 'تاريخ الطلب', 'تاريخ التسليم', 'القماش', 'العميل', 'إلغاء', 'السبب'` — flexes `[1.2, 1.0, 0.6, 0.6, 1.0, 1.0, 1.4, 1.3, 0.8, 1.4]`. عمود الإلغاء checkbox للأقمشة السارية فقط (`enabled: !fabric.cancelled`, `checked: selected || fabric.cancelled`)؛ عمود السبب حقل نصي داخلي `_cancelReasonField` (عرض 120، ارتفاع 22، maxLength 100، hint `'سبب الإلغاء…'`)، والصف الملغى مسبقاً يعرض `fabric.cancelLabel` كنص. المتحكمات تُبنى في `_rebuildCancelReasonCtrls` بنص `fabric.cancelNote ?? ''`.
- **القصاصون**: بلا رؤوس — صف: أيقونة `Icons.content_cut_rounded` + الاسم + chips تقارير.
- **الشريط السفلي `_auditStrip`**: `invoice.auditLabel` + `'القصاص المحدد: $_selectedCutterName'` مفصولة بـ `'   ·   '`؛ وعند الفراغ: `'حدد فاتورة لعرض التدقيق · حدد قصاصاً لعرض الأقمشة الموزعة'`.

### أزرار الإجراءات والصلاحيات (النص الحرفي للكود)
| الزر/الإجراء | الموقع | الصلاحية (حرفياً) | الملاحظة |
|---|---|---|---|
| بوابة عرض الشاشة كلها | `build()` | `auth.can(Perm.prodToCutView)` ⇒ نص `'لا تملك صلاحية عرض التسليم إلى القص'` | لا PermissionGate بل شرط مباشر |
| `'طباعة'` | عنوان جدول الفواتير | `PermissionGate(code: Perm.prodToCutView)` | زر `_panelActionButton` مع busy spinner |
| `'تسليم'` (Icons.outbound_outlined) | عنوان أقمشة الفاتورة | `PermissionGate(code: Perm.prodToCutDeliver)` | — |
| `'إلغاء تسليم'` (Icons.undo_rounded) | عنوان الأقمشة الموزعة | `PermissionGate(code: Perm.prodFromCutUndo)` — **لاحظ: شاشة التسليم تستخدم صلاحية `prod_from_cut.undo` حرفياً (يبدو نسخاً من شاشة الاستلام؛ أثبته كما هو)** | — |
| `'خلاصة للكل'` / `'كشف كلي'` | عنوان القصاصين | بلا بوابة | تقارير |
| `'خلاصه'` / `'الغير منجَز'` لكل قصاص | صف القصاص | بلا بوابة | — |

أكواد الصلاحيات الحرفية المستخدمة في الملف: `prod_to_cut.view`, `prod_to_cut.deliver`, `prod_from_cut.undo` (الثلاثة فقط؛ لم تُستخدم `prod_to_cut.undo` ولا print/export هنا).

### التقارير (طباعة PDF عبر `Printing.layoutPdf`)
- `'خلاصة للكل'`: `_pickRange` (DatePicker 'من تاريخ' ثم 'إلى تاريخ') → `fetchCutQtyReport(_fmt(from), _fmt(to))` → `buildCuttingToQtyPdf`.
- `'كشف كلي'`: نطاق → `fetchCutReportDet` → `buildCuttingToDetPdf`.
- `'خلاصه'` للقصاص: نطاق + `cutterNo: worker.no` → `buildCuttingToQtyOnePdf` (cutterName: worker.name).
- `'الغير منجَز'`: `_pickDate('حتى تاريخ')` → `fetchCutReportUn(_fmt(to), cutterNo: …)` → `buildCuttingToUnPdf`.
- التاريخ بصيغة `dd/MM/yyyy` (`_fmt`). الفشل: SnackBar `'تعذر إصدار التقرير: $error'` بخلفية `AppColors.error`.
- **طباعة الفواتير المحددة** `_printSelectedInvoices`: لكل فاتورة `tailoring.fetchBill(billNo, year)` → `buildCuttingBillOfficialReceiptPdf(detail, printedBy: user.displayName)` → `Printing.layoutPdf` → ثم `repository.recordPrinted(billNo, year)` داخل try/catch صامت. بعد الانتهاء: تفريغ التحديد + `refresh()` + إعادة تحميل أقمشة الفاتورة المحددة.

### رسائل النجاح/الخطأ/التحذير (حرفياً)
- `'اختر القصاص المستلم من قائمة القصاصين أولاً'` (warning) — قبل التسليم بلا قصاص
- `'حدد قماشاً واحداً على الأقل من جدول الأقمشة'` (warning) — قبل التسليم بلا قماش
- `'تم تسليم ${result.pieces} قماش إلى ${_selectedCutterName}'` (success)
- `'تعذر تسليم الأقمشة: $error'` (error)
- `'اختر القصاص من قائمة القصاصين أولاً'` (warning) — قبل الإلغاء بلا قصاص
- `'حدد قماشاً واحداً على الأقل من جدول الأقمشة الموزعة'` (warning)
- `'تم إلغاء تسليم ${fabrics.length} قماش من ${_selectedCutterName}'` (success)
- `'تعذر إلغاء التسليم: $error'` (error)
- `'حدد فاتورة واحدة على الأقل غير مطبوعة'` (warning) — الطباعة
- `'تعذر طباعة الفواتير: $error'` (error)
- `'تعذر إصدار التقرير: $error'` (error)
- `'تعذر جلب القصاصين: $_workersError'` (خطأ لوحة القصاصين)
- `'تعذر الجلب: $_distributedError'` (خطأ لوحة الموزعة)

### مسارات الشبكة (من repository، للسياق)
- قائمة الفواتير: `POST/GET /production/cut-delivery/invoices`
- أقمشة الفاتورة: `/production/cut-delivery/invoices/{ohid}/pieces`
- القصاصون: `/production/cut-delivery/cutters`
- التسليم: `deliver()` → `/production/cut-delivery/deliver` بجسم `{'cutter_no': cutterNo, 'items': [{'ohid': …, 'ohdids': [ … ]}], …}` — **التسليم على مستوى القماش لا الفاتورة**: الأقمشة المحددة تُجمّع حسب الفاتورة (`byOhid[ohid] = [ohdids]`).
- إلغاء التسليم: `undoDelivery()` → `/production/cut-delivery/undo` بجسم `{'items': [{'ohid','ohdids'}], 'reason': …?}` — يُنفَّذ **استدعاءً لكل قماش** (حلقة على الأقمشة المحددة، سبب كل قماش من حقل صفه؛ فارغ ⇒ null).
- الموزعة: `/production/cut-delivery/distributed?cutter_no=…`
- تسجيل الطباعة: `/production/cut-delivery/{billNo}/{year}/printed`

---

## 2. CuttingReceiptScreen — «الاستلام من القص»

بنية مطابقة تقريباً سطراً بسطر لشاشة التسليم (`_CuttingReceiptScreenState` + نفس الـ mixin). الفروقات:

- الحالة: `section: 'from_cut'`، والتوكن يُلغى برسالة `'cutting-receipt-disposed'`.
- **الفرق الأهم في الـ args — الفواتير تخص القصاص المحدد فقط**:
  ```dart
  ProductionListArgs(section: 'from_cut', workerNo: _selectedCutterNo, status:…, classification:…, sort:…)
  ```
  (تعليق الكود: قائمة الفواتير تخص القصاص المحدد فقط — null قبل اختياره فتظهر الكل).
- **اختيار قصاص تلقائي**: بعد `_loadWorkers` عبر `fetchWorkers('from_cut')`، أول قصاص يُحدَّد تلقائياً إن لم يحدَّد شيء أو اختفى المحدد من القائمة:
  ```dart
  if (workers.isNotEmpty && (_selectedCutterNo == null || !stillListed)) await _selectCutter(workers.first);
  ```
- `_selectCutter` هنا **يفرّغ التحديدات الثلاثة** (فواتير الطباعة، أقمشة الاستلام، أقمشة الإلغاء) ويجدد قائمة الفواتير (`notifier.load()`) ثم يحمّل الموزعة وأقمشة الفاتورة المحددة.
- `_loadDistributed` يستخدم `fetchReceivedFabrics(cutterNo)` (`/production/cut-receipt/received?cutter_no=…`) — «الأقمشة المسلمة من القصاص».
- `_loadInvoiceFabrics` يمرر `workerNo: _selectedCutterNo` إلى `fetchPieces('from_cut', ohid, workerNo: …)`.
- **بوابة الشاشة**: `Perm.prodFromCutView` ⇒ `'لا تملك صلاحية عرض الاستلام من القص'`.
- الأزرار والصلاحيات:
  - `'طباعة'` — `PermissionGate(code: Perm.prodFromCutView)`.
  - `'استلام'` (Icons.inbox_outlined) — `PermissionGate(code: Perm.prodFromCutReceive)`.
  - `'إلغاء استلام'` (Icons.undo_rounded) — `PermissionGate(code: Perm.prodFromCutUndo)`.
  - تقارير القصاصين: `'خلاصه استلام كلي'` → `fetchCutReceiptQtyReport` → `buildCuttingReceiptQtyPdf`؛ `'كشف استلام كلي'` → `fetchCutReceiptReportDet` → `buildCuttingReceiptDetPdf`.
  - لكل قصاص ثلاثة أزرار: `'خلاصه استلام'` → `fetchCutReceiptQtyOneReport(from,to,worker.no)` → `buildCuttingReceiptQtyOnePdf`؛ `'كشف المنجز'` (Icons.task_alt_outlined) → `fetchCutReceiptDoneReport` → `buildCuttingFromDonePdf`؛ `'الغير منجَز'` → `fetchCutReceiptUnReport` → `buildCuttingReceiptUnPdf`.
- **الاستلام** `_receiveSelectedFabrics`: نفس تجميع `{ohid, ohdids}` حسب الفاتورة ثم `repository.receive(cutterNo: _selectedCutterNo!, date: _isoToday(), items: items)` — `date` بصيغة `yyyy-MM-dd` من `DateTime.now()`.
- رؤوس الجداول **تختلف نصياً عن التسليم**: عمود التحديد في الفواتير وأقمشة الفاتورة معنون `'اختيار'` (في التسليم فارغ '').
- عنوان لوحة الموزعة: `'الأقمشة المسلمة من القصاص — اختر قصاصاً من القائمة'` / `'الأقمشة المسلمة من القصاص: $name'`.
- نص فراغ الموزعة: `'لا توجد أقمشة مستلمة من هذا القصاص لم تنتقل للمرحلة التالية'`.
- الشريط السفلي عند الفراغ: `'حدد فاتورة لعرض التدقيق · حدد قصاصاً لعرض الأقمشة المسلمة من القصاص'`.
- الرسائل:
  - `'اختر القصاص الذي تُستلم منه الأقمشة أولاً'` (warning)
  - `'حدد قماشاً واحداً على الأقل من جدول الأقمشة'` (warning)
  - `'تم استلام ${result.pieces} قماش من ${_selectedCutterName}'` (success)
  - `'تعذر استلام الأقمشة: $error'` (error)
  - `'حدد قماشاً واحداً على الأقل من جدول الأقمشة المسلمة'` (warning)
  - `'تم إلغاء استلام ${fabrics.length} قماش من ${_selectedCutterName}'` (success)
  - `'تعذر إلغاء الاستلام: $error'` (error)
  - `'تعذر جلب القصاصين: …'`, `'تعذر الجلب: …'`, `'تعذر إصدار التقرير: …'`, `'تعذر طباعة الفواتير: …'`, `'حدد فاتورة واحدة على الأقل غير مطبوعة'`
- إلغاء الاستلام: `repository.undoReceipt(items, reason)` — نفس نمط حلقة لكل قماش.
- الشبكة: الفواتير `/production/cut-receipt/invoices` (بنفس خريطة قسم repository)، الأقمشة `/production/cut-receipt/invoices/{ohid}/pieces`، القصاصون `/production/cut-receipt/cutters`، الاستلام `/production/cut-receipt/receive` بجسم `{'cutter_no':…, 'date':…, 'items':[{'ohid','ohdids'}]}`.

---

## 3. CuttingTransferScreen — «التحويل بين القصاصين»

### الكلاس والبنية
`CuttingTransferScreen extends ConsumerStatefulWidget` — بلا بارامترات؛ mixin `ProductionSectionExitMixin`. **لا يستخدم `productionListProvider` إطلاقاً** — كل حالة محلية + مستودع مباشر.

### الصفحة والحالة
- لا provider للقوائم؛ يعتمد على `productionLineRepositoryProvider` بقراءة مباشرة وثلاثة CancelTokens منفصلة: `_workersToken`, `_fabricsToken`, `_transferToken` (إلغاء عند dispose برسالة `'cutting-transfer-disposed'`، وعند التحديث `'cutter-list-refreshed'` / `'distributed-fabrics-refreshed'` / `'transfer-replaced'`).
- حماية سباق أقوى من الشاشتين الأخرىيتين: يتحقق `identical(token, _workersToken)` في finally و `_selectedCutter?.no != cutterNo` بعد الجلب.
- الحالة المحلية: `_workers`, `_fabrics`, `_selectedCutter` (كائن `ProductionWorker` كامل، لا رقم فقط), أعلام تحميل/خطأ، `_showCutterSearch`, `_showFabricSearch`, `_printing`.
- `initState`: `Future.microtask(_loadWorkers)` ثم يختار أول قصاص تلقائياً إن لم يُحدَّد شيء (`_selectCutter(workers.first)`). يحمّل القصاصين من `fetchWorkers('to_cut')` (مفتاح القص بالرغم من أن الشاشة تحويل).
- `_loadFabrics(cutterNo)` عبر `fetchDistributedFabrics` (نفس endpoint تسليم القص).
- `_refresh`: يحمّل القصاصين ثم أقمشة المحدد.

### البحث/الفرز/الفلاتر — **محلية بالكامل هنا (لا شبكة)**
- الشريط العلوي: بحث عام `_topSearchController` (hint `'رقم الطلب أو الفاتورة أو اسم العميل أو الهاتف…'`, `onChanged: setState` فقط) + نفس قوائم الحالة/التصنيف/الترتيب الثلاثة بنفس القيم والافتراضيات، لكن **لا تُرسل للخادم** — تُطبّق محلياً في `_fabricsPanel`:
  - الحالة: `billsKinds` — approved ⇒ `bk != 1` يُستبعد، stopped ⇒ `bk != 2`, cancelled ⇒ `bk != 3`, pending ⇒ `bk != 4`.
  - التصنيف: ready ⇒ `customerGroupId != 6`، detail ⇒ `(customerGroupId ?? 5) != 5`، urgent ⇒ `!fabric.urgent`.
  - البحث العام ولوحة القماش: نص مطابق في `[manualBillNo, ohdid, custName, dateTxt, styleName, color, l1, l5, beneficiaryName].join(' ')`.
  - الفرز: المستعجل أولاً، ثم `dateIso` تصاعدي/تنازلي، ثم `ohdid`.
- **لا debounce ولا بحث شبكي في هذه الشاشة**.
- بحث لوحة القصاصين `_cutterSearchController` ('بحث عن قصاص…') وبحث أقمشة القصاص `_fabricSearchController` ('ابحث في أقمشة القصاص…') — محلية.

### التخطيط
```
Scaffold / AppBar ('التحويل بين القصاصين' / 'نقل القماش إلى قصاص آخر مع حفظ سجل الحركة')
body: ProductionSectionsBackGuard → LayoutBuilder
  compact = maxHeight < 340 ⇒ SingleChildScrollView [لوحة القصاصين بارتفاع محسوب، أقمشة بارتفاع 240، فاصل تدقيق، شريط تدقيق]
  عادي ⇒ Column [ _topBar(), لوحة القصاصين بارتفاع _cuttersPanelHeight(), Expanded(أقمشة), _auditDivider(), spacer 12, _auditStrip() ]
_cuttersPanelHeight = min(30 + (بحث؟31) + صفوف*42 (أو 60), max(84, availableHeight*0.42))
```
- جدول الأقمشة: 12 عموداً بـ `_fabricColumnFlex = [8, 8, 14, 8, 7, 9, 5, 5, 5, 11, 8, 6]` والرؤوس الحرفية:
  `'رقم الفاتورة', 'الطلب الفرعي', 'العميل', 'التاريخ', 'موديل', 'القماش', 'لون', 'طول', 'عرض', 'المستفيد', 'مستعجل', 'الإجراء'`
  مع وضع ضيق `isNarrow = maxWidth < 700` (خط أصغر + FittedBox للخلايا القصيرة).
  ⚠️ تنبيه مطابق للكود: `_fabricRow` يعرض في العمود الأول (رقم الفاتورة) قيمة `fabric.ohdid.toString()` ضمن `values`، وخانة `الطلب الفرعي` تعرض `custName` — أي أن ترتيب القيم في `values` مزاح بمقدار عمود واحد بالنسبة للرؤوس (سلوك موجود كما هو في الكود؛ يُنسخ كما هو للخياطين دون «إصلاح»).
- صف القصاص ارتفاعه 42 ثابتاً.

### الصلاحيات (حرفياً)
- بوابة الشاشة: `auth.can(Perm.prodCutTransferView)` ⇒ `'لا تملك صلاحية عرض التحويل بين القصاصين'`.
- زر التحويل بكل صف: `PermissionGate(code: Perm.prodCutTransferTransfer)` + OutlinedButton أيقونة `Icons.swap_horiz_rounded` (semanticLabel `'تحويل'`).
- عرض رابط الفاتورة: `ref.watch(authNotifierProvider.select((auth) => auth.can(Perm.tailoringView)))` — إن صلاحية موجبة و`billNo/year` موجودان يُعرض `TextButton` underline يفتح:
  ```dart
  Navigator.push(MaterialPageRoute(builder: (_) => CuttingBillViewScreen(billKey: CuttingBillKey(billNo: billNo, year: year))))
  ```
  (استيراد من ميزة tailoring — نقطة اعتماد خارجية على ميزة أخرى).

### مسار التحويل (الإجراء الأساسي)
1. `_transferFabric(fabric)` — يتطلب `_selectedCutter` (القديم).
2. `showCutterPickerDialog(context, workers: _workers, currentCutterNo: old.no)` — منتقي القصاص الجديد (انظر §5).
3. `showTransferReasonDialog(fabric, oldCutter, newCutter, onConfirm)` — نافذة السبب (انظر §6)، تبقى مفتوحة عند فشل الخادم.
4. في `onConfirm`: `repository.transferFabric(ohdid: fabric.ohdid, newCutterNo: newCutter.no, reason: reason, cancelToken: token)` → `/production/cut-transfer/transfer` بجسم يضم `'ohdid'`, `'new_cutter_no'`, `'reason'` (من الكود: `'cutter_no'` القديم يُمرر أيضاً بالـ body عبر السطر `'cutter_no': oldCutter.no` في repository — قرأت المفاتيح `'new_cutter_no'` مباشرة، وبقية المفاتيح من grep repository).
5. `ProductionApiException` برمز **409** ⇒ إعادة تحميل أقمشة القصاص القديم (تعارض حالة القماش) وإرجاع `error.message` لعرضه داخل النافذة.
6. إلغاء التوكن أثناء الانتظار ⇒ `'أُلغي انتظار النتيجة؛ تحقّق من حالة القماش قبل إعادة المحاولة.'`.
7. النجاح ⇒ إغلاق النافذة (pop true)، تفريغ بحث اللوحة، إعادة تحميل الأقمشة، SnackBar `'تم تحويل القماش بنجاح'` (بدون لون success — الافتراضي).

### رسائل أخرى
- `'تعذر جلب القصاصين: …'`, `'لا يوجد قصاصون'`, `'لا توجد نتائج مطابقة'`
- `'اختر قصاصاً لعرض أقمشته الموجودة في مرحلة القص'`, `'لا توجد أقمشة سارية لهذا القصاص'`, `'لا توجد أقمشة مطابقة للبحث'`
- `'تعذر إصدار التقرير: $error'`
- الشريط السفلي: `'القصّاص المحدد: لا يوجد'` / `'القصّاص المحدد: ${name}'` (بشدة 'القصّاص' هنا).

### تقارير التحويل
نفس تقارير شاشة التسليم (`fetchCutQtyReport`/`fetchCutReportDet`/`fetchCutQtyReport(cutterNo:)`/`fetchCutReportUn`) وPDF builders نفسها (`cutting_reports_pdf_builder.dart`) لكن بلا CancelToken وبشرط `_printing` يعطّل chips التقارير (`onPressed: _printing ? null : action`).

---

## 4. production_pieces_sheet.dart — ورقة قطع الفاتورة

- `showProductionPiecesSheet(context, {section, invoice, date, workerNo})` → `showModalBottomSheet<bool>` بارتفاع 0.9 (`FractionallySizedBox(heightFactor: 0.9)`).
- **هي القناة الرسمية للتسليم في القالب العام** (وليست في شاشات القص المخصصة الثلاث — الشاشات المخصصة تسلم مباشرة من جدول الأقمشة). تُستدعى من `ProductionSectionScreen._openPieces` فقط.
- providers: `productionPiecesProvider(ProductionPiecesArgs(section.id, invoice.ohid, workerNo))` (family) و `productionMutationsProvider`.
- الحالة: تحديد مبدئي **كل القطع** عبر `addPostFrameCallback` عند أول data (`_initialized`).
- البنية: رأس (عنوان القسم + `'${invoice.displayBillNo} · ${invoice.custName}'` + زر `'الكل'` لقلب التحديد + إغلاق)، قائمة `CheckboxListTile` لكل قطعة (العنوان `'${piece.clothName ?? 'قماش'} · ${piece.colorLabel}'`، والسطر الفرعي: styleName · clothType · measurements · `'عدد ${piece.qty}'` · `'غبزور يد'` · `'تطريز'`)، تذييل: `'المحدد: ${_selected.length} قطعة'`، تحذير `'اختر العامل أولاً'` إن `needsWorker && workerNo == null`، وزر `section.actionLabel` داخل `PermissionGate(code: section.actionCode)`.
- الإجراء `switch (section.kind)`: approval ⇒ `repository.approve(items, pieces)`؛ delivery ⇒ `repository.deliver(cutterNo: workerNo!, items)`؛ receipt ⇒ `repository.receive(cutterNo: workerNo!, date: _isoDate(date), items)`؛ transfer/planned ⇒ null.
- الفشل: `'تعذر تنفيذ العملية'` أو خطأ الـ mutation بخلفية error. النجاح ⇒ pop(true) ويستقبل `ProductionSectionScreen` النجاح ليحدّث.
- الفواتير الكثيرة في القالب العام: حد 200 قطعة (`selectedPieces > 200` ⇒ تعطيل + `'الحد الأقصى 200 قطعة في العملية'`).

## 4-ب. production_widgets.dart — ويدجت القالب العام

- `ProductionStatusChip` — شريحة حالة (padding 8×3، radius 6، خلفية اللون بشفافية 0.12).
- `ProductionKpiStrip` — `Wrap` من بطاقات (label/value/icon) — استخدامه في القالب العام: `'الفواتير'`, `'القطع'`, `'العاملون'`, `'المحدد'`.
- `ProductionWorkerRail` — شريط العاملين بعنوان `'القصاصون'` يمرر إليه القالب العام؛ وضعان أفقي (ChoiceChip `'${name} · ${pieces}'`) وعمودي (بطاقات: الاسم، `'${pieces} قطعة · ${invoices} فاتورة'`، `'أقدم: ${oldestDays} يوم'`، وحالة الفراغ `'لا يوجد عاملون في هذه المحطة'`).
- `ProductionInvoiceCard` — بطاقة فاتورة القالب العام: `displayBillNo` + شريحة (`'${pieces} قطعة'` أو kindLabel عند الحجب) + العميل (`'بدون اسم'` عند الفراغ) + زر `'القطع'` يفتح ورقة القطع + ميتا: التاريخ، `telNo1`, `beneficiaryName`, `'مجموعة ${groupNo}'`, `'${oldestDays} يوم'`.
- `ProductionActionBar` — شريط العملية الثابت (summary + hint + زر section.actionLabel، وضع جوال عمودي).
- لون الحسب على kind: approval ⇒ `AppColors.info`, delivery/receipt/transfer ⇒ primary, receipt ⇒ success.

## 4-ج. production_section_screen.dart — القالب العام (لنقاط التحويل والسياق)

- التوجيه الداخلي إلى شاشات القص (مذكور في §0).
- الصلاحية: `auth.can(section.viewCode)` ⇒ `_forbidden()` بنص `'لا تملك صلاحية عرض هذا القسم'` + `'راجع مدير النظام لمنحك صلاحية العرض'`.
- args: `ProductionListArgs(section.id, workerNo: filtersByWorker ? _workerNo : null, kind: 'active' أو blocked tab للاعتماد)`.
- بحث القالب: hint `'رقم الفاتورة، اسم العميل، الهاتف…'` (يختلف عن الشاشات المخصصة).
- أعمدة إضافية: شريط KPI، `'تحديد الكل'` (بسقف 200 قطعة)، `ProductionWorkerRail` بعنوان `'القصاصون'`، حقل `'تاريخ الاستلام: …'` عند needsDate، حوار تأكيد `'سيتم ${actionLabel} ${count} فاتورة (${pieces} قطعة).'` + `'القصاص: ${worker.name}'` + `'إلغاء'/'تأكيد'`، ونجاح `'تمت العملية على ${result.pieces} قطعة'` أو `'تمت العملية — السند ${result.documentNo}'`.
- الفراغ: `'لا توجد طلبات بانتظار الاعتماد'`, `'لا توجد فواتير موقوفة أو ملغية بانتظار العرض'`, `'لا توجد قطع معتمدة بانتظار القص'` (to_cut), `'لا توجد قطع عند القصاصين'` (from_cut), `'لا توجد بيانات'`.
- التلميح `'اختر القصاص من الشريط أولاً'`.

## 4-د. production_line_launcher_screen.dart

- `initState` → post-frame → `_openPicker()` مرة واحدة (`_opening` guard). picker section ثم pushReplacement.
- عرض fallback: أيقونة متدرجة + `'خط الإنتاج'` + `'ثمانية أقسام: من اعتماد الطلب إلى التجهيز النهائي'` + زر `'اختيار القسم (${visible.length})'` حيث `visible = productionSections.where((s) => auth.can(s.viewCode))`.
- إن لا صلاحية: `'لا تملك صلاحية على أي قسم في خط الإنتاج.\nراجع مدير النظام لمنحك صلاحية العرض.'`

---

## 5. cutter_picker_dialog.dart — منتقي القصاص الجديد (شاشة التحويل)

- `showCutterPickerDialog({context, workers, currentCutterNo})` → `showDialog<ProductionWorker>` (barrierDismissible: true). **يتلقى قائمة العاملين جاهزة — لا شبكة داخله.**
- تصفية: يستبعد القصاص الحالي (`worker.no != currentCutterNo`) + بحث محلي `worker.name.contains(term)` — hint `'ابحث باسم القصاص…'`، مفتاح اختبار `ValueKey('cutter-picker-search')`.
- العنوان `'اختر القصاص الجديد'` + زر إغلاق tooltip `'إغلاق'`.
- الفراغ: `'لا يوجد قصاص آخر متاح للتحويل'` (بلا بحث) / `'لا توجد نتائج مطابقة'` (مع بحث).
- كل عنصر `ListTile` بأيقونة `Icons.content_cut_rounded`، الاسم، وإن `worker.pieces > 0`: subtitle `'${worker.pieces} قطعة عند القصاص'`.
- الاختيار ⇒ `Navigator.pop(worker)`. حدود الحوار: maxWidth 640، maxHeight 0.8×الشاشة.

## 6. transfer_reason_dialog.dart — نافذة سبب التحويل

- `showTransferReasonDialog({context, fabric, oldCutter, newCutter, onConfirm})` → `showDialog<bool>`؛ **`onConfirm` تنفذ الطلب فعلياً وترجع رسالة خطأ أو null**، والنافذة تبقى مفتوحة عند الخطأ (`setState(_error)`).
- عنوان `'تأكيد تحويل القماش'` (أيقونة swap_horiz)؛ صندوق ملخص:
  `'تحويل الطلب الفرعي ${fabric.ohdid} — ${styleName} / ${custName}\nمن ${oldCutter.name} إلى ${newCutter.name}'`
- حقل السبب `TextFormField` مفتاح `'transfer-reason'`: **إلزامي** (`validator` ⇒ `'سبب التحويل مطلوب'`)، maxLength 100، minLines 2/maxLines 3، label `'سبب التحويل'`، hint `'اكتب سبب التحويل (إلزامي)'`.
- خطأ داخل النافذة: نص أحمر بمفتاح `'transfer-error'`.
- الأزرار: `'إلغاء'` (Outlined) و `'تأكيد التحويل'` (Filled، مفتاح `'confirm-transfer'`، spinner أثناء `_busy`).

---

## 7. الاعتمادات المشتركة بين الشاشات الثلاث (يجب كسرها في نسخة الخياطين)

الخطة تطلب **استنساخاً كاملاً منفصلاً** — هذه قائمة كل نقطة مشاركة يجب استبدالها بنسخة خاصة بالخياطين:

### أ. Providers مشتركة (lib/features/production_line/presentation/providers/production_line_providers.dart)
- `productionListProvider` (family على `ProductionListArgs`): تستخدمه التسليم والاستلام؛ **التحويل لا يستخدمه**. مفاتيح القسم الحرفية: `'to_cut'`, `'from_cut'`. نسخة الخياطين ستحتاج section keys جديدة (مثل `'to_tailor'`/`'from_tailor'`/`'tailor_transfer'`) وإلا ستتصادم مع كاش الـ family.
- `productionSummaryProvider`, `productionPiecesProvider`, `productionMutationsProvider`, `productionWorkersProvider`, `productionLineRepositoryProvider` — كلها ملف واحد مشترك؛ التحويل يستعمل المستودع فقط، والألواح الأخرى تستعمل الباقي.
- الخارجي: `tailoringRepositoryProvider` (ميزة tailoring) و `appConfigNotifierProvider` و `authNotifierProvider` — أول واحد من ميزة أخرى، والثانيين من auth/app_config (معمارياً مقبول، وليس من ملفات القص).

### ب. مستودع الشبكة المشترك (production_line_repository.dart)
نقاط النهاية الحرفية للقص: `/production/cut-delivery/*` (invoices, pieces, cutters, deliver, undo, distributed, reports/qty|det|un, printed), `/production/cut-receipt/*` (invoices, pieces, cutters, receive, received), `/production/cut-transfer/transfer`. مفاتيح الجسم: `'cutter_no'`, `'new_cutter_no'`, `'ohdid'`, `'reason'`, `'date'`, `'items'`.

### ج. النماذج المشتركة (data/models/production_models.dart)
- `ProductionWorker.fromJson` يقرأ `cutter_no/CUTTER_NO`, `cutter_name/CUTTER_NAME`, `cutter_phone1/CUTTER_PHONE1`, `cutter_status/CUTTER_STATUS`, `pieces`, `invoices`, `oldestDays` — **الاسم في الـ API يبقى cutter_* رغم أن الكلاس عام**؛ نسخة الخياطين ستحتاج قراءة `TAILOR_*` أو مفاتيح tailor مكافئة.
- `ProductionPiece`: يقرأ `cutter_no1/CUTTER_NO1`, `cutting_date_iso/txt`, `CALC_CUTTER` (بنموذج قطعة آخر).
- `ProductionDistributedFabric`: `cutter_no1/CUTTER_NO1`, `cutter_name/CUTTER_NAME`, `ddate/DDATE`, `ordstat_name`, `time1/TIME1`, `calc_cutter/CALC_CUTTER`.
- صفوف التقارير: `ProductionCutQtyRow`, `ProductionCutQtyOneRow` — `cutter_no/CUTTER_NO`, `cutter_name/CUTTER_NAME`, `ddate/DDATE`, `pal/PAL`, `d/D`.
- نتيجة العملية: `ProductionActionResult` (pieces, documentNo) و `ProductionApiException` (statusCode, message — يستخدمها التحويل لرمز 409).

### د. ويدجت/مزيج مشترك داخل ميزة production_line
- `ProductionSectionExitMixin`, `exitProductionSection()`, `canExitProduction` (من widgets/production_sections_shortcut.dart).
- `ProductionSectionsShortcut` و `ProductionSectionsBackGuard` و `showProductionSectionPicker` (section_picker_dialog.dart).
- `cutting_reports_pdf_builder.dart` (buildCuttingToQtyPdf/Det/QtyOne/Un) و `cut_receipt_reports_pdf_builder.dart` (buildCuttingReceiptQty/Det/QtyOne/FromDone/Un) — PDF builders مشتركة؛ تُستنسخ أو تُعاد صياغتها بأسامي tailor.
- `cutting_bill_official_receipt_pdf_builder.dart` من ميزة tailoring (مستورد في التسليم والاستلام لطباعة الفواتير).
- `section_picker_dialog` يستخدم `productionSections` من domain — إذا أضيفت أقسام خياطين جديدة ستظهر في نفس النافذة إلا إذا فُصلت القائمة.

### هـ. ثوابت وويدجت core (مشتركة مشروعياً — طبيعي أن تبقى)
`AppColors`, `Perm.*`, `PermissionGate`, `ReportLetterheadInfo`, `Responsive` — ليست من ملفات القص ولا تُستنسخ.

### و. أوجه تشارك سلوكية يجب محاكاتها حرفياً في النسخة
- اختيار القصاص الأول تلقائياً في الاستلام والتحويل (لا في التسليم).
- التسليم/الاستلام **على مستوى القماش** مع تجميع `{ohid, ohdids}`؛ الإلغاء **حلقة لكل قماش** بسببه الخاص.
- الإلغاء في شاشة التسليم يستخدم صلاحية `prod_from_cut.undo` (كما هو — انظر §1)؛ إذا كانت النسخة «مطابقة سلوكياً» فمن الأفضل توثيق ما إذا كان الخيار الصحيح للخياطين هو `prod_from_tailor.undo` بما يقابله.
- شاشة التحويل: ثلاثة CancelTokens + حماية سباق + 409 ⇒ إعادة تحميل.
- حقل سبب الإلغاء داخل الصف (maxLength 100، يُقرأ عند الإلغاء فقط، فارغ ⇒ null).
- تعليمة `_isoToday()` بصيغة `yyyy-MM-dd` للاستلام، و`dd/MM/yyyy` لتواريخ التقارير.
- التنبيه البنيوي: وضع `tight` (height < ~482) في التسليم/الاستلام مقابل `compact` (< 340) في التحويل.
- ثوابت الجداول: `_kRowHeight = 30.0`, `_kVisibleRows = 5`, floor 22 (تعلّق الكود الداخلي على أرضية 20 قديم؛ القيمة الفعلية 22).

### ما لم يُتحقق منه (للعلم)
- لم أقرأ سطراً بسطر: `production_line_providers.dart` (تفاصيل debounce/أعلام التحميل داخل الـ Notifier — تأكيد مهلة 300ms), `production_line_repository.dart` كاملاً (قرأت منه فقط خريطة المسارات والمفاتيح عبر grep + الأسطر المذكورة), `production_sections.dart` (قيم viewCode/actionCode لكل قسم وترتيبها), وبناة PDF. كل ما سبق مذكور في هذا التقرير من حيث استدعاؤه من الشاشات، لا محتواه الداخلي.
- خادم جانب الـ API (`kyApp_API`) لم يُقرأ إطلاقاً — هذه مهمة تحليل العميل فقط.
