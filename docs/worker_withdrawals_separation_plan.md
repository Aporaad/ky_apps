# خطة الفصل التام بين سندات الصرف وسندات مسحوبات العاملين

> **الحالة:** خطة للمراجعة والاعتماد — لم يُنفَّذ أي كود بعد.
> **التاريخ:** 2026-12-15
> **النطاق:** قسم «مسحوبات العاملين» ضمن قسم «القيود والسندات» — `lib/features/finance/` + `kyApp_API/app/Http/Controllers/Finance/` + جداول Oracle.
>
> **المطلوب (حرفياً من العميل):**
> - الفصل التام بين سندات الصرف وسندات مسحوبات العاملين من جميع الجوانب: الواجهة، القوائم، العمليات، الخادم، والجداول — بحيث لا تُحفظ سندات السحبيات في جداول سندات الصرف إطلاقاً.
> - أن يكون قسم مسحوبات العاملين مبنيًا على جدوليه الخاصين `PAYABLE_DOC` و `PAYABLED_DOC`.

---

## 1. الوضع الحالي — نقاط الخلط المكتشفة في الكود الفعلي

| # | الطبقة | الموضع | الوضع الحالي | لماذا هو خلط |
|---|---|---|---|---|
| K1 | المسارات | `kyApp_API/routes/api.php:565-583` | كل مسارات `/finance/sarf-workers` (GET/POST/PUT/DELETE + activity) تُعرَّف بنفس `VoucherController` مع `defaults('direction','payment')` و `defaults('worker_withdrawal', true)` | قسم المسحوبات كله «قناع» فوق سندات الصرف؛ لا يوجد متحكم مستقل |
| K2 | الحفظ | `VoucherController::store()` | عند `isWorkerWithdrawal()` يفرض `source=cash` ثم يكتب صف سند صرف كامل في `ACCOUNTS.CASH_SARF` + قيدًا في `ENTRY_MAIN/ENTRY_SUB`، ثم يضيف كتابة إضافية في `PAYABLE_DOC/PAYABLED_DOC` عبر `PayableDocumentWriter::insert()` | **الخلط الجوهري**: المسحوبة تُحفظ في جدول سندات الصرف `CASH_SARF` |
| K3 | التعديل/الحذف | `VoucherController::update()` / `destroy()` | نفس الشيء: يعدّل/يحذف صف `CASH_SARF` ويزامن `PAYABLE_DOC` عند فرع المسحوبات | عمليات المسحوبة تمس جدول الصرف مباشرة |
| K4 | القائمة | `VoucherController::index()` → `sourceSelect()` | قائمة المسحوبات (`/finance/sarf-workers`) تُقرأ بـ UNION من `CASH_SARF` مع شرط `ACC_NO IN (حسابات العاملين)` فقط | القائمة تعرض من جداول سندات الصرف، لا من `PAYABLE_DOC` |
| K5 | تسريب للقائمة المعاكسة | `VoucherController::index()` لقسم سندات الصرف العام | كل مسحوبة محفوظة تظهر أيضًا في قائمة «سندات الصرف» العادية (نفس جدول `CASH_SARF` بلا أي تمييز) | العميل يرى المسحوبات ممزوجة بسندات الصرف |
| K6 | الترقيم | `FinancePolicy::nextVoucherNo()` / `nextVoucherEntryNo()` | المسحوبة تسحب رقمها من سلسلة سندات الصرف النقدي (`C_NO`، بادئة `PREFIX_CASH_SARF = 2`) | سلسلة أرقام مشتركة بين النوعين |
| K7 | الصلاحيات | `routes/api.php:569-583` | المسحوبات محمية بأكواد `payments.*` (view/create/update/delete/print/export) | لا وحدة صلاحيات مستقلة للمسحوبات |
| K8 | الواجهة — المستودع | `lib/features/finance/data/repositories/finance_repository.dart` (`fetchWorkerWithdrawals`, `saveWorkerWithdrawal`) | يستدعي نفس نهايات سندات الصرف (`/finance/sarf-workers`) بنفس موديل `VoucherSummary` | الواجهة تتعامل مع المسحوبة كصرف |
| K9 | الواجهة — الحالة | `lib/features/finance/presentation/providers/finance_providers.dart` (`WorkerWithdrawalsNotifier` فوق `FinancePagedNotifier<VoucherSummary>`) | نفس موديلات السندات ونفس مزوّد الطفرات `financeMutationsProvider` | ترابط حالة بين القسمين |
| K10 | الواجهة — الشاشات | `finance_links.dart` (`_WorkerWithdrawalsRoute` تعيد `VouchersScreen(direction: payment, workerOnly: true)`)، `worker_withdrawals_list_body.dart`، `worker_withdrawal_form_screen.dart`، `worker_withdrawal_host_screen.dart` | شاشات المسحوبات تعيد استخدام شاشات السندات مباشرة | إعادة استخدام تمنع أي فصل بصري أو وظيفي |
| K11 | لوحات الدخول | `finance_dashboard_screen.dart:75-82` + `home_shortcut_catalog.dart:348,356` | بطاقة «مسحوبات العاملين» واختصاراتها تنطلق من شاشات السندات المشتركة | لا مشكلة بحد ذاتها لكنها ستتأثر بالفصل |

