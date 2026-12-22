# واجهات القص في الواجهة الخلفية — تحليل مرجعي
# Backend Cutting (Production/Cut) Analysis

> مصدر التحليل: قراءة كاملة للملفات المذكورة في kyApp_API (Laravel 12 + yajra/oci8 على Oracle 11g، مخطط `ACCOUNTS`).
> نطاق التقرير: متحكمات `app/Http/Controllers/Production/` + طبقة `app/Support/Production/` + `CuttingViewReader` + مسارات production في `routes/api.php` + أكواد الصلاحيات + سجل التدقيق.
> الغرض: مرجع سلوكي لبناء واجهات الخياطين الثلاث (prod_to_tailor / prod_from_tailor / prod_tailor_transfer) كنسخة مطابقة سلوكياً.
> التاريخ: 2026-12-19.

---

## 1. جدول المسارات (routes/api.php، أسطر ~377–443)

كل مسارات production داخل `Route::middleware('auth:sanctum')`. الصلاحية عبر `permission:<codes>` (فاصلة = يكفي واحد منها).

| الطريقة | المسار | الصلاحية | الدالة |
|---|---|---|---|
| GET | `/production/summary` | `prod_approval.view,prod_to_cut.view,prod_from_cut.view,prod_cut_transfer.view,prod_to_tailor.view,prod_from_tailor.view,prod_tailor_transfer.view,prod_ready.view` (أيٌّ منها) | `ProductionSummaryController::index` |
| GET | `/production/approval/invoices` | `prod_approval.view` | `ApprovalController::invoices` |
| GET | `/production/approval/invoices/{ohid}/pieces` | `prod_approval.view` | `ApprovalController::pieces` |
| POST | `/production/approval/approve` | `prod_approval.approve` | `ApprovalController::approve` |
| POST | `/production/approval/unapprove` | `prod_approval.unapprove` | `ApprovalController::unapprove` |
| GET | `/production/cut-delivery/invoices` | `prod_to_cut.view` | `CutDeliveryController::invoices` |
| GET | `/production/cut-delivery/invoices/{ohid}/pieces` | `prod_to_cut.view` | `CutDeliveryController::pieces` |
| POST | `/production/cut-delivery/{billNo}/{year}/printed` | `prod_to_cut.view` | `CutDeliveryController::printed` |
| GET | `/production/cut-delivery/cutters` | `prod_to_cut.view,prod_cut_transfer.view` | `CutDeliveryController::cutters` |
| GET | `/production/cut-delivery/distributed` | `prod_to_cut.view,prod_cut_transfer.view` | `CutDeliveryController::distributed` |
| GET | `/production/cut-delivery/reports/det` | `prod_to_cut.view,prod_cut_transfer.view` | `CutDeliveryController::reportDet` |
| GET | `/production/cut-delivery/reports/un` | `prod_to_cut.view,prod_cut_transfer.view` | `CutDeliveryController::reportUn` |
| GET | `/production/cut-delivery/reports/qty` | `prod_to_cut.view,prod_cut_transfer.view` | `CutDeliveryController::reportQty` |
| POST | `/production/cut-delivery/deliver` | `prod_to_cut.deliver` | `CutDeliveryController::deliver` |
| POST | `/production/cut-delivery/undo` | `prod_to_cut.undo` | `CutDeliveryController::undo` |
| POST | `/production/cut-transfer/transfer` | `prod_cut_transfer.transfer` | `CutTransferController::transfer` |
| GET | `/production/cut-receipt/cutters` | `prod_from_cut.view` | `CutReceiptController::cutters` |
| GET | `/production/cut-receipt/invoices` | `prod_from_cut.view` | `CutReceiptController::invoices` |
| GET | `/production/cut-receipt/invoices/{ohid}/pieces` | `prod_from_cut.view` | `CutReceiptController::pieces` |
| GET | `/production/cut-receipt/received` | `prod_from_cut.view` | `CutReceiptController::received` |
| GET | `/production/cut-receipt/reports/det` | `prod_from_cut.view` | `CutReceiptController::reportDet` |
| GET | `/production/cut-receipt/reports/qty` | `prod_from_cut.view` | `CutReceiptController::reportQty` |
| GET | `/production/cut-receipt/reports/qty-one` | `prod_from_cut.view` | `CutReceiptController::reportQtyOne` |
| GET | `/production/cut-receipt/reports/done` | `prod_from_cut.view` | `CutReceiptController::reportDone` |
| GET | `/production/cut-receipt/reports/un` | `prod_from_cut.view` | `CutReceiptController::reportUn` |
| POST | `/production/cut-receipt/receive` | `prod_from_cut.receive` | `CutReceiptController::receive` |
| POST | `/production/cut-receipt/undo` | `prod_from_cut.undo` | `CutReceiptController::undo` |

ملاحظات هيكلية:
- التحويل بين القصاصين **لا يملك نقاط قراءة خاصة**: القراءة تتم عبر `/production/cut-delivery/distributed` و`cutters` والتقارير المشتركة (محميّة بكودي `prod_to_cut.view` أو `prod_cut_transfer.view`). الكتابة فقط في `POST /production/cut-transfer/transfer`.
- كل مسارات `{ohid}`، `{billNo}`، `{year}` مقيدة بـ `where(...) => '[0-9]+'`.
- محارم التراجع `undo` كتبت بصلاحية مستقلة `*.undo` منفصلة عن الفعل الأساسي.

---

## 2. أكواد الصلاحيات (PermissionCatalog، أسطر 160–250)

وحدات الخط الثماني داخل قسم التفصيل، `core` = `view` فقط، والأفعال المخصصة في `extra`:

| الموديل | الاسم العربي | الأكواد (module.action) وعناوينها |
|---|---|---|
| `prod_approval` | اعتماد طلبات التفصيل | `view`: عرض طلبات الاعتماد · `approve`: اعتماد قطع الطلب · `unapprove`: إلغاء اعتماد قطع الطلب · `print`: طباعة كشف الاعتماد · `export`: تصدير كشف الاعتماد |
| `prod_to_cut` | التسليم إلى القص | `view`: عرض الطلبات الجاهزة للقص · `deliver`: تسليم القطع إلى القصاص · `undo`: التراجع عن تسليم القص · `print`: طباعة سند التسليم إلى القص · `export`: تصدير بيانات التسليم إلى القص |
| `prod_from_cut` | الاستلام من القص | `view`: عرض القطع عند القصاصين · `receive`: استلام القطع من القصاص · `undo`: التراجع عن استلام القص · `print`: طباعة سند الاستلام من القص · `export`: تصدير بيانات الاستلام من القص |
| `prod_cut_transfer` | التحويل بين القصاصين | `view`: عرض القطع القابلة للتحويل بين القصاصين · `transfer`: تحويل القطع إلى قصاص آخر · `print`: طباعة إشعار التحويل بين القصاصين |
| `prod_to_tailor` | التسليم إلى الخياطين | `view`: عرض القطع الجاهزة للخياطة · `deliver`: تسليم القطع إلى الخياط · `undo`: التراجع عن تسليم الخياط · `print` · `export` |
| `prod_from_tailor` | الاستلام من الخياط | `view`: عرض القطع عند الخياطين · `receive`: استلام القطع من الخياط · `undo`: التراجع عن استلام الخياط · `print` · `export` |
| `prod_tailor_transfer` | التحويل بين الخياطين | `view`: عرض القطع القابلة للتحويل بين الخياطين · `transfer`: تحويل القطع إلى خياط آخر · `print`: طباعة إشعار التحويل بين الخياطين |
| `prod_ready` | التجهيز النهائي | `view` · `finish` · `undo` · `print` · `export` |

> أكواد الخياطين الثلاثة **موجودة مسبقاً في الكتالوج** — لا حاجة لإضافة أكواد جديدة للواجهات الجديدة.

---

## 3. سياسة الإنتاج ProductionPolicy (`app/Support/Production/ProductionPolicy.php`)

حالات القطعة (ORDSDID في MULTI_CLOTHS) — زوجية للحالة، فردية لحركة صرف مخزني داخل نفس السند:

| الثابت | القيمة | التسمية العربية (ORDSTATE) |
|---|---|---|
| STATUS_NEW | 0 | جديد |
| STATUS_APPROVED | 1 | معتمد |
| STATUS_AT_CUTTER | 2 | تسليم للقص |
| STATUS_CUT_DONE | 3 | تم القص |
| STATUS_RECEIVED_FROM_CUT | 4 | استلام من القص |
| STATUS_TO_TAILOR | 5 | تم التجهيز1 |
| STATUS_AT_TAILOR | 6 | تسليم للخياط |
| STATUS_TAILOR_DONE | 7 | تم الخياط |
| STATUS_RECEIVED_FROM_TAILOR | 8 | استلام من الخياط |
| STATUS_FINISHING | 9 | تجهيز 2 |
| STATUS_READY | 10 | انتظار التسليم |
| STATUS_DELIVERED | 11 | تم التسليم |

أقسام SECTIONS (خريطة العنوان/كود العرض/كود الفعل/from/to/available):

| القسم | من ⇒ إلى | view | action | available |
|---|---|---|---|---|
| approval | 0 ⇒ 1 | prod_approval.view | prod_approval.approve | true |
| to_cut | 1 ⇒ 2 | prod_to_cut.view | prod_to_cut.deliver | true |
| from_cut | 2 ⇒ 4 | prod_from_cut.view | prod_from_cut.receive | true |
| cut_transfer | 2 ⇒ 2 | prod_cut_transfer.view | prod_cut_transfer.transfer | true |
| to_tailor | 4 ⇒ 6 | prod_to_tailor.view | prod_to_tailor.deliver | **false** |
| from_tailor | 6 ⇒ 8 | prod_from_tailor.view | prod_from_tailor.receive | **false** |
| tailor_transfer | 6 ⇒ 6 | prod_tailor_transfer.view | prod_tailor_transfer.transfer | **false** |
| ready | 8 ⇒ 10 | prod_ready.view | prod_ready.finish | **false** |

أدوات مساعدة: `viewCodes()`، `isAvailable($section)`، `statusLabel(int)`، و`clip(?text, limit)` (قص بالمحارف لا بالبايتات).

**مهم للواجهات الجديدة**: عند تفعيل الخياطين يجب تغيير `available => false` إلى `true` للأقسام الثلاثة في `SECTIONS` (أو ما سيقرره فريق الخطة) — لا شيء آخر في السياسة يتغيّر لأن حالات 5–8 معرّفة أصلاً.

---

## 4. متحكمات القص: كل دالة بمدخلاتها وتحققها وردّها

### 4.1 الإساس ProductionBaseController

- `ok(data, message, meta=[])`: `{success:true, message, data[, meta]}` بحالة 200.
- `fail(message, status, errors=[], data=null)`: `{success:false, message[, errors][, data]}`.
- `page(request)`: `[page, limit]` — limit افتراضي `config('production.limits.page')=20`، أقصى `max_page=100`، أدنى 1.
- `meta(total,page,limit)`: `{total, page, limit, pages}` (pages = ceil).
- `cleanRows(rows)`: تحويل الصفوف لمصفوفات ثم `ArabicEncoding::cleanData()`.
- `handle(Throwable, fallback)`: خريطة الأخطاء — `ProductionConflictException` ⇒ 409 + `data=details`؛ `ProductionLockException` ⇒ 409 بلا details؛ `InvalidArgumentException` ⇒ 422؛ غير ذلك `report($e)` ثم 500 برسالة `fallback + ' / ' + $e->getMessage()`.
- `actor(request)`: `[user_id, user_name_ar ?? USER_NAME_AR ?? user_name_en ?? USER_NAME_EN]` أو `[null, null]`.

