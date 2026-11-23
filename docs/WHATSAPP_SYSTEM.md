# نظام إرسال رسائل واتساب — التوثيق الكامل

> **المؤسسة:** مؤسسة الكبودي للخياطة الرجالية
> **قاعدة البيانات:** Oracle 11.2.0.1 — المخطط `ACCOUNTS` — قاعدة `orcl`
> **البوابة:** OpenWA (NestJS + whatsapp-web.js) — `http://127.0.0.1:2785`
> **الجلسة الرسمية:** `kywhatsapi1` — الرقم `967780154000`
> **إصدار حزمة التوزيع:** `W_MSG_DISPATCHER 2.0.0`

---

## 1. نظرة عامة

النظام يرسل رسائل واتساب انطلاقًا من سجلات تُدخل في جدول طابور داخل أوراكل. لا يتصل أوراكل بواتساب مباشرة، بل يفوّض الإرسال إلى بوابة محلية (OpenWA) عبر HTTP، والبوابة تتحكم بمتصفح واتساب وبالجلسة.

```
┌──────────────────┐   1) صف جديد    ┌──────────────┐
│  نظام المؤسسة    │ ──────────────► │ W_MSG_QUEUE  │
│  (فواتير/سندات)  │                 └──────┬───────┘
└──────────────────┘                        │ 2) كل 50 ثانية
                                            ▼
                                  ┌────────────────────┐
                                  │ W_MSG_DISPATCHER   │ 3) يستلم الصف
                                  │   .PUSH_QUEUE      │    ويقفل عليه
                                  └─────────┬──────────┘
                                            │ 4) HTTP POST
                                            ▼
                                  ┌────────────────────┐
                                  │  بوابة OpenWA      │ 5) فحص التكرار
                                  │ 127.0.0.1:2785     │    في Postgres
                                  └─────────┬──────────┘
                                            │ 6) إرسال فعلي
                                            ▼
                                  ┌────────────────────┐
                                  │  واتساب / الهاتف   │
                                  └────────────────────┘
                                            │ 7) نتيجة
                                            ▼
                                  ┌────────────────────┐
                                  │ W_MSG_ARCHIVE      │
                                  │ + ATTEMPT_LOG      │
                                  └────────────────────┘
```

**المبدأ الأساسي:** أوراكل هي المصدر الوحيد للحقيقة، والطابور هو نقطة العبور، والبGateway تنفّذ فقط ولا تقرر. كل قرار (إعادة محاولة، إغلاق، أرشفة) يُتخذ داخل `W_MSG_DISPATCHER`.

---

## 2. المكوّنات

| المكوّن | النوع | الدور |
|---|---|---|
| `W_MSG_QUEUE` | جدول | الطابور: الرسائل التي تنتظر الإرسال |
| `W_MSG_ARCHIVE` | جدول | أرشيف نهائي لكل رسالة خرجت من الطابور |
| `W_MSG_CONFIG` | جدول | مفاتيح الضبط (14 مفتاحًا) |
| `W_MSG_TEMPLATE` | جدول | نصوص الرسائل الجاهزة (رسالة الترحيب) |
| `W_WELCOME_SENT` | جدول | سجل «من أُرسل له الترحيب» — مرة واحدة للأبد |
| `W_NUMBER_CACHE` | جدول | كاش فحص وجود الرقم على واتساب |
| `W_MSG_ATTEMPT_LOG` | جدول | سجل كل محاولة إرسال بمستوى تشخيصي |
| `W_MSG_STATUS_HIST` | جدول | تاريخ تغيّر حالة كل رسالة |
| `W_MSG_QUEUE_BI` | مشغّل | يولّد `REQUEST_ID` والقيم الافتراضية عند الإدراج |
| `W_MSG_QUEUE_STATUS_AU` | مشغّل | يسجّل تغيّر الحالة في `W_MSG_STATUS_HIST` |
| `W_MSG_DISPATCHER` | حزمة | العقل المدبّر: الاستلام، الإرسال، التصنيف، الإعادة |
| `SENDWHATSAPPAPI` | حزمة | طبقة HTTP فوق `UTL_HTTP` |
| `SendWhatsappAPI` | Java | بناء الطلب وإرساله وقراءة الرد |
| `SEND_TEXT_RID` / `SEND_CONTACT_RID` | دالتان | إرسال مباشر بمعرّف طلب (اختبار/طوارئ) |
| `V_W_MSG_STUCK` | عرض | الرسائل العالقة (`DEAD` / `UNKNOWN`) |
| `W_SEND_MSG` | وظيفة | `PUSH_QUEUE` كل 50 ثانية |
| `W_SEND_MSG_F` | وظيفة | `RETRY_DEFERRED` كل 560 ثانية |