> ملاحظة: `PayableDocumentWriter` (`kyApp_API/app/Support/Finance/PayableDocumentWriter.php`) موجود ويكتب فعلاً في `PAYABLE_DOC/PAYABLED_DOC` مربوطًا بالقيد عبر `GLH_ID`، مع تحديث `ENTRY_SUB.INVOICE_NO = PAYM_ID`. الأساس موجود — المشكلة أنه **إضافة فوق** كتابة `CASH_SARF` وليس بديلاً عنها، والقراءة لا تمر بهذين الجدولين إطلاقًا.

---

## 2. الهدف والحُكم التصميمي

- **الحالة المستهدفة:** مسار مستقل بالكامل للمسحوبات: مساراته، متحكمه، جداوله (`PAYABLE_DOC`/`PAYABLED_DOC`)، قوائمه، نماذجه، وصلاحياته — بلا أي كتابة أو قراءة في `CASH_SARF` أو `BANK_SARF`.
- **قيد الإرث الملتزم به (AGENTS.md §6):** لا DDL ولا Migrations على جداول الإرث إلا بموافقة صريحة؛ كل التواريخ عبر `SessionPolicy::dbNow()`؛ الربط بـ `TO_DATE` بصيغة الجدول المجاورة دائمًا؛ كل نص عربي عبر طبقة الإصلاح (`EntryLedger::arabic()` خادمًا و `ArabicEncodingUtils.fix()` عميلًا)؛ المغلف الموحد `{success, message, data, meta}`؛ المفاتيح ثنائية الحالة في النماذج.
- **القيد يبقى:** المسحوبة تظل تُنشئ قيدًا محاسبيًا (`ENTRY_MAIN/ENTRY_SUB`) لأن الصندوق يخرج منه مبلغ فعليًا — ما يتغير هو **جدول السند المرافق** للقيد فقط. (قرار يُعرض في §8-د1).

---

## 3. المرحلة 0 — استكشاف قراءة فقط على Oracle (عبر MCP `oracle`)

لا كتابة أي INSERT/UPDATE قبل إتمام هذه المرحلة. النتائج تُسجَّل في `DBdevloping_history.md`.

