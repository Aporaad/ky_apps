# الخطة التنفيذية: واجهات الخياطين في خط الإنتاج
# Tailor Line — Delivery / Receipt / Transfer Implementation Plan

> المشروع: ky_apps (Flutter) + kyApp_API (Laravel 12 + Oracle 11g، مخطط ACCOUNTS).
> الهدف: إنشاء ثلاث واجهات جديدة — **التسليم للخياط** و**الاستلام من الخياط** و**التحويل بين الخياطين** —
> كنسخة **مطابقة سلوكياً** لواجهات القص الثلاث (`cutting_delivery` / `cutting_receipt` / `cutting_transfer`)،
> مع استبدال القصاصين (CUTTER) بالخياطين (TAILOR) في الجداول والحقول والعمليات والصلاحيات وسجلات التدقيق والتقارير.
> قيد إلزامي: **كل الصفحات والعناصر والعمليات والمكونات والتقارير تُبنى ملفات جديدة منفصلة تماماً** —
> لا إعادة استخدام ولا اعتماد على ملفات قسم القص/القصاصين.
> التاريخ: 2026-12-19. الأساس: أربعة تقارير تحليل كامل في `docs/research/` (شاشات Flutter، طبقة البيانات، خلفية Laravel، مقارنة CUTTER↔TAILOR).

---

## 1. الملخص التنفيذي

| البند | القرار |
|---|---|
| مجلد العميل الجديد | `lib/features/tailoring_line/` (ميزة مستقلة كاملة عن `production_line`) |
| الخلفية الجديدة | `app/Http/Controllers/Production/TailorDeliveryController.php` + `TailorReceiptController.php` + `TailorTransferController.php` + طبقة دعم مستنسخة `app/Support/Production/TailorLine/` |
| الصلاحيات | **موجودة أصلاً في الكتالوج على الطرفين**: `prod_to_tailor.*` / `prod_from_tailor.*` / `prod_tailor_transfer.*` (عرض + فعل + undo + print/export) — لا يُخترع كود جديد، فقط يُتحقق من بذرها في `APP_PERMISSIONS` |
| حالات القطعة | `to_tailor: 4 ⇒ 6` · `from_tailor: 6 ⇒ 8` · `tailor_transfer: 6 ⇒ 6` (القيم الوسيطة 5 و7 هما صرف/توريد مخزني داخل السند نفسه — نمط القص بالضبط) |
| الجداول | نفس بنية القص: كتابة سندات الحركة وتحديث `MULTI_CLOTHS` بأعمدة الخياط — **مع مجهولين إلزاميّي التحقق (§5، المرحلة 0)**: عمود الخياط في جدول الحركات، وجداول تقارير الخياطين |
| نقطة الدخول | Launcher جديد مستقل + اختصار جديد في لوحة التفصيل والشاشة الرئيسية |
| الاختبارات | استنساخ أنماط الاختبارات الثلاثة + **إضافة اختبار واجهة لشاشة الاستلام** (مفقود في نسخة القص) |
| تقدير الحجم | العميل: ~26 ملفاً جديدًا (~7,500 سطر). الخلفية: ~7 ملفات جديدة (~2,800 سطر). مسارات جديدة: ~27 |

**المجهولان الحاكمان** (لا يمكن الكتابة قبل حلهما — المرحلة 0):
1. **حركة الخياط في جداول السندات**: `CUTING_TRANSM/CUTING_TRANSD` لا يحملان سوى عمود `CUTTER_NO` للعامل. أعمدة الخياط على القطعة موجودة (`MULTI_CLOTHS.TAILOR_NO1/TAILOR_NAME1`، مقيّسة في `CUTTING_SALES_BILL_VIEW`)، لكن لا يظهر في كود القص أي عمود خياط في جداول الحركات. يجب قياس صفوف حقيقية من النظام القديم لحركات بحالة 5–8 لتحديد: هل يكتب النظام القديم حركة الخياط في نفس `CUTING_TRANSD` بأعمدة أخرى، أم في جدول موازٍ؟
2. **جداول تقارير الخياطين**: تقارير القص تقرأ `CUTTING_BILL_IN_CUT` و`CUTTER_TO_QTY` و`CUTTER_FROM_QTY_N` و`CUTTING_BILL_CUT_DONE`. الموازيات للخياطين (أيّ ما يعادل `TAILOR_TO_QTY`…) يجب تحديدها من النظام القديم؛ المؤكد حالياً وجود `TAILOR_FROM_CALC` / `TAILOR_FROM_UNCALC` (كشف العمل) بفروقات أعمدة حقيقية (`AMT_ALL` بدل `AMT`، `TAILOR_DATE` بدل `CUTTING_DATE`، و`DDATE` نصية).

---

## 2. نتائج التحليل: بنية واجهات القص كما هي اليوم

### 2.1 خريطة الاستدعاء والتنقل
```
EmployeeMainLayout ─ لوحة التفصيل (tailoring_dashboard_screen) أو اختصار الشاشة الرئيسية
   └─> ProductionLineLauncherScreen
        └─ showProductionSectionPicker()  (يعرض الأقسام الممنوحة فقط، «قريباً» للغير منفذة)
             └─ pushReplacement → ProductionSectionScreen(section)
                  └─ build() يعيد التوجيه الداخلي حسب section.id:
                      'to_cut'      → CuttingDeliveryScreen()
                      'from_cut'    → CuttingReceiptScreen()
                      'cut_transfer'→ CuttingTransferScreen()
```
- الشاشات الثلاث **بلا بارامترات ولا route** — كل إعداداتها داخلية، وكلها تحمل `ProductionSectionExitMixin` وتفتح منتقي الأقسام من زر الـ AppBar ومن حارس الرجوع.
- التنقل بين المحطات يمر عبر `ProductionSectionScreen(section:)` ثم إعادة التوجيه الداخلية.

### 2.2 شاشة التسليم إلى القص (`cutting_delivery_screen.dart`، ~1,930 سطر)
- **المزودات**: `productionListProvider(ProductionListArgs(section:'to_cut', status, classification, sort))` للفواتير (بلا workerNo — القائمة عامة)، `productionSummaryProvider` يُبطَّل بعد كل عملية، المستودع بـ `ref.read`.
- **الحالة المحلية**: قائمة القصاصين (`fetchWorkers('to_cut')`)، القصاص المحدد، الأقمشة الموزعة (`fetchDistributedFabrics`)، أقمشة الفاتورة المحددة، CancelToken واحد كسول.
- **التخطيط**: شريط علوي (بحث + الحالة + التصنيف + الترتيب) فوق **أربعة ألواح**: القصاصون → الفواتير → أقمشة الفاتورة → الأقمشة الموزعة، وشريط تدقيق سفلي؛ وضع ضيق (< ~482px) يعيد الترتيب عمودياً بارتفاعات ثابتة 96.
- **الفلاتر**: الحالة (`all/approved/stopped/cancelled/pending`، الافتراضي approved)، التصنيف (`all/detail/ready/urgent` — من مجموعة حساب العميل: 6 جاهز، 5 أو فارغ تفصيل)، الترتيب (`asc/desc`). البحث الشبكي debounce 300ms داخل الـ Notifier؛ بحث محلي فوري داخل كل لوح.
- **حالات العرض الأربع** داخل كل لوح (تحميل 18×18 / خطأ 11 / فراغ 11.5 / نجاح: رأس ثابت + ListView بسطر متكيف بين 22–30 و5 صفوف مرئية).
- **الإجراءات والصلاحيات**: بوابة الشاشة `Perm.prodToCutView`؛ `طباعة` (prodToCutView، لفواتير غير مطبوعة فقط ثم `recordPrinted`)؛ `تسليم` (prodToCutDeliver)؛ `إلغاء تسليم` (**يستخدم `prodFromCutUndo` حرفياً — خلل موجود يُثبَّت كما هو**)؛ تقارير بلا بوابة: «خلاصة للكل» / «كشف كلي» / لكل قصاص «خلاصه» و«الغير منجَز».
- **التسليم على مستوى القماش**: تجميع المحدد `{ohid, [ohdids]}` ثم `deliver(cutterNo, items)`؛ **الإلغاء حلقة لكل قماش** بسببه الخاص (حقل نصي داخل الصف، maxLength 100، فارغ ⇒ null).
- **التقارير**: نطاق تواريخ dd/MM/yyyy → `fetchCutQtyReport` / `fetchCutReportDet` / `fetchCutReportUn` → بنّاؤو `cutting_reports_pdf_builder.dart`.
- **رسائل النجاح/التحذير/الخطأ**: نصوص عربية حرفية موثقة في تقرير الشاشات (`docs/research/flutter_cutting_screens.md` §1) — تُنسخ مع استبدال «القصاص» بـ«الخياط».

