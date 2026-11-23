# خطة تطوير «المزودين والخدمات» و«الرسائل» — الموجة الثانية

> **الحالة:** خطة للاعتماد — لا كود مُنفَّذ بعد.
> **النطاق:** عميل Flutter + كتلة الخدمات في Laravel + كتابة محدودة على جداول الطابور/الأرشيف القائمة.
> **المرجع:** [`AGENTS.md`](../AGENTS.md) · [`kyApp_API/AGENTS.md`](../kyApp_API/AGENTS.md) · [`WHATSAPP_SYSTEM.md`](WHATSAPP_SYSTEM.md) · الخطة السابقة [`services_providers_plan.md`](services_providers_plan.md).
> **تاريخ التحقق:** 2026-11-22 — كل رقم في §2 مقروء من القاعدة الحيّة عبر موصّل `oracledb`/`oci8` في هذا التاريخ، لا من الوثائق.

---

## 1. الملخص التنفيذي

قسم «الخدمات والمزودين» بُني في الموجة الأولى كـ**واجهة قراءة وتحكم** فوق عقد قائم. المطلوب الآن هو
تحويله إلى واجهة **تشغيل فعلية**: نموذج مزود يستوفّي الجدول كاملاً، اشتراكات تُستعرض بأسرارها وتُعدَّل
وتُفحص، قاموس خدمات يُحرَّر، وسجلّا رسائل (واتساب ونصي) بفلترة متقدمة وتحديد متعدد وإجراءات لكل رسالة
(استعراض/تعديل/حذف/إيقاف/استئناف/إرسال فوري/إعادة إرسال).

**الخبر العاجل أولاً — القراءة الحيّة كشفت أن الإرسال متوقف الآن:**

| الحقيقة المرصودة (2026-11-22) | الأثر |
|---|---|
| كل دورة `W_SEND_MSG` (كل 50 ثانية) تُسجّل في `W_MSG_ATTEMPT_LOG`: `SESSION / NOT_READY — ERROR:HTTP_401:{"message":"API key has expired"}` | **لا تُرسل أي رسالة واتساب اليوم** |
| `PROVIDERS_DTL#3` (القناة النشطة، الخدمة 3) مفتاحها `TOKEN` منتهٍ على البوابة `http://127.0.0.1:2788` | تحتاج تحديث المفتاح فوراً |
| `W_MSG_QUEUE` = 7 صفوف، كلها `STATUS='NEW'` لكن `IS_SENT='F'` | الشاشة الحالية تعرضها **«فاشلة»** وهي في الحقيقة مجدولة لإعادة المحاولة |
| مهمة `SEND_MSG` (SMS) **معطّلة**، وجسم `MSG_QUEUE_TAPI` و`MSG_ARCHIVE_TAPI` بحالة **INVALID** | قناة SMS ميتة تماماً؛ «إعادة إرسال» رسالة نصية ستُدرج صفاً لا يُرسله أحد |
| الوثيقة `WHATSAPP_SYSTEM.md` تذكر `127.0.0.1:2785` وجلسة أخرى؛ الحقيقة: `:2788` | الوثيقة **متأخرة عن الواقع** في عنوان البوابة وبعض أرقام الضبط — تُقرأ للتصميم لا للأرقام |

**النتيجة المقصودة:** أن يستطيع المسؤول — من داخل التطبيق — أن يرى سبب توقّف الإرسال، يصحّح المفتاح،
ينفّذ «إرسال الآن» لرسالة عالقة، ويعيد إرسال الفاشل دفعةً واحدة. الحجم التقديري **18–20 يوم عمل**.

---

## 2. الوضع الراهن المُتحقَّق منه

### 2.1 الجداول المعنية كما هي فعلاً

| الجدول | المفتاح | الأعمدة (بالترتيب الفعلي) | قيود حرجة |
|---|---|---|---|
| `PROVIDERS` | `PROVIDER_ID` | `PROVIDER_NAME, STATUS, USER_NAME, PASSWORD, URL, CREATED_AT, CREATED_BY, UPDATED_AT, UPDATED_BY, TYPE` | `PROVIDER_NAME` **NOT NULL** · `STATUS` **NOT NULL** · `TYPE` **NOT NULL** |
| `PROVIDERS_DTL` | `ID` | `PROVIDER_ID, SERVICE_ID, STATUS, CREATED_*, USER_NAME, PASSWORD, URL, BODY, TOKEN, SEND_ATTEMPT_CNT, SENT_ARCHIVE` | **FK** `PROVIDERS_DTL_PRV_FK` → `PROVIDERS` · **FK** `PROVIDERS_DTL_SRV_FK` → `SERVICES` · `SERVICE_ID/PROVIDER_ID/STATUS` **NOT NULL** · **لا قيد تفرّد** على `(PROVIDER_ID, SERVICE_ID)` |
| `SERVICES` | `SERVICE_ID` | `SERVICE_TYPE, CREATED_*, UPDATED_*, SERVICE_NAME` | `SERVICE_TYPE` **NOT NULL** · `SERVICE_NAME` **nullable** |
| `CORP` | **بلا مفتاح** (صف واحد) | `CORP_NAME, CORP_ADDR, CORP_TEL1, CORP_TEL2, SANF_TYPE, FILE_PATH` | `CORP_NAME`, `CORP_ADDR`, `SANF_TYPE` **NOT NULL** |
| `MSG_QUEUE` / `MSG_ARCHIVE` | `ID` | 12 عموداً: `MSG_TEXT, MOBILE_NO, IS_SENT, CREATED_*, SERVICE_ID, PROVIDER_ID, CUSTOMER_NAME, SEND_ATTEMPT` | **بلا `ERROR_MSG`** · `IS_SENT` VARCHAR2(1) |
| `W_MSG_QUEUE` | `ID` | 32 عموداً: الـ12 السابقة + `FILE_PATH/FILE_NAME/FILE_TYPE/CAPTION/ERROR_MSG/STATUS/ATTEMPTS/NEXT_ATTEMPT_AT/CLAIMED_BY/CLAIMED_AT/SENDING_AT/PROVIDER_MSG_ID/DEDUP_KEY/LAST_ERROR_CODE/REF_TYPE/REF_ID/SEND_LOCK/REVIVE_COUNT/REVIVED_AT/REQUEST_ID` | `W_MSG_QUEUE_PK` · **لا قيد CHECK على `STATUS`** (VARCHAR2(12)) |
| `W_MSG_ARCHIVE` | `ID` | 17 عموداً (بلا أعمدة الحالة التشغيلية) | `IS_SENT` VARCHAR2(5) — القيم الفعلية: `Y` 1321، `NV` 163 |
| `W_MSG_ATTEMPT_LOG` | `LOG_ID` (تسلسل `W_MSG_ATTEMPT_LOG_SEQ`) | `MSG_ID, ATTEMPT_NO, AT, STAGE, RESULT_CODE, HTTP_CODE, PROVIDER_MSG_ID, DURATION_MS, ERROR_TEXT` | المرجع الأول للتشخيص |
| `W_MSG_STATUS_HIST` | `H_ID` (تسلسل) | `MSG_ID, OLD_STATUS, NEW_STATUS, AT, MODULE, ACTION_NAME, SID, MACHINE` | يكتبه المشغّل `W_MSG_QUEUE_STATUS_AU` |
| `W_MSG_CONFIG` | `CKEY` | `CVAL, NOTE, UPDATED_AT` | 14 مفتاحاً فعلياً |

### 2.2 الأعداد الفعلية (لا تُصدَّق `NUM_ROWS`)

| الجدول | العدد | التفصيل |
|---|---|---|
| `PROVIDERS` | **1** | EngazSoft · `TYPE='URL'` · `STATUS=1` |
| `PROVIDERS_DTL` | **4** | #1 (خدمة 1، نشط) · #2 (خدمة 2، موقوف) · #3 (خدمة 3، نشط، `SEND_ATTEMPT_CNT=5`) · #4 (خدمة 3، موقوف، URL خارجي) |
| `SERVICES` | **3** | `SMS BY URL` · `SMS BY FIREBASE` · `SMS BY WHATSAPP` |
| `CORP` | **1** | صف الشركة الوحيد |
| `MSG_QUEUE` | **0** | لا شيء منتظر |
| `MSG_ARCHIVE` | **24,189** | `Y` 24,107 · `N` **82** (فاشلة) · آخر صف 2026-11-19 |
| `W_MSG_QUEUE` | **7** | كلها `STATUS='NEW'` و`IS_SENT='F'` و`SEND_LOCK='N'` |
| `W_MSG_ARCHIVE` | **1,484** | `Y` 1,321 · `NV` **163** (رقم ليس على واتساب) |
| `W_MSG_CONFIG` | **14** | `BATCH_SIZE=10` · `CYCLE_SECONDS=30` · `MAX_ATTEMPTS=3` · `MAX_PER_MINUTE=3` · `DEDUP_WINDOW_MIN=0` · `REQUEST_ID_ENABLED=Y` |