1. وصف أعمدة `PAYABLE_DOC`, `PAYABLED_DOC` من `ALL_TAB_COLUMNS` (OWNER=`ACCOUNTS`): الأنواع، NOT NULL، الأحجام، القيم الافتراضية — والتحقق من فهم `PayableDocumentWriter` الحالي للأعمدة.
2. عينة صفوف حية (`ROWNUM <= 20`) لكل جدول: آلية الترقيم الفعلي (`PAYM_ID`/`DOC_NO`)، بنية `PAYABLED_DOC` (سطر واحد أم عدة سطور للرأس؟)، دلالة `PAY_TYP`/`PTYPE`، ودلالة `POSTED`.
3. فحص `ENTRY_TYPE`: هل يوجد نوع قيد مخصص للمسحوبات؟ حاليًا المسحوبة تُقيَّد بـ `TYPE_CASH_SARF = 3` (نوع قيد سند الصرف) — سيلزم قرار نوع قيد مستقل أو الإبقاء على النوع المشترك (§8-د2)، ويُحدد ذلك من بيانات `ENTRY_TYPE` الحية.
4. حصر بيانات الترحيل: عدد صفوف المسحوبات الموجودة حاليًا داخل `CASH_SARF` (المعرَّفة بـ `ACC_NO ∈ حسابات العاملين` ووجود `GLH_ID` ↔ `PAYABLE_DOC.GLH_ID`)، وسنواتها، وترقيمها.
5. التحقق من أن أي جداول/شاشات إرث أخرى تقرأ `PAYABLE_DOC` (حتى لا يكسر الفصل شاشة إرث خارجية).

---

## 4. المرحلة 1 — الخادم: متحكم مسحوبات مستقل مبني على `PAYABLE_DOC/PAYABLED_DOC`

### 4.1 ملفات جديدة

| الملف | الدور |
|---|---|
| `app/Http/Controllers/Finance/WorkerWithdrawalController.php` | المتحكم المستقل: `index`, `show`, `store`, `update`, `destroy`, `activity` |
| `app/Support/Finance/WorkerWithdrawalPolicy.php` | تعريف جدول المسحوبة (الأعمدة، الأطوال، بادئة الترقيم، نوع القيد بعد قرار د2) — نظير `FinancePolicy::VOUCHERS` |

`PayableDocumentWriter` يبقى لكن يُلحَق بالمنطق الجديد (من كاتب تابع إلى الكاتب الأساسي): تُنقل إليه أو تُستدعى منه عمليات القراءة الجديدة، ويُعاد تسميته داخليًا لاحقًا إذا لزم دون كسر الاستدعاءات القديمة أثناء الترحيل.

### 4.2 عمليات القراءة (index/show)

- `index` يقرأ من `ACCOUNTS.PAYABLE_DOC` رأسًا (مع JOIN أو subquery على `PAYABLED_DOC` لاسم الحساب والمبلغ، وعلى `ENTRY_SUB` لعدد سطور القيد) — بلا أي لمسة لـ `CASH_SARF`.
- أعمدة موحدة للبطاقة: `no` (`PAYM_ID`/`DOC_NO` حسب الاستكشاف)، `year` (`YEAR`)، `date` (`PAY_DATE`)، `acc_no/acc_name` (حساب العامل من `PAYABLED_DOC.ACC_ID` ⋈ `CHART_ACC`)، `amount` (`TOTAL`)، `details` (`DECLARATION`)، `box` (`BOX`/`BOX_ID`)، `cur_no/cur_price`، `entry_no` (`GLH_ID`)، `created/updated` من `USR_C/USR_CDATE/USR_U/USR_UDATE`.
- الفلاتر نفسها المتبعة في قسم السندات: `from_date/to_date` (بـ `TO_DATE`)، `year`، `search` (رقم السند/القيد أو الاسم/البيان بصيغتي الحرفين العربيتين عبر `ArabicEncoding::toOracleSearchChars()` — قاعدة C1)، `acc_no`، `min_amount/max_amount`، `mine=1`، ترتيب `sort=date|no|amount|name` واتجاه `dir`، وترقيم يدوي `page/limit` مع `meta` بنفس شكل مجاورها `{total, page, limit, pages}`.
- `show` يرجع الرأس + سطر العامل + القيد كاملًا (`EntryLedger::readLines`) + بيانات التدقيق + التفقيط (`ArabicTafkeet`).

### 4.3 عمليات الكتابة (store/update/destroy)