### 2.3 شاشة الاستلام من القص (`cutting_receipt_screen.dart`، ~2,000 سطر)
- نسخة سلوكية للتسليم مع الفروقات:
  - الفواتير **تخص القصاص المحدد فقط** (`workerNo: _selectedCutterNo` في الـ args).
  - **اختيار أول قصاص تلقائياً** بعد التحميل إن لم يُحدَّد شيء أو اختفى المحدد.
  - `_selectCutter` يفرّغ التحديدات الثلاثة ويجدد الفواتير والموزعة (`fetchReceivedFabrics`) وأقمشة الفاتورة (بتمرير workerNo).
  - الاستلام **يتطلب تاريخاً** (`receive(cutterNo, date: yyyy-MM-dd)` — الخادم يرفض تاريخاً يسبق تاريخ التسليم بـ 409).
  - رؤوس عمود التحديد معنونة «اختيار» (فارغة في التسليم)؛ نصوص الفراغ مختلفة نصياً.
  - تقارير إضافية: «خلاصه استلام كلي» / «كشف استلام كلي» / «خلاصه استلام» / «كشف المنجز» / «الغير منجَز» → `cut_receipt_reports_pdf_builder.dart`.
  - الإلغاء يستخدم `undoReceipt` (حلقة لكل قماش) وبوابة `prodFromCutUndo` (هنا صحيحة).

### 2.4 شاشة التحويل بين القصاصين (`cutting_transfer_screen.dart`، ~1,180 سطر)
- **بلا provider قوائم إطلاقاً** — حالة محلية كاملة + مستودع مباشر + **ثلاثة CancelTokens** (`_workersToken/_fabricsToken/_transferToken`) وحماية سباق أقوى (`identical(token, …)` وفحص القصاص بعد الجلب).
- يحمّل القصاصين من `fetchWorkers('to_cut')` والأقمشة من `fetchDistributedFabrics` (نقاط قراءة مشتركة مع التسليم — لا نقاط قراءة خاصة للتحويل).
- **البحث والفلاتر والفرز محلية بالكامل**: الحالة عبر `billsKinds` (1 سارية/2 موقوفة/3 ملغية/4 معلقة)، التصنيف عبر `customerGroupId` (من `CHART_ACC.GROUP_ID`)، البحث النصي على حقول مدمجة، الفرز مستعجل→تاريخ→ohdid.
- **جدول الأقمشة 12 عموداً** (رقم الفاتورة/الطلب الفرعي/العميل/التاريخ/موديل/القماش/لون/طول/عرض/المستفيد/مستعجل/الإجراء) — مع **خلل إزاحة عمود واحد** بين الرؤوس والقيم موجود في الكود (يُنسخ كما هو، لا يُصلح).
- **مسار التحويل**: زر لكل صف (بوابة `prodCutTransferTransfer`) → `showCutterPickerDialog` (يستبعد الحالي، بحث محلي، يعرض عدد القطع) → `showTransferReasonDialog` (سبب **إلزامي** ≤100، النافذة تبقى مفتوحة عند فشل الخادم) → `transferFabric(ohdid, newCutterNo, reason)` → نجاح: «تم تحويل القماش بنجاح» + إعادة تحميل؛ **409 ⇒ إعادة تحميل وإظهار الخطأ داخل النافذة**؛ إلغاء الانتظار ⇒ «أُلغي انتظار النتيجة؛ تحقّق من حالة القماش قبل إعادة المحاولة».
- رابط عرض الفاتورة: `Perm.tailoringView` يفتح `CuttingBillViewScreen` (اعتماد خارجي على ميزة tailoring).
- تقارير التحويل = تقارير التسليم نفسها (مشتركة) بشرط `_printing`.

### 2.5 المكونات المشتركة المستخدمة (سلتُنسخ للخياطين أو تبقى عامة)
| العنصر | المصدر | القرار في نسخة الخياطين |
|---|---|---|
| `cutter_picker_dialog.dart` | production_line | **استنساخ** → `tailor_picker_dialog.dart` |
| `transfer_reason_dialog.dart` | production_line | **استنساخ** (نصوص «القصاص»→«الخياط») |
| `cutting_reports_pdf_builder.dart` + `cut_receipt_reports_pdf_builder.dart` | production_line | **استنساخ** → مولّدا PDF للخياطين («اسم الخياط»/«توقيع الخياط») |
| `production_widgets.dart`، `production_pieces_sheet.dart`، `production_section_screen.dart` | production_line | لا تستخدمها الشاشات الثلاث المخصصة إطلاقاً (خاصية القالب العام فقط) — لا تُستنسخ؛ الشاشات الجديدة مستقلة عن القالب العام |
| `ProductionSectionsShortcut/BackGuard/ExitMixin` + منتقي الأقسام | production_line | **استنساخ** ضمن الميزة الجديدة بقائمة أقسام خاصة |
| `production_sections.dart` (سجل الأقسام) | production_line | **سجل جديد منفصل** بثلاث محطات فقط |
| `Perm.*`، `PermissionGate`، `AppColors`، `ReportLetterheadInfo`، `Responsive`، `ArabicEncodingUtils` | core | تبقى عامة (ليست من ملفات القص) |
| `tailoringRepositoryProvider` (تفاصيل الفاتورة للطباعة) + `cutting_bill_official_receipt_pdf_builder` | tailoring | تُستخدم كما هي (ميزة أخرى، ليست قصاً) — طباعة الفواتير في التسليم والاستلام |

### 2.6 طبقة البيانات (المرجع للاستنساخ)
- **النماذج** (`production_models.dart`، 11 كلاساً): مفاتيح JSON مزدوجة (lower/UPPER)، إصلاح عربي إجباري، دوال `_int/_double/_text`. ما يحمل القصاص ويحتاج إعادة تسمية: `ProductionWorker` (يقرأ أصلاً `cutter_no/CUTTER_NO/no/NO` بشكل ثلاثي — نسخة الخياطين تقرأ `tailor_no/TAILOR_NO`)، `ProductionPiece.cutterNo` (`cutter_no1`)، `ProductionDistributedFabric.cutterNo/cutterName/calcCutter`، صفوف التقارير `ProductionCutQtyRow/QtyOneRow/CutReportRow` (`cutter_no/cutter_no1/cutter_name`).
- **المستودع** (`production_line_repository.dart`، 26 دالة): خريطة أقسام للمسارات (`_invoicesPath/_piecesPath/_workersPath`)، بارامتر العامل اسمه `cutter_no` في كل القوائم، عمليات الكتابة `deliver/receive/undoDelivery/undoReceipt/transferFabric`، قراءات `distributed/received`، تقارير، `recordPrinted`.
- **المزودات** (`production_line_providers.dart`): repository-provider يراقب الجلسة؛ summary/workers (FutureProvider.autoDispose)؛ **ListNotifier** بمفتاح `ProductionListArgs` (== وhash كاملان)، debounce 300ms، `_searchVersion` ضد السباق، CancelToken، دمج بالـ ohid، `loadMore`، `removeInvoices`، pageSize=20؛ pieces؛ **mutations** (يجب أن تراقبها نماذج الحفظ كي لا تُفرَّغ قبل اكتمال الحفظ).
- **الاختبارات الحالية**: نماذج + منتقي + شاشة التسليم + شاشة التحويل (بمستودع وهمي يمتد المستودع) + `production_models_test` يشمل مرآة الصلاحيات وسجل الأقسام. **شاشة الاستلام بلا اختبار واجهة.**