---

## 3. جداول قاعدة البيانات

### 3.1 `W_MSG_QUEUE` — الطابور

الأعمدة الأصلية (يستخدمها نظام المؤسسة عند الإدراج):

| العمود | النوع | المعنى |
|---|---|---|
| `ID` | NUMBER | معرّف الرسالة — يُدخله نظام المؤسسة |
| `MSG_TEXT` | VARCHAR2 | نص الرسالة |
| `MOBILE_NO` | NUMBER | رقم المستلم بصيغة دولية بلا `+` (9677…) |
| `IS_SENT` | VARCHAR2 | `N` جديد، `Y` أُرسل، `DUP` مكرر |
| `CREATED_AT` / `CREATED_BY` | DATE / VARCHAR2 | بيانات الإنشاء |
| `SERVICE_ID` / `PROVIDER_ID` | NUMBER | `3` / `1` — مفتاح إعدادات الاتصال في `GET_API_CONFIG` |
| `CUSTOMER_NAME` | VARCHAR2 | اسم المستلم (يُستخدم في جهة الاتصال) |
| `FILE_PATH` / `FILE_NAME` / `FILE_TYPE` | VARCHAR2 | مرفق؛ `TEXT` للرسائل النصية |
| `CAPTION` | VARCHAR2 | تعليق المرفق |

الأعمدة التي أضافها نظام التوزيع:

| العمود | المعنى |
|---|---|
| `REQUEST_ID` | **البصمة الفريدة** — يُولّدها المشغّل، تُرسل للبوابة كـ`clientRequestId` |
| `STATUS` | حالة المعالجة: `NEW`, `SENT`, `TRANSIENT_*`, `PERMANENT_ERR`, `UNKNOWN`, `DEAD` |
| `ATTEMPTS` | عدد المحاولات |
| `NEXT_ATTEMPT_AT` | موعد المحاولة القادمة (تأخير تصاعدي) |
| `CLAIMED_BY` / `CLAIMED_AT` | من استلم الصف ومتى |
| `SENDING_AT` | لحظة بدء الإرسال الفعلي |
| `PROVIDER_MSG_ID` | معرّف الرسالة في واتساب |
| `SEND_LOCK` | قفل الإرسال (`Y` = مشغول) — يمنع معالجة متزامنة |
| `REVIVE_COUNT` / `REVIVED_AT` | عدد مرات إحياء الرسالة الميتة |
| `LAST_ERROR_CODE` / `ERROR_MSG` | آخر خطأ |
| `DEDUP_KEY` | مفتاح منع التكرار القديم (غير مستخدم بعد إيقاف نافذة النص) |
| `REF_TYPE` / `REF_ID` | مرجع اختياري لسجل المصدر (فاتورة/سند) |

### 3.2 `W_MSG_ARCHIVE` — الأرشيف

نسخة من صف الطابور + `ERROR_MSG`. لا يوجد عمود حالة؛ الحالة تُقرأ من `IS_SENT`:
`Y` = أُرسلت، `DUP` = مكررة، `N` = فشلت نهائيًا.

### 3.3 `W_MSG_CONFIG` — الضبط

| المفتاح | القيمة الحالية | المعنى |
|---|---|---|
| `BATCH_SIZE` | 20 | أقصى عدد رسائل في الدورة |
| `CYCLE_SECONDS` | 20 | دورية الدورة |
| `MAX_ATTEMPTS` | 3 | أقصى محاولات قبل `DEAD` |
| `MAX_PER_MINUTE` | 3 | سقف الإرسال في الدقيقة |
| `MAX_CONSECUTIVE_ERRORS` | 3 | قاطع الدائرة: يوقف الدورة بعد 3 أخطاء متتالية |
| `DEDUP_WINDOW_MIN` | **0** | نافذة منع تكرار النص — **معطّلة** (انظر §9) |
| `REQUEST_ID_ENABLED` | **Y** | تفعيل إرسال البصمة للبوابة |
| `DEAD_RETRY_HOURS` | 1 | أقل عمر للرسالة الميتة قبل إحيائها |
| `DEAD_MAX_REVIVE` | 2 | أقصى مرات إحياء |
| `DEAD_RETRY_BATCH` | 50 | حجم دفعة الإحياء |
| `STALE_CLAIM_MIN` | 10 | تحرير الاستلام إذا تجاوز 10 دقائق |
| `WELCOME_ENABLED` | Y | إرسال رسالة ترحيب |
| `NUMBER_CACHE_DAYS` | 30 | صلاحية كاش الأرقام |
| `CONTACT_CACHE_DAYS` | 900 | صلاحية كاش جهات الاتصال |