### 2.3 كيف يقرّر المحرّك فعلاً (مقروء من الحزم، لا مفترض)

**واتساب — `W_MSG_DISPATCHER` إصدار 2.0.0:**

```sql
-- شرط الاستلام داخل RUN_CYCLE (السطر الحاكم في كل ما نبنيه)
WHERE IS_SENT = 'N' AND STATUS = 'NEW' AND NEXT_ATTEMPT_AT <= SYSDATE AND NVL(SEND_LOCK,'N') = 'N'
```

| الإجراء | ما يفعله بالضبط |
|---|---|
| `RESET_STALE_CLAIMS` | `PROCESSING` أقدم من 10 دقائق → `NEW` · `SENDING` أقدم من 10 → `UNKNOWN` + `UNCERTAIN_AFTER_SEND` |
| `SET_RETRY` | يزيد التأخير (1/5/15/60/180 دقيقة)، وبعد `MAX_ATTEMPTS` → `DEAD` + `IS_SENT='F'` |
| `SET_DEAD` / `MARK_UNKNOWN` | `DEAD`/`UNKNOWN` + `IS_SENT='F'` |
| `CLOSE_ARCHIVE` | يُدرج في `W_MSG_ARCHIVE` عبر `SendWhatsappAPI.INS_W_MSG_ARCHIVE` ثم **يحذف صف الطابور** |
| `REQUEUE(ID)` | `STATUS='NEW'`, `IS_SENT='N'`, `ATTEMPTS=0`, `NEXT_ATTEMPT_AT=SYSDATE`, يمسح الأخطاء |
| `RESOLVE_UNKNOWN(ID,'N')` | نفس `REQUEUE` بلا مسح لرمز الخطأ |
| `RETRY_DEFERRED` | يُحيي `DEAD` بأخطاء `TRANSIENT%` فقط بعد ساعة، بحدّ `DEAD_MAX_REVIVE=2` |

**قراءة الأسرار من `PROVIDERS_DTL` (هذا هو العقد الحقيقي، وليس ما توحي به أسماء الأعمدة):**

| `GET_API_CONFIG` | العمود |
|---|---|
| `BASE_URL` | `URL` |
| `SESSION_ID` | **`PASSWORD`** |
| `API_KEY` | **`TOKEN`** |
| `SEND_ATTEMPT` | `SEND_ATTEMPT_CNT` |

**SMS — `MSG_QUEUE_TAPI.PUSH_QUEUE`:** يقرأ `MSG_QUEUE.IS_SENT='N'`، يطابق اشتراكاً نشطاً، يبني URL من
`#USERNAME#`/`#PASSWORD#`/`#MESSAGE#`/`#PHONE_NO#`، ثم يؤرشف. **المهمة `SEND_MSG` معطّلة، والجسمان
`MSG_QUEUE_TAPI` و`MSG_ARCHIVE_TAPI` بحالة INVALID بلا أخطاء تجميع مسجّلة (إبطال تبعية).**

### 2.4 الفجوات والأخطاء المؤكَّدة (كل واحدة مقروءة من الكود أو القاعدة)

| # | الموضع | العيب | الأثر |
|---|---|---|---|
| **F1** | `ProviderController@store` | `TYPE` nullable في التحقق، و`NOT NULL` في القاعدة | إضافة مزود بلا نوع ⇒ **ORA-01400 / 500** |
| **F2** | `ProviderController@storeSubscription` | `service_id` غير مُتحقَّق من وجوده، والـFK قائم | خدمة غير موجودة ⇒ **ORA-02291 / 500** |
| **F3** | `ProviderController@destroy` | لا فحص لاشتراكات تابعة، والـFK قائم | حذف مزود له اشتراكات ⇒ **ORA-02292 / 500** |
| **F4** | `ServiceConfigController@destroyService` | لا فحص لاستخدام الخدمة، والـFK قائم | حذف خدمة مستخدمة ⇒ **ORA-02292 / 500** |
| **F5** | `ServiceConfigController@storeService` | `service_type` nullable/حر، و`NOT NULL` في القاعدة | إضافة خدمة بلا نوع ⇒ 500 · ونوع حر يكسر محرّك الإرسال (يفرّع على `URL`/`FIREBASE`/`WHATSAPP`) |
| **F6** | `ServiceConfigController@updateCorp` | `CORP_NAME`/`CORP_ADDR`/`SANF_TYPE` تُكتب `null` عند غيابها وهي NOT NULL | حفظ إعدادات الشركة ⇒ **ORA-01400 / 500** |
| **F7** | `MessageChannelController@index` | الحالة تُشتق من `IS_SENT` وحده | صفوف `STATUS='NEW'` + `IS_SENT='F'` تظهر «فاشلة» وهي مجدولة — **الخطأ الذي دفع هذا الطلب** |
| **F8** | `MessageChannelController@index` | يدمج الطابور والأرشيف **في PHP** بعد جلب كل الصفوف، ثم يقصّ | لا فلترة/فرز خادمي، ولا عدّادات، وأداء يتدهور مع النمو |
| **F9** | `MessageChannelController@update` | يعدّل 3 حقول فقط، والطابور فقط | لا تعديل لملف/مزود/خدمة، ولا معالجة للفاشلة المؤرشفة |
| **F10** | `ProviderController@subscriptions` | تُقنَّع الأسرار **دائماً** ولا مسار لكشفها | لا يمكن استعراض `TOKEN`/`PASSWORD` لاشتراك — وهو المطلوب صريحاً |
| **F11** | العميل — `ProviderSubscriptionModel` | يُسقط `SEND_ATTEMPT_CNT` و`SENT_ARCHIVE`، ولا `toJson` | حقول الجدول غير ممثَّلة، و`PUT` الخادم غير مستخدم إطلاقاً |
| **F12** | العميل — شاشة الخدمات | إضافة وحذف فقط، بلا تعديل | `PUT /services/{id}` موجود في الخادم وغير مستخدم |
| **F13** | `ProviderFormScreen` | لا يجبر النوع، ولا يعرض بيانات التدقيق أو الاشتراكات | F1 يتكرر من الواجهة |
| **F14** | `V_W_MSG_STUCK` | العرض **INVALID** | لا يمكن الاعتماد عليه لرصد العالق |

---

## 3. القرارات المعمارية

| # | القرار | المبرر |
|---|---|---|
| **D1** | **الحالة «المؤثرة» تُحسب في الخادم من `STATUS` + `IS_SENT` + المصدر**، ولا تُشتق في العميل | F7؛ والحالة المخزَّنة (`NEW`/`DEAD`/`UNKNOWN`) أصدق من راية واحدة |
| **D2** | **الإيقاف المؤقت = `STATUS='PAUSED'`** بلا أي DDL (العمود VARCHAR2(12)، ولا CHECK، والمحرّك لا يستلم إلا `NEW`) | أرخص وأأمن من عمود جديد، ومُتحقَّق من كود المحرّك سطراً سطراً |
| **D3** | **«الإرسال المباشر» يتم من Laravel عبر دوال أوراكل نفسها** (`SEND_TEXT_RID` / `SendWhatsappAPI.sendFile`) مع أرشفة عبر `INS_W_MSG_ARCHIVE` وسطر في `W_MSG_ATTEMPT_LOG` | لا DDL على حزمة الإرسال الحيّة؛ نفس النقل ونفس بصمة `clientRequestId`؛ قابل للنشر والتراجع مع التطبيق |
| **D4** | **إعادة الإرسال = صف طابور جديد** بمعرّف جديد (و`REQUEST_ID` يشتقّه المشغّل)، مع `REF_TYPE='RESEND'` و`REF_ID=<المعرّف الأصلي>` | الأرشيف نهائي؛ والأعمدة موجودة فعلاً وتصلح لهذا الغرض تماماً |
| **D5** | **لا أكواد صلاحية جديدة.** تُعاد استخدام أكواد الكتالوج الـ240 القائمة | لا DML على `APP_PERMISSIONS`، ولا خطر على كاش `PermissionResolver` |
| **D6** | **كشف الأسرار عبر مسار فرعي مستقل** `/credentials` محروس بـ`providers.reveal_credentials` ومُدقَّق | القائمة والتفاصيل تبقى مقنَّعة دائماً؛ الكشف حدث صريح له سطر في سجل النشاط |
| **D7** | **الفلترة والفرز والتقسيم كلها في Oracle** (UNION ALL + `ROWNUM`) | F8؛ عدّادات دقيقة، وصفحة واحدة تُنقل |
| **D8** | **حذف رسالة مؤرشفة مسموح** لكن يُسلسَل الصف كاملاً إلى سجل النشاط قبل الحذف | طلب صريح من المستخدم + حفظ الأثر خارج جدول الرسائل |
| **D9** | **فحص الاتصال لا يرسل رسالة أبداً**، ولا يقبل URL من الطلب (يقرأه من الصف) | منع إساءة استخدام الخادم كوسيط (SSRF) ومنع إرسال حقيقي بضغطة «فحص» |
| **D10** | **`SERVICE_TYPE` و`PROVIDERS.TYPE` قائمتان مضبوطتان** (`URL`/`FIREBASE`/`WHATSAPP` + «أخرى» للمزود فقط) | محرّك SMS يفرّع على القيمة الحرفية؛ قيمة حرة = إرسال صامت |
| **D11** | **لا يمكن تعطيل/حذف آخر اشتراك نشط لقناة** (409) | تعطيله يوقف الإرسال بصمت — نفس عطل اليوم |
| **D12** | **SMS يُعامَل بنفس الواجهة، مع لافتة جهوزية صريحة**، ولا يُصلَح `MSG_QUEUE_TAPI` في هذه الخطة | إصلاح حزمة معطّلة قرار تشغيلي منفصل (§13) |