### 2.7 الخلفية (المرجع للاستنساخ)
- **المسارات** (27 مسار production): قراءة `cut-delivery/*` محمية `prod_to_cut.view` (وبالتبادل `prod_cut_transfer.view` على نقاط القراءة المشتركة)، الكتابة بأكواد مستقلة (`deliver/receive/undo/transfer`)، التقارير `DD/MM/YYYY` إجبارية (regex ⇒ 422)، كل معرفات المسار `where([0-9]+)`.
- **الغلاف**: `{success, message(ثنائي اللغة), data, meta:{total,page,limit,pages}}` — متسق داخل Production.
- **الكاتب `ProductionLineWriter`** (المعاملات المطلوبة للنسخة الجديدة):
  - معاملة أوراكل واحدة لكل عملية + `LOCK TABLE … SHARE ROW EXCLUSIVE WAIT 5` قبل الترقيم (`NVL(MAX(id),0)+1`)؛ `ORA-00054` ⇒ `ProductionLockException` ⇒ 409 «أعد المحاولة».
  - `resolvePieces` يتحقق من الحالة المتوقعة (`ORDSDID = from`) و`F_CANCEL=0` وقيد العامل، ويرمي `ProductionConflictException` (409 مع تفاصيل) عند عدم التطابق.
  - `deliver`: رأس `CUTING_TRANSM` (dept=21) + تفصيل `CUTING_TRANSD` (type=4) لكل قطعة + `UPDATE MULTI_CLOTHS SET ORDSDID=2, TIME1, CUTTER_NO1, CUT_QTY=QTY WHERE OHDID AND ORDSDID=1` (affected≠1 ⇒ 409).
  - `receive`: **حركتان لكل قطعة** (صرف من مخزن القص dept=21/ordsid=3، توريد إلى الرئيسي dept=12/ordsid=4) + تعبئة `CUTTER_PCS_PRICE1` من `CUTTER_DETAILS` عند NULL + فحص «تاريخ الاستلام لا يسبق تاريخ التسليم» ⇒ 409.
  - `transferToCutter`: خمسة فحوص بالترتيب (موجودة وغير ملغاة / ORDSID=2 / BILLS_KINDS ليس 2,3,4 / CUTTER_NO1>0 والجديد≠القديم / **أحدث حركة تعود للقصاص القديم**) ثم رأس+تفصيل جديدان (لا يُلغى التاريخ) + `UPDATE MULTI_CLOTHS SET CUTTER_NO1=new, CUTTER_NO_OLD=old, RESON_CHANG=reason WHERE ORDSDID=2 AND CUTTER_NO1=old` — بلا إعادة حساب حالة الفاتورة.
  - `undoDelivery`: فحص حركة لاحقة (ORDSID 3,4) و`CUTTER_NO_OLD` غير NULL ⇒ 409؛ إلغاء حركة التسليم (`CANCEL=1, CANCEL_NOTE≤50, CANCEL_DATE, POST=0`) وتصفير القطعة.
  - `undoReceipt`: فحص ORDSID≥5 ⇒ 409 «بعد تسليم القطعة إلى الخياط»؛ إلغاء الحركتين وإعادة فتح حركة التسليم (`POST=0` على ordsid=2).
  - `recomputeInvoiceStatus`: ORDSID للفاتورة = أضعف قطعة نشطة (فقط للعمليات التي تغيّر الحالة — لا في التحويل).
  - كل نص عربي مكتوب يمر `ArabicEncoding::toOracleSearchChars()` (بيانات ≤200، أسباب ≤50/100، أسماء ≤20)؛ «اليوم» يأتي من `SYSDATE` لا PHP (قاعدة C13)؛ `TO_DATE` بصيغتين: `YYYY-MM-DD` للكاتب و`DD/MM/YYYY` للتقارير.
- **الاستعلام `ProductionQuery`** (~758 سطراً): قوائم الفواتير/القطع/القصاصين، الأقمشة الموزعة/المستلمة (مع أعمدة جدول التحويل `CUTTER_NO_OLD/RESON_CHANG`)، وخمسة جداول تقارير.
- **التدقيق** (ActivityLogger ⇒ `APP_USER_ACTIVITY`): أكواد `production.approve/unapprove/deliver_cut/receive_cut/transfer_cutter/undo_delivery/undo_receipt/bill_printed` بوصف عربي ≤480 — الفشل لا يكتب صف تدقيق، وفشل التسجيل لا يفشل الطلب.
- **RequestDedup** متاح عاماً (`X-Client-Request-Id`) لكنه غير مسجل لنقاط القص — قرار في §4.
- **قيم config/production.php**: مخازن main=12, delivery=14, cutting=21, **tailoring=22**, finishing=23؛ types in=4/out=5؛ حدود page=20/max_page=100/max_pieces=200؛ lock_wait=5.

### 2.8 مقارنة CUTTER ↔ TAILOR (الاختلاف الفعلي المطلوب)
| البند | القصاص | الخياط |
|---|---|---|
| جدول العامل | `ACCOUNTS.CUTTER` | `ACCOUNTS.TAILOR` |
| الأعمدة | `CUTTER_NO/NAME/PHONE1/PHONE2/EMAIL/STATUS` | `TAILOR_NO/NAME/PHONE1/PHONE2/EMAIL/STATUS` — **والفروق تنتهي عند البادئة**: `ACC_NO`, `CUR_NO`, `NOTES1` بأسمائها في الجدولين |
| القطعة | `MULTI_CLOTHS.CUTTER_NO1/CUTTER_NAME1/CUTTER_NO_OLD/CUTTER_PCS_PRICE1` | `TAILOR_NO1/TAILOR_NAME1` موجودة ومقيّسة؛ عمود التسعير الموازي وجدول `TAILOR_DETAILS` **غير مؤكدين — قياس (§5)** |
| جدول الحركات | `CUTING_TRANSM/D` بعمود `CUTTER_NO` | **غير محسوم من الكود — قياس إلزامي (§5)** |
| كشف العمل | `CUTTER_FROM_CALC` / `AMT` / `CUTTING_DATE` | `TAILOR_FROM_CALC` / `AMT_ALL` / `TAILOR_DATE` — و**`TAILOR_FROM_CALC.DDATE` نصية: لا يجوز تمريرها في مسار CALC (ORA-01722)** |
| حالة العامل | تمثيل غير متجانس (نص «فعال/معطل» في toggle، رقمي 1 في `cuttersWithWork`) | تمثيل `TAILOR_STATUS` الفعلي يجب قياسه قبل أي فلترة |

---

## 3. مصفوفة الاختلافات المطلوبة (قص → خياط) — القاعدة الوحيدة للنسخ