- `store` داخل معاملة واحدة:
  1. `EntryLedger::insertHeader` + `insertLines` (صندوق العهدة دائن، حساب العامل مدين — كما هو اليوم) + `EntryAudit::created`؛
  2. كتابة الرأس في `PAYABLE_DOC` والسطر في `PAYABLED_DOC` عبر `PayableDocumentWriter::insert` (بترقيم مستقل عن السندات — انظر §8-د3)؛
  3. **لا يُكتب أي صف في `CASH_SARF` إطلاقًا.**
- نفس تحققات اليوم تُنقل كما هي إلى المتحكم الجديد: صندوق من عهود المستخدم (`BOX_USR` ⋈ `BANK_BOX`)، حساب مقابل من حسابات العاملين (`TAILOR_EMPLOYEES`/`CUTTER`/`TAILOR`)، سطر واحد فقط، حسابات غير موقوفة، عملة الصندوق وسعر الصرف من `CUR_PRICE` — مع كل الرسائل 422 العربية الواضحة.
- `update`: يحدّث الرأس والسطر في `PAYABLE_DOC/PAYABLED_DOC` + يستبدل سطور القيد — يحتفظ برقم المسحوبة ورقم القيد.
- `destroy`: يحذف السطر والرأس من الجدولين ثم القيد — داخل المعاملة نفسها.
- الذرّية: أي فشل في أي جدول يُرجع المعاملة كاملة.
- `activity`: تسجيل طباعة/تصدير بنفس نمط السندات.
- الترقيم: `PAYM_ID` بـ `MAX+1` داخل معاملة الإدراج (النمط القائم في `PayableDocumentWriter`)؛ رقم القيد عبر `SalesPolicy::nextEntryNo` ببادئة مستقلة إن وُجد قرار د3، وإلا تبقى بادئة الصرف (يُوثَّق ذلك).

### 4.4 المسارات الجديدة (`routes/api.php`)

```
GET    /finance/worker-withdrawals                      → index
POST   /finance/worker-withdrawals                      → store
GET    /finance/worker-withdrawals/{no}/{year}          → show
PUT    /finance/worker-withdrawals/{no}/{year}          → update
DELETE /finance/worker-withdrawals/{no}/{year}          → destroy
POST   /finance/worker-withdrawals/{no}/{year}/activity → activity
```

- حارس الصلاحيات: §8-د4 — إما وحدة جديدة `worker_withdrawals.*` (تتطلب إضافة أكواد إلى `APP_PERMISSIONS` + `permission_codes.dart` بموافقة صريحة، وهي الطريقة الصحيحة للفصل التام) أو إبقاء `payments.*` مؤقتًا. **التوصية: وحدة جديدة** لأن الفصل المطلوب يشمل الصلاحيات، والبادئة العربية في القسم الجديد: «مسحوبات العاملين».
- المسارات القديمة `/finance/sarf-workers` تُحذف في المرحلة 2 (بعد ترحيل العميل) — لا تُترك توازيًا إلا خلال التطوير فقط.

---

## 5. المرحلة 2 — الخادم: إزالة فروع المسحوبات من متحكم السندات

1. `VoucherController`: حذف كل تفرعات `isWorkerWithdrawal()` من `store`, `update`, `destroy`, `payload`, `sourceSelect`, `index` وحذف الدوال المساعدة (`isWorkerWithdrawal`, `isWorkerAccount` — تنتقل للمتحكم الجديد).
2. `routes/api.php`: حذف كتلة `/finance/sarf-workers` (سطور 565-583) نهائيًا.
3. `BusinessRoutesSealedTest.php` يُحدَّث ليعكس الختم الجديد: قائمة السندات العامة (قبض/صرف) بلا أي مسار مسحوبات، والمسار الجديد تحت حارسه.
4. التحقق من أن قائمة «سندات الصرف» لن تعرض أي مسحوبة بعد ترحيل البيانات (§6) — هذا هو إغلاق الخلط K5.

---

## 6. المرحلة 3 — ترحيل البيانات الموجودة (يتطلب موافقة صريحة قبل أي كتابة)

