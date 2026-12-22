# مقارنة بنية القصاصين CUTTER مع الخياطين TAILOR — واختبارات خط الإنتاج

بحث تحليلي استعداداً لبناء ثلاث واجهات خياطين (التسليم للخياط / الاستلام من الخياط / التحويل بين الخياطين)
كنسخة سلوكية من واجهات القص الثلاث في `lib/features/production_line/` — تحليل فقط، بلا تعديل كود.
التاريخ: 2026-12-19.

## 1. جدول مقارنة الأعمدة كما تظهر في الكود

المصدر الأساسي: `kyApp_API/app/Http/Controllers/WorkerController.php` (ثابت `TABLES`، أسطر 24–95)،
مطابقٌ لما في `lib/features/workers/data/models/worker_model.dart` و
`DBdevloping_history.md` (سطر 57–61، توثيق 2026-09-08).

| الدور | جدول القصاصين `ACCOUNTS.CUTTER` | جدول الخياطين `ACCOUNTS.TAILOR` |
|---|---|---|
| المفتاح الأساسي | `CUTTER_NO` | `TAILOR_NO` |
| الاسم | `CUTTER_NAME` | `TAILOR_NAME` |
| هاتف 1 | `CUTTER_PHONE1` | `TAILOR_PHONE1` |
| هاتف 2 | `CUTTER_PHONE2` | `TAILOR_PHONE2` |
| البريد | `CUTTER_EMAIL` | `TAILOR_EMAIL` |
| الحالة | `CUTTER_STATUS` | `TAILOR_STATUS` |
| ملاحظات | `NOTES1` | `NOTES1` (الاسم نفسه، بلا بادئة) |
| رقم الحساب | `ACC_NO` | `ACC_NO` (الاسم نفسه) |
| العملة | `CUR_NO` (ضمن `extra_cols`) | `CUR_NO` (ضمن `extra_cols`) |

النتيجة: **الاختلاف الوحيد هو البادئة** `CUTTER_*` ↔ `TAILOR_*`؛ بينما `NOTES1` و`ACC_NO` و`CUR_NO`
تحمل الأسماء نفسها في الجدولين. لا يوجد مثال على اسم جذري مختلف (مثل `CUTTING_NO` مقابل `TAILOR_NO`).
نمط المفتاح في كشف العمل من جداول CALC: `CUTTER_FROM_CALC.CUTTER_NO` ↔ `TAILOR_FROM_CALC.TAILOR_NO`
مع `CUTTER_ACC`/`TAILOR_ACC` (انظر `DBdevloping_history.md` سطر 2748).

### فروقات كشف العمل (وليست أعمدة سجل العامل)

| البند | القصاص | الخياط |
|---|---|---|
| جدول المرحَّل | `CUTTER_FROM_CALC` | `TAILOR_FROM_CALC` |
| جدول غير المرحَّل/غير المنجز | `CUTTER_FROM_UNCALC` | `TAILOR_FROM_UNCALC` |
| عمود تاريخ العمل | `CUTTING_DATE` | `TAILOR_DATE` |
| عمود الإجمالي | `AMT` | `AMT_ALL` (يشمل `ADDCOST2/3` — انظر `DBdevloping_history.md` سطر 680–681) |
| الكمية | `POST` (متطابق) | `POST` (متطابق) |
| `STYLE_NAME` | VARCHAR2(30) في CALC، VARCHAR2(100) في UNCALC | نفس الاختلاف بين CALC/UNCALC |
| `DDATE` في CALC | نصية | **`TAILOR_FROM_CALC.DDATE` نصية VARCHAR2(10) — لا يجوز تمريرها في مسار CALC** (`DBdevloping_history.md` سطر 2744، 2764–2765) |

## 2. مسارات وواجهات القص الحالية (المرجع للاستبدال)

### مسارات الخادم (kyApp_API/routes/api.php: 396–442)