| # | المحور | القص | الخياط | ملاحظة |
|---|---|---|---|---|
| X1 | جدول العامل وقوائمه | `CUTTER` (`cuttersForDelivery/cuttersWithWork`) | `TAILOR` بنفس استعلامَي القص بعد استبدال البادئة | فحص `TRIM(TAILOR_STATUS) IS NOT NULL` للتسليم و`NVL(TAILOR_STATUS,0)=1` لمن لديه قطع — بعد قياس التمثيل |
| X2 | بارامتر الطلب | `cutter_no` | `tailor_no` — **على الطرفين معاً** | لا يُرسل `cutter_no` ولا يُقبل |
| X3 | أعمدة القطعة | `CUTTER_NO1/CUTTER_NAME1/CUTTER_NO_OLD` | `TAILOR_NO1/TAILOR_NAME1` + عمود أثر التحويل المقابل (قياس) | عمود `RESON_CHANG` واحد على الأرجح يخدم الاثنين — قياس |
| X4 | جدول الحركات | `CUTING_TRANSM/D` + `CUTTER_NO` | نفس الجداول أو جدول موازٍ — **قرار المرحلة 0** | على أي حال مخزن العمليات = tailoring(22) بدل cutting(21)، والتوريد إلى finishing(23) أو main(12) حسب النمط القديم المقيس |
| X5 | حالات القطع | 1⇒2، 2⇒4، 2⇒2 | 4⇒6، 6⇒8، 6⇒6 (وسيطا الصرف/التوريد 5 و7) | معرّفة أصلاً في ProductionPolicy — المنفذ يصير `available:true` |
| X6 | المسارات | `/production/cut-delivery|cut-receipt|cut-transfer` | `/production/tailor-delivery|tailor-receipt|tailor-transfer` | نفس البنية والصلاحيات المقابلة |
| X7 | الصلاحيات | `prod_to_cut.*` … | `prod_to_tailor.*` / `prod_from_tailor.*` / `prod_tailor_transfer.*` — **موجودة** | تحقق بذرها في `APP_PERMISSIONS` |
| X8 | أكواد التدقيق | `production.deliver_cut` … | `production.deliver_tailor` / `production.receive_tailor` / `production.transfer_tailor` / `production.undo_tailor_delivery` / `production.undo_tailor_receipt` (تسميات جديدة على النمط نفسه) | الوحدات `MODULE_CODE` = `prod_to_tailor/prod_from_tailor/prod_tailor_transfer` الموجودة |
| X9 | التقارير | جداول `CUTTING_*` و`CUTTER_*` | موازيات الخياطين — **قياس** (المؤكد: `TAILOR_FROM_CALC/UNCALC`) | «اسم الخياط»/«توقيع الخياط» في PDF |
| X10 | نصوص الواجهة | «القصاص» | «الخياط» في كل العناوين والأزرار والرسائل والفراغات | تُنسخ حرفياً مع الاستبدال؛ «التسليم إلى القص»→«التسليم إلى الخياط» إلخ |
| X11 | الملفات | production_line | ميزة جديدة `tailoring_line` + طبقة خلفية `TailorLine/*` | استنساخ كامل، صفر مشاركة ملفات مع القص |
| X12 | نقاط الدخول | Launcher القص | Launcher مستقل + اختصارات جديدة | إدخال من لوحة التفصيل والشاشة الرئيسية بأكواد الخياطين |

---

## 4. القرارات المعمارية (D1–D8)

- **D1 — ميزة Flutter مستقلة**: `lib/features/tailoring_line/` بنفس الشكل (`data/models`, `data/repositories`, `domain`, `presentation/{providers,screens,widgets,utils}`)، بلا أي `import` لملفات `production_line`. الاعتمادات المسموحة فقط: core (`Perm`, `PermissionGate`, `AppColors`, `ArabicEncodingUtils`, `Responsive`, `ReportLetterheadInfo`، `dioClientProvider`) وميزة tailoring للطباعة وعرض الفاتورة (كما تعتمد عليها شاشات القص اليوم).
- **D2 — طبقة خلفية مستنسخة**: ثلاثة متحكمات جديدة + `app/Support/Production/TailorLine/` يحوي `TailorLineWriter`, `TailorLineQuery`, `TailorLinePolicy` (نسخ معدلة؛ السياسة الجديدة تعيد تعريف حالات الخياطين 4/5/6/7/8 والقسم الثلاثي بدل قراءة SECTIONS المشتركة). لا استيراد لأصناف القص (`ProductionLineWriter/Query/Policy`). الاستثناءات العامة (`ProductionConflictException/ProductionLockException`) ومعالج الأساس `ProductionBaseController` — قرار: **استنساخ أساس خاص `TailorLineBaseController`** والتخلي عن مشاركة أصناف القص كلها، مع إبقاء الاستثناءين المعاد استخدامهما بوصفهما بنية أخطاء عامة (أو استنساخهما أيضاً — الأنظف: استنساخ ضمن TailorLine لتطابق قيد «صفر مشاركة»).
- **D3 — سجل أقسام مستقل**: `domain/tailor_sections.dart` بثلاث محطات فقط (`to_tailor`/`from_tailor`/`tailor_transfer`) بأكواد الصلاحيات الموجودة، مع launcher ومنتقي أقسام خاصين. **لا يُلمس** سجل `production_sections.dart` القائم؛ لكن تُحجب مداخله المخططة الثلاثة (`to_tailor/from_tailor/tailor_transfer` بشارة «قريباً») من منتقي القص لتجنب الإدخال المزدوج المضلل — تعديل عرضي واحد صغير في ملف المنتقي (حذف الإدخالات المخططة أو تصفية kind==planned)، يُعرض على المالك قبل تنفيذه لأنه يلمس ملفاً من ميزة القص.
- **D4 — الجداول والمخازن**: الكتابة في نفس بنية القص (`CUTING_TRANSM/D` أو ما يقيسه النظام القديم — قرار المرحلة 0) بعمليات موازية: مخزن المصدر للتحويل بين الخياطين = **22**، وصرف/توريد الاستلام من الخياط = صرف من 22 وتوريد إلى **23 (finishing)** إن قيس ذلك، وإلا إلى 12 — **يحسم في المرحلة 0 بقياس صف حقيقي من النظام القديم**. الترقيم `NVL(MAX(id),0)+1` تحت نفس آلية القفل.
- **D5 — الترقيم المشترك للأندية**: تسليم الخياط يحفظ رقم السند من نفس سلسلة `CUTING_TRANSM` (ما لم يقيس النظام القديم خلاف ذلك) — بنفس مبرر «السلسلة المشتركة» في القص.
- **D6 — RequestDedup**: تفعيله للعمليات الثلاث الكاتبة (نقاط transfer/receive/deliver الجديدة) بنمط `TailoringCreateController` — تحسين مقبول لأنه طبقة عامة وليست من ملفات القص، ويمنع الازدواج عند ضعف الشبكة. (اختياري، قرار المالك.)
- **D7 — إصلاح خلل البوابة عند النسخ**: خلل شاشة التسليم (استخدام `prod_from_cut.undo` لإلغاء التسليم) **لا يُنسخ**؛ نسخة الخياطين تستخدم `prod_to_tailor.undo` الصحيحة الموجودة في الكتالوج. وخلل إزاحة عمود جدول التحويل يُنسخ كما هو (سلوك مرئي مقصود المحاكاة).
- **D8 — الاختبارات**: تُبنى اختبارات الواجهات الثلاث الجديدة كاملة، **بما فيها شاشة الاستلام** (المفقودة في نسخة القص)، بنفس نمط المستودع الوهمي.

---

## 5. المرحلة 0 — قياسات إلزامية من النظام القديم (قبل أي كود)

تنفيذها عبر خادم Oracle MCP للقراءة فقط (أو مطالبة المالك بنتائجها). كل بند يخرج بقرار مكتوب في هذا الملف قبل الانتقال للمرحلة 1:

| # | السؤال | القياس |
|---|---|---|
| Q1 | أين يكتب النظام القديم حركة تسليم/استلام الخياط؟ | `SELECT * FROM CUTING_TRANSD WHERE OHDID IN (SELECT OHDID FROM MULTI_CLOTHS WHERE ORDSDID IN (6,8) AND ROWNUM<=20)` + فحص وجود أعمدة `TAILOR_NO`/بادئات أخرى في `USER_TAB_COLUMNS` لـ `CUTING_TRANSM/CUTING_TRANSD` و`MULTI_CLOTHS` (قائمة كل أعمدة `%TAILOR%` و`%CUTTER%`) |
| Q2 | عمود تسعير القطعة عند استلامها من الخياط؟ | بحث عمود موازٍ لـ `CUTTER_PCS_PRICE1` في `MULTI_CLOTHS` (مثل `TAILOR_PCS_PRICE1`) + جدول `TAILOR_DETAILS` بنيته (`TAILOR_NO, STYLE_NO, CUST_GROUP_ID, PIECE_PRICE`؟) |
| Q3 | جداول تقارير الخياطين؟ | وجود `TAILOR_TO_QTY`/`TAILOR_TO_UN`/موازيات `CUTTING_BILL_IN_CUT` و`CUTTING_BILL_CUT_DONE` في `USER_TABLES`/`ALL_VIEWS`؛ وإن غابت: تعريف المصدر المعتمد (`MULTI_CLOTHS`+`CUTING_TRANSD`+`TAILOR`) |
| Q4 | تمثيل `TAILOR_STATUS`؟ | `SELECT DISTINCT TAILOR_STATUS FROM TAILOR` |
| Q5 | مخازن عمليات الخياط؟ | من صف حركة خياط حقيقي: `STORE_NO/STORENO/DEPTID` في `CUTING_TRANSM/D` لحركة بحالة 5–8 (هل 22 وتوريد إلى 23؟) |
| Q6 | عمود أثر التحويل بين الخياطين؟ | هل يُستخدم `RESON_CHANG` مع عمود خياط قديم منفصل، أم قيم أخرى؟ |
| Q7 | بذر الصلاحيات؟ | `SELECT COUNT(*) FROM APP_PERMISSIONS WHERE PERMISSION_CODE LIKE 'prod_%tailor%'` — 12 كوداً يجب أن توجد؛ إن غابت تُبذر بسكربت DDL جديد مرقّم (`19_tailor_permissions.sql` بأسلوب `02_ibac_seed.php`) ثم `PermissionGrantSync` |

