# خطة تنفيذ: إرسال رسائل واتساب إلى المجموعات — قاعدة البيانات و Laravel

> **التاريخ:** 2026-12-22
> **الحالة:** جاهزة ومقسمة إلى مراحل. خطة تطبيق Flutter في ملف مستقل: `docs/whatsapp_groups_flutter_plan.md` وتُنفَّذ لاحقاً بمهمة أخرى.
> **النطاق الحالي:** قاعدة بيانات Oracle (`ACCOUNTS`) + خادم Laravel (`kyApp_API`) فقط. لا تعديل على تطبيق Flutter في هذه المرحلة.

---

## 1. المتطلبات والملاحظات المعتمدة

1. جدول المجموعات `ACCOUNTS.W_MSG_GROUP` جاهز ويحتوي:
   - `SEQ` (المفتاح الأساسي، يُولَّد من `W_MSG_GROUP_SEQ` ومشغّل `W_MSG_GROUP_BI`)
   - `CODE`, `G_NAME`, `G_NUMBER`, `NOTE`, `IS_ACTIVE`, `ACC_NO`
   - `G_NUMBER` يخزن **معرّف المجموعة فقط** بدون لاحقة `@g.us`.
   - العمود الصحيح هو `IS_ACTIVE` (تم إصلاح الخطأ القديم `IS_ACYIVE`).
2. `W_MSG_QUEUE` و `W_MSG_ARCHIVE`:
   - إضافة عمود `GROUP_ID NUMBER` (موجود فعلياً في القاعدة الحيّة).
   - `MOBILE_NO` يقبل القيمة `0` (موجود ومطبَّق).
   - `IS_GROUP = 1` ⇒ رسالة مجموعة تُعرَّف بـ `GROUP_ID` و `MOBILE_NO = 0`.
   - `IS_GROUP = 0` ⇒ رسالة رقم هاتف تُعرَّف بـ `MOBILE_NO` ومسارها الحالي كما هو.
3. `REQUEST_ID`: يجب أن يتضمن `IS_GROUP` و `GROUP_ID` في بصمة التكرار.
4. الحزمة `W_MSG_DISPATCHER`:
   - إذا كان `IS_GROUP = 1`: التحقق من وجود المجموعة وأنها نشطة، بناء المحادثة `${G_NUMBER}@g.us`، وتخطي فحص الرقم/جهة الاتصال/الترحيب/كاش الرقم.
   - إذا كان `IS_GROUP = 0`: نفس المسار الحالي للهاتف دون أي تغيير وظيفي.
   - الحفاظ الكامل على سلوك التأخير العشوائي في `RUN_CYCLE`.
5. `REF_TYPE` و `REF_ID` ليس لهما علاقة بالمجموعات وتبقى كما هي.
6. البوابة تقبل `chatId: "<groupid>@g.us"` للنص والملفات/الصور.
7. صلاحيات إدارة المجموعات تستخدم صلاحيات الواتساب الحالية: `whatsapp.view`, `whatsapp.create`, `whatsapp.update`, `whatsapp.delete`, `whatsapp.toggle`.

---

## 2. المرحلة أ — قاعدة البيانات (Oracle 11g)

### أ.1 كائنات الجدول والمجموعات
السكربت المحفوظ: `kyApp_API/database/oracle/22_whatsapp_groups_schema.sql`

- التأكد من وجود `GROUP_ID NUMBER` في `W_MSG_QUEUE` و `W_MSG_ARCHIVE` (مع إضافة العمود إن لم يوجد).
- التأكد من وجود `W_MSG_GROUP_SEQ` ومشغّل `W_MSG_GROUP_BI` على `W_MSG_GROUP`.
- لا حاجة لتعديل `MOBILE_NO` (يقبل 0 أصلاً ولا يوجد قيد CHECK عليه).

### أ.2 مشغّل `W_MSG_QUEUE_BI`
السكربت المحفوظ: `kyApp_API/database/oracle/23_whatsapp_groups_queue_bi.sql`