### 4.2 CutDeliveryController (التسليم إلى القص، 1 ⇒ 2)

| الدالة | المدخلات | التحقق | الرد |
|---|---|---|---|
| `invoices` | query: `search`, `status` (default `all`), `classification` (`all`), `sort` (`asc`/`desc`), `page`, `limit` | عبر `page()` فقط | قائمة فواتير + meta. `query->deliveryInvoices` |
| `pieces($ohid)` | مسار ohid | فحص وجود الفاتورة `SELECT COUNT(*) FROM ACCOUNTS.SALES_BILL WHERE OHID=:ohid` ⇒ 404 | قطع القسم `SECTION_TO_CUT` (from=1) عبر `query->pieces` |
| `cutters` | — | — | `query->cuttersForDelivery()` — القصاصون المتاحون للتسليم |
| `deliver` | body: `cutter_no` (required int≥1), `date` (nullable `Y-m-d`), `items[]` (required array 1..200؛ `items.*.ohid` required int≥1، `items.*.ohdids` nullable array of int≥1) | Validator ⇒ 422 | `writer->deliver(...)` ⇒ `{document_no, pieces, invoices}` برسالة «تم تسليم N قطعة… السند X» |
| `undo` | body: `items[]` (نفس البنية), `reason` (nullable ≤100) | Validator ⇒ 422 | `writer->undoDelivery(...)` ⇒ `{pieces, invoices}` |
| `reportDet` | query: `from`, `to` بصيغة **DD/MM/YYYY** (regex `^\d{2}/\d{2}/\d{4}$` وإلا InvalidArgumentException ⇒ 422) | dateParam | `query->cutReportDet` — كشف المسلَّم للقصاصين (CUTTING_BILL_IN_CUT) |
| `reportUn` | query: `to` (DD/MM/YYYY), `cutter_no` اختياري | dateParam | `query->cutReportUn` — غير المنجَز حتى تاريخ (CUTTING_BILL_IN_CUT) |
| `reportQty` | query: `from`,`to` (DD/MM/YYYY), `cutter_no` اختياري | dateParam | `query->cutReportQty` — خلاص التسليم حسب الموديل (CUTTER_TO_QTY) |
| `distributed` | body/query: `cutter_no` (required int≥1، Validator) | 422 عند الغياب | `query->distributedFabrics` — الأقمشة الموزّعة لقصاص واحد |
| `printed($billNo,$year)` | مسار | — | `UPDATE SALES_BILL SET PRINT_DATE=SYSDATE, PRINT_USER=:user_name, PRINT_TIMES=NVL(+1) WHERE BILL_NO AND YEAR` ⇒ 404 عند 0 صف؛ وتدقيق `production.bill_printed` |

### 4.3 CutReceiptController (الاستلام من القص، 2 ⇒ 4)

| الدالة | المدخلات | التحقق | الرد |
|---|---|---|---|
| `cutters` | — | — | `query->cuttersWithWork()` — القصاصون الذين لديهم قطع |
| `invoices` | query: `search`, `cutter_no` اختياري, `status`, `classification`, `sort`, `page`, `limit` | — | `query->receiptInvoices` + meta |
| `pieces($ohid)` | مسار ohid + query `cutter_no` اختياري | فحص وجود الفاتورة ⇒ 404 | `query->pieces(SECTION_FROM_CUT, ohid, cutterNo)` |
| `receive` | body: `cutter_no` (required int≥1), `date` (**required** `Y-m-d`), `items[]` (نفس بنية deliver) | Validator ⇒ 422 | `writer->receive(...)` ⇒ `{document_no, pieces, invoices}` |
| `undo` | body: `items[]`, `reason` ≤100 | Validator ⇒ 422 | `writer->undoReceipt(...)` |
| `received` | query `cutter_no` (≥1 وإلا 422 يدوية) | — | `query->receivedFabrics` — الأقمشة المسلَّمة من قصاص ولم تنتقل |
| `reportDet` | `from`,`to` DD/MM/YYYY | dateParam | `cutReportDet` |
| `reportQty` | `from`,`to`, `cutter_no` | dateParam | `cutReportQty` |
| `reportQtyOne` | `cutter_no` required + `from`,`to` | Validator + dateParam | `cutReceiptReportQtyOne` (CUTTER_FROM_QTY_N) |
| `reportDone` | `from`,`to`, `cutter_no` | dateParam | `cutReceiptReportDone` (CUTTING_BILL_CUT_DONE) |
| `reportUn` | `to`, `cutter_no` | dateParam | `cutReportUn` |

**فرق جوهري عن التسليم**: `receive` يتطلب `date` (لا يقبل اليوم تلقائياً من العميل — الكاتب يفرض `date >= تاريخ التسليم` لكل قطعة وإلا 409).

### 4.4 CutTransferController (التحويل بين القصاصين، 2 ⇒ 2)

دالة واحدة `transfer`:
- body: `ohdid` (required int≥1), `new_cutter_no` (required int≥1), `reason` (required 1..100 حرف).
- رسالة 422 موحّدة: «بيانات التحويل غير صالحة: رقم القماش والقصاص الجديد وسبب التحويل (حتى 100 حرف) مطلوبة…».
- تنفيذ: `writer->transferToCutter(...)` ⇒ `{document_no, ohdid, old_cutter_no, new_cutter_no}` برسالة «تم تحويل القماش إلى القصاص الجديد — السند X».

### 4.5 ProductionSummaryController

- `index`: يقرأ `query->summary()` ثم يُرجع فقط الأقسام التي يملك المستخدم كود `view` الخاص بها (فحص عبر `PermissionResolver::can` مع `ProductionPolicy::SECTIONS[$section]['view']`). الرد: خريطة `section => {pieces, invoices}`.

### 4.6 ApprovalController (الاعتماد، 0 ⇒ 1)