**معيار خروج المرحلة 0**: كل سؤال عليه إجابة موثقة + تحديث القرارات D3–D5 و§6/§10 وفقها. أي بند تتعذر قياسه يُعرض على المالك قبل المتابعة.

---

## 6. هيكل الجداول والحقول للنسخة الجديدة

(بعد افتراضات المرحلة 0 — يتحدث القياس)

**قوائم العاملين**: استعلامان على `ACCOUNTS.TAILOR` بطباعتي `cuttersForDelivery` (للتسليم والتحويل: `TAILOR_NO, TAILOR_NAME, TAILOR_PHONE1, TAILOR_STATUS WHERE TRIM(TAILOR_STATUS) IS NOT NULL ORDER BY TAILOR_NAME`) و`cuttersWithWork` (للاستلام: خياطون يملكون قطعاً عبر `MULTI_CLOTHS.TAILOR_NO1` مع `NVL(TAILOR_STATUS,0)=1`، بعد التأكد من التمثيل).

**قوائم الفواتير والقطع**: نفس استعلامات القص بعد تبديل قيود الحالة (from=4 للقوائم قبل التسليم، from=6 للاستلام والتحويل) واستبدال `CUTTER_NO1` بـ `TAILOR_NO1` وبارامتر `tailor_no`.

**الأقمشة الموزعة/المستلمة**: استعلاما `distributedFabrics`/`receivedFabrics` بعد الاستبدال، مع أعمدة أثر التحويل حسب Q6.

**الكتابة** (`TailorLineWriter`): العمليات السبع الموازية للقص بنفس التسلسل والفحوص والأخطاء (§2.7) مع:
- حالات: تسليم `UPDATE MULTI_CLOTHS SET ORDSDID=6, TIME1, TAILOR_NO1=:no WHERE OHDID AND ORDSDID=4`؛ استلام `SET ORDSDID=8, TAILOR_DONE=1, TAILOR_DATE=TO_DATE(:dat,'YYYY-MM-DD') (+ عمود التسعير من Q2)`؛ تحويل `SET TAILOR_NO1=new, (عمود القديم من Q6), RESON_CHANG=:reason WHERE ORDSDID=6 AND TAILOR_NO1=old`؛ تراجع التسليم يصفّر `ORDSDID=4, TAILOR_NO1=NULL, TAILOR_DATE=NULL, TIME1=NULL`؛ تراجع الاستلام يعيد إلى 6.
- حركات السند: dept = tailoring(22) للمصدر، والوجهة حسب Q5؛ بيان السند العربي: «تسليم للخياط / استلام من الخياط / تحويل للخياط» + اسم الخياط، عبر `toOracleSearchChars` مقصوصاً 200.
- فحوص تاريخ الاستلام («لا يسبق تاريخ التسليم» بـ 409) وحد القطع (200) وحد الصفحة (≤100) كما في القص.

---

## 7. الخلفية الجديدة — المسارات والمتحكمات

### 7.1 المسارات (تُضاف إلى `routes/api.php` بنفس أسلوب القص، لاحقاً في `BusinessRoutesSealedTest`)
| الطريقة | المسار | الصلاحية |
|---|---|---|
| GET | `/production/tailor-delivery/invoices` | `prod_to_tailor.view` |
| GET | `/production/tailor-delivery/invoices/{ohid}/pieces` | `prod_to_tailor.view` |
| GET | `/production/tailor-delivery/tailors` | `prod_to_tailor.view,prod_tailor_transfer.view` |
| GET | `/production/tailor-delivery/distributed` | `prod_to_tailor.view,prod_tailor_transfer.view` |
| GET | `/production/tailor-delivery/reports/{det,un,qty}` | `prod_to_tailor.view,prod_tailor_transfer.view` |
| POST | `/production/tailor-delivery/deliver` | `prod_to_tailor.deliver` |
| POST | `/production/tailor-delivery/undo` | `prod_to_tailor.undo` |
| POST | `/production/tailor-delivery/{billNo}/{year}/printed` | `prod_to_tailor.view` |
| GET | `/production/tailor-receipt/{tailors,invoices,invoices/{ohid}/pieces,received,reports/det,reports/qty,reports/qty-one,reports/done,reports/un}` | `prod_from_tailor.view` |
| POST | `/production/tailor-receipt/receive` | `prod_from_tailor.receive` |
| POST | `/production/tailor-receipt/undo` | `prod_from_tailor.undo` |
| POST | `/production/tailor-transfer/transfer` | `prod_tailor_transfer.transfer` |

مع `where(['ohid'=>…, 'billNo'=>…, 'year'=>…]) => '[0-9]+'`، وتقارير `from/to` بصيغة `DD/MM/YYYY` (regex ⇒ 422) كما في القص، و`GET /production/summary` يُوسَّع بحساب عدادات الخياطين لمن يملك أكوادها (تعديل وحيد على `ProductionSummaryController` — طبقة عرض عامة، وليس من ملفات القص الثلاث).

### 7.2 المتحكمات (كل واحدة بالتحقق الحرفي الموازي)
- **TailorDeliveryController**: `invoices` (search/status/classification/sort/page/limit) · `pieces($ohid)` (فحص وجود الفاتورة ⇒ 404، قطع from=4) · `tailors` · `deliver` (body: `tailor_no` required int≥1، `date` nullable Y-m-d، `items[]` 1..200 ببنية `{ohid, ohdids[]}`) · `undo` (`items[]`, `reason` ≤100) · `distributed` (`tailor_no` required) · `reportDet/reportUn/reportQty` (DD/MM/YYYY + `tailor_no` اختياري) · `printed` (UPDATE PRINT_DATE/PRINT_USER/PRINT_TIMES + تدقيق).
- **TailorReceiptController**: `tailors` (من لديه قطع) · `invoices` (+`tailor_no` اختياري) · `pieces($ohid, tailor_no)` · `receive` (`tailor_no` + **`date` required** Y-m-d + items) · `undo` · `received` (`tailor_no`) · التقارير الخمسة.
- **TailorTransferController**: `transfer` فقط (body: `ohdid` + `new_tailor_no` + `reason` required 1..100) برسالة 422 موحدة على نمط رسالة القص.
- الردود: غلاف موحد، `meta {total,page,limit,pages}`، أخطاء 409 (تعارض/قفل مع التفاصيل)، 422 (Validator/منطق)، 500 برسالة مركبة — كما في `ProductionBaseController` المستنسخ.

### 7.3 التدقيق الجديد (ActivityLogger — بنية موجودة عامة، أكواد جديدة)
| ACTION_CODE | MODULE_CODE | ENTITY_TYPE | الوصف العربي (نمط القص) |
|---|---|---|---|
| `production.deliver_tailor` | `prod_to_tailor` | `production_document` (سند) | «تسليم N قطعة إلى الخياط {اسم} — السند {id}» |
| `production.receive_tailor` | `prod_from_tailor` | `production_document` | «استلام N قطعة من الخياط {اسم} — السند {id}» |
| `production.transfer_tailor` | `prod_tailor_transfer` | `production_document` | «تحويل القماش {ohdid} من الخياط {قديم} إلى {جديد} — السبب: {reason} — السند {id}» |
| `production.undo_tailor_delivery` | `prod_to_tailor` | `sales_bill` | «تراجع عن تسليم N قطعة إلى الخياط» |
| `production.undo_tailor_receipt` | `prod_from_tailor` | `sales_bill` | «تراجع عن استلام N قطعة من الخياط» |
| `production.tailor_bill_printed` | `prod_to_tailor` | `production_bill` (`no:year`) | «طباعة فاتورة التفصيل {no}/{year} من قسم التسليم للخياط» |