**المشكلة:** كل مسحوبة محفوظة حتى اليوم موجودة في `CASH_SARF` (+ صف مقابل في `PAYABLE_DOC/PAYABLED_DOC` أُنشئ منذ تطبيق `PayableDocumentWriter`).

1. **الجرد (قراءة فقط):** تحديد صفوف المسحوبات في `CASH_SARF` بالمعرّف الاتفاقي في المرحلة 0 (حساب عامل + ربط `ENTRY_NO` ↔ `PAYABLE_DOC.GLH_ID`). الصفوف الأقدم من وجود الكاتب لن يكون لها صف في `PAYABLE_DOC` — تُحصر كذلك.
2. **الخطة:** لكل صف مسحوبة:
   - إن وُجد صف `PAYABLE_DOC` مطابق: يُحذف صف `CASH_SARF` فقط (القيد و`PAYABLE_DOC` يبقيان)؛
   - إن لم يوجد (سجلات أقدم): يُنشأ رأس وسطر في `PAYABLE_DOC/PAYABLED_DOC` من بيانات صف `CASH_SARF` وقيدِه، ثم يُحذف صف `CASH_SARF`.
3. **التنفيذ:** سكربت SQL يُراجَع سطرًا سطرًا مع العميل، يُنفَّذ على نسخة اختبار أولًا، ثم على الحية، ويُسجَّل حرفيًا في `db_commends.md`. الحذف من `CASH_SARF` لا يمس القيد (`ENTRY_MAIN/ENTRY_SUB` يبقيان كما هما) — فلا يتغير الرصيد المحاسبي إطلاقًا.
4. **التراجع:** أخذ تصدير (نسخة) من صفوف `CASH_SARF` المتأثرة قبل التنفيذ (CREATE TABLE باكِت مؤقتة أو تصدير ملف) — يُعرض على العميل اختيار آلية النسخ.
5. لا ترحيل خلفي إلا بعد موافقة صريحة — إن فضّل العميل تأجيله، يعمل القسم الجديد على `PAYABLE_DOC` والسجلات القديمة تُوثَّق كحدّ معروف (قائمة المسحوبات الجديدة لن تعرضها).

---

## 7. المرحلة 4 — الواجهة (Flutter)

| # | الملف | التغيير |
|---|---|---|
| 1 | `data/models/` جديد `worker_withdrawal_summary_model.dart` (أو إعادة تسمية الاستخدام) | موديل مستقل بتحليل ثنائي الحالة (`_parseInt/_parseDouble/_parseString`) و `ArabicEncodingUtils.fix()` على كل نص عربي؛ لا يعود يشارك `VoucherSummary` |
| 2 | `data/repositories/finance_repository.dart` | `fetchWorkerWithdrawals` و `saveWorkerWithdrawal` و `deleteWorkerWithdrawal` تنتقل إلى نهايات `/finance/worker-withdrawals` الجديدة بموديل القسم |
| 3 | `presentation/providers/finance_providers.dart` | `WorkerWithdrawalsNotifier` فوق الموديل الجديد، وبقاء نمط `Notifier` + `CancelToken` + debounce 300ms كما هو |
| 4 | `presentation/screens/vouchers_screen.dart` | إزالة فرع `workerOnly` وشاشة المسحوبات منه — شاشة سندات الصرف تعرض صرفًا فقط |
| 5 | جديد `worker_withdrawals_screen.dart` | شاشة قائمة مستقلة (أربع حالات: تحميل/نجاح/فراغ/خطأ + بحث وترتيب وتصفية وتصدير PDF/Excel بنمط القسم) — تقرأ من المزوّد الجديد |
| 6 | `worker_withdrawal_form_screen.dart` | يفصل حفظه عن `financeMutationsProvider` للسندات أو يبقى عليه حسب شكل المزوّد الجديد (قرار تنفيذي أثناء العمل — مع مراعاة قاعدة autoDispose المذكورة في AGENTS.md §15) |
| 7 | `finance_links.dart` | `buildWorkerWithdrawalsScreen()` تفتح الشاشة المستقلة الجديدة |
| 8 | `finance_dashboard_screen.dart` + `home_shortcut_catalog.dart` | البطاقة والاختصارات تفتح الشاشة الجديدة (لا تغيير في النصوص) |
| 9 | التصدير PDF/Excel | أعمدة القائمة الجديدة تُغذّي `FinanceDocumentTable` بنفس قاعدة عكس خلايا pw.Table/pw.Row (AGENTS.md §15) |
| 10 | صلاحيات الواجهة | إن اعتُمدت وحدة `worker_withdrawals.*` (د4): إضافة أكواد `Perm.workerWithdrawals*` إلى `permission_codes.dart` واستبدال `Perm.payments*` في شاشات القسم وبوابة `PermissionGate` |