### 3.4 `W_WELCOME_SENT`

`(MOBILE_NO, SENT_AT)` — وجود الرقم يعني أن الترحيب أُرسل، فلا يُعاد أبدًا.

### 3.5 `W_NUMBER_CACHE`

`(MOBILE_NO, EXISTS_ON_WA, CHECKED_AT, ...)` — يوفّر آلاف نداءات الفحص.

### 3.6 `W_MSG_ATTEMPT_LOG`

`(LOG_ID, MSG_ID, ATTEMPT_NO, AT, STAGE, RESULT_CODE, HTTP_CODE, DURATION_MS, PROVIDER_MSG_ID, ERROR_TEXT)` — كل محاولة تُسجَّل هنا. هذا الجدول هو المرجع عند التحقيق في أي تكرار.

### 3.7 `W_MSG_STATUS_HIST`

`(HIST_ID, MSG_ID, OLD_STATUS, NEW_STATUS, CHANGED_AT, CHANGED_BY, NOTE)` — يُكتب بواسطة المشغّل `W_MSG_QUEUE_STATUS_AU`.

---

## 4. المشغّلات

### `W_MSG_QUEUE_BI` — قبل الإدراج

1. تعبئة القيم الافتراضية: `CREATED_AT`, `UPDATED_AT`, `IS_SENT='N'`, `STATUS='NEW'`, `NEXT_ATTEMPT_AT=SYSDATE`.
2. توليد `REQUEST_ID` إذا كان فارغًا:

```
REQUEST_ID = 'WMSG-' || ID || '-' || TO_CHAR(
               DBMS_UTILITY.GET_HASH_VALUE(
                 ID || '|' || MOBILE_NO || '|' || MSG_TEXT || '|' || FILE_NAME
               , 1, 1073741823), 'FMXXXXXXXX')
```

مثال حقيقي: `WMSG-995002-F732D79`.

**خصائص البصمة:**
- حتمية: نفس (المعرّف، الرقم، النص، الملف) ⇒ نفس البصمة دائمًا.
- التغيير في أي عنصر ⇒ بصمة مختلفة ⇒ رسالة جديدة مشروعة.
- لا تعتمد على الوقت ولا على `SYS_GUID` ⇒ تصمد أمام إعادة التشغيل.

### `W_MSG_QUEUE_STATUS_AU` — بعد التحديث

يسجّل الانتقال في `W_MSG_STATUS_HIST` عندما يتغيّر `STATUS`.

---

## 5. حزمة `W_MSG_DISPATCHER`

### الإجراءات العامة

| الإجراء | الدور |
|---|---|
| `PUSH_QUEUE` | نقطة الدخول: يحرّر الاستلامات الميتة، يضبط الإيقاع، يستدعي `RUN_CYCLE` |
| `RUN_CYCLE(LIMIT)` | يستلم دفعة من الطابور ويعالج كل صف عبر `PROCESS_ONE` |
| `RESET_STALE_CLAIMS` | يحرّر أي صف استُلم قبل أكثر من `STALE_CLAIM_MIN` دقيقة |
| `REQUEUE(ID)` | يُعيد رسالة فاشلة إلى الطابور يدويًا |
| `RESOLVE_UNKNOWN(ID, AS_SENT)` | يحسم رسالة `UNKNOWN` (أُرسلت أم لا) |
| `RETRY_DEFERRED` | يُحيي الرسائل الميتة ذات الأخطاء العابرة فقط |
| `PENDING_COUNT` | عدد الرسائل المنتظرة |

### الإجراءات الداخلية المهمة