الاستقلالية المطلوبة: هذه الأكواد **جديدة ومستقلة** عن أكواد القص (لا تُشارك `deliver_cut` إلخ)، وتُكتب في `APP_USER_ACTIVITY` بآلية `ActivityLogger` العامة (تسجيل فشل لا يفشل الطلب، وصف ≤480، `CLIENT_REQUEST_ID` عند تفعيل D6).

---

## 8. الصلاحيات

**لا كود جديد** — الأكواد الاثنا عشرة موجودة في `PermissionCatalog.php` (أسطر 160–250) وفي `lib/core/constants/permission_codes.dart` (88–153):

| الوحدة | الأكواد |
|---|---|
| `prod_to_tailor` (التسليم إلى الخياطين) | `view` · `deliver` · `undo` · `print` · `export` + wildcard `prod_to_tailor.*` |
| `prod_from_tailor` (الاستلام من الخياط) | `view` · `receive` · `undo` · `print` · `export` + wildcard |
| `prod_tailor_transfer` (التحويل بين الخياطين) | `view` · `transfer` · `print` + wildcard |

التنفيذ:
1. **تحقق البذر** (Q7): صفوف `APP_PERMISSIONS` الاثنا عشر موجودة وفعالة؛ غيابها ⇒ سكربت بذر جديد بأسلوب `02_ibac_seed.php` (DDL جديد مرقّم، يُسجل في `db_commends.md`).
2. `Perm.productionViewCodes` يشمل أكواد الخياطين أصلاً (فتح البطاقة/المنتقي) — يتحقق الاختبار.
3. الروابط في الواجهة: بوابة كل شاشة بكود view الخاص بها، وأزرار الفعل بأكواد `deliver/receive/transfer/undo` عبر `PermissionGate`، وطباعة الفواتير بكود view، وربط فاتورة التحويل بكود `tailoringView` (نمط القص).
4. المنح للمستخدمين عبر واجهة الإدارة الموجودة (IBAC مباشر) — بلا أي تعديل على البنية.

---

## 9. الواجهات والمكونات الجديدة (Flutter) — قائمة الملفات

```
lib/features/tailoring_line/
├── data/
│   ├── models/tailor_models.dart            ← استنساخ production_models.dart: إعادة تسمية cutter*→tailor*
│   │                                          (ProductionWorker يقرأ tailor_no/TAILOR_NO…، القطعة/Mوزعة/صفوف التقارير كذلك)
│   └── repositories/tailor_line_repository.dart ← استنساخ بأسماء tailor_line_repositoryProvider،
│                                                 بارامتر tailor_no، مسارات §7.1، خريطة أقسام خاصة
├── domain/tailor_sections.dart              ← سجل ثلاث محطات (أكواد الصلاحيات الموجودة) + Kind
└── presentation/
    ├── providers/tailor_line_providers.dart ← استنساخ كامل الأنماط: repository-provider يراقب الجلسة،
    │                                          summary/workers (autoDispose + CancelToken عند الإتلاف)،
    │                                          ListNotifier (debounce 300ms + _searchVersion + دمج ohid +
    │                                          loadMore + removeInvoices)، pieces، mutations
    ├── screens/
    │   ├── tailor_line_launcher_screen.dart     ← launcher مستقل + منتقي أقسام خاص
    │   ├── tailor_sections_picker_dialog.dart   ← يعرض المحطات الثلاث الممنوحة فقط + العدادات
    │   ├── tailor_delivery_screen.dart          ← «التسليم إلى الخياط» (نسخة سلوكية كاملة للتسليم)
    │   ├── tailor_receipt_screen.dart           ← «الاستلام من الخياط» (مع التاريخ الإلزامي والاختيار التلقائي)
    │   ├── tailor_transfer_screen.dart          ← «التحويل بين الخياطين» (3 CancelTokens + فلاتر محلية)
    ├── widgets/
    │   ├── tailor_picker_dialog.dart            ← منتقي الخياط الجديد (يستبعد الحالي)
    │   ├── tailor_transfer_reason_dialog.dart   ← سبب إلزامي ≤100، يبقى مفتوحاً عند الفشل
    │   ├── tailor_sections_shortcut.dart        ← Shortcut + BackGuard + ExitMixin (نسخة مستقلة)
    └── utils/
        ├── tailor_delivery_reports_pdf_builder.dart  ← 4 قوالب التسليم («اسم الخياط»/«توقيع الخياط»)
        └── tailor_receipt_reports_pdf_builder.dart   ← 5 قوالب الاستلام
```

**نقاط الالتزام السلوكي الحرفي عند الاستنساخ** (من تقرير الشاشات §7 «و»):
- تسليم/استلام على مستوى القماش بتجميع `{ohid, ohdids}`؛ إلغاء حلقة لكل قماش بسببه (≤100، فارغ ⇒ null).
- اختيار أول خياط تلقائياً في الاستلام والتحويل (لا في التسليم)، وإفراغ التحديدات عند تغيير الخياط في الاستلام.
- صيغ التاريخ: `yyyy-MM-dd` للاستلام، `dd/MM/yyyy` للتقارير.
- أوضاع الضيق: tight (< ~482) في التسليم/الاستلام، compact (< 340) في التحويل؛ ثوابت الجداول `_kRowHeight=30, _kVisibleRows=5, floor=22`.
- شاشة التحويل: فلاتر محلية عبر `billsKinds` و`customerGroupId`، فرز مستعجل→تاريخ→ohdid، خلل إزاحة عمود واحد يُنسخ كما هو، 409 ⇒ إعادة تحميل وخطأ داخل النافذة، رسالة إلغاء الانتظار حرفياً.
- كل النصوص العربية (عناوين/أزرار/فراغ/أخطاء/نجاح) تُنسخ حرفياً مع استبدال «القصاص»→«الخياط» و«القص»→«الخياط» (قائمة النصوص الكاملة في `docs/research/flutter_cutting_screens.md` §1–§3).
- **نقاط الدخول الجديدة** (تعديلات صغيرة على ملفات أخرى، بلمس صفر لملفات القص):
  1. `tailoring_dashboard_screen.dart`: بطاقة/زر جديد «الخياطون» يفتح `TailorLineLauncherScreen` (بأكواد `prod_*_tailor.view`).
  2. `home_shortcut_catalog.dart`: اختصار جديد `id: 'tailor.line'` بأكواد الخياطين.
  3. تعديل عرضي على منتقي القص لإخفاء المداخيل المخططة الثلاثة (قرار D3، بموافقة المالك).

---

## 10. التقارير الجديدة

| الشاشة | التقرير | المصدر (حسب Q3) | القالب الجديد |
|---|---|---|---|
| التسليم للخياط | خلاصة للكل (حسب الموديل) | موازي `CUTTER_TO_QTY` | `buildTailorToQtyPdf` — جدول ضيق لكل خياط + إجمالي عام |
| | كشف كلي (تفصيلي) | موازي `CUTTING_BILL_IN_CUT` | `buildTailorToDetPdf` — كتل بخياط: العدد/البند/الحالة/تاريخ التسليم/المورد/تاريخ الفاتورة/اسم الخياط/الفاتورة/رقم الطلب |
| | خلاصه لخياط | نفس المصدر بـ `tailor_no` | `buildTailorToQtyOnePdf` + مربع «توقيع الخياط» |
| | الغير منجَز | موازي `CUTTING_TO_UN` | `buildTailorToUnPdf` (مع وقت التسليم) |
| الاستلام من الخياط | خلاصه استلام كلي / لخياط | موازيات `CUTTER_TO_QTY`/`CUTTER_FROM_QTY_N` | `buildTailorReceiptQtyPdf` / `QtyOnePdf` (جدولا الرصيد المرحّل وحركات الفترة + الثلاثية السفلية) |
| | كشف المنجز | موازي `CUTTING_BILL_CUT_DONE` (بعمود «المحتسب للخياط» من Q2) | `buildTailorFromDonePdf` |
| | كشف استلام كلي / الغير منجَز | موازيات DET/UN | `buildTailorReceiptDetPdf` / `buildTailorReceiptUnPdf` |
| التحويل بين الخياطين | تقارير التسليم نفسها (نمط القص) | — | نفس مولّدات التسليم الجديدة |