---

## 8. القرارات المعلّقة (تُعرض على العميل قبل التنفيذ)

| # | القرار | التوصية |
|---|---|---|
| د1 | هل يبقى إنشاء القيد المحاسبي للمسحوبة كما هو؟ | نعم — القيد يمثل خروج المبلغ من الصندوق، و`PAYABLE_DOC.GLH_ID` مصمم للربط به |
| د2 | نوع القيد في `ENTRY_TYPE`: نوع مستقل للمسحوبات أم إبقاء `TYPE_CASH_SARF = 3`؟ | يُحسم من استكشاف المرحلة 0؛ إن أُنشئ نوع جديد فهو صف بيانات (INSERT) لا DDL، ويحتاج موافقة |
| د3 | بادئة ترقيم قيد المسحوبة مستقلة أم مشتركة مع الصرف؟ | مستقلة إن أمكن دون كسر `SalesPolicy::nextEntryNo`؛ وإلا تبقى وتُوثَّق |
| د4 | الصلاحيات: وحدة جديدة `worker_withdrawals.*` (تتطلب إضافة أكواد للكتالوج) أم إبقاء `payments.*`؟ | وحدة جديدة — الفصل التام يشمل الصلاحيات، وإضافة الكود تتطلب موافقتك صراحةً |
| د5 | ترحيل البيانات القديمة من `CASH_SARF` (§6) الآن أم لاحقًا؟ | الآن، على دفعات بعد التصدير الاحتياطي |
| د6 | المسحوبات المصرفية (بنكية) — هل تُدعم لاحقًا على جدول مستقل أم النقدي فقط كما هو اليوم؟ | النقدي فقط حاليًا، بلا تغيير سلوك |

---

## 9. المرحلة 5 — الاختبارات

1. **Pest جديد** `tests/Feature/WorkerWithdrawalsTest.php` (قراءة فقط على البيانات الحية، بنمط المشروع):
   - فروع الرفض: صندوق ليس من عهد المستخدم ⇒ 422، لا عهد ⇒ 422، الحساب المقابل ليس عاملًا ⇒ 422، أكثر من سطر ⇒ 422؛
   - شكل المغلف و`meta` للقائمة الجديدة؛ حارس الصلاحية 403 للمسار الجديد؛
   - **ختم الفصل**: لا يوجد أي مسار عام خارج القائمة المتوقع، و`VoucherController` لم يعد يحمل تفرعات `worker_withdrawal` (اختبار انعكاسي على `route:list` أو قراءة المصدر — يُحدد عند التنفيذ).
2. **تحديث** `BusinessRoutesSealedTest.php` ليعكس المسارات الجديدة.
3. **Flutter** `test/features/finance/`: اختبار الموديل الجديد (JSON ثنائي الحالة + تعريب)، واختبار بناء شاشة القائمة الجديدة وفق نمط الاختبارات القائمة، وتوسيع `responsive_layout_test.dart` للشاشة الجديدة (اختبار تجاوز الفائض هو نمط الفشل المتكرر في المشروع).
4. **اختبار دخان للترحيل** (إن اعتُمد د5): سكربت يُنفَّذ على نسخة اختبار مع تحقق توازن: مجموع ما حُذف من `CASH_SARF` = مجموع ما أُضيف للجدولين، والأرصدة في `ENTRY_MAIN/ENTRY_SUB` لم تتغير.