---

## 4. نموذج الحالة الموحّد

### 4.1 الحالات المؤثرة

| الحالة | المصدر | الشرط | العربي | اللون |
|---|---|---|---|---|
| `sending` | طابور | `STATUS IN ('PROCESSING','SENDING')` | قيد الإرسال | كهرماني |
| `paused` | طابور | `STATUS='PAUSED'` | موقوفة مؤقتاً | رمادي |
| `unknown` | طابور | `STATUS='UNKNOWN'` | تحتاج قراراً | بنفسجي |
| `failed` | طابور | `STATUS='DEAD'` أو (`IS_SENT='F'` و`STATUS NOT IN ('NEW','PAUSED','UNKNOWN','PROCESSING','SENDING')`) | فاشلة | أحمر |
| `pending` | طابور | `STATUS='NEW'` (وإن كانت `IS_SENT='F'` فهي **إعادة محاولة** لا فشل) | منتظرة | أزرق |
| `sent` | أرشيف | `IS_SENT='Y'` | مُرسلة | أخضر |
| `invalid_number` | أرشيف | `IS_SENT='NV'` | الرقم ليس على واتساب | برتقالي |
| `failed` | أرشيف | `IS_SENT='N'` | فاشلة (نهائية) | أحمر |
| `duplicate` | أرشيف | `IS_SENT='DUP'` | مكررة (مُنع الإرسال) | رمادي |

**أهم سطر في هذه الخطة:** `IS_SENT` لا يعني الحالة في الطابور. الصف `NEW` + `F` **منتظر**؛ ومعنى `F`
هناك «آخر محاولة فشلت» فقط. كل الشاشات والخادم يقرآن `STATUS` أولاً.

### 4.2 مصفوفة الإجراءات (تُغذّي الأيقونات والتحقق الخادمي معاً)

| الحالة | استعراض | تعديل | حذف | إيقاف | استئناف | إرسال فوري | إعادة إرسال |
|---|:--:|:--:|:--:|:--:|:--:|:--:|:--:|
| `pending` | ✅ | ✅ | ✅ | ✅ | — | ✅ | — |
| `paused` | ✅ | ✅ | ✅ | — | ✅ | ✅ | — |
| `sending` | ✅ | — | — | — | — | — | — |
| `failed` (طابور) | ✅ | ✅ | ✅ | — | — | ✅ | ✅ |
| `unknown` (طابور) | ✅ | ✅ | ✅ | — | — | — | ✅ |
| `sent` (أرشيف) | ✅ | — | ✅ | — | — | — | — |
| `invalid_number` / `duplicate` (أرشيف) | ✅ | — | ✅ | — | — | — | ✅¹ |
| `failed` (أرشيف) | ✅ | ✅² | ✅ | — | — | — | ✅¹ |

¹ إعادة إرسال رسالة مؤرشفة = صف جديد (D4) — تظهر فقط إن كان للقناة اشتراك نشط.
² «تعديل» على رسالة مؤرشفة يفتح نفس النافذة بزر **«حفظ وإعادة الإرسال»** (يُنشئ صفاً جديداً بالتعديلات).

> **حدّ مقصود:** لا يوجد زر «اعتبرْها مُرسلة» لحالة `unknown` — حسمها يدوياً يقابل
> `W_MSG_DISPATCHER.RESOLVE_UNKNOWN` ولم يُطلب. إعادة الإرسال من `unknown` أو `DEAD` تحمل تحذيراً صريحاً
> في نافذة التأكيد: «قد يكون العميل استلم الرسالة الأولى» — وهو نفس التحذير المنصوص في §14 من وثيقة النظام.
> «الإرسال الفوري» على `DEAD`/`UNKNOWN` يصفّر المحاولات ثم يرسل (لا يترك الصف ميتاً بعد نجاحه).

**خريطة الأكواد:** استعراض/فلترة/تصدير `*.view` · إنشاء/إرسال جديد `*.create` · تعديل `*.update` ·
حذف (فردي/متعدد) `*.delete` · إيقاف/استئناف/إرسال فوري/إعادة إرسال `*.toggle` · أسرار الاشتراك
`providers.reveal_credentials` · تعديل الاشتراكات وفحص الاتصال `providers.subscriptions_manage`.

---

## 5. الخادم — المسارات

### 5.1 مسارات جديدة (17)

كلها داخل مجموعة `auth:sanctum` القائمة في `routes/api.php`، وكلها بـ`permission:` صريح.
(قراءة رسالة SMS واحدة `GET /sms/messages/{id}` موجودة أصلاً؛ تُعاد كتابتها ضمن §5.2 لا تُضاف من جديد.)

| # | المسار | الطريقة | الصلاحية | الوظيفة |
|---|---|---|---|---|
| 1 | `/providers/{id}/subscriptions/{dtlId}` | GET | `providers.view` | تفاصيل اشتراك (مقنَّعة) + اسم الخدمة/المزود + عدد رسائل نفس `(PROVIDER_ID, SERVICE_ID)` |
| 2 | `/providers/{id}/subscriptions/{dtlId}/credentials` | GET | `providers.reveal_credentials` | كشف `USER_NAME/PASSWORD/TOKEN/BODY` + سطر تدقيق |
| 3 | `/provider-subscriptions/{dtlId}/toggle` | PATCH | `providers.subscriptions_manage` | تفعيل/تعطيل (مع حارس D11) |
| 4 | `/provider-subscriptions/{dtlId}/test` | POST | `providers.subscriptions_manage` | فحص اتصال (D9) |
| 5 | `/services/{id}` | GET | `services.view` | خدمة واحدة + عدد الاشتراكات المستخدمة |
| 6 | `/whatsapp/messages/{id}/attempts` | GET | `whatsapp.view` | سجل المحاولات من `W_MSG_ATTEMPT_LOG` |
| 7 | `/whatsapp/messages/{id}/history` | GET | `whatsapp.view` | تاريخ الحالات من `W_MSG_STATUS_HIST` |
| 8 | `/whatsapp/messages/{id}/send-now` | POST | `whatsapp.toggle` | إرسال فوري (D3) |
| 9 | `/whatsapp/messages/{id}/pause` | POST | `whatsapp.toggle` | `PAUSED` |
| 10 | `/whatsapp/messages/{id}/resume` | POST | `whatsapp.toggle` | `NEW` + `NEXT_ATTEMPT_AT=SYSDATE` |
| 11 | `/whatsapp/messages/{id}/resend` | POST | `whatsapp.toggle` | صف جديد (D4) |
| 12 | `/whatsapp/messages/bulk/resend` | POST | `whatsapp.toggle` | دفعة (≤100) |
| 13 | `/whatsapp/messages/bulk/pause` | POST | `whatsapp.toggle` | دفعة |
| 14 | `/whatsapp/messages/bulk/delete` | POST | `whatsapp.delete` | دفعة (≤100) |
| 15 | `/sms/messages/{id}/resend` | POST | `sms.toggle` | صف جديد في `MSG_QUEUE` |
| 16 | `/sms/messages/bulk/resend` | POST | `sms.toggle` | دفعة |
| 17 | `/sms/messages/bulk/delete` | POST | `sms.delete` | دفعة |

> `/bulk/*` تُعلَن **قبل** `/{id}` وتُقيَّد `{id}` بـ`[0-9]+` (قاعدة قائمة في الملف) فلا تعارض.
> `BusinessRoutesSealedTest` يمرّ بلا تعديل: لا مسار عام جديد، وكل مسار يحمل `permission:`.

### 5.2 مسارات معدَّلة (نفس العدد، عقد أوسع)

**`GET /whatsapp/messages` و`GET /sms/messages`** — تُعاد كتابتهما:

| المعامل | النوع | القيمة |
|---|---|---|
| `status` | enum | `all·pending·paused·sending·failed·sent·unknown·invalid·duplicate` |
| `source` | enum | `all·queue·archive` |
| `search` | string | اسم عميل / رقم / نص (بالشكلين: CP1256 وUTF-8) |
| `from` · `to` | `YYYY-MM-DD` | على `CREATED_AT` (نفس صيغة `CurrencyController` → `TO_DATE(:d,'YYYY-MM-DD')`) |
| `provider_id` · `service_id` | int | تصفية مباشرة |
| `has_file` | bool | مرفق / نصي |
| `error_code` | string | على `LAST_ERROR_CODE` (طابور) أو `ERROR_MSG` (أرشيف) |
| `min_attempts` | int | `NVL(ATTEMPTS, SEND_ATTEMPT)` |
| `sort` | enum | `created_at·id·mobile·attempts·status` (افتراضي `created_at`) |
| `dir` | enum | `asc·desc` (افتراضي `desc`) |
| `page` · `limit` | int | سقف 200 (كان 500 — لا شاشة تحتاج أكثر) |

**الغلاف الجديد** (متوافق مع القديم، يضيف العدّادات):

```json
{
  "success": true,
  "data": [ { "...": "صف موحّد (أدناه)" } ],
  "meta": {
    "total": 1491, "page": 1, "limit": 50, "pages": 30,
    "counts": { "all": 1491, "pending": 6, "paused": 0, "failed": 1, "sent": 1321, "invalid": 163, "unknown": 0 },
    "filters_applied": { "status": "all", "source": "all" }
  }
}
```

**الصف الموحّد** (يُبنى مرة واحدة في `MessageQuery` فيخدم القائمة والنافذة):

```json
{
  "id": 10873, "source": "queue", "status": "pending", "queue_status": "NEW",
  "is_sent": "F", "mobile_no": "967711507016", "customer_name": "ARSLAN 71",
  "message_text": "…", "provider_id": 1, "service_id": 3,
  "provider_name": "EngazSoft", "service_name": "SMS BY WHATSAPP",
  "attempts": 1, "attempt_limit": 5, "next_attempt_at": "2026-11-22 02:00:00",
  "last_error_code": "UNCERTAIN_AFTER_SEND", "error_msg": null,
  "request_id": "WMSG-10873-CB8EAFA", "provider_msg_id": null,
  "send_lock": "N", "claimed_by": null, "claimed_at": null, "sending_at": null,
  "ref_type": null, "ref_id": null,
  "file_path": null, "file_name": null, "file_type": null, "caption": null,
  "created_at": "2026-11-19 11:08:42", "updated_at": "2026-11-22 01:23:10",
  "actions": ["view","edit","delete","pause","send_now"]
}
```

`actions` تُحسب في الخادم من مصفوفة §4.2 **مضروبة في صلاحيات المستخدم** — فالعميل لا يخمّن، والأيقونة
التي لا يملكها لا تظهر أصلاً (لا تُعطَّل فقط).

### 5.3 عقود الإجراءات

**`POST /whatsapp/messages/{id}/send-now`** → `200`

```json
{ "success": true, "status": "sent", "http_code": 201,
  "provider_msg_id": "false_967…@c.us_3A…", "message": "أُرسلت الرسالة الآن.",
  "archive_id": 10873 }
```
أو `422` (لا اشتراك نشط) · `409` (قيد الإرسال/مقفلة) · `502` (البوابة رفضت — مع نصها) · `504` (مهلة).

**`POST …/pause`** → `{"success":true,"status":"paused"}` · `409` إن كانت `SENDING`/`PROCESSING`
مع نص: «الرسالة قيد الإرسال الآن؛ لا يمكن إيقافها».
**`POST …/resume`** → `{"success":true,"status":"pending","next_attempt_at":"…"}`.
**`POST …/resend`** → `{"success":true,"new_id":10874,"message":"أُدرجت رسالة جديدة في الطابور."}`.
**`POST …/bulk/resend`** → `{"success":true,"requested":7,"queued":7,"skipped":0,"results":[{"id":1,"new_id":10,"status":"queued"}]}`
— لا تفشل الدفعة كلها لفشل صف؛ كل نتيجة مستقلة.

**`POST /provider-subscriptions/{dtlId}/test`** →

```json
{ "success": true, "data": {
    "service_type": "WHATSAPP", "reachable": true, "http_status": 401,
    "latency_ms": 38, "verdict": "unauthorized",
    "detail_ar": "المفتاح منتهٍ أو غير صحيح (API key has expired).",
    "checked_at": "2026-11-22 23:20:11"
} }
```

`verdict`: `ready` · `unauthorized` · `session_down` · `not_found` · `unreachable` · `misconfigured`
(ناقص URL/SESSION_ID/API_KEY) · `template_incomplete` (SMS بلا `#PHONE_NO#`/`#MESSAGE#`).

### 5.4 التحقق (422) — القواعد الملزِمة

| الحقل | القاعدة |
|---|---|
| `provider_name` | `required\|string\|min:2\|max:250` |
| `type` | `required\|in:URL,FIREBASE,WHATSAPP,API,OTHER` (F1) |
| `url` | `nullable\|url\|max:1000` (يُقبل `#USERNAME#` وأخواتها كقوالب) |
| `user_name` / `password` | `nullable\|max:80` / `max:250` (والاشتراك 1000) |
| `token` / `body` | `nullable\|max:4000` |
| `service_id` | `required\|integer` + **وجود فعلي** في `SERVICES` (F2) |
| `send_attempt_cnt` | `integer\|min:0\|max:20` · `sent_archive` `in:0,1` |
| `service_type` | `required\|in:URL,FIREBASE,WHATSAPP` (F5) |
| `corp_name` / `corp_addr` | `required\|string\|max:100` (F6) |
| `sanf_type` | `required\|integer\|min:0\|max:99` (F6) |
| `corp_tel1/2` | `nullable\|digits_between:6,10` |
| `msg_text` | `required\|string\|max:4000` |
| `mobile_no` / `mobile_nos.*` | أرقام فقط بعد التطبيع، 9–15 خانة، بلا `+` (العمود NUMBER) |
| `file_type` | `nullable\|in:TEXT,IMAGE,DOCUMENT,PDF` |
| `status` | `in:0,1` |

**الأخطاء:** `404` صريح · `409` لتعارض الحالة أو الـFK أو آخر اشتراك نشط · `422` للحقول ·
`502/504` للبوابة. لا `500` بسبب قيد قاعدة بعد اليوم.

---

## 6. الخادم — الطبقات الجديدة

```
app/Support/Messaging/
├── MessageStatus.php        الحالة المؤثرة + تعبير SQL + التسميات العربية (مصدر واحد)
├── MessageQuery.php         بناء UNION ALL + الفلاتر + الفرز + ROWNUM + العدّادات
├── MessageActions.php       مصفوفة §4.2 ∩ الصلاحيات
├── MessageWriter.php        تعديل/حذف/إيقاف/استئناف/إعادة إرسال — كل الكتابة هنا
├── WhatsAppDirectSender.php الإرسال الفوري + التصنيف + الأرشفة + سطر المحاولة
├── SmsDirectSender.php      (اختياري — مرحلة 9) نفس الفكرة عبر قالب URL
└── SubscriptionProbe.php    فحص الاتصال لكل نوع خدمة
```

### 6.1 `WhatsAppDirectSender` — الخوارزمية الدقيقة (D3)

```
1) gate + احمِ الصف: STATUS IN (NEW,PAUSED,DEAD,UNKNOWN) و NVL(SEND_LOCK,'N')='N'
   وإلا 409 برسالة دقيقة (قيد الإرسال / مقفلة بمحاولة أخرى).
2) الوجهة: SERVICE_ID/PROVIDER_ID من الصف، وإلا MessageQueueWriter::resolveDestination('whatsapp').
3) الاشتراك النشط من PROVIDERS_DTL (provider_id, service_id, STATUS=1):
   url=URL · sid=PASSWORD · key=TOKEN · limit=SEND_ATTEMPT_CNT.  غيابه ⇒ 422.
4) فحص مسبق: SendWhatsappAPI.checkApiStatus(url,sid,key) — يعيد 'ERROR:HTTP_401:…' هنا بالضبط.
   غير جاهز ⇒ 409 بنص البوابة (لا نحاول الإرسال أصلاً).
5) الاستيلاء ثم COMMIT (كما يفعل PROCESS_ONE):
   UPDATE W_MSG_QUEUE SET IS_SENT='P', STATUS='SENDING', SENDING_AT=SYSDATE, SEND_LOCK='Y',
          ATTEMPTS=NVL(ATTEMPTS,0)+1, CLAIMED_BY='api:<userId>', CLAIMED_AT=SYSDATE, UPDATED_AT=SYSDATE
    WHERE ID=:id AND NVL(SEND_LOCK,'N')='N'   -- ROWCOUNT يجب أن يساوي 1
6) الإرسال (نص عربي كما هو مخزَّن — بلا إعادة ترميز، انظر §7.1):
   نص  : REQUEST_ID_ENABLED='Y' ? SEND_TEXT_RID(url,sid,key,chat,text,request_id)
                                : SendWhatsappAPI.sendText(url,sid,key,chat,text)
   ملف : SendWhatsappAPI.sendFile(url,sid,key,chat,GET_FILE_URL(...),file_name,
                                  GET_MIME_TYPE(...),caption,is_image)
   chat = CHAT_ID(mobile) = '<digits>@c.us'
7) التصنيف (مطابق لجدول §5 من WHATSAPP_SYSTEM.md):
   OK 20x            → أرشيف 'Y' → DELETE صف الطابور   (معرّف البوابة يُحفظ في W_MSG_ATTEMPT_LOG —
                                                        فعمود PROVIDER_MSG_ID غير موجود في الأرشيف)
   409 (DUP)         → أرشيف 'DUP' بلا إرسال        → DELETE
   400/404/413/414   → أرشيف 'N' (خطأ دائم)          → DELETE
   429 / TRANSIENT_* → إبقاء: STATUS='NEW', IS_SENT='N', SEND_LOCK='N',
                       NEXT_ATTEMPT_AT=SYSDATE+تأخير، LAST_ERROR_CODE
   5xx               → STATUS='UNKNOWN', IS_SENT='F' (قرار بشري، لا إعادة تلقائية)
   شبكة/مهلة         → TRANSIENT_NET + إعادة
8) الأرشفة عبر SendWhatsappAPI.INS_W_MSG_ARCHIVE (عام) — نفس أعمدة المحرّك.
9) سطر محاولة: INSERT W_MSG_ATTEMPT_LOG (LOG_ID=W_MSG_ATTEMPT_LOG_SEQ.NEXTVAL, MSG_ID, ATTEMPT_NO,
   AT, STAGE='DIRECT', RESULT_CODE, HTTP_CODE, PROVIDER_MSG_ID, DURATION_MS, ERROR_TEXT).
10) ActivityLogger + الاستجابة (§5.3).
```