- `invoices`: filters `search`, `status` (default `unapproved`), `classification`, `sort` + pagination.
- `pieces($ohid)`: فحص الفاتورة ⇒ 404؛ قطع `SECTION_APPROVAL` (from=0).
- `approve`: يقبل نمطين متنافيين (`required_without`): `items[]` (ohid + ohdids[]) **أو** `pieces[]` (ohid + ohdid إجباريان لكل قطعة + أعلام اختيارية: `gabzor_hand` bool, `gabzor_hand_amt` numeric, `tatryz_in` bool, `tatryz_amt` numeric) — الصفائح تُجمَّع per-ohid والأعلام تُفهرسة per-ohdid قبل التمرير للكاتب.
- `unapprove`: `items[]` فقط.

---

## 5. ProductionLineWriter — الكاتب (`app/Support/Production/ProductionLineWriter.php`)

كل كتابة: `DB::connection('oracle')->beginTransaction()` … `commit()`، وعند أي استثناء `rollBack()` ثم إعادة رمي.

### الجداول Oracle الملموسة (بأسمائها الحرفية)

**الجداول الأساسية:**

1. `ACCOUNTS.MULTI_CLOTHS` — صف القطعة. أعمدة الماسة في العمليات:
   - `OHDID` (PK القطعة، في كل WHERE)، `OHID` (الفاتورة)، `ORDSDID` (الحالة 0/1/2/4…)
   - `CUTTER_NO1` (القصاص الحالي)، `CUTTER_NO_OLD` + `RESON_CHANG` (أثر التحويل — لا يُكتب في التحويل إلا هذان؛ `CUT_TRANSFER_NO/DATE/CREATED_BY` تبقى NULL)
   - `TIME1` (`TO_CHAR(SYSDATE,'HH24:MI')`)، `CUT_QTY = QTY` عند التسليم، `CUTTING_DONE`, `CUTTING_DATE` (`TO_DATE(:dat,'YYYY-MM-DD')`)
   - `CUTTER_PCS_PRICE1` — عند الاستلام يُملأ إن كان NULL من `SELECT MAX(cd.PIECE_PRICE) FROM ACCOUNTS.CUTTER_DETAILS cd, ACCOUNTS.SALES_BILL sb WHERE cd.CUTTER_NO=:cutter_no AND cd.STYLE_NO=SHAPE_STYLE_NO AND cd.CUST_GROUP_ID=sb.GROUP_NO AND sb.OHID=OHID`
   - `UPDATED_BY_NAME`، `SANF_NO`, `SANF_DNO`, `SHAPE_STYLE_NO`, `QTY`, `BILL_NO`, `YEAR`, `F_CANCEL`
2. `ACCOUNTS.SALES_BILL` — الفاتورة: `OHID`, `BILL_NO`, `YEAR`, `BILLS_KINDS` (1 سارية؛ 2/3/4 موقوفة/ملغية/معلقة ⇒ رفض)، `HANDING_DONE`, `GROUP_NO`, `ORDSID` (يُعاد حسابها)، `PRINT_DATE/PRINT_USER/PRINT_TIMES`.
3. `ACCOUNTS.CUTING_TRANSM` — **رأس سند الحركة**. الإدراج بالأعمدة: `TR_INV_M_ID, BILL_NO, YEAR, BILL_TYPE(=1), TYPENO(=4), DAT(TO_DATE YYYY-MM-DD), GOV_NO(=1), STORE_NO(=dept), DETAILES, COSTCN_ID(=1), TOTAL(=0), SANF_NUMS, CUR_NO(=1), CUR_PRICE(=1), NET(=0), CUR_NO1(=1), CUR_PRICE1(=1), SELECT1(=2), ACC_NO(=12310000), ACC_NO1(=41210001), SEQ_BILL(=mid), PROCESS_NO(=mid), FLAG_POST(=0), FLAG_CANCEL(=0), RCV_DONE(=0), CREATE_DATE(TO_CHAR SYSDATE 'DD-MON-YY' NLS_DATE_LANGUAGE=ENGLISH), CREATED_ON(SYSDATE), BRANCH_NO(NULL), ORDSID, DEPTID, CUTTER_NO`. حقل `DETAILES` يحمل البيان العربي («تسليم للقص / استلام من القص / تحويل للقص» + اسم العامل) عبر `ArabicEncoding::toOracleSearchChars` مقصوصاً 200.
4. `ACCOUNTS.CUTING_TRANSD` — **تفاصيل الحركة (حركات التسليم/الصرف/الاستلام)**. أعمدة الإدراج: `TR_INV_D_ID, TR_INV_M_ID, BILL_NO, YEAR, TYPENO(4 توريد/5 صرف), DDATE(TO_DATE YYYY-MM-DD), DEPTID, STORENO, DETAILE, SANF_NO, SANF_DNO, QTY(NULL), PCS(=1), OHID, OHDID, ORDSID, CUTTER_NO, POST(=1), CANCEL(=0), CREATEBY(user_id), CREATEDATE(TO_CHAR SYSDATE DD-MON-YY ENGLISH), CREATED_BY_NAME(≤20 عبر oracleText)`. شروط التراجع تقرأ منه `ORDSID`, `CANCEL`, وتحدّث `CANCEL=1, CANCEL_NOTE(≤50), CANCEL_DATE=SYSDATE, POST=0, UPDATED_BY_NAME`.
5. `ACCOUNTS.CUTTER` — قراءة `CUTTER_NAME WHERE CUTTER_NO=:no` (التحقق من وجود القصاص؛ الاسم يدخل البيان والتدقيق). فشل ⇒ InvalidArgumentException «القصاص غير موجود».
6. `ACCOUNTS.CUTTER_DETAILS` — قراءة فقط لتسعير القطعة عند الاستلام (الفرعي لـ CUTTER: `CUTTER_NO, STYLE_NO, CUST_GROUP_ID, PIECE_PRICE`).

**جدول التدقيق:**
7. `ACCOUNTS.APP_USER_ACTIVITY` — عبر `ActivityLogger` (قسم 9).