| الإجراء | الدور |
|---|---|
| `PROCESS_ONE` | يوزّع حسب `FILE_TYPE`: `TEXT` / `CONTACT` / `DOCUMENT` / `IMAGE` |
| `SEND_TEXT_PLAIN` / `SEND_TEXT_RID` | إرسال نص، مع أو بدون بصمة |
| `SEND_CONTACT` / `SEND_CONTACT_RID` | إرسال جهة اتصال (vCard) |
| `SEND_DOCUMENT` / `SEND_IMAGE` | إرسال مرفق |
| `SEND_WELCOME` | إرسال رسالة الترحيب مرة واحدة |
| `SESSION_READY` | يتحقق أن الجلسة `ready` قبل الإرسال |
| `CHECK_NUMBER` / `ENSURE_CONTACT` | فحص الرقم وإضافة جهة الاتصال |
| `CLOSE_ARCHIVE` | ينقل الصف إلى الأرشيف بحالة نهائية |
| `SET_RETRY` / `SET_DEAD` / `MARK_UNKNOWN` | تحديد مصير الرسالة |
| `CFG` / `CFG_N` | قراءة الضبط |
| `LOG_ATTEMPT` | كتابة سطر في `W_MSG_ATTEMPT_LOG` |

### تصنيف الردود

| الشرط | التصنيف | النتيجة |
|---|---|---|
| HTTP 201 + `messageId` | `OK` | أرشفة `Y` |
| HTTP 400 / 404 / 413 / 414 | `DEAD` | خطأ دائم — لا إعادة |
| **HTTP 409** | **`UNKNOWN`** | **لا إعادة** (الطلب قيد التنفيذ أو مُنع) |
| HTTP 429 | `TRANSIENT_*` | إعادة بعد تأخير |
| HTTP 5xx | `UNKNOWN` | قد يكون أُرسل — يتطلب قرارًا بشريًا |
| خطأ شبكة (رفض اتصال) | `TRANSIENT_NET` | إعادة |
| `DUPLICATE_SUPPRESSED` | `DUP` | أرشفة `DUP` بلا إرسال |

---

## 6. طبقة HTTP

### `SENDWHATSAPPAPI` (PL/SQL)

تلتف حول `UTL_HTTP`: تبني الطلب، تضبط الترويسات (`X-API-Key`)، ترسل، تقرأ الرد، وتُرجع سلسلة موحّدة:

```
OK:{"messageId":"...","timestamp":1794104822}
ERROR:HTTP_409:{...}
ERROR:NET_ERR:Connection refused
```

### `SendWhatsappAPI` (Java)

بنية الطلب الفعلي:

```json
POST /api/sessions/69773bf9-.../messages/text
X-API-Key — القيمة تُقرأ وقت التشغيل من GET_API_CONFIG
{"chatId":"967776422777@c.us","text":"...","clientRequestId":"WMSG-9999-325F0307"}
```

الدوال المتاحة: `sendText` (5 معاملات)، `sendContact` (6 معاملات)، `sendDocument`، `sendImage`، `checkNumber`، `sessionStatus`.

> ملاحظة تقنية: جسم الحزمة يتجاوز 32 كيلوبايت، لذلك أُضيفت الدالتان المستقلتان `SEND_TEXT_RID` و`SEND_CONTACT_RID` للنداء المباشر.

---

## 7. دورة حياة الرسالة

```
1) INSERT في W_MSG_QUEUE
      └─ المشغّل: STATUS=NEW, REQUEST_ID=WMSG-<ID>-<HASH>

2) W_SEND_MSG (كل 50 ثانية) → PUSH_QUEUE
      └─ RESET_STALE_CLAIMS ثم RUN_CYCLE

3) استلام الصف:
      UPDATE ... SET CLAIMED_BY, CLAIMED_AT, SEND_LOCK='Y'
      WHERE STATUS IN ('NEW','TRANSIENT%') AND NEXT_ATTEMPT_AT<=SYSDATE
        AND NVL(SEND_LOCK,'N')='N'

4) PROCESS_ONE:
      أ) SESSION_READY؟ لا → TRANSIENT_SESSION (إعادة لاحقًا)
      ب) CHECK_NUMBER / ENSURE_CONTACT
      ج) الإرسال: SEND_TEXT_RID مع REQUEST_ID (إن كان مفعّلًا)

5) البوابة تفحص clientRequestId في Postgres:
      غير موجود → تُسجّل وتُرسل   → 201 + messageId
      موجود     → لا تُرسل        → 200 بنفس المعرّف / 409

6) أوراكل تُصنّف الرد:
      OK        → CLOSE_ARCHIVE(Y)  + PROVIDER_MSG_ID
      DUP       → CLOSE_ARCHIVE(DUP)
      TRANSIENT → SET_RETRY (تأخير تصاعدي، حتى MAX_ATTEMPTS)
      DEAD      → CLOSE_ARCHIVE(N)
      UNKNOWN   → يبقى في الطابور للمراجعة البشرية

7) W_SEND_MSG_F (كل 560 ثانية):
      يُحيي DEAD + TRANSIENT فقط، ≥ DEAD_RETRY_HOURS، ≤ DEAD_MAX_REVIVE
```