**لماذا لا نعدّل `W_MSG_DISPATCHER`؟** لأن إعادة تجميع جسم حزمة حيّة يحتوي نصوصاً عربية مخزَّنة بترميز
`WE8MSWIN1252` خطر عالٍ على قناة الإرسال الوحيدة العاملة، مقابل ربح صغير. البديل (إضافة
`SEND_NOW(ID)` إلى الحزمة) مسجَّل كخيار في §13 لصاحب القرار.

**الحدود:** مهلة الاستدعاء تُقاس من التطبيق؛ عند تجاوز 25 ثانية يُعاد الرد `504` **مع إبقاء الصف
`SENDING`** — و`RESET_STALE_CLAIMS` سيحوّله إلى `UNKNOWN` بعد 10 دقائق كما في المسار العادي. هذا
سلوك مقصود: لا ندّعي إرسالاً لم نتحقق منه.

### 6.2 `SubscriptionProbe` — فحص الاتصال (D9)

| نوع الخدمة | ما يُفحص | ما لا يُفحص |
|---|---|---|
| `WHATSAPP` | `GET {URL}/api/sessions/{PASSWORD}/status` + `X-API-Key: TOKEN` — يُحلَّل `status` كما في `SESSION_READY` | لا إرسال · لا فتح جلسة · لا `addContact` |
| `URL` (SMS) | `GET scheme://host[:port]/` **مجرداً من المسار والاستعلام** + التحقق أن القالب يحتوي `#PHONE_NO#` و`#MESSAGE#` | **لا** يُستدعى القالب بمعاملاته — ذلك يُرسل SMS حقيقية ويكلّف مالاً |
| `FIREBASE` | `HEAD {host}` فقط | لا إرسال إشعار |

- المهلة 5 ثوانٍ اتصال / 8 إجمالاً، وبلا متابعة تحويلات (>2).
- **الـURL يُقرأ من الصف فقط**؛ لا معامل URL في الطلب.
- النتيجة لا تحتوي أي سر — فقط `verdict` و`http_status` و`latency_ms` ونص عربي.
- تُسجَّل في `APP_USER_ACTIVITY` بوصف «فحص اتصال اشتراك #x → verdict».

### 6.3 `MessageQuery` — الاستعلام

```sql
WITH U AS (
  -- الفرعان يعيدان نفس الأعمدة بنفس الترتيب؛ الأعمدة غير الموجودة في الأرشيف تُعاد NULL
  SELECT 'queue'          AS SRC,
         q.ID, q.MSG_TEXT, q.MOBILE_NO, q.IS_SENT,
         q.STATUS         AS QUEUE_STATUS,
         q.ATTEMPTS, q.NEXT_ATTEMPT_AT,
         q.LAST_ERROR_CODE, q.ERROR_MSG, q.REQUEST_ID
    FROM ACCOUNTS.W_MSG_QUEUE q
  UNION ALL
  SELECT 'archive',
         a.ID, a.MSG_TEXT, a.MOBILE_NO, a.IS_SENT,
         NULL,                       -- QUEUE_STATUS
         NULL, NULL,                 -- ATTEMPTS, NEXT_ATTEMPT_AT
         NULL,                       -- LAST_ERROR_CODE
         a.ERROR_MSG,                -- ERROR_MSG
         NULL                        -- REQUEST_ID
    FROM ACCOUNTS.W_MSG_ARCHIVE a
)
SELECT * FROM (
  SELECT U.*, ROWNUM rn FROM (
    SELECT * FROM U WHERE <filters> ORDER BY <sort>, ID DESC
  ) WHERE ROWNUM <= :off + :lim
) WHERE rn > :off
```

- `total` و`counts` باستعلامَي `COUNT(*)` على نفس الـCTE بنفس الفلاتر (بلا `status` في `counts`).
- الفلاتر كلها binds — بما فيها `:sort` عبر خريطة بيضاء (`match`) لا باللصق.
- البحث العربي بالشكلين (`toOracleSearchChars($q)` و`$q`) كما في `MessageChannelController` الحالي.
- الحجم الحالي (1,491 صفاً) لا يحتاج فهرساً؛ إن تجاوز `W_MSG_ARCHIVE` مئات الآلاف يُضاف
  `CREATE INDEX IX_W_MSG_ARCHIVE_CRT ON W_MSG_ARCHIVE (CREATED_AT)` بقرار منفصل.

---

## 7. قواعد الكتابة على القاعدة

### 7.1 العربية
- **القراءة**: `ArabicEncoding::cleanData()` على كل صف (كما في `MessageChannelController` الحالي) ثم `ArabicEncodingUtils.fix()` في العميل.
- **الكتابة من الطلب**: `toOracleSearchChars()` حصراً (اسم مزود/خدمة/نص رسالة جديدة).
- **إعادة إرسال**: نص الرسالة يُنسخ **من الصف كما هو** بلا أي تحويل — إعادة الترميز تحوّل العربية إلى
  `bf,bf,bf`. القاعدة: لا يمرّ نص مقروء من القاعدة عبر دالة ترميز مرة ثانية.
- **الإرسال المباشر**: يُمرَّر النص المخزَّن كما هو إلى دوال أوراكل.

### 7.2 المعرّفات
- `W_MSG_QUEUE.ID` (وإعادة الإرسال): `MessageQueueWriter::nextId('whatsapp')` — `GREATEST(MAX queue, MAX archive)+1`.
- `MSG_QUEUE.ID`: `MessageQueueWriter::nextId('sms')`.
- `PROVIDERS.PROVIDER_ID` و`PROVIDERS_DTL.ID`: `NVL(MAX,0)+1` (لا تسلسل) — يبقى كما هو مع توثيق التسابق.
- **لا تسلسلات ولا triggers جديدة.**

### 7.3 الإيقاف المؤقت والاستئناف

```sql
-- إيقاف
UPDATE ACCOUNTS.W_MSG_QUEUE
   SET STATUS='PAUSED', IS_SENT='N', SEND_LOCK='N', UPDATED_AT=SYSDATE, UPDATED_BY=:actor
 WHERE ID=:id AND STATUS='NEW' AND NVL(SEND_LOCK,'N')='N';       -- ROWCOUNT=1 أو 409

-- استئناف
UPDATE ACCOUNTS.W_MSG_QUEUE
   SET STATUS='NEW', IS_SENT='N', SEND_LOCK='N', NEXT_ATTEMPT_AT=SYSDATE,
       UPDATED_AT=SYSDATE, UPDATED_BY=:actor
 WHERE ID=:id AND STATUS='PAUSED';
```

المشغّل `W_MSG_QUEUE_STATUS_AU` يسجّل الانتقال في `W_MSG_STATUS_HIST` تلقائياً — لا نكتب فيه يدوياً.

### 7.4 الحذف (D8)

| المصدر | السلوك |
|---|---|
| طابور | `DELETE` بعد التقاط الصف في سجل النشاط. لا يُحذف صف `SENDING/PROCESSING` (409). |
| أرشيف | `SELECT` الصف كاملاً → `ActivityLogger` (وصف يتضمن id/رقم/بصمة النص) → `DELETE`. |
| دفعة | ≤100 معرّف لكل نداء؛ تُعاد نتيجة لكل معرّف. |