| الواجهة | القراءة | الكتابة | الصلاحيات |
|---|---|---|---|
| التسليم للقص | `GET /production/cut-delivery/invoices`، `/invoices/{ohid}/pieces`، `/cut-delivery/cutters`، `/cut-delivery/distributed`، `/reports/det`، `/reports/un`، `/reports/qty` | `POST /production/cut-delivery/deliver`، `/undo` | `prod_to_cut.view` / `prod_to_cut.deliver` / `prod_to_cut.undo` |
| الاستلام من القص | `GET /production/cut-receipt/invoices`، `/pieces`، `/cutters`، `/received`، `/reports/det|qty|qty-one|done|un` | `POST /production/cut-receipt/receive`، `/undo` | `prod_from_cut.view` / `prod_from_cut.receive` / `prod_from_cut.undo` |
| التحويل بين القصاصين | القراءة من `/production/cut-delivery/distributed` الموسّعة + `/cut-delivery/cutters` (مشتركة بصلاحيتي `prod_to_cut.view,prod_cut_transfer.view`) | `POST /production/cut-transfer/transfer` | `prod_cut_transfer.view` / `prod_cut_transfer.transfer` |

### ملفات Flutter للواجهات الثلاث (المطلوب استنساخها بملفات جديدة)

- `lib/features/production_line/presentation/screens/cutting_delivery_screen.dart`
- `lib/features/production_line/presentation/screens/cutting_receipt_screen.dart`
- `lib/features/production_line/presentation/screens/cutting_transfer_screen.dart`
- مشتركة: `production_line_repository.dart` (المسارات في `_invoicesPath/_piecesPath/_workersPath` — بارامتر العامل اسمه `cutter_no`)،
  `production_models.dart`، `production_line_providers.dart`، `production_sections.dart`،
  `cutter_picker_dialog.dart` (منتقي الوجهة في التحويل)، `cutting_reports_pdf_builder.dart`،
  `cut_receipt_reports_pdf_builder.dart`، `production_widgets.dart`، `transfer_reason_dialog.dart`.

### منطق الخادم المعني

- `CutDeliveryController` + `CutReceiptController` + `CutTransferController` في `app/Http/Controllers/Production/`.
- `ProductionQuery::cuttersForDelivery()` (سطر ~699): `SELECT CUTTER_NO, CUTTER_NAME, CUTTER_PHONE1, CUTTER_STATUS FROM ACCOUNTS.CUTTER WHERE TRIM(CUTTER_STATUS) IS NOT NULL ORDER BY CUTTER_NAME` — **لا تُقرأ قائمة القصاصين من ACC_NO هنا ولا من `/workers/cutters`**؛ إنما استعلام مباشر على جدول القصاصين.
- `ProductionQuery::cuttersWithWork()` (سطر ~719): قصاصون يملكون قطعاً عبر `MULTI_CLOTHS.CUTTER_NO1` مع شرط `NVL(c.CUTTER_STATUS,0)=1` (الحالة هنا رقمية 1، بينما مبدّل حالة العاملين في `WorkerController@toggleWorker` يكتب نصاً «فعال/معطل» — تفاوت في تمثيل الحالة يجب الانتباه له).
- الكتابة في `ProductionLineWriter.php`: يكتب سندات `CUTING_TRANSM`/`CUTING_TRANSD` بعمود `CUTTER_NO`، ويحدّث `MULTI_CLOTHS.CUTTER_NO1/CUTTER_NAME1/CUTTER_NO_OLD/CUTTER_PCS_PRICE1`، والحالة عبر `ProductionPolicy::STATUS_AT_CUTTER = 2`.

## 3. الاختبارات الحالية لخط الإنتاج

### الخادم — Pest (kyApp_API/tests/)