---

## 10. المرحلة 6 — بوابات الجودة والتسليم

1. `vendor/bin/pint --dirty --format agent` بعد كل ملف PHP.
2. `php artisan test --filter=WorkerWithdrawals,BusinessRoutesSealed` ثم يُطلب من العميل تشغيل المجموعة الكاملة.
3. `flutter analyze` نظيف («No issues found!») + `flutter test` على ملفات finance المتأثرة.
4. تحديث التوثيق: `DBdevloping_history.md` (بنية الجدولين وقرار نوع القيد)، `devloping_history.md` (ملخص التغيير بمسارات الملفات)، `todo.md` (مهمة مؤرخة)، و`db_commends.md` (SQL الترحيل حرفيًا).
5. **تسجيل إلغاء التوجيه السابق**: توجيه 2026-11-16 القائل إن `PAYABLE_DOC/PAYABLED_DOC` «غير مرتبطتين بالقيود ولا تُستخدم نهائيًا» أصبح ملغيًا نهائيًا بأمر العميل — الجدولان هما الجداول الرسمية لقسم المسحوبات.

## 11. المخاطر ومعالجتها

| الخطر | المعالجة |
|---|---|
| جدولان إرثيان غير موثقين بعمق (أعمدة إلزامية غير معروفة) | المرحلة 0 إلزامية قبل أي INSERT؛ أي تعارض مع هذه الخطة يُحدّث الخطة قبل التنفيذ |
| فقدان مسحوبات قديمة من القائمة بعد الفصل | ترحيل البيانات (§6) + خيار التأجيل الموثق (د5) |
| كسر شاشات إرث خارجية تقرأ `CASH_SARF` وتعتمد على صفوف المسحوبات فيها | استكشاف المرحلة 0-5 يجيب قبل التنفيذ |
| خلط أرقام السندات بعد الفصل (فجوات في سلسلة `C_NO` نتيجة حذف صفوف المسحوبات) | توثيق الفجوات في `DBdevloping_history.md` — لا يعاد ضبط أي تسلسل |
| تعارض ترقيم `PAYM_ID` بـ `MAX+1` تحت الكتابة المتزامنة | نفس نمط المشروع القائم داخل معاملة واحدة + إعادة المحاولة `withNumberRetry` كما في `store()` الحالي |
| الكاتالوج والصلاحيات (د4) يغيّران منح المستخدمين | إن اعتُمدت الوحدة الجديدة، تُضاف الأكواد للكتالوج ويُمنحها المستخدمون الحاليون في نفس مرحلة النشر — إدراج منح أولية عبر `PermissionGrantSync`/سكربت موافَق عليه |

---

## 12. تسلسل التنفيذ المُلخّص

```
المرحلة 0  استكشاف Oracle (قراءة فقط) + حسم د2 ود3 → تحديث الخطة
المرحلة 1  WorkerWithdrawalController + WorkerWithdrawalPolicy + مسارات جديدة + صلاحيات (د4)
المرحلة 2  إزالة فروع worker_withdrawal من VoucherController وroutes + تحديث ختم المسارات
المرحلة 3  ترحيل بيانات CASH_SARF (بعد موافقة د5) + سجل db_commends
المرحلة 4  الواجهة: موديل/مستودع/مزوّد/شاشة قائمة/نموذج/روابط/لوحات + صلاحيات العميل
المرحلة 5  الاختبارات (Pest + Flutter) + اختبار دخان الترحيل
المرحلة 6  بوابات الجودة + التوثيق + التسليم
```

كل مرحلة تُسلَّم وتُراجَع قبل بدء التالية؛ المراحل 1-2 و4 قابلة للتطوير المتوازي بعد تجميد عقد الـ API للمرحلة 1.
