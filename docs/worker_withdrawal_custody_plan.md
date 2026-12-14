# خطة إصلاح وإكمال قسم «مسحوبات العاملين» — حسابات العهد من BOX_USR + الكتابة في PAYABLE_DOC/PAYABLED_DOC

> **الحالة:** خطة للمراجعة والاعتماد — لم يُنفَّذ أي كود بعد.
> **التاريخ:** 2026-12-15
> **النطاق:** قسم مسحوبات العاملين ضمن قسم القيود والسندات (`lib/features/finance/` + `kyApp_API/app/Http/Controllers/Finance/VoucherController.php`).
>
> **متطلبات العميل (حرفياً):**
> 1. حساب الصندوق يجب أن يُجلب ويُختار من حسابات العهد من جدول عهد المستخدمين `BOX_USR`، بحيث تظهر في قائمة اختيار حساب الصندوق قائمة حسابات العهد المربوطة بالمستخدم فقط (جدول حسابات العهد هو `BANK_BOX`).
> 2. عند حفظ المسحوبة يجب الحفظ في جدولي القيود `ENTRY_MAIN`/`ENTRY_SUB` **وفي جدولي السحبيات** `PAYABLE_DOC`/`PAYABLED_DOC` أيضاً.

---

## السياق (ما وجدته في الكود الفعلي)

| الطبقة | الوضع الحالي | المشكلة |
|---|---|---|
| قائمة الصناديق | `/finance/reference` → `FinanceReferenceController@reference` يجلب الصناديق من `CHART_ACC` بنطاق 121–122، والافتراضي من `CASH_ACC` العام | لا يقرأ `BOX_USR` إطلاقاً؛ الشاشة تعرض كل صناديق النقدية لمن يملك `tailoring.cash_boxes_view` (`worker_withdrawal_form_screen.dart` — `canChooseBox`) |
| التحقق عند الحفظ | `VoucherController::payload()` لفرع `worker_withdrawal`: يفرض `FinancePolicy::boxKind($boxAcc) === 'cash'` (نطاق 121)، ويقبل الصندوق الافتراضي `CASH_ACC_NO` للمستخدم أو أي صندوق لمن يملك `tailoring.cash_boxes_view` | لا تحقق من أن الصندوق من عهد المستخدم (`BOX_USR`) |
| الحفظ | `store()` يكتب في `ENTRY_MAIN`/`ENTRY_SUB` + `CASH_SARF` فقط، داخل معاملة واحدة | لا كتابة في `PAYABLE_DOC`/`PAYABLED_DOC` |
| التعديل/الحذف | `update()`/`destroy()` على `CASH_SARF` + القيد | سيحتاج مزامنة الجدولين الجديدين أيضاً |
| بنية الجدولين الجديدين | غير موثقة — `db_commends.md` (2026-11-16) سجل استعلام `ALL_TAB_COLUMNS` للجدولين دون نتيجته | خطوة استكشاف إلزامية قبل كتابة أي INSERT |
| تنبيه توثيقي | `user_commends.md` (2026-11-16): توجيه سابق «جداول PAYABLE_DOC و PAYABLED_DOC غير مرتبطة بالقيود ولا تُستخدم نهائياً» | توجيه اليوم (2026-12-15) يلغيه صراحة — توجيه العميل الأحدث هو المرجع، وسيسجَّل الإلغاء في `DBdevloping_history.md` |

**ملاحظة تصميمية مهمة:** حسابات العهد في `BANK_BOX` قد لا تقع في نطاق 121 النقدي، لذا يجب تخفيف تحقق `boxKind === 'cash'` لفرع المسحوبات والاستبدال بتحقق انتساب: الصندوق ∈ عهود المستخدم الحالي في `BOX_USR`.

### المسارات المتأثرة (كما هي في المستودع)

| الطبقة | الملفات |
|---|---|
| الخادم (مرجع) | `kyApp_API/app/Http/Controllers/Finance/FinanceReferenceController.php` — تمديد `reference()` |
| الخادم (حفظ) | `kyApp_API/app/Http/Controllers/Finance/VoucherController.php` — `payload()` و`store()` و`update()` و`destroy()` لفرع `worker_withdrawal` |
| الخادم (كاتب جديد) | `kyApp_API/app/Support/Finance/PayableDocumentWriter.php` — ملف جديد |
| الخادم (مسارات) | `kyApp_API/routes/api.php` (سطور 566–583) — لا تغيير في البنية إلا عند إضافة نهاية قراءة العهود |
| العميل | `lib/features/finance/presentation/screens/worker_withdrawal_form_screen.dart` |
| العميل (مرجع) | `lib/features/finance/data/models/finance_reference_model.dart` + `data/repositories/finance_repository.dart` |
| العميل (نافذة الاختيار) | `lib/features/finance/presentation/widgets/cash_box_picker_dialog.dart` (حسب التوافق) |
| الاختبارات | `kyApp_API/tests/Feature/` (Pest، قراءة فقط على البيانات الحية) + `test/features/finance/` (Flutter) |
| التوثيق | `DBdevloping_history.md` + `devloping_history.md` + `todo.md` |