- إعادة إنشاء المشغّل بحيث:
  - يضبط `IS_GROUP := 0` إذا كانت فارغة.
  - يولّد `REQUEST_ID` من بصمة تشمل:
    `ID | IS_GROUP | GROUP_ID | MOBILE_NO | MSG_TEXT | FILE_NAME`
  - يحافظ على تعبئة `CREATED_AT`, `UPDATED_AT`, `IS_SENT`, `STATUS`, `NEXT_ATTEMPT_AT`.

### أ.3 حزمة `W_MSG_DISPATCHER`
السكربت المحفوظ: `kyApp_API/database/oracle/24_whatsapp_groups_dispatcher.sql`

- إعادة إنشاء جسم الحزمة مع الإضافات الآتية:
  1. في `PROCESS_ONE`:
     - مقارنة التكرار في الأرشيف حسب النوع:
       - للمجموعات: `NVL(IS_GROUP,0)=1 AND GROUP_ID = L.GROUP_ID`
       - للهاتف: `NVL(IS_GROUP,0)=0 AND MOBILE_NO = L.MOBILE_NO`
     - فرع `IS_GROUP = 1`:
       - `GROUP_ID` فارغ ⇒ `SET_DEAD` بالرمز `PERMANENT_GROUP_ID_MISSING`.
       - المجموعة غير موجودة ⇒ `SET_DEAD` بالرمز `PERMANENT_GROUP_NOT_FOUND`.
       - `IS_ACTIVE <> 1` ⇒ `SET_DEAD` بالرمز `GROUP_INACTIVE`.
       - `G_NUMBER` فارغ ⇒ `SET_DEAD` بالرمز `PERMANENT_GROUP_NUMBER_MISSING`.
       - بناء `L_CHAT` بعرض 120: إذا كان `G_NUMBER` ينتهي بـ `@g.us` يُستخدم كما هو، وإلا يُضاف `@g.us`.
       - تخطي `CHECK_NUMBER` و `ENSURE_CONTACT` و `WELCOME_DUE` و `W_NUMBER_CACHE`، وضبط `L_NEW := FALSE`.
     - فرع `IS_GROUP = 0`:
       - حماية `MOBILE_NO` فارغ أو صفر ⇒ `SET_DEAD` بالرمز `INVALID_MOBILE`.
       - بقية خطوات الهاتف كما هي حرفياً.
  2. في `CLOSE_ARCHIVE`:
     - بعد استدعاء `SendWhatsappAPI.INS_W_MSG_ARCHIVE(...)` وقبل الحذف من الطابور:
       `UPDATE W_MSG_ARCHIVE SET IS_GROUP = NVL(L.IS_GROUP,0), GROUP_ID = L.GROUP_ID WHERE ID = P_ID;`
     - السبب: دالة الأرشيف الحالية لا تستقبل حقلي المجموعة، فلا تعديل عليها.
  3. الحفاظ على كود التأخير العشوائي في `RUN_CYCLE` كما هو دون تغيير.

### أ.4 التحقق بعد التنفيذ
- `USER_OBJECTS`: `W_MSG_DISPATCHER` بحالة `VALID`، والمشغّلات `ENABLED`.
- `W_MSG_QUEUE_BI` يحتوي `IS_GROUP` و `GROUP_ID` في توليد `REQUEST_ID`.
- تجربة قراءة/إرسال لاحقاً عبر صف مجموعة نشطة، وصف مجموعة معطلة، وصف مجموعة غير موجودة (بدون إرسال حقيقي إن أمكن).

---

## 3. المرحلة ب — خادم Laravel (`kyApp_API`)

### ب.1 إدارة المجموعات
- ملف دعم جديد: `app/Support/WhatsAppGroup.php` (قراءة/كتابة `ACCOUNTS.W_MSG_GROUP` مع ترميز العربية عبر `ArabicEncoding`).
- متحكّم جديد: `app/Http/Controllers/Services/WhatsAppGroupController.php`.
- مسارات جديدة في `routes/api.php` تحت قسم واتساب:
  - `GET    /whatsapp/groups` — `permission:whatsapp.view`
  - `POST   /whatsapp/groups` — `permission:whatsapp.create`
  - `PUT    /whatsapp/groups/{id}` — `permission:whatsapp.update`
  - `DELETE /whatsapp/groups/{id}` — `permission:whatsapp.delete`
  - `POST   /whatsapp/groups/{id}/toggle` — `permission:whatsapp.toggle`