### 7.5 الصلاحيات والتدقيق
كل كتابة تمرّ بـ`ActivityLogger::success` بنفس نمط `UserAdminController`، مع `module_code` الصحيح
(`providers` / `services` / `whatsapp` / `sms`).

---

## 8. العميل (Flutter)

### 8.1 الملفات

```
lib/features/services/
├── data/models/
│   ├── message_model.dart              ← يُعاد كتابته: source, queueStatus, effectiveStatus,
│   │                                     requestId, providerMsgId, attempts, nextAttemptAt,
│   │                                     claimedBy/At, sendingAt, refType/Id, actions[]
│   ├── message_filter.dart             ← جديد: كائن الاستعلام بـ==/hashCode + toQuery()
│   ├── message_page.dart               ← جديد: rows + meta + counts
│   ├── message_attempt_model.dart      ← جديد
│   ├── message_history_model.dart      ← جديد
│   ├── subscription_probe_result.dart  ← جديد: verdict + httpStatus + latency + detailAr
│   ├── provider_subscription_model.dart← +sendAttemptCnt +sentArchive +copyWith +toJsonFor*
│   ├── service_model.dart              ← +toJson +usageCount
│   └── provider_model.dart             ← +createdBy +updatedBy +copyWith
├── data/repositories/
│   ├── message_repository.dart         ← filters/sort/page/counts + الإجراءات + bulk
│   ├── provider_repository.dart        ← تفاصيل اشتراك/كشف/تبديل/فحص
│   └── service_config_repository.dart  ← updateService + fetchService
├── providers/
│   ├── messages_provider.dart          ← حالة الفلتر + التحديد + إجراءات + refresh بعد كل كتابة
│   ├── providers_provider.dart         ← notifier للاشتراكات (بدل FutureProvider عند الحاجة للتحديث)
│   └── service_config_provider.dart    ← updateService
└── presentation/
    ├── widgets/
    │   ├── wide_dialog.dart            ← جديد: نافذة وسطية واسعة (نمط tailoring_centered_dialog)
    │   ├── message_card.dart           ← بطاقة الرسالة + شريط أيقونات صغير
    │   ├── message_actions_bar.dart    ← الأيقونات المشتقة من actions[]
    │   ├── message_filter_sheet.dart   ← الفلتر المتقدم + الفرز
    │   ├── message_detail_dialog.dart  ← الاستعراض المرتّب + تبويبا المحاولات/التاريخ
    │   ├── message_edit_dialog.dart    ← كل حقول الرسالة
    │   ├── selection_bar.dart          ← شريط التحديد المتعدد
    │   ├── message_status_chip.dart    ← بديل message_status_segments (تبويبات + عدّادات)
    │   └── subscription_probe_sheet.dart
    └── screens/
        ├── messaging/message_log_screen.dart   ← يُعاد كتابته
        ├── messaging/message_compose_screen.dart ← يُعاد كتابته
        ├── providers/provider_form_screen.dart ← كل الحقول
        ├── providers/provider_subscriptions_screen.dart ← تفاصيل/تعديل/تبديل/فحص/كشف
        └── config/service_config_screen.dart   ← قائمة خدمات قابلة للتعديل
```

**ملاحظة معمارية:** `wide_dialog.dart` يوضع **داخل الميزة** (`features/services/presentation/widgets/`)
ولا يُضاف إلى `lib/core/widgets/` — فالقاعدة تقول إن `permission_gate.dart` هو الودجت المشترك الوحيد،
ولا نوسّع الـcore في مهمة ميزة. إن احتاجته ميزة أخرى لاحقاً يُنقل بقرار مستقل.

### 8.2 سجل الرسائل (واتساب ونصي)

**الشريط العلوي:** عنوان + «تحديث» + أيقونة «تحديد» (تدخل وضع التحديد المتعدد).
**تحت العنوان:** حقل بحث (إهالة 300 مللي كما هو) + زر «تصفية» بشارة عدد الفلاتر النشطة + شرائح الحالة
بعدّادات (`الكل 1491 · منتظرة 6 · فاشلة 1 · مُرسلة 1321`).
**شرائح الفلاتر النشطة** تظهر كـChips قابلة للإزالة تحت الحقل (تاريخ، مزود، خدمة، محاولات…).
**البطاقة:** الحالة + الرقم + اسم العميل + الوقت، سطران من النص، سطر المرفق/الخطأ، ثم شريط أيقونات صغير
(18px، `tooltip` عربي) مبني من `actions[]`:

```
[👁 استعراض] [✏️ تعديل] [⏸ إيقاف|▶ استئناف] [⚡ إرسال الآن] [🔁 إعادة إرسال] [🗑 حذف]
```

كل أيقونة داخل `PermissionGate`، + تأكيد للحذف/الإرسال الفوري، + SnackBar بنتيجة الخادم.
**التحديد المتعدد:** ضغطة مطوّلة أو زر «تحديد» ⇒ مربعات اختيار؛ شريط سفلي بعدد المحدد وإجراءات
**مشتركة فقط** (تقاطع `actions` لكل الصفوف). لا تُعرض أيقونة لا تنطبق على الكل.

### 8.3 نافذة الاستعراض

`showWideDialog` — وسط الشاشة، `maxWidth` 760 (وعلى الجوال `0.96×العرض`)، ارتفاع `0.86`، رأس ثابت
وشريط سفلي ثابت للإجراءات. المحتوى مُجمَّع في بطاقات:

| القسم | الحقول |
|---|---|
| الهوية | المعرّف · المصدر (طابور/أرشيف) · الحالة · تاريخ الإنشاء/التحديث |
| المستلم | الرقم · `chatId` · اسم العميل |
| الإرسال | المزود/الخدمة (بالاسم لا بالرقم) · المحاولات/الحد · المحاولة القادمة · مقفلة بواسطة/متى · بدء الإرسال · `REQUEST_ID` · `PROVIDER_MSG_ID` (من الطابور أو من سجل المحاولات) · `REF_TYPE/REF_ID` |
| المحتوى | النص كاملاً (`SelectableText`) · التعليق · اسم/مسار/نوع الملف · MIME |
| التشخيص (واتساب) | آخر رمز خطأ + `ERROR_MSG` + **جدول المحاولات** (`W_MSG_ATTEMPT_LOG`) + **تاريخ الحالات** (`W_MSG_STATUS_HIST`) |

### 8.4 نافذة التعديل

كل الحقول القابلة للتعديل: النص · الرقم · اسم العميل · المزود · الخدمة · (واتساب) الملف والتعليق.
الحفظ: طابور ⇒ `PUT`. أرشيف ⇒ `PUT` غير منطقي ⇒ **«حفظ وإعادة الإرسال»** (إنشاء صف جديد).
التحقق في العميل مطابق لـ§5.4، والأخطاء الحقلية تُعرض تحت الحقول من `errors{}`.

### 8.5 شاشة الإرسال (تطوير)

- **الوجهة**: قائمة منسدلة من الاشتراكات النشطة (المزود + الخدمة + الحالة) بدل حقلي معرّف خامّين،
  مع شارة جهوزية تظهر نتيجة آخر فحص اتصال (اليوم: «المفتاح منتهٍ»). وإن لم يوجد اشتراك نشط يظهر
  تحذير أحمر مع رابط إلى شاشة الاشتراكات.
- **الأرقام**: مُدخل متعدد الأسطر، تطبيع لكل سطر (إزالة `+` والمسافات، فرض `967` عند البداية بصفر)،
  إزالة التكرار، عدّاد «3 أرقام صالحة، 1 مرفوض» مع سبب الرفض.
- **النص**: عدّاد أحرف + تحذير عند تجاوز 4000 (سقف العمود).
- **المرفق (واتساب)**: اسم/مسار/نوع + تحقق الامتداد من `GET_MIME_TYPE`.
- **وضع الإرسال**: `إدراج في الطابور` (افتراضي) | `إرسال مباشر` — الثاني يظهر فقط لمن يملك
  `whatsapp.toggle`، ويشرح: «سيُرسل الآن عبر البوابة، ولن ينتظر دورة الطابور».
- عند المباشر: تُنشأ الرسالة في الطابور أولاً (`POST` عادي) ثم تُستدعى `send-now` على المعرّف الناتج —
  فيبقى أثر الرسالة في السجل حتى لو فشل الإرسال (لا رسائل «شبح»).

### 8.6 شاشات المزودين والخدمات

**نموذج المزود:** الاسم · النوع (قائمة `URL/FIREBASE/WHATSAPP/API/أخرى` — إلزامي) · الرابط · المستخدم ·
كلمة المرور · الحالة، **بالإضافة إلى** لوحة للقراءة فقط: المعرّف، أنشأه/متى، عدّله/متى، عدد الاشتراكات
(مع زر انتقال). حقول السر لا تُعبَّأ بالقناع `***` — تبقى فارغة ومعها تلميح «اتركها فارغة للإبقاء».