---

## المرحلة 0 — التوثيق والاستكشاف (قراءة فقط على Oracle)

1. عبر MCP `oracle` (قراءة فقط، صفر DDL):
   - وصف أعمدة `PAYABLE_DOC`, `PAYABLED_DOC`, `BANK_BOX`, `BOX_USR` من `ALL_TAB_COLUMNS` (OWNER = `ACCOUNTS`).
   - عينة صفوف (`ROWNUM <= 20`) لكل جدول لفهم: مفتاح سند الصرف المتعدد، أعمدته الإلزامية (NOT NULL)، طريقة الترقيم، علاقة `PAYABLED_DOC` برأسه، وكيف يربط `BANK_BOX` بحساب الدليل (`ACC_NO`)، وعمود ربط `BOX_USR` بالمستخدم.
   - **قرار ربط يُحسم هنا:** إن كان `BOX_USR` يربط بـ `USER_NO` (الرقم الإرثي المحذوف من `APP_USERS` — انظر §11-C12 من AGENTS.md) لا `USER_ID`، يجب عرض ذلك على العميل فوراً قبل المتابعة.
2. تسجيل النتائج في `DBdevloping_history.md` مع ملاحظة إلغاء التوجيه القديم الخاص بعدم استخدام جدولي `PAYABLE_DOC`/`PAYABLED_DOC`.

## المرحلة 1 — الخادم: عهود المستخدم كمصدر لصندوق المسحوبة

3. **تمديد `FinanceReferenceController@reference`**: إضافة قائمة `custody_boxes` تجلب **عهود المستخدم الحالي فقط** (الهيكل النهائي للأعمدة حسب الاستكشاف):

   ```sql
   SELECT b.BOX_NO, b.ACC_NO, c.ACC_NAME,
          NVL((SELECT SUM(NVL(e.ENTRY_MNT,0)) FROM ACCOUNTS.ENTRY_SUB e
                WHERE e.ACC_NO = b.ACC_NO), 0) AS BALANCE
     FROM ACCOUNTS.BOX_USR u
     JOIN ACCOUNTS.BANK_BOX b ON b.BOX_NO = u.BOX_NO
     LEFT JOIN ACCOUNTS.CHART_ACC c ON c.ACC_NO = b.ACC_NO
    WHERE u.USER_ID = :user_id      -- يُربط بالمستخدم الجالس، لا برمز من الطلب
    ORDER BY b.BOX_NO
   ```

   - `ArabicEncoding::cleanData()` على كل نص عربي؛ مفاتيح ثنائية الحالة (`box_no`/`BOX_NO`) كما هو المتبع في النماذج.
   - القراءة تحت حارس المسار القائم (`payments.view` لقسم المسحوبات) — لا كود صلاحية جديد إلا بقرار صريح من العميل.
4. **التحقق في `VoucherController::payload()`** لفرع `worker_withdrawal`: استبدال منطق `CASH_ACC_NO` + `tailoring.cash_boxes_view` بـ:
   - جلب مجموعة أرقام حسابات العهد (`BOX_USR` ⋈ `BANK_BOX`) للمستخدم الحالي؛
   - `box_acc_no` يجب أن ينتمي إليها، وإلا 422 برسالة عربية واضحة؛
   - تخفيف شرط `FinancePolicy::boxKind(...) !== 'cash'` لهذا الفرع (العهد قد تكون خارج نطاق 121) مع إبقاء التحقق من توافق العملة بين الصندوق والحساب المقابل كما هو.

## المرحلة 2 — الخادم: الكتابة في `PAYABLE_DOC` + `PAYABLED_DOC`

5. **كاتب جديد** `app/Support/Finance/PayableDocumentWriter.php` يُستدعى داخل نفس معاملة `store()` بعد إدراج القيد و`CASH_SARF`:
   - رأس في `PAYABLE_DOC`: المبلغ، التاريخ (`TO_DATE` بصيغة الجدول)، البيان، مرجع القيد `ENTRY_NO`، المُنشئ — بالأعمدة الفعلية المكتشفة في المرحلة 0؛
   - سطر واحد في `PAYABLED_DOC` لحساب العامل (المسحوبة سطر واحد دائماً)؛
   - الترقيم بأسلوب الجدول الفعلي (يُكتشف في المرحلة 0 — `MAX+1` أو عمود مخصص)؛ إن كان الجدول يربط بالقيد يُستعمل `ENTRY_NO` مرجعاً لتجنّب تضارب الترقيم.
