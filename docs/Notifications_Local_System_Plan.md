# خطة نظام الإشعارات الفورية المحلية (Local/Instant Notifications) — ky_apps

> **الهدف:** إشعار فوري يصل لهاتف المستخدم عند حدوث حدث في قاعدة Oracle (فاتورة، قيد، سند…) عبر المسار:
> **Oracle (Trigger → طابور) → Procedure + Job مجدول → Laravel API → FCM/APNs → الهاتف.**
> الخطة تقلد **نمط نظام واتساب القائم والمُثبت** (`W_MSG_QUEUE` + `W_MSG_DISPATCHER.PUSH_QUEUE` عبر `UTL_HTTP` + مهمة `W_SEND_MSG` كل 50 ثانية) بدل ابتكار نمط جديد — المرجع: `docs/WHATSAPP_SYSTEM.md` و`docs/services_providers_plan.md`.

---

## 0) السياق والقرارات المعمارية

| # | القرار | المبرر |
|---|---|---|
| D1 | **لا Migrations.** كل DDL في سكربتات `kyApp_API/database/oracle/` (`09…15`) وتُسجَّل سطرياً في `db_commends.md` | القاعدة ليست ملكنا (`AGENTS.md §6`) — نفس نمط سكربتات IBAC `01–08` |
| D2 | **أوراكل لا تتصل بـ FCM مباشرة**؛ تدفع JSON إلى Laravel عبر `UTL_HTTP`، وLaravel وحده يرسل إلى FCM HTTP v1 | أوراكل 11g لا تدعم TLS/OAuth2 المطلوب لـ FCM؛ والأسرار في `.env` فقط؛ والنمط مثبت (بوابة OpenWA عبر UTL_HTTP) |
| D3 | **`APP_USER_DEVICES` مصدر الأجهزة الوحيد** — توكن FCM وتوكن البايومتري وكل حقول الجهاز تنتقل من `APP_USERS` إليه (§2 مفصّلة) | قرار المستخدم: مصدر واحد للأجهزة يخدم البايومتري والإشعارات معاً |
| D4 | **النص العربي في الإشعارات** يُكتب من الـ Triggers بنفس بايتات CP1256 لنظام المؤسسة، ويُقرأ في Laravel عبر `ArabicEncoding::cleanData()` الموجودة | عقد الترميز C1 (`AGENTS.md §11`) — لا مسار كتابة عربي جديد من Flutter |
| D5 | **حالة الإشعار مشتقة من الطابور + الأرشيف** مع `ATTEMPTS` و`LAST_ERROR` صريحين | درسا فشل F2/F4 في نظام SMS القديم: لا إشعار «عالق» بلا سبب مرئي |
| D6 | **التسلسلات غير مؤهلة داخل PL/SQL** (`SEQ_X.NEXTVAL` لا `ACCOUNTS.SEQ_X.NEXTVAL`) | فخ الـ VIEW المسمى `ACCOUNTS` (ORA-04098) في `AGENTS.md §6` |
| D7 | **اعتمادات جديدة تتطلب موافقة هذه الخطة:** `firebase_core`+`firebase_messaging`+`flutter_local_notifications` في Flutter، و`kreait/laravel-firebase` في API | `AGENTS.md §13` بند 5؛ التطبيق اليوم «no Firebase» |
| D8 | كل مسار API جديد خلف `auth:sanctum` + `permission:`، واستثناء واحد لمسار الاستقبال من أوراكل بمصادقة ترويسة `X-Notification-Ingest-Token` (رمز عشوائي في `.env`، نسخته في `APP_NOTIF_CONFIG`) | فلسفة `BusinessRoutesSealedTest`: لا مسار مكشوف |

---

## 1) المرحلة 1 — جداول قاعدة البيانات (DDL)

**الملفات الجديدة (في `kyApp_API/database/oracle/`):**

| الملف | المحتوى |
|---|---|
| `09_notifications_schema.sql` | جدولا الطابور والأرشيف + جدول الإعدادات + التسلسلات + الـ Triggers التقنية + الفهارس |
| `10_notifications_dispatcher.sql` | حزمة `KY_NOTIFICATIONS` + مهمة الجدولة |
| `11_notifications_triggers_events.sql` | Triggers الأحداث على الفواتير والقيود والسندات |
| `12_notifications_devices.sql` | جدول `APP_USER_DEVICES` + ترحيل البيانات من `APP_USERS` (§2) |
| `13_notifications_acl.sql` | ACL لـ `UTL_HTTP` — **يُنفَّذ بصلاحية DBA وبموافقة صريحة** |
| `14_notifications_rollback.sql` | سكربت تراجع كامل (DROP كتعليقات، نمط `08_app_support_tickets.sql`) |
| `15_notifications_permissions.sql` | بذور أكواد الصلاحيات الجديدة (`notifications.view`, `notifications.update`) في `APP_PERMISSIONS` |

### 1.1 جدول الطابور `APP_NOTIFICATIONS_QUEUE`