الالتزامات: A4/RTL/ترويسة الشركة (`ReportLetterheadInfo.fromConfig`)، عكس الخلايا لأن `pw.Table` يتجاهل الاتجاه، تصفية `DD/MM/YYYY` من الخادم، و**فخ `TAILOR_FROM_CALC.DDATE` النصية**: أي تعبير تاريخ يمسها يُبنى بالتحويل النصي (`TO_DATE(q.DDATE,'DD/MM/YYYY')`) لا بالربط الحسابي — وإن كانت التقارير تقرأ جدولاً موازياً فهذا يُحسم في Q3. النصوص: «اسم الخياط» و«توقيع الخياط» بدل القصاص.

---

## 11. ترتيب التنفيذ (المراحل ومعايير الخروج)

| المرحلة | العمل | معيار الخروج |
|---|---|---|
| **0. قياس وتثبيت** | الإجابة على Q1–Q7 من أوراكل الحية؛ تحديث D3–D5 و§6/§10؛ عرض قرار D3/D6 على المالك | كل سؤال موثق؛ لا كود قبل ذلك |
| **1. الخلفية — السياسة والاستعلام** | `TailorLinePolicy/Query/Exception/BaseController` + مسارات القراءة (invoices/pieces/tailors/distributed/received) | `route:list` يظهرها بالصلاحيات الصحيحة؛ Pest للحراسة (401/403/422/صيغة التاريخ) أخضر على جهاز أوراكل الحي |
| **2. الخلفية — الكاتب والتقارير** | `TailorLineWriter` (العمليات السبع) + `reportDet/Un/Qty/QtyOne/Done` | اختبارات رفض الحالات (422/409) + سندات تُقرأ من أوراكل بالأعمدة الصحيحة (حسب Q1/Q5) |
| **3. الصلاحيات والتدقيق** | تحقق البذر (Q7) + تدقيق الأكواد الستة الجديدة في الكاتب | صفوف `APP_USER_ACTIVITY` صحيحة البنية لكل عملية؛ `BusinessRoutesSealedTest` محدث ولا يفشل |
| **4. العميل — طبقة البيانات** | `tailor_models.dart` + `tailor_line_repository.dart` + `tailor_line_providers.dart` + `tailor_sections.dart` | `flutter analyze` نظيف؛ `tailor_models_test.dart` أخضر (fromJson مزدوج + مرآة الصلاحيات + السجل) |
| **5. العميل — شاشة التسليم للخياط** | `tailor_delivery_screen.dart` + الاختبار | اختبار الواجهة أخضر (جداول، اختيار خياط يجلب الموزعة، تسليم/إلغاء برسائل النص الجديدة) |
| **6. العميل — شاشة الاستلام من الخياط** | `tailor_receipt_screen.dart` + **اختبار واجهة جديد (D8)** | تاريخ الاستلام إلزامي، اختيار تلقائي، تقارير الخمسة |
| **7. العميل — شاشة التحويل بين الخياطين** | الشاشة + المنتقي + نافذة السبب + الاختبار | السيناريو الكامل: تحويل/استبعاد الحالي/سبب إلزامي/409 يُظهر الخطأ داخل النافذة ويعيد التحميل |
| **8. التقارير وPDF** | مولّدا PDF + ربط الشاشات | الطباعة على بيانات حية مطابقة نمط القص (أعمدة معكوسة، توقيع الخياط) |
| **9. نقاط الدخول والتكامل** | بطاقة لوحة التفصيل + اختصار الشاشة الرئيسية + إخفاء المخطط من منتقي القص | الظهور فقط لمن يملك أكواد view؛ خروج/دخول بين المحطات يمر بالمنتقي الجديد |
| **10. التحقق النهائي** | `flutter analyze` («No issues found!») + `flutter test` + `pint --dirty --format agent` + Pest كامل + اختبار يدوي E2E للثلاث | كل البوابات خضراء؛ اختبار يدوي موثق في تقرير الإنجاز |

الترتيب مقصود: الخلفية قبل العميل (المسارات مصدر الحقيقة)، وشاشة التسليم قبل الاستلام (الأبسط)، والتحويل أخيراً (يعتمد قراءات الموزعة والمنتقي).

---

## 12. المخاطر والتخفيف

| # | الخطر | الاحتمال | التخفيف |
|---|---|---|---|
| R1 | عمود حركة الخياط غير موجود في `CUTING_TRANSM/D` ويلزم DDL على جدول إرثي | متوسط | المرحلة 0 حسمه قبل الكتابة؛ إن لزم DDL فهو سكربت مرقّم جديد يُعرض على المالك (لا تعديل بنيوي صامت) |
| R2 | تضارب مع شاشات Forms القديمة أثناء الكتابة الموازية (قفل/ترقيم) | مرتفع | نفس آلية `LOCK TABLE … WAIT 5` و`MAX+1` تحت القفل؛ رسالة «أعد المحاولة» تصل المستخدم |
| R3 | القصاص يُخلط بالخياط في بارامتر `cutter_no/tailor_no` عند النسخ | متوسط | اختبارات خادم ترفض `cutter_no` على مسارات الخياطين، واختبار عمود العميل يفحص اسم البارامتر |
| R4 | `TAILOR_STATUS` تمثيله غير متجانس (نص/رقم) فيكسر قوائم الخياطين | متوسط | Q4 يحسمها؛ فلترة محايدة تُبنى على المقيَس |
| R5 | فخ `TAILOR_FROM_CALC.DDATE` النصية (ORA-01722) في تقارير الخياط | مرتفع إن مُسّ | قاعدة صريحة في §10 + اختبار خادم لتقرير خياط حقيقي |
| R6 | ازدواجية دخول (منتقي القص يظهر «قريباً» + المنتقي الجديد) | مؤكد إن لم يُنفذ D3 | تنفيذ إخفاء المخطط في المرحلة 9 |
| R7 | نسخ خلل الإزاحة أو خلل الصلاحية عن قصد أو بالخطأ | — | D7: خلل الإزاحة يُنسخ (سلوك مرئي)، وخلل `prod_from_cut.undo` **لا** يُنسخ؛ موثق في الاختبارات |
| R8 | بيانات خياطين بأسماء «لا يوجد» (قيمة النظام القديم للحقل الفارغ) تظهر كخياط حقيقي | متوسط | تطبيع `CuttingViewReader.normalizeTailorName` في طبقة القراءة الجديدة (القيمة الحرفية «لا يوجد» ⇒ غير مسند) |
| R9 | تجاوز حد القطع/الصفحة بين الطرفين | منخفض | التحقق على الطرفين بنفس الحدود (items 1..200، limit ≤100) |
| R10 | الاعتماد على ميزة tailoring للطباعة/عرض الفاتورة يُعد «إعادة استخدام» | قراري | D1 يوثق أن القيد يستهدف ملفات القص فقط؛ هذه نفس الاعتمادات الموجودة في شاشات القص |

---

## 13. خطة الاختبار ومعايير التحقق لكل واجهة