**شاشة الاشتراكات:** بطاقة لكل اشتراك تعرض الخدمة بالاسم والنوع، الحالة، المحاولات (`SEND_ATTEMPT_CNT`)،
الأرشفة (`SENT_ARCHIVE`)، وجود سر/توكن (✅/—)، والرابط. أزرار: **تفاصيل** (نافذة واسعة فيها كل الحقول)،
**تعديل**، **تفعيل/تعطيل**، **فحص الاتصال**، **كشف الأسرار** (محروس ومؤقّت 60 ثانية)، **حذف** (بحارس D11).
صفوف «خدمة غير معروفة» (لو وُجدت) تُوسم بالأحمر بلا إجراءات.

**شاشة إعدادات الخدمات:** جدول الخدمات (الرقم · الاسم · النوع · عدد الاشتراكات) مع **تعديل داخل حوار**
(الاسم + النوع من قائمة مغلقة)، إضافة، وحذف محروس بـ409 وسرد الاشتراكات المانعة. بطاقة `CORP` تبقى كما
هي لكن بحقول إلزامية (F6) وتحقق أرقام الهاتف.

### 8.7 الحالات الأربع والتخطيط
كل شاشة: تحميل / نجاح / فارغ (**بسبب** + إجراء مقترح) / خطأ (+ إعادة محاولة). `Responsive` للتبديل بين
بطاقات الجوال وجدول سطح المكتب عند 768/1100، ولا ألوان خارج `AppColors`، ولا `withOpacity` مهجورة.
تُوسَّع `test/responsive_layout_test.dart` بالشاشات والنوافذ الجديدة على 360×640 و1280×800.

---

## 9. الأمان

| # | الخطر | الضابط |
|---|---|---|
| T1 | أسرار المزودين | لا تُعاد في القوائم إطلاقاً · مسار `/credentials` منفصل ومؤقّت · كل كشف = سطر تدقيق · لا سرّ في أي `Log::` |
| T2 | SSRF عبر «فحص الاتصال» | الـURL من الصف فقط، `http/https` فقط، بلا متابع تحويلات، مهلة قصيرة، ولا استدعاء لقالب SMS بمعاملاته |
| T3 | إرسال غير مقصود | الإرسال الفوري و«إعادة الإرسال» خلف `*.toggle` + تأكيد صريح + سطر سجل نشاط لكل نداء |
| T4 | حذف أرشيف رسمي | تدقيق كامل قبل الحذف (D8) + تأكيد مكتوب بعدد الرسائل |
| T5 | إيقاف قناة بصمت | D11: لا تعطيل/حذف آخر اشتراك نشط + تحذير في الواجهة عند تعديل اشتراك نشط |
| T6 | تلف العربية | لا إعادة ترميز لنص مقروء من القاعدة (§7.1) + اختبار وحدة يثبّت ذلك |
| T7 | تنفيذ SQL عبر الفرز/الفلاتر | `match` بخريطة بيضاء + binds فقط |
| T8 | تفعيل رسائل بلا اشتراك | `resolveDestination` قبل أي إدراج — نفس قاعدة `MessageQueueWriter` |

---

## 10. الاختبارات

### 10.1 Flutter (`flutter_test`، بلا شبكة — نمط `_FakeAdapter` القائم)

| الملف | التغطية |
|---|---|
| `test/features/services/message_status_test.dart` (جديد) | مصفوفة §4.1 كاملة، **وعلى رأسها** `IS_SENT='F'` + `STATUS='NEW'` ⇒ `pending` (حالة البيانات الحيّة) |
| `test/features/services/message_actions_test.dart` (جديد) | §4.2 × الصلاحيات: لا أيقونة بلا كود، ولا إجراء غير مسموح لحالة |
| `test/features/services/message_filter_test.dart` (جديد) | `toQuery()` والتساوي (`==`/`hashCode`) وعدم إعادة البناء بلا تغيير |
| `test/features/services/services_models_test.dart` (توسيع) | الحقول الجديدة، المفاتيح UPPER/lower، الأرقام كنصوص، `fix()` للعربية |
| `test/features/services/subscription_probe_test.dart` (جديد) | تحليل `verdict` وتلوينه ونصه العربي |
| `test/features/services/services_repository_test.dart` (توسيع) | الفلاتر في الاستعلام، الدفعات، وأشكال الأخطاء |
| `test/responsive_layout_test.dart` (توسيع) | بطاقة الرسالة + النوافذ الثلاث على مقاسين، `takeException() == null` |

### 10.2 Laravel (Pest 3 — قراءة/رفض فقط على القاعدة الحيّة)

| الملف | التغطية |
|---|---|
| `tests/Unit/MessageStatusTest.php` | الحالة المؤثرة وتعبير SQL — بلا قاعدة |
| `tests/Unit/WhatsAppClassificationTest.php` | كل شكل رد (`OK:`, `ERROR:HTTP_409:`, `ERROR:NET_ERR:`, JSON 5xx) → القرار الصحيح |
| `tests/Feature/MessagingRoutesTest.php` | 401 بلا توكن · 403 بكود ناقص · 422 لفلتر/فرز غير معروف · `meta.counts` موجود · **لا `PASSWORD`/`TOKEN` في أي استجابة** |
| `tests/Feature/MessagingActionsTest.php` | 404 لمعرّف مجهول · 409 لإيقاف رسالة `SENDING` · 409 لإرسال بلا اشتراك نشط · رفض الدفعات >100 |
| `tests/Feature/SubscriptionsTest.php` | 403 بلا `reveal_credentials` · أن `/credentials` يكتب سطر نشاط · 409 لتعطيل آخر اشتراك نشط · 409 لحذف مزود له اشتراكات |
| `tests/Feature/ServiceCatalogTest.php` | 409 لحذف خدمة مستخدمة · 422 لنوع خارج القائمة · 422 لغياب `service_type` |
| `tests/Feature/BusinessRoutesSealedTest.php` | يمرّ **بلا تعديل** — كل مسار جديد محروس |

> **لا كتابة على جداول ERP.** اختبارات الكتابة تُغطّى بفروع الرفض (409/422/404) التي تعود قبل أي
> `INSERT`. أي اختبار يحتاج كتابة حقيقية على `W_MSG_QUEUE` يُعلَّم `WHATSAPP_WRITE_SMOKE=1` ويُشغَّل يدوياً
> بموافقة صريحة على رقم اختبار.

### 10.3 مصفوفة قبول يدوية

1. بلا `whatsapp.toggle`: لا تظهر أيقونات الإيقاف/الإرسال الفوري/إعادة الإرسال، والمسارات تُعيد 403.
2. إيقاف الرسالة #10873 ثم استئنافها: تتحول `PAUSED` ثم `NEW`، ويظهر السطران في `W_MSG_STATUS_HIST`.
3. «فحص الاتصال» على الاشتراك #3 **الآن** يعطي `unauthorized` بنص «API key has expired» في أقل من ثانية.
4. بعد تحديث `TOKEN` من شاشة التعديل: الفحص يعطي `ready`، ثم «إرسال الآن» على صف اختباري ينقل الصف
   إلى `W_MSG_ARCHIVE` بحالة `Y` ويضيف سطراً في `W_MSG_ATTEMPT_LOG` بـ`STAGE='DIRECT'`.
5. صف استنفد محاولاته (`DEAD`): «إعادة إرسال الكل» ⇒ صف جديد لكل فاشل، بمعرّف و`REQUEST_ID` مختلفين عن الأصل.
6. حذف رسالة مؤرشفة ⇒ تختفي من السجل، ويظهر سطر نشاط يحمل معرّفها ورقمها.
7. تعطيل آخر اشتراك نشط لواتساب ⇒ 409 وتلميح «سيوقف كل الإرسال».
8. إضافة مزود بلا نوع ⇒ 422 من الواجهة والخادم (لا 500).
9. عربي: اسم خدمة/مزود يُحفظ ويُقرأ سليماً بعد إعادة التحميل.

---

## 11. المراحل ومعايير القبول

| المرحلة | العمل | معيار القبول | التقدير |
|---|---|---|---|
| **0** | اعتماد القرارات D1–D12 وإجابات §13 | لا بند مفتوح | 0.5 يوم |
| **1** | `MessageStatus` + `MessageQuery` + `MessageActions` + إعادة كتابة `index/show` | `meta.counts` مطابق لاستعلام يدوي · صف `NEW+F` يظهر «منتظرة» | 2 يوم |
| **2** | تفاصيل موحّدة + `/attempts` + `/history` + أسماء المزود/الخدمة | نافذة الاستعراض تعرض كل الحقول بلا N+1 | 1.5 يوم |
| **3** | تعديل/حذف/إيقاف/استئناف/إعادة إرسال (فردي ودفعة) | §10.3 (2)(5)(6) | 2.5 يوم |
| **4** | `WhatsAppDirectSender` + `/send-now` + تطوير شاشة الإرسال بخياري الإرسال | §10.3 (3)(4) | 2.5 يوم |
| **5** | المزودون: النموذج الكامل + إصلاح F1/F3 | 422 لا 500 · كل حقول الجدول ممثَّلة | 1.5 يوم |
| **6** | الاشتراكات: تفاصيل/كشف/تعديل/تبديل/فحص + إصلاح F2/F10/F11/D11 | §10.3 (7) · الفحص يعطي الحكم الصحيح لكل حالة | 3 أيام |
| **7** | الخدمات: قائمة/تعديل/حذف محروس + إصلاح F4/F5/F6 | 409 لحذف مستخدمة · 422 لنوع حر | 1.5 يوم |
| **8** | مرآة SMS (فلاتر/إجراءات/إعادة إرسال) + لافتة جهوزية القناة | الواجهة تعمل على 82 صفاً فاشلاً | 1.5 يوم |
| **9** | الاختبارات والضبط والتوثيق (`db_commends.md` / `devloping_history.md` / أرقام AGENTS) | `flutter analyze` + `flutter test` + `pest` + `pint` خضراء | 3 أيام |