**جداول القراءة في ProductionQuery** (لا كتابة): `SALES_BILL`, `MULTI_CLOTHS`, `ORDSTATE` (LEFT JOIN على ORDSID للتسمية)، `CHART_ACC` (على `sb.ACC_NO`)، `SALES_DETAILES_SHAPES` (المواصفات)، `CUTING_TRANSD` (EXISTS/LEFT JOIN للحركة السارية)، و**جداول التقارير المكمّلة**: `CUTTING_BILL_IN_CUT`, `CUTTER_TO_QTY`, `CUTTER_FROM_QTY_N` (+JOIN `CUTTER`), `CUTTING_BILL_CUT_DONE`. وقوائم القصاصين تُبنى من `CUTTER` و`MULTI_CLOTHS/CUTING_TRANSD`.

### العمليات السبع بالتفصيل

**1) `approve(items, flags, ...)` — 0 ⇒ 1**
- `resolvePieces(SECTION_APPROVAL)` (from=0)، لكل قطعة `UPDATE MULTI_CLOTHS SET ORDSDID=1, UPDATED_BY_NAME WHERE OHDID=:ohdid AND ORDSDID=0` — `affected !== 1` ⇒ `ProductionConflictException` (expected STATUS_NEW). عند وجود علم للقطعة تُضاف `GABZOR_HAND, GABZOR_HAND_AMT, TATRYZ_IN, TATRYZ_AMT` (booleans ⇒ 0/1).
- ثم `recomputeInvoiceStatus` لكل فاتورة، ثم تدقيق `production.approve` (module `prod_approval`, entity `sales_bill`, entity_id أول 10 فاتورة).

**2) `unapprove(items, ...)` — 1 ⇒ 0**
- `resolvePieces(SECTION_TO_CUT)` (from=1)؛ فحص: `SELECT COUNT(*) FROM CUTING_TRANSD WHERE OHDID=:ohdid AND ORDSID >= 2 AND NVL(CANCEL,0) <> 1` — أي حركة لاحقة ⇒ 409 «بدأت رحلتها إلى القص». ثم `UPDATE ... SET ORDSDID=0 WHERE ORDSDID=1`.

**3) `deliver(cutterNo, date|null, items, ...)` — 1 ⇒ 2**
- `cutter($no)` للتحقق، `dateOrToday($date)` — التاريخ الفارغ يعود `TO_CHAR(SYSDATE,'YYYY-MM-DD')` **من أوراكل** لا PHP (C13).
- `lockNumbering()` ثم `resolvePieces(SECTION_TO_CUT)` ثم `nextMasterId()` (`NVL(MAX(TR_INV_M_ID),0)+1`).
- رأس واحد (dept=cutting=21, ordsid=2, cutter_no) + تفصيل لكل قطعة (type=in=4, dept=21, detail «توزيع للقص»).
- لكل قطعة: `UPDATE MULTI_CLOTHS SET ORDSDID=2, TIME1=TO_CHAR(SYSDATE,'HH24:MI'), CUTTER_NO1=:cutter_no, CUT_QTY=QTY WHERE OHDID=:ohdid AND ORDSDID=1` — `affected!==1` ⇒ 409 (expected 1).
- إعادة حساب الفاتورة لكل OHID، تدقيق `production.deliver_cut` (module `prod_to_cut`, entity `production_document`, entity_id=masterId).

**4) `receive(cutterNo, date, items, ...)` — 2 ⇒ 4، حركتان لكل قطعة**
- `lockNumbering()`، `resolvePieces(SECTION_FROM_CUT, items, cutterNo)` (يقيّد بـ `CUTTER_NO1 = :cutter_no`).
- لكل قطعة: تحقق تاريخي — `date < CUTTING_DATE_ISO` ⇒ 409 «تاريخ الاستلام لا يسبق تاريخ التسليم». ثم:
  - تفصيل **صرف** من مخزن القص: type=out(5), dept=cutting(21), ordsid=3 (STATUS_CUT_DONE), detail «صرف من القص».
  - تفصيل **توريد** إلى المخزن الرئيسي: type=in(4), dept=main(12), ordsid=4, detail «استلام من القص».
  - `UPDATE MULTI_CLOTHS SET ORDSDID=4, CUTTING_DONE=1, CUTTING_DATE=TO_DATE(:dat,'YYYY-MM-DD'), TIME1=..., CUTTER_PCS_PRICE1=NVL(CUTTER_PCS_PRICE1, (SELECT MAX(cd.PIECE_PRICE)...)) WHERE OHDID AND ORDSDID=2`.
- تدقيق `production.receive_cut` (module `prod_from_cut`).

**5) `transferToCutter(ohdid, newCutterNo, reason, ...)` — 2 ⇒ 2**
- `lockNumbering()`، ثم قراءة القطعة + `NVL(sb.BILLS_KINDS,1)`. الفحوص بالترتيب:
  1. القطعة موجودة وغير ملغاة (`NVL(mc.F_CANCEL,0)=0`) وإلا 409 «القطعة غير موجودة».
  2. `ORDSDID == 2` وإلا 409 «القطعة لم تعد عند القصاص».
  3. `BILLS_KINDS` ليس 2/3/4 وإلا 409 «الفاتورة موقوفة أو ملغية أو معلقة».
  4. `CUTTER_NO1 > 0` وإلا 409 «غير مرتبطة بقصاص»؛ الجديد ≠ القديم وإلا 422 «القصاص الجديد هو نفسه القصاص الحالي».
  5. أحدث حركة `CUTING_TRANSD WHERE OHDID AND ORDSID=2 ORDER BY TR_INV_D_ID DESC, ROWNUM=1` يجب أن يكون `CUTTER_NO == oldCutterNo` وإلا 409 «تحوّلت القطعة للتو».