| الملف | ما يغطيه |
|---|---|
| `tests/Feature/ProductionCutDeliveryTest.php` | أن كل مسارات تقارير cut-delivery تطلب جلسة، ورفض غير المصرّح لهم، وصيغة التاريخ DD/MM/YYYY إلزامية، أن التقارير و`distributed` تتبع الغلاف الموحد، و404 عند تسجيل طباعة لفاتورة مجهولة. يتخطى نفسه عند غياب أوراكل الحية. |
| `tests/Feature/ProductionCutTransferTest.php` | مسار transfer يطلب جلسة، القاءات المشتركة (delivery-view أو transfer-view) مقبولة على مسارات القراءة المشتركة، رفض غير المصرّح، التحقق من حمولة التحويل قبل أي استعلام قديم، وأن `distributed` الموسّعة تحمل حقول جدول التحويل (`CUTTER_NO_OLD` وغيرها). تخطٍّ ذاتي عند غياب أوراكل. |
| `tests/Unit/ProductionPolicyTest.php` | خريطة المحطات الثمانية بحالات from/to، أن المرحلة الأولى تنفّذ ثلاث محطات فقط، رموز عرض فريدة لكل محطة، تسميات الحالات القديمة، وقصّ العربية دون شق حرف. |
| مرتبطة: `tests/Feature/SequenceIntegrityTest.php` وغيرها تغطي أرقاماً متسلسلة عموماً — لا اختبار مخصص لكاتب خط الإنتاج `ProductionLineWriter` نفسه (الكتابة الحية إلى `CUTING_TRANSD` غير مغطاة). |

### العميل — Flutter (test/features/production_line/)

| الملف | ما يغطيه |
|---|---|
| `production_models_test.dart` | نماذج `ProductionSummary/Invoice/Piece/Worker`، نماذج تقارير التسليم، مرآة الصلاحيات، وسجل أقسام الإنتاج. |
| `cutting_delivery_screen_test.dart` | عرض الجداول الأربعة وشريط الفلاتر، أن اختيار قصاص يجلب أقمشته الموزعة، وعدم انفجار التخطيط على هاتف ضيق. |
| `cutting_transfer_screen_test.dart` | لوحتا التحويل وحقول صف القماش، التصنيف من مجموعة العميل، النص العاجل وفتح عرض الفاتورة، لوحة القصاص تتبع الصفوف المرئية وشريط التدقيق، المنتقي يستبعد القصاص الحالي ويستلم سبباً، العرض الضيق، والطلب الملغى لا يُعرض كتحويل ناجح. |
| **غير موجود** | لا يوجد `cutting_receipt_screen_test.dart` — شاشة الاستلام من القص بلا اختبار واجهة حالياً. |

اختبارات تفصيل ذات صلة بالعاملين: `tailoring_edit_models_test.dart`، `tailoring_repository_test.dart`، `tailoring_request_dedup_test.dart` (واجهة التفصيل تعرض القصاص والخياط معاً).

## 4. الفروقات الواجب مراعاتها عند استبدال القصاصين بالخياطين