6. **المزامنة في `update()` و`destroy()`**: تحديث الرأس والسطر عند التعديل وحذفهما عند الحذف، داخل نفس المعاملة — حتى لا تبقى صفوف يتيمة. السندات القديمة المحفوظة قبل هذا التغيير لن يكون لها صفوف في الجدولين — يُوثَّق ذلك كحدّ معروف (لا ترحيل خلفي إلا بطلب صريح).
7. **الذرّية**: أي فشل في إدراج `PAYABLE_DOC`/`PAYABLED_DOC` يُرجع المعاملة كاملة (القيد + `CASH_SARF` لا يُكتبان نصف عمليّة).
8. كل نص عربي يمر عبر طبقة الإصلاح (`EntryLedger::arabic()` كما في `columns()` الحالي) — وإلا حُفظت مُشوَّهة.

## المرحلة 3 — العميل (Flutter)

9. **موديل/مزوّد**: تمديد `FinanceReference` (`finance_reference_model.dart`) بحقل `custodyBoxes` بنفس نمط الملفات المجاورة (تحليل ثنائي الحالة `_parseInt/_parseDouble/_parseString`، و`ArabicEncodingUtils.fix()` على الاسم العربي).
10. **`worker_withdrawal_form_screen.dart`**: قائمة اختيار الصندوق تُبنى من `custody_boxes` بدل `refData.boxes.where((b) => b.boxKind == 'cash')`؛ الافتراضي أول عهدة للمستخدم؛ إزالة بوابة `canChooseBox` (`tailoring.cash_boxes_view`) من اختيار الصندوق لأن القائمة أصلاً عهود المستخدم فقط، مع إبقاء بطاقة الصندوق تعرض الاسم/العملة/الرصيد من بيانات العهدة.
11. **`cash_box_picker_dialog.dart`**: تعمل كما هي على القائمة الجديدة إن توافق شكل العنصر، وإلا يُكيَّف ليقبل موديل العهدة.

## المرحلة 4 — الاختبارات

12. **Pest** (`kyApp_API/tests/Feature/` — قراءة فقط على البيانات الحية كما هي عينة المشروع): اختبار فروع الرفض — صندوق ليس من عهد المستخدم ⇒ 422، غياب عهد للمستخدم ⇒ 422، ورسائل الخطأ عربية؛ لا اختبارات تكتب في `PAYABLE_DOC` دون موافقة صريحة.
13. **Flutter** (`test/features/finance/`): اختبار نموذج العهدة (JSON ثنائي الحالة + تعريب)، واختبار بناء الشاشة من قائمة العهد وفق نمط اختبارات القسم القائمة.

## المرحلة 5 — بوابات الجودة والتسليم

14. `flutter analyze` (يجب أن يكون نظيفاً: «No issues found!») + `flutter test` على ملفات finance المتأثرة.
15. `vendor/bin/pint --dirty --format agent` + `php artisan test --filter=<الاختبارات الجديدة>`.
16. تحديث `todo.md` (تسجيل المهمة المؤرخة كما هي عينة المشروع) و`devloping_history.md` بملخص التغيير.
17. **تسليم ملف الخطة** `docs/worker_withdrawal_custody_plan.md` عبر بطاقة الملف.

---

## ما لا يتغيّر

- لا DDL ولا Migrations على جداول الإرث (`BANK_BOX`, `BOX_USR`, `PAYABLE_DOC`, `PAYABLED_DOC`) — أي حاجة DDL تُعرض على العميل أولاً.
- كل تواريخ الجلسات عبر `SessionPolicy::dbNow()`؛ وربط التواريخ بـ `TO_DATE` بصيغة الجدول المجاور لكل استعلام، والربط دائماً (لا دمج نصي).
- لا يُمسّ `CASH_ACC_NO` (الصندوق الافتراضي) ولا بقية أقسام السندات (قبض/صرف العام) — التغيير محصور بفرع `worker_withdrawal` وبمرجع المسحوبات.
- الرسائل ثنائية اللغة العربية/الإنجليزية والمغلف الموحد `{success, message, data, meta}` كما هو.

## الافتراضات والقرارات المعلّقة

1. **إلغاء التوجيه القديم**: توجيه 2026-11-16 «لا تستخدم PAYABLE_DOC/PAYABLED_DOC نهائياً» يُلغى بأمر العميل بتاريخ 2026-12-15 — سيُسجَّل ذلك صراحةً في `DBdevloping_history.md`.
2. ربط `BOX_USR` بالمستخدم متوقع على `USER_ID` — إن ثبت خلاف ذلك (`USER_NO` المحذوف) أتوقف وأعرض القرار قبل المتابعة.
3. بقاء السجلات التاريخية للمسحوبات القديمة دون صفوف في `PAYABLE_DOC` (لا ترحيل خلفي) — إلا إن طُلب خلاف ذلك.
4. صلاحية قائمة العهود: تُقرأ تحت حارس المسار القائم دون كود صلاحية جديد في `APP_PERMISSIONS` — إضافة كود جديد تتطلب قراراً صريحاً من العميل.
5. بنية أعمدة `PAYABLE_DOC`/`PAYABLED_DOC` وآلية ترقيمها تُستنتج من الاستكشاف الحي في المرحلة 0 قبل كتابة أي INSERT؛ إن ظهر تعارض مع ما هو موثق هنا تُحدَّث الخطة قبل التنفيذ.