---

## 8. حالات الرسالة

| الحالة | المعنى | ماذا يحدث |
|---|---|---|
| `NEW` | جديدة | تُرسل في الدورة القادمة |
| `SENT` | أُرسلت بنجاح | أُرشفت `Y` |
| `DUP` | مكررة | أُرشفت `DUP` بلا إرسال |
| `TRANSIENT_SESSION` | الجلسة غير جاهزة | إعادة |
| `TRANSIENT_NET` | فشل شبكة | إعادة |
| `TRANSIENT_5XX` | خطأ خادم | إعادة |
| `PERMANENT_ERR` | خطأ دائم (رقم/ملف) | أُرشفت `N` |
| `UNKNOWN` | قد تكون أُرسلت | **لا إعادة تلقائية** |
| `DEAD` | استنفدت المحاولات | إحياء مشروط فقط |

---

## 9. منع التكرار — ثلاث طبقات

### الطبقة 1: البصمة في أوراكل
`REQUEST_ID` حتمي من (المعرّف، الرقم، النص، الملف). يضمن أن نفس الصف يُرسل دائمًا بنفس الهوية.

### الطبقة 2: سجل الالتزام في البوابة
جدول `public.message_idempotency (sessionId, clientRequestId)`:

```sql
INSERT INTO message_idempotency ("sessionId","clientRequestId")
VALUES ($1,$2) ON CONFLICT DO NOTHING RETURNING ...
```

- نجح الإدراج ⇒ أول مرة ⇒ يُرسل.
- فشل ⇒ موجود:
  - وله `messageId` ⇒ **يُعاد نفس الرد ولا يُرسل شيء**.
  - وبلا `messageId` ⇒ `409 already in progress`.
- مفتاح فاشل قبل التسليم (4xx) ⇒ يُحرَّر فورًا.
- مفتاح مات بلا نتيجة ⇒ يُنظَّف بعد 120 ثانية.

### الطبقة 3: قفل الصف
`SEND_LOCK='Y'` أثناء المعالجة يمنع دورتين من معالجة نفس الصف.

### ⚠️ قرار جوهري: نافذة منع تكرار النص معطّلة

كانت هناك نافذتان تمنعان «نفس النص لنفس الرقم خلال مدة»:
- في أوراكل (`DEDUP_WINDOW_MIN=180`)
- في البوابة (90 ثانية)

كلتاهما **تتجاهل المعرّف**، فكانتا ترفضان رسائل مشروعة مختلفة المعرّفات. لذلك:
- `DEDUP_WINDOW_MIN = 0` (معطّلة في أوراكل).
- البوابة تتجاوز نافذتها كليًا عندما يصل `clientRequestId`.

**النتيجة:** رسالتان بنفس النص والرقم ومعرّفين مختلفين ⇒ **تُرسلان الاثنتان**.

---

## 10. عقد الـAPI مع البوابة

| العنصر | القيمة |
|---|---|
| القاعدة | `http://127.0.0.1:2785` |
| الترويسة | المفتاح X-API-Key — قيمته تُقرأ وقت التشغيل من GET_API_CONFIG |
| الجلسة | `69773bf9-015e-4f8f-beeb-e8cff57da3e4` |
| النص | `POST /api/sessions/{id}/messages/text` |
| جهة اتصال | `POST /api/sessions/{id}/messages/contact` |
| مستند | `POST /api/sessions/{id}/messages/document` |
| صورة | `POST /api/sessions/{id}/messages/image` |
| الحالة | `GET /api/sessions/{id}/status` |

جسم الطلب النصي:
```json
{ "chatId": "967776422777@c.us", "text": "...", "clientRequestId": "WMSG-9999-325F0307" }
```

الردود: `201` نجاح، `200` إعادة رد سابق، `409` مكرر/قيد التنفيذ، `400` مدخل خاطئ.

---

## 11. التشغيل والمراقبة

### استعلامات جاهزة