### 13.1 الخلفية (Pest — على جهاز أوراكل الحي، قراءة فقط)
ملفات جديدة: `ProductionTailorDeliveryTest.php`, `ProductionTailorReceiptTest.php`, `ProductionTailorTransferTest.php`, `TailorLinePolicyTest.php` — على نمط نظيراتها:
- كل مسار يتطلب جلسة (401) ورفض غير المصرح (403 برسالة الصلاحية العربية) وأكواد الحماية (422: غياب/تجاوز الحدود/صيغة التاريخ/سبب التحويل).
- `BusinessRoutesSealedTest` يتوسع: لا مسار خياطين بلا حارس، ولا مسار عام خارج الستة.
- تدقيق: كل عملية كتابة تكتب صفاً صحيح البنية في `APP_USER_ACTIVITY` بالأكواد الجديدة.
- سياسة: خريطة الحالات 4/5/6/7/8، الفحوص السبعة للتحويل، رفض فواتير 2/3/4، رفض تاريخ استلام يسبق التسليم.

### 13.2 العميل (flutter_test — بنفس أنماط `test/features/production_line/`)
| الملف | ما يغطيه |
|---|---|
| `tailor_models_test.dart` | fromJson مزدوج المفاتيح + أرقام أوراكل النصية + إصلاح العربي + مرآة الصلاحيات (الأكواد الاثنا عشر فريدة وبتغطية) + سجل الأقسام الثلاث |
| `tailor_sections_picker_test.dart` | المنتقي يعرض الممنوحة فقط مع العدادات |
| `tailor_delivery_screen_test.dart` | الجداول الأربعة، اختيار خياط يجلب الموزعة، بوابة `prodToTailorDeliver` للتسليم و`prodToTailorUndo` للإلغاء (**الصحيحة** — لا خليل القص)، رسائل النجاح بالخياط |
| `tailor_receipt_screen_test.dart` | **جديد**: الاختيار التلقائي، فراغ التحديدات عند تغيير الخياط، التاريخ الإلزامي، التقارير الخمسة |
| `tailor_transfer_screen_test.dart` | المنتقي يستبعد الحالي، السبب الإلزامي، 409 داخل النافذة، فلاتر billsKinds/customerGroupId، فتح عرض الفاتورة، الضيق |

### 13.3 معايير التحقق اليدوية لكل واجهة (النظام القديم حي)
**التسليم للخياط**: فاتورة معتمدة (حالة 4) تظهر بفلتر approved → اختيار خياط → تسليم قماش → ظهورها في «الأقمشة الموزعة» وحالتها 6 في `MULTI_CLOTHS` وسند في `CUTING_TRANSM` (حسب Q1/Q5) + صف تدقيق `production.deliver_tailor` → إلغاء التسليم بسببه يعيدها إلى 4 ويلغي الحركة. تحقق عربي E2E: اسم خياط وأسماء أقمشة عربية سليمة في كل الجداول وPDF (لا mojibake).
**الاستلام من الخياط**: قطعة عند خياط (6) → استلام بتاريخ اليوم → الحالة 8 + حركتا صرف/توريد بالمخازن المقيسة + التسعير (حسب Q2) → محاولة تاريخ يسبق التسليم ⇒ 409 يظهر في الواجهة → تراجع الاستلام يعيد إلى 6.
**التحويل بين الخياطين**: قطعة عند خياط أ → تحويل إلى ب بسبب إلزامي → `TAILOR_NO1` أصبح ب + أثر القديم/السبب (حسب Q6) + سند تحويل جديد دون إلغاء التاريخ → محاولة تحويل بعد استلامها ⇒ 409 «القطعة لم تعد عند الخياط» → فواتير موقوفة لا تُحوَّل → سباق مزدوج يُدار بالقفل/التكرار.
**مشتركة**: صلاحيات — مستخدم بلا أكواد الخياطين لا يرى البطاقة ولا الشاشات؛ منح `view` فقط يعطي قراءة بلا أزرار فعل؛ IS_ADMIN يرى الكل. التقارير الثلاث بمطابقة أعمدة القص المعكوسة وتوقيع الخياط. عربية القصاص/الخياط لا تظهر إطلاقاً في نصوص الواجهات الجديدة.

### 13.4 بوابات الجودة (لا تُخترق)
`flutter analyze` = «No issues found!» · `flutter test` أخضر كامل · `vendor/bin/pint --dirty --format agent` بعد كل ملف PHP · Pest كامل أخضر على جهاز أوراكل الحي (تخطي ذاتي مقبول بدونها ويُصرّح به) · لا حذف لأي اختبار قائم · لا commit إلا بطلب المالك وبأسلوب التاريخ العربي الأمرى.

---

## 14. خارج نطاق الخطة
- القالب العام (`production_section_screen`/`production_pieces_sheet`) وواجهة الاعتماد: لا يُستنسخ لأن شاشات القص الثلاث لا تستخدمه؛ الشاشات الجديدة مستقلة عنه.
- قسم «التجهيز النهائي» (`prod_ready`) والمحطات الوسيطة 5/7: خارج الطلب، تُبنى لاحقاً على النمط نفسه.
- أي تعديل على سلوك القص القائم (عدا إخفاء المداخيل المخططة من منتقي القص — قرار D3 بموافقة المالك) أو على بنية أوراكل بغير سكربتات مرقّمة معروضة.

---

## 15. نتائج التنفيذ — 2026-12-20 18:05 (Buffy / Freebuff)

### 15.1 نتائج المرحلة 0 (القياس الحي من أوراكل)
- حركات الخياطين تُخزَّن في نفس جدولي القص `CUTING_TRANSM`/`CUTING_TRANSM_D` وعمود `CUTTER_NO` يحمل رقم الخياط؛ `DETAILE`: «تسليم للخياط / تم الخياط / تم التجهيز 1 / استلام من الخياط».
- صفوف التسليم: `ORDSID=5 TYPENO=5 DEPTID/STORENO=12` (رئيسي) و`ORDSID=6 TYPENO=4 DEPT=22` (خياطة). صفوف الاستلام: `ORDSID=7 TYPENO=5 DEPT=22` و`ORDSID=8 TYPENO=4 DEPT=12`.
- `MULTI_CLOTHS` يحوي `TAILOR_NO1, TAILOR_NO_OLD, TAILOR_DONE, TAILOR_DATE, TAILOR_PCS_PRICE1, RESON_CHANG2, TAILOR_TRANSFER_NO/DATE, CALC_TAILOR` — **لا يوجد `TAILOR_NAME1`** فيها.
- `TAILOR_STATUS` قيمه `'1'` (42 صفاً) أو NULL (73)؛ `TAILOR_DETAILS` موجودة (501 صف)؛ أكواد الخياطين الـ16 موجودة في `APP_PERMISSIONS`؛ العروض `CUTTING_BILL_IN_TAILOR`, `TAILOR_TO_QTY`, `TAILOR_FROM_QTY`, `TAILOR_DONE_AMT`, `TAILOR_FROM_CALC/UNCALC` موجودة. لا DDL مطلوب.

### 15.2 ما أُنجز
- **الخادم**: `app/Support/Production/TailorLine/*` (سياسة، استثناءات، استعلامات، كاتب العمليات الخمس) + متحكمات `Tailor*` + 22 مساراً تحت `production/tailor-delivery|receipt|transfer` + دمج الملخص. اختبارات Pest جديدة (تسليم/استلام/تحويل/سياسة) وتوسيع ختم المسارات؛ `pint` نظيف.
- **العميل**: `lib/features/tailoring_line/` كامل ومستقل (شاشات، منتقيات، تقارير PDF، نماذج، مستودع، مزوّدات) + مدخلان جديدان (بطاقة التفصيل واختصار الرئيسية) + إخفاء المحطات المخططة من منتقي القص (D3) + إصلاح بوابة إلغاء التسليم (D7).
- **الاختبارات**: 39 اختبار Flutter ناجحاً في `test/features/tailoring_line/` مع تحديث اختبارات المنتقي والكتالوج؛ 28 اختبار Pest ناجحاً في الملفات المستهدفة.
- **ملاحظة**: فشلان قديمان في `test/home_catalog_test.dart` (`tailoring.edit` وعدد بطاقات `defaultOn`) غير متعلقين بهذه المهمة ولم يُعدّلا. لم تُجرَّب الواجهات بصرياً على جهاز، ولم تُنفَّذ كتابة حقيقية على أوراكل.