- رأس + تفصيل **جديدان** للقصاص الجديد (لا يُلغى شيء من التاريخ)؛ ثم:
  `UPDATE MULTI_CLOTHS SET CUTTER_NO1=:new, CUTTER_NO_OLD=:old, RESON_CHANG=:reason(≤100) WHERE OHDID=:ohdid AND ORDSDID=2 AND CUTTER_NO1=:old_cutter_no` — `affected!==1` ⇒ 409.
- **لا إعادة حساب لحالة الفاتورة** (2 ⇒ 2). تدقيق `production.transfer_cutter` (module `prod_cut_transfer`) بوصف يحمل السبب.

**6) `undoDelivery(items, reason, ...)` — 2 ⇒ 1**
- `resolvePieces(SECTION_FROM_CUT)`؛ فحص حركتَي لاحق: `ORDSID IN (3,4)` غير ملغاة ⇒ 409. فحص `CUTTER_NO_OLD` غير NULL ⇒ 409 «بعد تحويل القطعة بين القصاصين».
- إلغاء حركة التسليم: `UPDATE CUTING_TRANSD SET CANCEL=1, CANCEL_NOTE=:reason(≤50), CANCEL_DATE=SYSDATE WHERE OHDID AND ORDSID=2 AND NVL(CANCEL,0)<>1`.
- تصفير القطعة: `ORDSDID=1, CUTTING_DONE=NULL, CUTTING_DATE=NULL, TIME1=NULL, CUTTER_NO1=NULL, CUT_QTY=NULL WHERE ORDSDID=2`. تدقيق `production.undo_delivery`.

**7) `undoReceipt(items, reason, ...)` — 4 ⇒ 2**
- `resolvePieces(SECTION_TO_TAILOR)` (from=5 — للقراءة فقط عبر الفحص اللاحق؛ لاحظ أن القسم يضبط الحالة المتوقعة، والفحص الفعلي على ORDSDID=4 في الـ UPDATE)؛ فحص `ORDSID >= 5` غير ملغاة ⇒ 409 «بعد تسليم القطعة إلى الخياط».
- إلغاء الحركتين 3 و4 (`CANCEL=1, CANCEL_NOTE, CANCEL_DATE`) وإعادة فتح حركة التسليم (`POST=0` على ORDSID=2 — تعود للعرض عند القصاص).
- `UPDATE MULTI_CLOTHS SET ORDSDID=2, CUTTING_DONE=NULL, CUTTING_DATE=NULL WHERE OHDID AND ORDSDID=4`. تدقيق `production.undo_receipt`.

### أدوات الكاتب الداخلية
- `resolvePieces(section, items, cutterNo=null, allowAnyStatus=false)`: يبني استعلام `MULTI_CLOTHS JOIN SALES_BILL` مع `ORDSDID = from`، `F_CANCEL=0`، قيد `CUTTER_NO1` الاختياري، و`OHDID IN (:ohdidN)` عند التحديد الصريح؛ تحقق العدّاد (المطلوب ≠ الموجود ⇒ 409)؛ فحص `assertInvoiceRules` لكل صف؛ إزالة التكرار بـ `$seen`؛ حد إجمالي `config('production.limits.max_pieces')` — **انتبه: الكاتب يقرأ max_pieces من الكونفج، وقيمته في `config/production.php` هي 200 بينما رسالة الـ Validator في المتحكمات تسمح بـ 200 عنصر قصوى**.
- `assertInvoiceRules`: للقسم `approval`: يجب `BILLS_KINDS == 1` و `HANDING_DONE == 0` و `CUTTING_DONE == 0`؛ لأي قسم آخر: رفض `BILLS_KINDS IN (2,3,4)`.
- `recomputeInvoiceStatus(ohid)`: `UPDATE SALES_BILL SET ORDSID = COALESCE((SELECT MIN(mc.ORDSDID) FROM MULTI_CLOTHS WHERE OHID AND F_CANCEL=0 AND ORDSDID IN (0,1,2,4,6,8,10,11)), sb.ORDSID) WHERE OHID AND BILLS_KINDS=1` — «أضعف قطعة نشطة».
- `lockNumbering()`: `LOCK TABLE ACCOUNTS.CUTING_TRANSM IN SHARE ROW EXCLUSIVE MODE WAIT {config('production.lock_wait_seconds')=5}` — عند `ORA-00054` ⇒ `ProductionLockException` («النظام القديم ينفّذ عملية… أعد المحاولة»).
- `nextMasterId` / `nextDetailId`: `NVL(MAX(...),0)+1` **تحت القفل** — بلا identity وبلا قيد فريد، والقفل يمنع تطبيقنا وشاشات Forms القديمة من أخذ الرقم نفسه.
- `insertMaster`/`insertDetail`: قيم مثبتة من عينة قديمة حقيقية (§ أعلاه).
- `cutter(no)`: وجود CUTTER واسمه.
- `dateOrToday(null)`: اليوم من أوراكل (`TO_CHAR(SYSDATE,'YYYY-MM-DD') FROM dual`) — لا من PHP (قاعدة C13).
- `dept(key)`/`type(key)`: من `config/production.php` — main=12, delivery=14, cutting=21, tailoring=22, finishing=23؛ in=4, out=5.
- `arabic(text, limit)` / `oracleText(?text, limit)`: كل نص عربي مكتوب لـ Oracle يمر عبر `ArabicEncoding::toOracleSearchChars()` (oracleText يفعلها فقط إذا احتوى `\x{0600}-\x{06FF}`)، مقصوصاً بالمحارف قبل التحويل.
- `value(row, key)`: قراءة عمود بالحالتين (uppercase/lowercase).
- `numeric(v)`: رقم أو NULL.

---

## 6. الإغلاق والتعارض (Lock & Conflict)