```sql
-- ما ينتظر الآن
SELECT STATUS, COUNT(*) FROM W_MSG_QUEUE GROUP BY STATUS;

-- العالق
SELECT * FROM V_W_MSG_STUCK;

-- آخر 20 محاولة
SELECT * FROM (
  SELECT MSG_ID, AT, RESULT_CODE, HTTP_CODE, DURATION_MS
  FROM W_MSG_ATTEMPT_LOG ORDER BY LOG_ID DESC
) WHERE ROWNUM <= 20;

-- معدل الإرسال اليومي
SELECT TRUNC(CREATED_AT) d, COUNT(*) FROM W_MSG_ARCHIVE
WHERE CREATED_AT > SYSDATE-7 GROUP BY TRUNC(CREATED_AT) ORDER BY 1;
```

### إجراءات تشغيلية

```sql
-- إعادة رسالة فاشلة
BEGIN W_MSG_DISPATCHER.REQUEUE(12345); END;

-- حسم رسالة UNKNOWN (أُرسلت فعلًا)
BEGIN W_MSG_DISPATCHER.RESOLVE_UNKNOWN(12345, 'Y'); END;

-- تشغيل دورة فورًا
BEGIN W_MSG_DISPATCHER.PUSH_QUEUE; END;
```

---

## 12. الأعطال الشائعة

| العرض | السبب | الحل |
|---|---|---|
| `HTTP_409 Session is not connected` | الجلسة غير جاهزة | البوابة تعيد الاتصال تلقائيًا؛ الرسالة تُعاد |
| تكرار رسالة واحدة | موت الصفحة أثناء الإرسال + إعادة | البصمة تمنع الإعادة؛ تحقّق من `W_MSG_ATTEMPT_LOG` |
| `TRANSIENT_NET` متكرر | البوابة متوقفة | تحقّق `GET /health` |
| رسالة عالقة `UNKNOWN` | 5xx من البوابة | راجع السجل ثم `RESOLVE_UNKNOWN` |
| لا شيء يُرسل | `MAX_CONSECUTIVE_ERRORS` | راجع آخر خطأ ثم أعد التشغيل |

### فحص صحة سريع

```sql
SELECT W_MSG_DISPATCHER.PENDING_COUNT FROM DUAL;                 -- يجب أن ينخفض
SELECT COUNT(*) FROM W_MSG_ARCHIVE WHERE CREATED_AT > SYSDATE-1/24; -- آخر ساعة
```

---

## 13. ملفات SQL المرفقة

| الملف | المحتوى |
|---|---|
| `00_install.sql` | سكربت التنصيب بالترتيب |
| `01_tables.sql` | الجداول الثمانية |
| `02_indexes.sql` | الفهارس |
| `03_sequences.sql` | التسلسلات |
| `04_triggers.sql` | المشغّلات |
| `05_views.sql` | `V_W_MSG_STUCK` |
| `06_package_sendwhatsappapi.sql` | حزمة HTTP (spec + body) |
| `07_package_w_msg_dispatcher.sql` | حزمة التوزيع (spec + body) |
| `08_functions_rid.sql` | `SEND_TEXT_RID` و`SEND_CONTACT_RID` |
| `09_java_sendwhatsappapi.sql` | مصدر Java |
| `10_jobs.sql` | الوظائف المجدولة |
| `11_config.sql` | مفاتيح الضبط |

**ترتيب التنصيب على قاعدة جديدة:** `01 → 02 → 03 → 04 → 05 → 09 (Java) → 08 → 06 → 07 → 10 → 11`.

> تحذير: جسم `SENDWHATSAPPAPI` مخزّن بترميز `WE8MSWIN1252` ويحتوي نصوصًا عربية. عند إعادة تنصيبه استخدم الملف المصدَّر كما هو دون تحويل ترميز، وإلا تشوّهت النصوص.

---

## 14. حدود النظام المعروفة

1. **موت الصفحة أثناء الإرسال**: إذا انهار المتصفح بعد وصول الرسالة وقبل قراءة الرد، تعتبر البوابة الإرسال فاشلًا. البصمة تمنع إعادة الإرسال التلقائية، لكن الإرسال اليدوي (`REQUEUE`) قد يكرر.
2. **`UNKNOWN` تحتاج تدخلًا بشريًا** — قرار متعمد: الأفضل عدم الإرسال من الإرسال مرتين.
3. **`DEDUP_WINDOW_MIN=0`** يعني أن أي رسالة تُدخل بمعرّف جديد ستُرسل ولو تطابق نصها. هذا مقصود ليطابق تعريف «الثلاثة معًا».
4. **الجلسة واحدة**: انقطاعها يوقف كل الإرسال حتى تعود.