1. **البادئة فقط تختلف في جدول العامل**: أي استعلام قراءة/كتابة على `ACCOUNTS.TAILOR` يستبدل `CUTTER_NO→TAILOR_NO`، `CUTTER_NAME→TAILOR_NAME`، `CUTTER_PHONE1→TAILOR_PHONE1`، `CUTTER_STATUS→TAILOR_STATUS`. أما `ACC_NO` و`CUR_NO` و`NOTES1` فتبقى بأسمائها — خطر الخلط الوحيد هو نسيان أن أعمدة الحساب **لا** تحمل البادئة.
2. **القطعة في `MULTI_CLOTHS`**: أعمدة القصاص `CUTTER_NO1/CUTTER_NAME1/CUTTER_NO_OLD/CUTTER_PCS_PRICE1`، وخياط القطعة محفوظ في `TAILOR_NO1/TAILOR_NAME1` (مقيسة في `CUTTING_SALES_BILL_VIEW` — `DBdevloping_history.md` سطر 1496، 1697). واجهات الخياطين يجب أن تقرأ/تكتب أعمدة `TAILOR_*1` وليس استبدال القصاص.
3. **حركات السند (`CUTING_TRANSD`)**: العمود الوحيد للعامل في جدول الحركات هو `CUTTER_NO`. لا يوجد جدول حركات خياطين منفصل ظاهر في الكود؛ محطات الخياطين (حالات 5/6/7/8 في `ProductionPolicy`) معرّفة لكن **غير منفّذة** في المرحلة الأولى. هل ستُكتب حركات الخياط في نفس `CUTTING_TRANSD.CUTTER_NO` (كما يفعل النظام القديم غالباً) أم في جدول آخر — **غير محسوم من الكود** ويتطلب تحققاً من النظام القديم قبل التنفيذ.
4. **حسابات الخياطين ACC_NO**: كل خياط يملك حساباً خاصاً في `ENTRY_SUB` عبر `TAILOR.ACC_NO` (مقيس في `WorkerController@fetchStatement` والتقارير المالية `VoucherController/WorkerWithdrawalController` التي تجمع `ACC_NO` من CUTTER وTAILOR معاً). مستحقات الخياط تُقرأ من `TAILOR_FROM_CALC` بالإجمالي `AMT_ALL` وليس `AMT`.
5. **توافر بيانات الخياطين**: حجم البيانات موجود ومؤكد (`TAILOR_FROM_CALC` = 10,531 صفاً مقابل 3,127 للقصاصين — `DBdevloping_history.md` سطر 2753–2756). لكن انتبه إلى أن ربط الـ VIEW العام يسقط الموديلات بلا خياط (`NVL(TAILOR_NO1,0) = TAILOR.TAILOR_NO` بربط داخلي — سطر 1512)، وأن القيمة الحرفية «لا يوجد» تُكتب مكان الخياط الفارغ وتُطبَّع إلى null (`CuttingViewReader.php:59,209`).
6. **فخ `TAILOR_FROM_CALC.DDATE` النصية**: إعادة استخدام منطق تقارير القصاصين مع تعبير تاريخ يمس `DDATE` في مسار CALC ستفشل بـ ORA-01722 للخياطين تحديداً (الموثق في `DBdevloping_history.md:2764–2765`).
7. **الحالة**: تمثيل `CUTTER_STATUS` غير متجانس (نص «فعال/معطل» في toggle العاملين، رقمي 1 في `cuttersWithWork`). قبل بناء فلترة «الخياط الفعّال» تحقق من تمثيل `TAILOR_STATUS` الفعلي في القاعدة.
8. **الصلاحيات**: واجهات القص الثلاث محمية بأكواد `prod_to_cut.*` / `prod_from_cut.*` / `prod_cut_transfer.*`. واجهات الخياطين تحتاج أكواداً جديدة (نمطاً مقابلاً `prod_to_tailor.*` / `prod_from_tailor.*` / `prod_tailor_transfer.*`) تضاف إلى كتالوج `APP_PERMISSIONS` و`permission_codes.dart` — لا توجد حالياً في الكتالوج (تحقق قبل الافتراض).
9. **بارامتر العميل**: المستودع يرسل اسم الحقل `cutter_no` ثابتاً (`production_line_repository.dart`)، والمحمّلات في الخادم تتحقق من `cutter_no`. نسخ الخياطين يجب أن توحّد الاسم (مثلاً `tailor_no`) على الطرفين معاً.

## 5. ما لم أتمكن من التحقق منه

- تمثيل `TAILOR_STATUS` الفعلي في القاعدة (نصي/رقمي) — قراءة الكود فقط، بلا اتصال أوراكل.
- جدول حركات الخياطين على الخادم القديم (هل يُعاد استخدام `CUTING_TRANSD`؟) — غير موجود في الكود الحالي لأن محطات الخياطين غير منفّذة.
- ما إذا كانت أعمدة `TAILOR_PCS_PRICE1` أو ما شابه موجودة في `MULTI_CLOTHS` (لم تظهر في الاستعلامات المقروءة).