| الاستثناء | متى | الترجمة في المتحكم |
|---|---|---|
| `ProductionConflictException(message, details[])` | تعارض حالة القطعة/الفاتورة بين وقت العرض ووقت التنفيذ (ORDSDID غير متوقع، فاتورة موقوفة، حركة لاحقة موجودة، تاريخ استلام قبل تسليم…) | 409 + `data: details` (الحالة المتوقعة وأحياناً الفعلية) |
| `ProductionLockException` | `LOCK TABLE … WAIT 5` رمى `ORA-00054` — النظام القديم أو مستخدم آخر يحمل قفل الترقيم | 409 بلا details، رسالة «أعد المحاولة بعد لحظات» |
| `InvalidArgumentException` | تحقق منطقي خارج Validator (قصاص غير موجود، تجاوز حد القطع، تاريخ بصيغة خاطئة في dateParam) | 422 |

**RequestDedup (Idempotency)** — `app/Support/RequestDedup.php`: طبقة عامة لكل الأقسام، مبنية على أعمدة `CLIENT_REQUEST_ID`/`DEVICE_ID` في `APP_USER_ACTIVITY` (سكربت 18) والفهرس الفريد `IX_APP_USER_ACTIVITY_REQID`. الآلية: معرّف الطلب من ترويسة `X-Client-Request-Id` أو حقل `client_request_id` (تطهير `[^A-Za-z0-9._-]`، قص 64)؛ `guardInsert()` يدرج صف الحارس **داخل معاملة العمل نفسها** فتتراجع المعاملة الثانية عند `ORA-00001`؛ `findByRequestId`/`duplicateResponse`/`statusOf` تعيد نتيجة الطلب الأصلي بدل تكراره؛ غياب المعرّف ⇒ سلوك قديم كامل. **حالياً مسجّل فقط في `ENDPOINT_ACTIONS` لنقطة `tailoring.create.bills` — متحكمات القص الثلاثة لا تستخدمه بعد** (وهي ترسل التدقيق بلا `client_request_id`). إن رغبت واجهات الخياطين بحماية التكرار فيمكن إدراجها في `ENDPOINT_ACTIONS` وتمرير `RequestDedup::resolve()` من المتحكم الجديد — نمط TailoringCreateController هو المرجع.

---

## 7. صيغة الـ envelope والترقيم

```json
// نجاح
{ "success": true, "message": "<عربي> / <English>", "data": ..., "meta": { "total": N, "page": P, "limit": L, "pages": ceil } }
// فشل
{ "success": false, "message": "...", "errors": {field: [msgs]} }        // 422 Validator
{ "success": false, "message": "...", "data": {ohdid, expected, ...} }   // 409 تعارض
```
- `meta` تُضاف فقط عند وجودها (القوائم المرقّمة فقط)؛ شكلها موحّد `{total,page,limit,pages}` — خلافاً لبقية المشروع، فمتسق داخل Production.
- حدود الترقيم: `page ≥ 1`, `1 ≤ limit ≤ 100` (افتراضي 20) من `config/production.limits`.
- الرسائل ثنائية اللغة دائماً «عربي / English».

---

## 8. ArabicEncoding و TO_DATE داخل القص

- **القراءة**: كل الصفوف تمر عبر `cleanRows()` ⇒ `ArabicEncoding::cleanData()` (إصلاح mojibake لكل النصوص، مرة واحدة بالضبط).
- **الكتابة**: `ArabicEncoding::toOracleSearchChars()` في `arabic()` (بيان الرأس/التفصيل، 100/200 حرف) و`oracleText()` (أسماء المستخدمين ≤20، أسباب الإلغاء ≤50، سبب التحويل ≤100) — كلها تُقص بالمحارف قبل التحويل، والوصف العربي للتدقيق ≤480 ثم يُحوَّل وقيّد ببايتات العمود (1000).
- **TO_DATE — صيغتان حسب المكان، غير متسقتين (طابق المجاورة عند التوسّع):**
  - الكاتب والإدخال الجديد: `TO_DATE(:dat, 'YYYY-MM-DD')` و`TO_CHAR(SYSDATE,'YYYY-MM-DD')`.
  - التقارير في ProductionQuery: `DDATE >= TO_DATE(:fd, 'DD/MM/YYYY') AND DDATE < TO_DATE(:td, 'DD/MM/YYYY') + 1` — ولهذا تفرض المتحكمات regex `DD/MM/YYYY` على معاملات `from/to`. في `CUTTER_FROM_QTY_N` تُحوَّل النص المخزن نفسه: `TO_DATE(q.CUTTING_DATE,'DD/MM/YYYY')`.
  - `CREATE_DATE`/`CREATEDATE` تُكتب كنص: `TO_CHAR(SYSDATE,'DD-MON-YY','NLS_DATE_LANGUAGE=ENGLISH')`.
- التاريخ «اليوم» يأتي دائماً من أوراكل (`SYSDATE`) لا من PHP — قاعدة الساعتين (C13).

---

## 9. سجل التدقيق كاملاً لنقاط القص (ActivityLogger → APP_USER_ACTIVITY)

الآلية: `ActivityLogger::record/success/failed(actionCode, context, request)` — إدراج مربوط في `ACCOUNTS.APP_USER_ACTIVITY` بالأعمدة `USER_ID, TARGET_USER_ID, ACTION_CODE(≤60), MODULE_CODE(≤30), ENTITY_TYPE(≤40), ENTITY_ID(≤60), DESCRIPTION_AR(عربي ⇒ toOracleSearchChars، 480 محرف ثم ≤1000 بايت), STATUS(success/failed), IP_ADDRESS(≤45), USER_AGENT(≤200), PLATFORM(≤20), CREATED_ON=SYSDATE, CLIENT_REQUEST_ID(≤64), DEVICE_ID, RESULT_MSG(≤2000)`. فشل التسجيل **لا يفشل الطلب** (try/catch صامت + report).

كل استدعاءات التدقيق في متحكمات القص والكاتب:

| ACTION_TYPE (action_code) | MODULE_CODE | ENTITY_TYPE | ENTITY_ID | الوصف العربي (description_ar) | نقطة الاستدعاء |
|---|---|---|---|---|---|
| `production.approve` | `prod_approval` | `sales_bill` | أول 10 رقم فاتورة مفصولة بفواصل | «اعتماد N قطعة من M فاتورة» (مقصوص 480) | `approve()` |
| `production.unapprove` | `prod_approval` | `sales_bill` | أول 10 فاتورة | «إلغاء اعتماد N قطعة» | `unapprove()` |
| `production.deliver_cut` | `prod_to_cut` | `production_document` | TR_INV_M_ID | «تسليم N قطعة إلى القصاص {اسم} — السند {id}» | `deliver()` |
| `production.receive_cut` | `prod_from_cut` | `production_document` | TR_INV_M_ID | «استلام N قطعة من القصاص {اسم} — السند {id}» | `receive()` |
| `production.transfer_cutter` | `prod_cut_transfer` | `production_document` | TR_INV_M_ID | «تحويل القماش {ohdid} من القصاص {old} إلى {new} — السبب: {reason} — السند {id}» | `transferToCutter()` |
| `production.undo_delivery` | `prod_to_cut` | `sales_bill` | أول 10 فاتورة | «تراجع عن تسليم N قطعة إلى القص» | `undoDelivery()` |
| `production.undo_receipt` | `prod_from_cut` | `sales_bill` | أول 10 فاتورة | «تراجع عن استلام N قطعة من القص» | `undoReceipt()` |
| `production.bill_printed` | `prod_to_cut` | `production_bill` | `billNo:year` | «طباعة فاتورة التفصيل {no}/{year} من قسم التسليم للقص» | `CutDeliveryController::printed()` |

الكل عبر `success()` (STATUS=success). لا يوجد استدعاء `failed()` في القص — الفشل يرجع 4xx/5xx دون صف تدقيق.

---

## 10. CuttingViewReader (`app/Support/CuttingViewReader.php`) — ملخص

صنف ثابت قراءة-فقط لمصدر المقاسات المشترك بين كروت التفصيل ومقاسات العملاء. المصادر المعرّفة:
`VIEW_BILL = ACCOUNTS.CUTTING_SALES_BILL_VIEW`، `SALES_BILL`، `SALES_DETAILES_SHAPES`، `STYLE`، `TYPES`، `ORDSTATE`، `CUTTING_TRANSD` (سجل حركة القطع)، `DEPTS`، `GENERAL_LABELS_CODING` (تسميات L1..L12، 12 خانة ثابتة `MEASURE_SLOTS`). دواله: `measurements` (L1..L12)، `specs` (مواصفات الموديل من SALES_DETAILES_SHAPES)، `measureLabels` (فشل القاموس لا يفشل الشاشة)، `orderStateName` (من ORDSTATE، تجاهل حالة المفاتيح)، `normalizeTailorName` (القيمة الحرفية «لا يوجد» = غير مسند)، `value/txt/num/lower/dateTxt/billKeys` (قراءة بحالتين، ترميز مُصلح، أرقام قد تصل نصوصاً، تاريخ `< 1900` = فراغ، مفتاح مركب bill_no+year لأن 11g بلا OFFSET/FETCH). لا يكتب أي جدول إرثي.

---

## 11. خلاصة للواجهات الثلاث الجديدة (الخياطون)

ما الذي يتكرر سلوكياً وما الذي يستبدل:
1. **حالات القطع جاهزة**: to_tailor 4 ⇒ 6، from_tailor 6 ⇒ 8، tailor_transfer 6 ⇒ 6 — كلها معرّفة في ProductionPolicy (القيم الفردية 5 و7 صرف مخزني وسيط، كالنمط القص بالضبط).
2. **الأرقام الثابتة المقيسة**: مخزن الخياطة `tailoring = 22` موجود في config؛ لعمليات الاستلام من الخياط سيكون الصرف من 22 والتوريد إلى 23 (finishing) أو 22 حسب النمط القديم — يحتاج تأكيداً من بيانات النظام القديم قبل الكتابة (غير موثّق في الكود الحالي؛ يُنصح بقياس صف حقيقي من CUTING_TRANSM/D لحركة خياط).
3. **التحويل بين الخياطين** لا يحتاج نقاط قراءة جديدة إذا قلّد القص: القراءة من endpoint موزّعات موسّع، والكتابة تحويل واحد بـ `NEW_TAILOR_NO` مقابل — **تنبيه**: القطعة تحمل `CUTTER_NO1/CUTTER_NO_OLD/RESON_CHANG`؛ أعمدة الخياط المقابلة غير موجودة في المخطط المعروف — مطلوب قياس النظام القديم (أي عمود يحمل الخياط في MULTI_CLOTHS) قبل بناء التحويل، أو استخدام نمط «أحدث حركة» فقط.
4. أكواد الصلاحيات الثلاثة موجودة في الكتالوج بالفعل، والـ routes تُضاف بنفس النمط (view group + write routes مستقلة).
5. التدقيق: `production.deliver_tailor` / `production.receive_tailor` / `production.transfer_tailor` أسماء مقترحة على نمط القص (غير موجودة بعد — قرار تسمية).
6. RequestDedup متاح عاماً إذا أرادت الواجهات الجديدة حماية التكرار.

## 12. ما لم أتمكن من التحقق منه
- صفوف INSERT الفعلية في ProductionQuery للتقارير التفصيلية (قرأت الجداول والأسماء وأسطر الربط، لا كل عمود من ~839 سطراً) — الجداول المذكورة حرفية من الاستعلامات.
- أعمدة الخياط في MULTI_CLOTHS / CUTING_TRANSD لحركة الخياطين (غير مستخدمة في كود القص الحالي) — مطلوب قياس من النظام القديم أو `DBdevloping_history.md`.
- الفهرس `IX_APP_USER_ACTIVITY_REQID` وسكربت `18_request_dedup.sql` مذكوران في تعليقات RequestDedup دون قراءة السكربت نفسه.