**الإجمالي: 18–20 يوم عمل.** المراحل 1–3 و5–7 مستقلة تقريباً ويمكن توزيعها على مسارين.

---

## 12. المخاطر والتراجع

| # | الخطر | الأثر | التخفيف |
|---|---|---|---|
| R1 | الإرسال المباشر يرسل مرتين | متوسط | `clientRequestId` (بصمة `REQUEST_ID`) يمنع التكرار على البوابة + `SEND_LOCK` + تأكيد صريح |
| R2 | انهيار PHP أثناء الإرسال | منخفض | الصف يبقى `SENDING` والمنظّف يحوّله `UNKNOWN` بعد 10 دقائق — لا ادّعاء نجاح |
| R3 | تعديل اشتراك نشط أثناء الإرسال | متوسط | قراءة الاشتراك مرة واحدة داخل العملية + `activity log` قبل/بعد |
| R4 | حذف أرشيف لا رجعة فيه | متوسط | تدقيق كامل قبل الحذف + صلاحية مستقلة + تأكيد |
| R5 | بطء الاستعلام بعد نمو الأرشيف | منخفض الآن | `ROWNUM` + عدّادات مستقلة + فهرس عند تجاوز الحد |
| R6 | تعارض حالة الإيقاف مع دورة جارية | متوسط | كل تحديث بشرط `WHERE STATUS=…` و`ROWCOUNT=1` وإلا 409 |
| R7 | العميل يعرض إجراءً يرفضه الخادم | منخفض | `actions[]` من الخادم هي المصدر الوحيد |

**التراجع:** لا تغيير في المخطط ⇒ التراجع = إعادة نشر الواجهة السابقة. الصفوف التي تغيّرت حالتها إلى
`PAUSED` تُعاد بـ`W_MSG_DISPATCHER.REQUEUE(id)` (إجراء قائم). ملفات SQL الاختيارية (§14) لها سكربت عكسي.

---

## 13. قرارات مطلوبة منك

| # | السؤال | التوصية |
|---|---|---|
| **D-1** | الإرسال المباشر: تنفيذه في Laravel عبر دوال أوراكل (لا DDL) أم بإضافة `SEND_NOW(ID)` إلى حزمة `W_MSG_DISPATCHER` (يحتاج إعادة تجميع جسم حزمة حيّة)؟ | **Laravel** — خطر أقل، ونفس النقل |
| **D-2** | حذف رسالة من الأرشيف: مسموح (بتدقيق كامل) أم ممنوع والاكتفاء بالإخفاء؟ | **مسموح بتدقيق** — كما طلبت، مع أثر محفوظ في سجل النشاط |
| **D-3** | SMS: نكتفي بالطابور والواجهة (وإرسالها يبقى متوقفاً)، أم تُصلَح حزمتا `MSG_QUEUE_TAPI`/`MSG_ARCHIVE_TAPI` (إعادة تجميع/إصلاح، DDL) في مرحلة منفصلة؟ | **منفصلة** — لا تخلطها بهذه الموجة |
| **D-4** | `PROVIDERS.TYPE`: قائمة مغلقة (`URL/FIREBASE/WHATSAPP/API`) أم قائمة + «أخرى» بنص حر؟ | **قائمة + «أخرى»** (العمود NOT NULL ويحتمل أي وصف) |

**سؤال تشغيلي عاجل (خارج نطاق الكود):** مفتاح واتساب في الاشتراك #3 منتهٍ — هل نحدّثه عبر الشاشة
بعد بنائها، أم تحدّثه أنت الآن من `PROVIDERS_DTL.TOKEN` ليعود الإرسال قبل تسليم الكود؟

---

## 14. ملاحق

### 14.1 استعلامات تحقق (قبل/بعد)

```sql
-- 1) الحالة الحقيقية للطابور (يجب أن تفرّق NEW عن DEAD صراحةً)
SELECT STATUS, IS_SENT, COUNT(*) FROM W_MSG_QUEUE GROUP BY STATUS, IS_SENT ORDER BY 1;

-- 2) هل القناة جاهزة الآن؟
SELECT SendWhatsappAPI.checkApiStatus(
         (SELECT URL      FROM PROVIDERS_DTL WHERE ID=3),
         (SELECT PASSWORD FROM PROVIDERS_DTL WHERE ID=3),
         (SELECT TOKEN    FROM PROVIDERS_DTL WHERE ID=3)) FROM DUAL;

-- 3) آخر ما جرى على البوابة
SELECT * FROM (SELECT STAGE, RESULT_CODE, HTTP_CODE, TO_CHAR(AT,'MM-DD HH24:MI') AT,
                      SUBSTR(ERROR_TEXT,1,90) ERR
                 FROM W_MSG_ATTEMPT_LOG ORDER BY LOG_ID DESC) WHERE ROWNUM<=10;

-- 4) الاشتراكات وصلاحيتها للاستخدام
SELECT d.ID, d.PROVIDER_ID, d.SERVICE_ID, s.SERVICE_TYPE, d.STATUS, d.SEND_ATTEMPT_CNT,
       CASE WHEN d.URL IS NULL THEN 'NO' ELSE 'YES' END HAS_URL,
       CASE WHEN d.PASSWORD IS NULL THEN 'NO' ELSE 'YES' END HAS_SESSION,
       CASE WHEN d.TOKEN IS NULL THEN 'NO' ELSE 'YES' END HAS_KEY
  FROM PROVIDERS_DTL d LEFT JOIN SERVICES s ON s.SERVICE_ID = d.SERVICE_ID ORDER BY d.ID;

-- 5) خدمات مستخدمة (تمنع الحذف)
SELECT s.SERVICE_ID, s.SERVICE_NAME, COUNT(d.ID) USED_BY
  FROM SERVICES s LEFT JOIN PROVIDERS_DTL d ON d.SERVICE_ID = s.SERVICE_ID
 GROUP BY s.SERVICE_ID, s.SERVICE_NAME ORDER BY 1;
```

### 14.2 خريطة الملفات المتأثرة

| الملف | التغيير |
|---|---|
| `kyApp_API/routes/api.php` | +17 مساراً محمياً (279 → 296) |
| `kyApp_API/app/Http/Controllers/Services/MessageChannelController.php` | إعادة كتابة (فلاتر/فرز/عدّادات/أفعال) |
| `kyApp_API/app/Http/Controllers/Services/ProviderController.php` | كشف/تفاصيل/تبديل/فحص + حراس FK + `TYPE` إلزامي |
| `kyApp_API/app/Http/Controllers/Services/ServiceConfigController.php` | `service_type` مغلق + حراس `CORP`/الحذف |
| `kyApp_API/app/Support/Messaging/*` | 7 ملفات جديدة |
| `lib/features/services/**` | 8 ملفات معدَّلة + 13 ملفاً جديداً (§8.1) |
| `lib/core/constants/permission_codes.dart` | **لا تغيير** |
| `test/features/services/*` · `test/responsive_layout_test.dart` | 3 جديدة + 3 موسّعة |
| `kyApp_API/tests/{Unit,Feature}/*` | 4 جديدة |
| `AGENTS.md` · `devloping_history.md` · `db_commends.md` | تحديث أرقام المسارات والأدلة |

### 14.3 ما لا تفعله هذه الخطة (قائمة سلبية)

- لا جداول جديدة، لا migrations، لا `build_runner`، لا freezed.
- لا تعديل على `W_MSG_DISPATCHER` أو `SENDWHATSAPPAPI` ولا إعادة تجميع حزم.
- لا تعديل على `MSG_QUEUE_TAPI`/`MSG_ARCHIVE_TAPI` (قرار D-3).
- لا أكواد صلاحية جديدة، ولا DML على `APP_PERMISSIONS`.
- لا مسارات في `app_router.dart` — الشاشات تُدفع بـ`Navigator.push`.
- لا `UPDATE/DELETE` على جداول ERP (`CUST`, `ENTRY_MAIN`, …).
- لا أسرار في استجابة أو سجل، ولا `git commit` قبل مراجعتك.