| العمود | النوع | المعنى |
|---|---|---|
| `NOTIF_ID` | NUMBER PK | من تسلسل `SEQ_APP_NOTIF` عبر Trigger `TRG_APP_NOTIF_QUEUE_BI` (BEFORE INSERT، اسم تسلسل **غير مؤهل** داخل PL/SQL) |
| `TARGET_USER_ID` | NUMBER | `APP_USERS.USER_ID` المستهدف — **مع FK** إلى `APP_USERS(USER_ID)` `ON DELETE CASCADE` (قرار المستخدم، يلغي فلسفة APP_SUPPORT_TICKETS بلا FK) |
| `TARGET_ACC_NO` | VARCHAR2(30) | رقم الحساب المالي المرتبط بالحدث — أساس الاستهداف (§3) |
| `TITLE` | VARCHAR2(200) | عنوان الإشعار (عربي) |
| `BODY` | VARCHAR2(1000) | نص الإشعار |
| `EVENT_TYPE` | VARCHAR2(30) | `INVOICE_CREATED` / `INVOICE_UPDATED` / `ENTRY_CREATED` / `VOUCHER_CREATED` / `GENERIC` |
| `REF_TYPE` | VARCHAR2(30) | جدول المصدر: `SALES_BILL` / `ENTRY_MAIN` / `CASH_RECEIVE` / `CASH_SARF` / `BANK_RECEIVE` / `BANK_SARF` |
| `REF_ID` | NUMBER | مفتاح الصف المصدر (رقم الفاتورة/القيد/السند) |
| `STATUS` | VARCHAR2(15) | `NEW` → `PUSHED` → أرشفة. فشل نهائي: `FAILED` |
| `ATTEMPTS` | NUMBER(3) DEFAULT 0 | عدد المحاولات، سقف 5 |
| `LAST_ERROR` | VARCHAR2(500) | سبب آخر فشل (رسالة HTTP/ORA) |
| `CREATED_ON` | DATE DEFAULT SYSDATE | وقت الإنشاء بساعة أوراكل (لا خلط ساعات C13: كل الزمن هنا SYSDATE إلى SYSDATE) |
| `PUSHED_AT` | DATE | وقت آخر دفعة ناجحة للخادم |

**الفهارس:**
- `IX_APP_NOTIF_Q_STATUS ON (STATUS, NOTIF_ID)` — استعلام الدورة (`WHERE STATUS='NEW'`)؛ الفهرس الوحيد الذي يلمسه الإرسال الدوري.
- `IX_APP_NOTIF_Q_REF ON (REF_TYPE, REF_ID)` — تتبع المصدر.
- **منع التكرار لا بفهرس فريد** بل فحص داخل `ENQUEUE`: صف مطابق `(TARGET_USER_ID, EVENT_TYPE, REF_ID)` خلال آخر 60 ثانية يُتجاهل — لأن UPDATE متسلسل قد يُطلق الـ Trigger مرتين، والقيد الفريد على CREATED_ON يمنع دفعة صالحة.

### 1.2 جدول الأرشيف `APP_NOTIFICATIONS_ARCHIVE`

نسخة كاملة من أعمدة الطابور +:

| العمود | المعنى |
|---|---|
| `ARCHIVE_ID` NUMBER PK | تسلسل `SEQ_APP_NOTIF_ARC` |
| `SENT_AT` DATE | لحظة وصوله للخادم |
| `FCM_MSG_ID` VARCHAR2(200) | معرّف الرسالة من FCM (projects/*/messages/*) |
| `DELIVERED_AT` DATE | تأكيد الفتح من التطبيق (ack) |
| `RECIPIENT_COUNT` NUMBER | عدد أجهزة استلمت (مستخدم = عدة أجهزة بعد §2) |

**فهارس:** `(TARGET_USER_ID, CREATED_ON)` للصندوق، و`(STATUS)` لتقرير الفشل.

**دورة الحياة:** الإرسال الناجح ينسخ الصف إلى الأرشيف ثم يحذفه من الطابور (نفس سلوك `ARCHIVE_MSG`)؛ الفاشل يبقى حتى 5 محاولات ثم `FAILED` ويُؤرشف بعلامة فشل.

**FK:** `TARGET_USER_ID` يحمل FK إلى `APP_USERS(USER_ID)` `ON DELETE CASCADE` في الطابور والأرشيف (قرار المستخدم).

### 1.3 جدول الإعدادات `APP_NOTIF_CONFIG`

مفتاح/قيمة (`CONFIG_KEY`, `CONFIG_VALUE` VARCHAR2(200)) — البذور:
`API_BASE_URL = http://192.168.0.11:8000/api` (نفس مضيف `api_constants.dart`) · `INGEST_PATH = /notifications/ingest` · `INGEST_TOKEN = <رمز عشوائي 40 حرفاً يولَّد مرة ويُنسخ إلى .env>` · `BATCH_SIZE = 20` · `HTTP_TIMEOUT = 10` (ثوانٍ).

فصلها عن `APP_SETTINGS` لأن الأخيرة تُدار من شاشة الإعدادات وتُخزَّن مؤقتاً في `SettingsStore` (سقف 3000 بايت — فخ S7)، بينما هذه إعدادات قناة إرسال تقرؤها **أوراكل** لا Laravel.

**نقاط تحقق المرحلة 1:** تنفيذ الـ DDL بلا `ORA-04098`؛ إدراج صف اختباري يولّد `NOTIF_ID` تلقائياً؛ `USER_INDEXES` يظهر الفهارس؛ التراجع عبر `14` يعيد الحالة على بيئة اختبار؛ تسجيل كل أمر في `db_commends.md`.

---

## 2) المرحلة 1-ب — `APP_USER_DEVICES`: مصدر الأجهزة الوحيد (تفصيل كامل)

> **قرار المستخدم:** جدول أجهزة واحد يضم توكن FCM **وحقول البايومتري** المنقولة من `APP_USERS`، وكل عمليات التوكنات (تسجيل الجهاز، الدخول بالبصمة، الإشعارات) تعمل على هذا الجدول.

### 2.1 المخطط الكامل

```sql
CREATE TABLE ACCOUNTS.APP_USER_DEVICES (
  DEVICE_ID                NUMBER(10)      NOT NULL,  -- PK من تسلسل
  USER_ID                  NUMBER(10)      NOT NULL,  -- APP_USERS.USER_ID (بدون FK)
  DEVICE_TOKEN             VARCHAR2(512 BYTE)  NOT NULL,  -- sha256(rawDeviceId + ":ky_apps_biometric_v1_2026")
  DEVICE_NAME              VARCHAR2(200 BYTE),
  PLATFORM                 VARCHAR2(20 BYTE),   -- android / ios
  FCM_TOKEN                VARCHAR2(512 BYTE),  -- توكن الإشعارات (nullable حتى أول تسجيل إشعارات)
  IS_ACTIVATED             NUMBER(1) DEFAULT 0, -- 1 = جهاز فعّال للبايومتري/الإشعارات
  BIOMETRIC_ENABLED        NUMBER(1) DEFAULT 0, -- منقول من APP_USERS
  BIOMETRIC_REGISTERED_AT  DATE,                -- منقول من APP_USERS
  BIOMETRIC_LAST_USED      DATE,                -- منقول من APP_USERS
  NOTIF_ENABLED            NUMBER(1) DEFAULT 1, -- تشغيل/إطفاء الإشعارات لهذا الجهاز
  LAST_SEEN_AT             DATE,                -- آخر اتصال ناجح (يُجدد عند كل تسجيل دخول)
  NOTE                     VARCHAR2(200 BYTE),  -- ملاحظة إدارية اختيارية
  CREATED_ON               DATE DEFAULT SYSDATE,
  CONSTRAINT PK_APP_USER_DEVICES PRIMARY KEY (DEVICE_ID),
  CONSTRAINT UK_APP_USER_DEV_TOKEN UNIQUE (USER_ID, DEVICE_TOKEN),
  CONSTRAINT FK_APP_USER_DEV_USER FOREIGN KEY (USER_ID) REFERENCES APP_USERS (USER_ID) ON DELETE CASCADE
);
```

- **فهرس فريد على FCM:** في Oracle 11g يتحقق بفهرس قائم على دالة: `CREATE UNIQUE INDEX IX_APP_USER_DEV_FCM ON APP_USER_DEVICES (CASE WHEN FCM_TOKEN IS NOT NULL THEN FCM_TOKEN END)` — يمنع توكن FCM واحداً على جهازين.
- **التسلسل:** `SEQ_APP_USER_DEVICES` + Trigger `TRG_APP_USER_DEVICES_BI` (BEFORE INSERT، اسم تسلسل **غير مؤهل** داخل PL/SQL).
- **FK على USER_ID مع `ON DELETE CASCADE` — قرار المستخدم** (حذف مستخدم يزيل أجهزته؛ ويُطبَّق نفسه على `TARGET_USER_ID` في الطابور والأرشيف)، والتحقق العلائقي الإضافي في التطبيق.
- **تعدد الأجهزة:** يُنهى قيد «جهاز واحد لكل مستخدم» في البايومتري — الآن `(USER_ID, DEVICE_TOKEN)` فريد، فالمستخدم يجمع أجهزة متعددة، كل جهاز بتوكنه وبصمته وتوكن إشعاراته. **يغيّر سلوكاً قائماً** — معروض في §9 (Q3).

### 2.2 ترحيل البيانات من `APP_USERS` (سكربت واحد داخل `12_notifications_devices.sql`)

1. **إنشاء الجدول والتسلسل والـ Trigger والفهارس.**
2. **الترحيل:**
```sql
INSERT INTO APP_USER_DEVICES
  (USER_ID, DEVICE_TOKEN, DEVICE_NAME, PLATFORM,
   IS_ACTIVATED, BIOMETRIC_ENABLED, BIOMETRIC_REGISTERED_AT, BIOMETRIC_LAST_USED, CREATED_ON)
SELECT USER_ID, DEVICE_TOKEN, DEVICE_NAME, PLATFORM,
       1, NVL(BIOMETRIC_ENABLED,0), BIOMETRIC_REGISTERED_AT, BIOMETRIC_LAST_USED, SYSDATE
  FROM APP_USERS
 WHERE DEVICE_TOKEN IS NOT NULL;
```
3. **مطابقة ما بعد الترحيل:** `COUNT(*)` قبل وبعد متساويان؛ لا صف `DEVICE_TOKEN` في `APP_USERS` بلا نظير في الجدول الجديد (استعلام فرق يجب أن يعيد صفراً).
4. **ماذا يحدث لحقول `APP_USERS`؟ — قرار المستخدم المعتمد (Q2): تعطيل ناعم** — تُترك الأعمدة موجودة وتتوقف الكتابة عليها فوراً؛ وبعد أسبوع يثبت الجدول الجديد فيُنفَّذ `ALTER TABLE APP_USERS DROP COLUMN ...` في سكربت لاحق موثّق في `db_commends.md` — نقطة رجوع ممكنة طوال الأسبوع.
5. **Laravel:** `App\Models\UserDevice` على الجدول الجديد (PK `DEVICE_ID`، علاقة `USER_ID`)؛ `User.php` يزيل حقول البايومتري من `$fillable`؛ **كل** الكود الذي يقرأ `APP_USERS.DEVICE_TOKEN` يتحوّل إلى `UserDevice`: `AuthController@registerBiometric`، `biometricLogin`، `revokeBiometric`، وحدود IBAC في الاختبارات.
6. **العقد يبقى سالماً:** قيمة `DEVICE_TOKEN` لا تتغير أبداً (`sha256("$rawDeviceId:ky_apps_biometric_v1_2026")` — عقد ثابت مع الخادم). فقط **مكان التخزين** يتغير؛ الأجهزة المسجّلة قديماً تعمل بالبصمة بلا إعادة تسجيل لأن القيمة نفسها وجدت في الجدول الجديد.
7. **الاختبارات تتكيف:** أي اختبار Pest يلمس أعمدة البايومتري يتحول إلى `UserDevice`؛ يُضاف اختبار ترحيل يقارن عدد الصفوف (يعمل حيث أوراكل متاحة فقط، كبقية الاختبارات).

**نقاط تحقق المرحلة 1-ب:** الترحيل في معاملة واحدة؛ العدّ متطابق؛ دخول بالبصمة على جهاز مُسجَّل قديماً ينجح **بعد** إعادة توجيه الكود للجدول الجديد؛ تسجيل جهاز جديد يُدرج صف `IS_ACTIVATED=1`؛ توكن FCM واحد لا يقبل في جهازين (اختبار الفهرس الدالّي).

---

## 3) المرحلة 2 — Triggers الأحداث (الفواتير والقيود والسندات)

**الملف:** `kyApp_API/database/oracle/11_notifications_triggers_events.sql`

| Trigger | الجدول | الحدث | نص الإشعار |
|---|---|---|---|
| `TRG_SALES_BILL_NOTIF_AI` | `SALES_BILL` | AFTER INSERT | «فاتورة بيع جديدة رقم {BILL_NO} للعميل {اسم}» |
| `TRG_SALES_BILL_NOTIF_AU` | `SALES_BILL` | AFTER UPDATE OF (أعمدة الإجمالي/الحالة) | «تعديل على الفاتورة رقم X» |
| `TRG_ENTRY_SUB_NOTIF_AI` | `ENTRY_SUB` (القيود الفرعية — قرار المستخدم) | AFTER INSERT | «قيد جديد سطر رقم X — الحساب {ACC_NO}» |
| `TRG_CASH_RECEIVE_NOTIF_AI` | `CASH_RECEIVE` | AFTER INSERT | «سند قبض جديد رقم X بمبلغ Y» |
| `TRG_CASH_SARF_NOTIF_AI` | `CASH_SARF` | AFTER INSERT | «سند صرف جديد رقم X» |
| `TRG_BANK_RECEIVE_NOTIF_AI` / `TRG_BANK_SARF_NOTIF_AI` | `BANK_RECEIVE` / `BANK_SARF` | AFTER INSERT | سندات بنكية |

**قواعد صارمة:**

1. **كل Trigger يستدعي `KY_NOTIFICATIONS.ENQUEUE(p_event_type, p_ref_type, p_ref_id, p_acc_no, p_title, p_body)` فقط** — لا INSERT خام ولا استعلام ثقيل داخل الـ Trigger. الحزمة هي نقطة منطق الترميز والتحقق ومنع التكرار.
2. **تحديد المستهدفين — قرار المستخدم: الاستهداف برقم الحساب المالي.** المستهدف هو **صاحب الحساب المالي المرتبط بالفاتورة/القيد/السند**: يُمرَّر رقم الحساب (`p_acc_no`) من `:new`، وتبحث `NOTIF_TARGET_USERS(p_ref_type, p_ref_id, p_acc_no)` داخل الحزمة عن المستخدم الموظف الذي **يمتلك** هذا `ACC_NO`؛ وإن لم يوجد مالك فخطة استثنائية: أصحاب صلاحية الوحدة + `IS_ADMIN`. لا استعلام على الجدول المُشغِّل داخل الـ Trigger (منع MUTATING TABLE) — رقم الحساب يُمرَّر نصاً من `:new`.
3. **القيد — قرار المستخدم:** Trigger القيود يُنشأ على **`ENTRY_SUB` (القيود الفرعية)** لا `ENTRY_MAIN`، لأن الحساب المرتبط بكل سطر قيد هو سطره الفرعي؛ فيُولّد إشعاراً بسطر القيد وحسابه ورقم القيد الأب (`ENTRY_NO` من `:new`).
4. **بلا حلقات:** الـ Triggers تكتب فقط في جداول الإشعارات، وجداول الإشعارات مستبعدة من Triggers أحداث.
5. **على الفشل — قرار المستخدم المعتمد (Q1):** ابتلع داخل الـ Trigger (`EXCEPTION WHEN OTHERS THEN NULL`) — **لا يفشل إدراج الفاتورة الأصلية أبداً**، مع كتابة صف `GENERIC` بـ `TARGET_USER_ID = NULL` يحمل نص الخطأ إن أمكن (يُراقب دورياً).

**نقاط تحقق المرحلة 2:** إدراج فاتورة/قيد تجريبي **بموافقة المستخدم** (كتابة على جداول ERP حية ممنوعة بلا إذن — قاعدة `FinanceWriteSmokeTest` / `FINANCE_WRITE_SMOKE=1`) يولّد صف إشعار لكل مستهدف؛ التعديل يولّد إشعار تعديل؛ استدعاءان متقاربان لنفس `REF_ID` لا يكرر الصف؛ فشل الإشعار لا يفشل الفاتورة.

---

## 4) المرحلة 3 — Procedure والجدولة

**الملف:** `kyApp_API/database/oracle/10_notifications_dispatcher.sql`

**حزمة `KY_NOTIFICATIONS`** (نمط `W_MSG_DISPATCHER`):

| الوحدة | الدور |
|---|---|
| `ENQUEUE(...)` | نقطة الإدراج الموحدة — منع التكرار + `NOTIF_TARGET_USERS` + إدراج الدفعة |
| `GET_CONFIG(p_key)` | يقرأ من `APP_NOTIF_CONFIG` مع كاش جلسة |
| `PUSH_QUEUE` | الدورة: `WHERE STATUS='NEW' AND ROWNUM <= BATCH_SIZE`، لكل صف يبني JSON ويستدعي `SEND_ONE` |
| `SEND_ONE` | `UTL_HTTP.begin_request(API_BASE_URL||INGEST_PATH, 'POST', 'application/json')` + ترويسة `X-Notification-Ingest-Token`؛ مهلة `HTTP_TIMEOUT`؛ عند HTTP 200 و`"success":true` يرفع الحالة، ينسخ للأرشيف، يحذف من الطابور، ويحفظ `FCM_MSG_ID` من الرد |
| `ARCHIVE_ROW` | النسخ إلى الأرشيف ثم حذف الطابور |
| `RECOVER_STUCK` | الصفوف `NEW` بعد 30 دقيقة بمحاولات تامة → `FAILED` |

**بنية JSON المُرسلة:**
```json
{ "notifications": [
   { "notif_id": 12, "user_id": 3, "title": "فاتورة بيع جديدة", "body": "فاتورة رقم 105",
     "event_type": "INVOICE_CREATED", "ref_type": "SALES_BILL", "ref_id": 105,
     "created_on": "2026-12-12 10:30:00" } ] }
```

- **ACL لـ `UTL_HTTP` (`13_notifications_acl.sql`):** أوراكل 11g ترفض `UTL_HTTP` لعنوان بلا ACL. **يُتحقق أولاً** من ACL قائم (نظام واتساب يرسل فعلاً إلى `127.0.0.1:2785` — إن غطّى ACL المضيف الصحيح يُعاد استخدامه)، وإلا يُنشأ `DBMS_NETWORK_ACL_ADMIN.assign_acl`/`append_host_ace` لعنوان `192.168.0.11` منفذ 8000 للمخطط `ACCOUNTS`. تنفيذ بصلاحية DBA وبموافقة صريحة.
- **مهمة `DBMS_SCHEDULER`:**
```sql
DBMS_SCHEDULER.CREATE_JOB(
  job_name        => 'KY_SEND_NOTIF',
  job_type        => 'PLSQL_BLOCK',
  job_action      => 'begin KY_NOTIFICATIONS.PUSH_QUEUE; end;',
  repeat_interval => 'FREQ=SECONDLY; INTERVAL=15',
  enabled         => TRUE);
```
كل 15 ثانية (بين واتساب 50 ثانية وSMS 3 ثوانٍ — فوري عملياً بلا إغراق). المهمة باسم `KY_` تحميها قواعد D2/D3 القائمة في واجهة المهام.
- **`MAX_RUN_DURATION` 30 ثانية** على المهمة حتى لا تتكدس الدورات على HTTP متأخر (درس D4 في نظام SMS).
- **الساعة:** كل الزمن هنا `SYSDATE` (أوراكل) — فخ C13 (خلط ساعة PHP/Oracle) غير موجود في هذا المسار.

**نقاط تحقق المرحلة 3:** `PUSH_QUEUE` يدوياً بوجود Laravel يعمل يُرسل JSON ويؤرشف الصف؛ إيقاف Laravel → `ATTEMPTS` يزيد و`LAST_ERROR` يُكتب؛ بعد 5 محاولات الصف `FAILED`؛ `USER_SCHEDULER_JOB_RUN_DETAILS` تُظهر دورات ناجحة.

---

## 5) المرحلة 4 — الخادم (Laravel API)

**ملفات جديدة في `kyApp_API`:**

| الملف | الدور |
|---|---|
| `app/Http/Controllers/Notification/NotificationIngestController.php` | استقبال دفعة أوراكل، تحقق الرمز، تنظيف العربية، إرسال FCM |
| `app/Http/Controllers/Notification/NotificationDeviceController.php` | تسجيل/تحديث/إلغاء توكن الجهاز من التطبيق (على `APP_USER_DEVICES.FCM_TOKEN`) |
| `app/Http/Controllers/Notification/NotificationInboxController.php` | صندوق الأرشيف + ack + تبديل NOTIF_ENABLED |
| `app/Support/Notifications/FcmSender.php` | غلاف FCM HTTP v1: OAuth2 بحساب خدمة Google (`FIREBASE_CREDENTIALS` في `.env`)، بناء الرسالة، تحليل الرد، اكتشاف `UNREGISTERED` |
| `app/Models/UserDevice.php` | على `APP_USER_DEVICES` (PK `DEVICE_ID`) — مصدر الجهاز الوحيد |
| `config/notifications.php` + `.env` | `FIREBASE_CREDENTIALS`، `NOTIF_INGEST_TOKEN` |
| `routes/api.php` (إضافة) | المسارات أدناه |
| `composer require kreait/laravel-firebase` | **اعتماد جديد — ضمن الموافقة على الخطة** |

**المسارات:**

| المسار | الحماية | الدور |
|---|---|---|
| `POST /api/notifications/ingest` | ترويسة `X-Notification-Ingest-Token` (D8) — بلا جلسة، مصدره قاعدة | لكل صف: أجهزة `IS_ACTIVATED=1` و`NOTIF_ENABLED=1` و`FCM_TOKEN` غير فارغ للمستهدف → `FcmSender::send()` لكل توكن → `{"success":true,"results":[{notif_id, fcm_msg_id, sent:1}]}` |
| `POST /api/auth/device/register` | `auth:sanctum` | التطبيق بعد دخول ناجح: `{device_token, fcm_token, platform, device_name}` — يُنشئ/يُحدّث صفاً في `APP_USER_DEVICES` (`UK (USER_ID, DEVICE_TOKEN)` يفصل التحديث عن الإدراج) ويستبدل توكن FCM لنفس الجهاز |
| `POST /api/auth/device/unregister` | `auth:sanctum` | عند الخروج الكامل: يصفّر `FCM_TOKEN` ويُبقي صف البايومتري |
| `GET /api/notifications/inbox?page=&limit=` | `auth:sanctum` + `permission:notifications.view` | سحب الأرشيف؛ ترقيم يدوي `page/limit` بغلاف `meta {total, page, limit, pages}` (نمط الجيران) |
| `POST /api/notifications/{id}/ack` | `auth:sanctum` | تأكيد الفتح → `DELIVERED_AT` في الأرشيف |
| `POST /api/notifications/settings` | `auth:sanctum` + `permission:notifications.update` | تبديل `NOTIF_ENABLED` للجهاز الحالي |

**تدفق الـ Ingest بالترتيب:** تحقق الرمز (timing-safe) → تحقق بنية JSON (`notifications` مصفوفة ≤ 50) → `ArabicEncoding::cleanData()` على كل `title`/`body` (عقد القراءة C1، مرة واحدة) → لكل إشعار: جلب التوكنات → FCM HTTP v1 (`notification` + `data` معاً، أولوية `high`، وفي `data`: `event_type`, `ref_type`, `ref_id`) → التوكن المرفوض `UNREGISTERED` يُعطَّل (`IS_ACTIVATED=0`, `FCM_TOKEN=NULL`) → `ActivityLogger` يقيّد الدفعة → الرد بغلاف موحد ثنائي اللغة. كل استعلام Oracle عبر oci8 بالـ binding، والترقيم يدوي كما هو العرف، والرسائل عربية/إنجليزية.

**نقاط تحقق المرحلة 4:** Pest: ingest برمز خاطئ/غائب → 401؛ دفعة بلا توكنات → نجاح بصفر إرسال؛ رسالة تجريبية تصل جهاز حقيقي؛ توكن مرفوض يُعطَّل؛ تسجيل جهاز يستبدل التوكن القديم ولا يكرر الصف؛ `FcmSender` unit test بلا شبكة (Fake)؛ `vendor/bin/pint --dirty --format agent`؛ توسيع `BusinessRoutesSealedTest` ليشمل المسارات الجديدة.

---

## 6) المرحلة 5 — التطبيق (Flutter)

**اعتمادات جديدة في `pubspec.yaml`:** `firebase_core`, `firebase_messaging`, `flutter_local_notifications`.

**ملفات الميزة:**

| الملف | الدور |
|---|---|
| `lib/core/notifications/notification_bootstrap.dart` | `Firebase.initializeApp()` مرة واحدة + تهيئة `flutter_local_notifications` + تسجيل المعالجات؛ يُستدعى من `main()` بعد `ensureInitialized()` |
| `lib/core/notifications/background_handler.dart` | معالج الخلفية بعلامة `@pragma('vm:entry-point')` (شرط firebase_messaging: دالة top-level في ملف root مستقل) — يعرض إشعاراً محلياً |
| `lib/features/notifications/data/models/app_notification_model.dart` | نموذج الرسالة (`event_type`, `ref_type`, `ref_id`) — قراءة مزدوجة المفتاح + `_parseString` ككل النماذج |
| `lib/features/notifications/data/repositories/notification_repository.dart` | `registerDevice`, `unregister`, `fetchInbox`, `ack`, `setNotifEnabled` — الطبقة الوحيدة التي تلمس Dio (المزودات العالمية من `authNotifierProvider` ككل الميزات) |
| `lib/features/notifications/presentation/providers/notifications_provider.dart` | Notifier للصندوق + عدّاد غير المقروء + `refreshNow()`، بنمط `Notifier` (المفضّل للكود الجديد) و`CancelToken` عند الإلغاء |
| `lib/features/notifications/presentation/screens/notifications_inbox_screen.dart` | صندوق الإشعارات — يُدفع بـ `Navigator.push` (لا مسار GoRouter) |
| `lib/features/notifications/presentation/widgets/notification_navigator.dart` | عند الضغط: يوجّه حسب `ref_type` إلى شاشة المرجع (فاتورة/قيد/سند) |
| تعديل `portal_sections.dart` | قسم جديد بكود `notifications.view` — **سجل الأقسام الوحيد** (الدرج + الشريط + لوحة الرئيسية تقرأه تلقائياً) |
| تعديل `AuthNotifier` | بعد `login`/`biometricLogin` ناجح: `registerDevice`؛ **عند الخروج: لا يُلغى تسجيل الجهاز** (قرار Q5 أدناه) — الجهاز يبقى مستعداً للإشعارات إن كان آخر جهاز نشط للمستخدم ولم يسجل مستخدم آخر عليه بجلسة أحدث |
| تعديل `permission_codes.dart` | `Perm.notificationsView`, `Perm.notificationsUpdate` — ASCII فقط، وأكوادها تُبذر في `APP_PERMISSIONS` عبر `15_notifications_permissions.sql` |

**قناة الاستماع الفوري (Foreground):** `FirebaseMessaging.onMessage` → إشعار محلي فوري عبر `flutter_local_notifications` بقناة `ky_notifications` عالية الأولوية — FCM وحده لا يعرض شيئاً والتطبيق مفتوح.

**الخلفية (التطبيق بالخلفية أو مقتول):** `FirebaseMessaging.onBackgroundMessage` من ملف root؛ على أندرويد FCM يستقبل عبر Service مستقلة يعمل حتى بعد قتل التطبيق، وعلى iOS عبر APNs. الرسالة تحمل `notification` + `data` معاً وأولوية `high` ليستيقظ الجهاز فوراً. عند الضغط: `getInitialMessage()` (فتح التطبيق من الإشعار) أو `onMessageOpenedApp` (بالخلفية) → `NotificationNavigator` يفتح شاشة المرجع.

**الصلاحيات والتسجيل:**
- طلب `requestPermission(alert, badge, sound)` بعد أول تسجيل دخول ناجح فقط؛ أندرويد 13+ يطلب `POST_NOTIFICATIONS` وقت التشغيل من الحزمة نفسها (بلا إدخال مانيفست يدوي)؛ iOS يحتاج وصفاً عربياً في Info.plist.
- تسجيل التوكن بعد **كل** دخول (توكن FCM يتجدد عند مسح النظام للبيانات أو استعادة الجهاز) — الاستدعاء متكرر آمن لأن الخادم يحدّث الصف نفسه (`UK (USER_ID, DEVICE_TOKEN)`).
- **إلزامي قبل الإصدار:** إضافة `INTERNET` إلى `AndroidManifest.xml` الرئيسي (فجوة S6 القائمة)، وضبط `applicationId` قبل إنشاء مشروع Firebase — `com.example.ky_apps` لا يصلح للإصدار والتبديل قرار منفصل يُعرض على المستخدم.
- **الخروج (Q5 — قرار المستخدم):** `logout()` يستدعي `updateLastSeen` فقط ولا `unregister`؛ `unregister` يُستدعى فقط عند تغيير جهاز، والخادم يطبّق شرطي القاعدة: الجهاز يبقى `NOTIF_ENABLED` ما دام آخر جهاز نشط لمستخدمه، ويُسحب توكنه من مستخدم سابق إذا سجل مستخدم آخر بنفس الجهاز بجلسة أحدث (استلام الـ FCM_TOKEN في التسجيل الجديد يصفّره من الصف القديم).
- **الحد الأدنى:** `minSdk 23` القائم يغطي الحزم الثلاث — لا تغيير.

**نقاط تحقق المرحلة 5:** `flutter analyze` نظيف؛ اختبارات للنموذج والمستودع (بلا شبكة) وتمديد `responsive_layout_test.dart` لشاشة الصندوق (نمط اختبار الفائض المتكرر)؛ على جهاز أندرويد حقيقي: الدخول يصل التوكن إلى `APP_USER_DEVICES`؛ إدراج فاتورة تجريبية يولّد إشعاراً يصل في **الحالات الثلاث: التطبيق مفتوح / بالخلفية / مقتول**؛ الضغط يفتح الشاشة الصحيحة؛ الـ ack يسجّل `DELIVERED_AT`.

---

## 7) تدفق الإشعار كاملاً — من القاعدة إلى الهاتف (نسخة الاستهداف بالحساب المالي)

```
1. محاسب يُدخل فاتورة في نظام المؤسسة/التطبيق
2. TRG_SALES_BILL_NOTIF_AI ──► KY_NOTIFICATIONS.ENQUEUE(... p_acc_no=حساب الفاتورة ...)
3. NOTIF_TARGET_USERS يبحث عن مستخدم يمتلك ACC_NO المطابق ──► صفّ في APP_NOTIFICATIONS_QUEUE لكل مستهدف
4. KY_SEND_NOTIF (كل 15 ثانية) ──► KY_NOTIFICATIONS.PUSH_QUEUE ──► SEND_ONE
5. UTL_HTTP POST /api/notifications/ingest (JSON + X-Notification-Ingest-Token)
6. Laravel: تحقق الرمز → cleanData() → جلب FCM_TOKEN من APP_USER_DEVICES → FCM HTTP v1 (high)
7. FCM/APNs ──► الهاتف: onMessage (مفتوح) / onBackgroundMessage (خلفية/مقتول) → إشعار محلي
8. نجاح: الصف يُنسخ إلى APP_NOTIFICATIONS_ARCHIVE (+FCM_MSG_ID) ويحذف من الطابور
9. فشل: ATTEMPTS++ + LAST_ERROR؛ بعد 5 محاولات → FAILED (وRECOVER_STUCK يعالج العالق)
10. الضغط على الإشعار ──► NotificationNavigator يفتح شاشة ref_type/ref_id
11. ack ──► POST /notifications/{id}/ack ──► DELIVERED_AT في الأرشيف
```

---

## 8) ترتيب التنفيذ والتحقق الإجمالي

| # | الخطوة | المخرجات | بوابة التحقق |
|---|---|---|---|
| 1 | DDL الجداول (§1) | `09_notifications_schema.sql` | إدراج اختباري يولّد معرّفاً؛ الفهارس موجودة |
| 2 | `APP_USER_DEVICES` + الترحيل (§2) | `12_notifications_devices.sql` + UserDevice + تحويل البايومتري | العدّ متطابق؛ دخول بالبصمة القديم ينجح؛ توكن FCM فريد |
| 3 | Triggers الأحداث (§3) | `11_notifications_triggers_events.sql` | حدث تجريبي (بإذن) يولّد إشعارات بلا إفشال الفاتورة |
| 4 | الحزمة + ACL + Job (§4) | `10` + `13_notifications_acl.sql` | PUSH_QUEUE يدوياً يصل Laravel؛ Job يعمل؛ الفشل يزيد المحاولات |
| 5 | الخادم (§5) | Controllers + FcmSender + routes + config | Pest + BusinessRoutesSealedTest؛ رسالة تصل جهاز حقيقي |
| 6 | التطبيق (§6) | ميزة notifications + pubspec + أكواد صلاحيات | analyze نظيف؛ وصول فوري بالحالات الثلاث؛ التنقل عند الضغط |
| 7 | الطرف إلى الطرف | — | فاتورة حقيقية → إشعار على الهاتف خلال ≤ 20 ثانية؛ توثيق `db_commends.md` |

---

## 9) القرارات المعتمدة من المستخدم (مُقرَّرة — مرجع التنفيذ)
> **تم الحسم في 2026-12-12 — هذه ليست خيارات معلّقة بعد الآن:**
| # | القرار | الخيار الموصى به |
|---|---|---|
| Q1 | فشل Trigger الإشعار | **مُقرَّر:** ابتلع الصمت — لا يفشل إدراج الفاتورة الأصلية أبداً، مع صف GENERIC يحمل نص الخطأ |
| Q2 | أعمدة البايومتري في APP_USERS بعد الترحيل | **مُقرَّر:** تعطيل ناعم أسبوعاً (بلا كتابة) ثم DROP موثّق |
| Q3 | تعدد الأجهزة | **مُقرَّر:** يُسمح لمستخدم واحد بأكثر من جهاز نشط — ومراجعة شاشة الجلسات/الأجهزة في الإدارة |
| Q4 | من يُستهدف في كل حدث | **مُقرَّر (بقرار الاستهداف):** صاحب الحساب المالي المرتبط بالحدث عبر ACC_NO، وإن لا مالك: أصحاب صلاحية الوحدة + IS_ADMIN |
| Q5 | جهاز مستخدم خرج/أُخرِج | **مُقرَّر:** يبقى مستعداً للإشعارات إن كان آخر جهاز نشط للمستخدم ولم يسجل مستخدم آخر عليه بجلسة أحدث (استلام التوكن في تسجيل جديد يصفّره من الصف القديم) |

**افتراضات:** خادم Laravel على الشبكة يصل إليه أوراكل عبر `UTL_HTTP`؛ حساب Firebase مشروع جديد يُربط بـ `applicationId` بعد تعديله؛ بيانات حساب خدمة Google في `.env` فقط ولا تُكومِت أبداً؛ كل DDL يُسجَّل في `db_commends.md`؛ لا commit إلا بطلب المستخدم؛ اختبار iOS يُؤجَّل لجهاز Apple متاح.
