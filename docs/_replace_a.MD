إصلاح تكرار فاتورة التفصيل — على أساس اقتراح المستخدم: إيصال الحفظ في APP_USER_ACTIVITY بحقلين جديدين.

**السياق:** عند انقطاع الشبكة أثناء إنشاء فاتورة تفصيل، الخادم قد يُتمّ الحفظ لكن مهلة الاستقبال (15 ث) تنتهي عند العميل فيعرض فشلاً زائفًا؛ إعادة الإرسال تنشئ فاتورة كاملة جديدة بمعرّفات جديدة بلا أي فحص تكرار.

## الجزء الأول — Oracle DDL (بموافقة المستخدم، يُسجَّل في db_commends.md)
1. `ALTER TABLE APP_USER_ACTIVITY ADD (CLIENT_REQUEST_ID VARCHAR2(64))` — معرّف الطلب الفريد.
2. `ALTER TABLE APP_USER_ACTIVITY ADD (DEVICE_ID NUMBER)` — يربط الصف بجهاز المستخدم في APP_USER_DEVICES.
3. `CREATE UNIQUE INDEX APP_ACT_REQID_UK ON APP_USER_ACTIVITY (CLIENT_REQUEST_ID)` — يجعل منع التكرار ذرياً (ORA-00001)؛ NULL المتعدد مسموح فلا يتأثر السجل القديم.

## الجزء الثاني — الخادم (kyApp_API)
4. **كتابة الإيصال داخل transaction**: ميثود جديدة (Support/Tailoring، بجانب ActivityLogger دون تعديل قاعدته الصامتة): إدراج صف ACTION_CODE='tailoring.save_receipt'، ENTITY_ID=UUID، DESCRIPTION_AR=نتيجة الحفظ JSON مختصرة (bill_no/year/manual_bill_no/ohid/entry_no — ASCII يتسع في 1000)، CLIENT_REQUEST_ID=UUID، DEVICE_ID — **كأول خطوة داخل transaction الحفظ في TailoringCreateController@store**؛ فشله يفشل الطلب قبل أي كتابة على ERP.
5. **التحقق قبل التنفيذ**: عند ORA-00001 أو فحص مسبق للـ UUID ⇒ قراءة الإيصال وإرجاع نتيجة الفاتورة الأصلية 200 {duplicate:true, data:…} — بلا لمس جداول ERP. غياب UUID ⇒ سلوك قديم (توافق رجعي).
6. **حل الجهاز**: العميل يرسل X-Device-Token في طلبات الحفظ؛ الخادم يحلّه إلى APP_USER_DEVICES.DEVICE_ID بشرط USER_ID (صامت/NULL عند عدم التطابق).
7. **حارس تكرار محتوى (قراءة فقط)** قبل transaction: فاتورة نفس العميل + الإجمالي + BILLS_KINDS بتاريخ اليوم ⇒ 409 {reason:'possible_duplicate'}، يتجاوز فقط مع confirm_duplicate:true بعد تأكيد المستخدم.
8. رسائل envelope موحدة مع reason (save_receipt_returned / possible_duplicate / validated_failed / number_exhausted / trigger_failed).

## الجزء الثالث — العميل (Flutter)
9. **UUID ثابت لكل فاتورة منطقية** يولد عند أول محاولة حفظ ويعاد استخدامه في كل المحاولات (حقل client_request_id في الـ payload) + ترويسة X-Device-Token (القيمة من device_id_helper.dart الحالي).
10. **مهلة استقبال 60 ث** لعمليات الحفظ الثلاث (saveBill/updateBillFull/patchBillFinancial) دون تغيير المهلة العامة.
11. **تصنيف أخطاء صريح**: ambiguous (timeout/connection — «قد تكون محفوظة، لا تعيد الحفظ») مقابل definite (403/422/5xx — «لم تُحفظ»). لا مزيد من رسالة «أعد المحاولة» العمياء.
12. **تدفق «تحقق من الحفظ»**: عند خطأ غامض يتحول زر الحفظ إلى تحقق (حوار متمركز، لا bottom sheet) يبحث بنفس العميل + الإجمالي + تاريخ اليوم: مطابقة ⇒ نجاح برقم الفاتورة؛ لا مطابقة ⇒ إعادة حفظ آمنة؛ فشل التحقق ⇒ بقاء القفل مع رسالة مراجعة القائمة. استجابة duplicate:true تُعرض كنجاح فوري.

## ملفات
kyApp_API: TailoringCreateController.php · Support/Tailoring (كاتب الإيصال الجديد) · routes/api.php إن لزم · database/oracle/ (سكربت DDL الموثق) + db_commends.md
Flutter: tailoring_create_repository.dart · tailoring_create_models.dart · create_invoice_screen.dart · dio_client.dart (ترويسة الجهاز)

## اختبارات وتحقق
- Pest: نفس UUID مرتين ⇒ الثانية ترجع نتيجة الأولى بلا صفوف ERP جديدة؛ حارس المحتوى 409؛ حل X-Device-Token.
- Flutter: تصنيف الأخطاء، منطق مطابقة التحقق، ثبات UUID عبر المحاولات.
- الجودة: flutter analyze نظيف · flutter test (بلا إخفاقات جديدة) · pint --dirty · Pest للملفات المعدلة.
- يدوي: محاكاة انقطاع أثناء الحفظ ثم إعادة الإرسال ⇒ فاتورة واحدة فقط، إيصال بـ CLIENT_REQUEST_ID وDEVICE_ID في سجل النشاط، ورسالة واضحة عند كل خطأ.