- الحقول: `code` (اختياري), `g_name` (مطلوب), `g_number` (مطلوب — معرّف فقط، تُزال لاحقة `@g.us` تلقائياً), `note` (اختياري).
- الترقيم والبحث والفرز: صفحة/حد/بحث عربي بالصيغتين مثل بقية المتحكّمات.

### ب.2 إنشاء الرسائل الجماعية
- `MessageChannelController::store`:
  - قبول `group_id` أو `group_ids` (واتساب فقط، حد أقصى 50، ولا يجوز خلطها مع أرقام الهاتف).
  - التحقق من أن كل مجموعة موجودة ونشطة، وإلا 422.
  - الإدراج: `MOBILE_NO = 0`, `IS_GROUP = 1`, `GROUP_ID = SEQ`, `CUSTOMER_NAME = G_NAME` (منسوخ خاماً من القاعدة).
  - الإدراج للهاتف يبقى كما هو مع `IS_GROUP = 0`.
  - الإرسال المباشر: حد أقصى 20 وجهة (أرقام أو مجموعات).
- `MessageQueueWriter::enqueue`: دعم اختياري لـ `groupId` مع نفس القواعد (قناة واتساب فقط).

### ب.3 الإرسال والأرشفة والاستعلام
- `WhatsAppDirectSender`:
  - قراءة `IS_GROUP` و `GROUP_ID` من صف الطابور.
  - للمجموعة: جلب `G_NUMBER` من `W_MSG_GROUP` والتحقق من وجودها ونشاطها، وبناء `chatId = "<G_NUMBER>@g.us"` للنص والملفات.
  - بعد `INS_W_MSG_ARCHIVE`: تحديث صف الأرشيف بـ `IS_GROUP` و `GROUP_ID`.
- `MessageWriter::restoreToQueue`:
  - السماح بصفوف المجموعات (`MOBILE_NO = 0` مع `GROUP_ID` صالح) وإعادة إدراج `IS_GROUP` و `GROUP_ID`.
- `MessageQuery`:
  - إضافة `is_group`, `group_id`, `group_name` إلى صفوف `UNION` والنتيجة (`present`).
  - بحث باسم المجموعة، وفلتر الوجهة `destination` (`all|phone|group`).
- `MessageChannelController::index`: قبول `destination` وتمريره للفلتر.

### ب.4 الاختبارات والتحقق
- تشغيل `php -l` على الملفات المعدلة.
- تشغيل `vendor/bin/pint --dirty --format agent`.
- اختبارات موجّهة: `MessagingRoutesTest` + أي اختبار جديد لمسارات المجموعات (قراءة ورفض فقط دون كتابة على القاعدة الحية).
- اختبارات الكتابة الحية اختيارية وتُشغَّل فقط عند الطلب لأنها تلمس جداول الإنتاج.

---

## 4. سجلات التوثيق
- `user_commends.md`: نص الأمر.
- `db_commends.md`: سكربتات SQL المنفذة.
- `DBdevloping_history.md`: تغييرات قاعدة البيانات.
- `devloping_history.md`: تغييرات Laravel.
- `todo.md`: ملخص المهمة.

---

## 5. المخاطر والضوابط
- عدم تعديل `SENDWHATSAPPAPI` لتجنب إتلاف النصوص العربية المخزنة بترميز `WE8MSWIN1252`؛ التعديل محصور في `W_MSG_DISPATCHER` و`W_MSG_QUEUE_BI`.
- عدم إعادة ترميز أي نص يُقرأ من القاعدة (خاصة `G_NAME` و `MSG_TEXT`).
- إبقاء مسار الهاتف مطابقاً تماماً، وعدم تغيير سلوك التأخير العشوائي.
- أي رسالة مجموعة لمجموعة غير موجودة/معطلة تُغلق كخطأ دائم واضح ولا تُرسل.
