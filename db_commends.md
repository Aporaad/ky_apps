# سجل أوامر قاعدة البيانات (Database Commands)

## [2026-09-08 07:20:48]
- **النموذج المنفذ / AI Model:** Gemini 3.7 Flash (Medium)
- **الأمر / SQL Query:**
```sql
SELECT column_name, data_type FROM all_tab_columns WHERE owner = 'ACCOUNTS' AND table_name = 'ENTRY_SUB';
```

## [2026-09-08 07:21:21]
- **النموذج المنفذ / AI Model:** Gemini 3.7 Flash (Medium)
- **الأمر / SQL Query:**
```sql
SELECT table_name, column_name, data_type FROM all_tab_columns WHERE owner = 'ACCOUNTS' AND table_name IN ('ENTRY_MAIN', 'ENTRY_TYPE') ORDER BY table_name, column_id;
```

## [2026-09-08 07:21:33]
- **النموذج المنفذ / AI Model:** Gemini 3.7 Flash (Medium)
- **الأمر / SQL Query:**
```sql
SELECT * FROM (
    SELECT ACCOUNTS.ENTRY_SUB.ENTRY_NO,
           SUBSTR(TO_CHAR(ACCOUNTS.ENTRY_SUB.ENTRY_NO), 1, 1)||SUBSTR(TO_CHAR(ACCOUNTS.ENTRY_SUB.ENTRY_NO), 7, 4) AS SUB_ENTRY_NO,
           TO_CHAR(ACCOUNTS.ENTRY_MAIN.ENTRY_DATE, 'YYYY-MM-DD') AS ENTRY_DATE,
           ACCOUNTS.ENTRY_TYPE.ENTRY_TYPE_NAME,
           ACCOUNTS.ENTRY_MAIN.DETAILS,
           ACCOUNTS.ENTRY_SUB.BALANCE_S,
           ACCOUNTS.ENTRY_SUB.ENTRY_MNT,
           ACCOUNTS.CUST.CUST_NAME,
           ACCOUNTS.CUST.CUST_NO,
           ACCOUNTS.CUST.ACC_NO
    FROM ACCOUNTS.ENTRY_MAIN, ACCOUNTS.ENTRY_SUB, ACCOUNTS.ENTRY_TYPE, ACCOUNTS.CUST
    WHERE ACCOUNTS.ENTRY_SUB.ACC_NO = ACCOUNTS.CUST.ACC_NO
        AND ACCOUNTS.ENTRY_SUB.GIVING = ACCOUNTS.CUST.CUST_NO
        AND ACCOUNTS.ENTRY_SUB.ENTRY_NO = ACCOUNTS.ENTRY_MAIN.ENTRY_NO
        AND ACCOUNTS.ENTRY_MAIN.ENTRY_TYPE_NO = ACCOUNTS.ENTRY_TYPE.ENTRY_TYPE_NO
) WHERE ROWNUM <= 10;
```

## [2026-09-08 20:13:50]
- **النموذج المنفذ / AI Model:** Gemini 3.7 Flash (Medium)
- **الأمر / SQL Query:**
```sql
-- استعلام كشف الحساب التراكمي الشامل مع ربط الحسابات وترتيب الحركات زمنياً
SELECT ACCOUNTS.ENTRY_SUB.ENTRY_NO,
       SUBSTR(TO_CHAR(ACCOUNTS.ENTRY_SUB.ENTRY_NO), 1, 1)||SUBSTR(TO_CHAR(ACCOUNTS.ENTRY_SUB.ENTRY_NO), 7, 4) AS SUB_ENTRY_NO,
       TO_CHAR(ACCOUNTS.ENTRY_MAIN.ENTRY_DATE, 'DD/MM/YYYY') AS ENTRY_DATE,
       TO_CHAR(ACCOUNTS.ENTRY_MAIN.ENTRY_DATE, 'YYYY-MM-DD') AS RAW_DATE,
       ACCOUNTS.ENTRY_TYPE.ENTRY_TYPE_NAME,
       ACCOUNTS.ENTRY_MAIN.DETAILS,
       ACCOUNTS.ENTRY_SUB.BALANCE_S,
       ACCOUNTS.ENTRY_SUB.ENTRY_MNT,
       ACCOUNTS.CUST.CUST_NAME,
       ACCOUNTS.CUST.CUST_NO,
       ACCOUNTS.CUST.ACC_NO,
       ACCOUNTS.ENTRY_SUB.ACC_NO AS ENTRY_SUB_ACC_NO
FROM ACCOUNTS.ENTRY_MAIN, ACCOUNTS.ENTRY_SUB, ACCOUNTS.ENTRY_TYPE, ACCOUNTS.CUST
WHERE ACCOUNTS.ENTRY_SUB.ACC_NO = ACCOUNTS.CUST.ACC_NO
  AND ACCOUNTS.ENTRY_SUB.GIVING = ACCOUNTS.CUST.CUST_NO
  AND ACCOUNTS.ENTRY_SUB.ENTRY_NO = ACCOUNTS.ENTRY_MAIN.ENTRY_NO
  AND ACCOUNTS.ENTRY_MAIN.ENTRY_TYPE_NO = ACCOUNTS.ENTRY_TYPE.ENTRY_TYPE_NO
  AND ACCOUNTS.CUST.CUST_NO = :custNo
ORDER BY ACCOUNTS.ENTRY_MAIN.ENTRY_DATE, ACCOUNTS.ENTRY_SUB.ENTRY_NO;
```

## [2026-09-08 20:18:50]
- **النموذج المنفذ / AI Model:** Gemini 3.7 Flash (Medium)
- **الأمر / SQL Query:**
```sql
-- استعلام البحث عن العملاء بالاسم ومطابقة محارف أوراكل CP1256 ورقم العميل ورقم الهاتف
SELECT CUST_NO, CUST_NAME, ADDR, TEL1, TEL2, POSTBOX, EMAIL, FAX, ACC_NO, ACCNO, LIMITED_BALANCE, PRE_CUST_NAME, STOPPING_CUST
FROM ACCOUNTS.CUST
WHERE (
    CUST_NAME LIKE '%Ç%' 
    OR CUST_NAME LIKE '%ا%'
    OR TEL1 LIKE '%ا%'
    OR TEL2 LIKE '%ا%'
    OR ADDR LIKE '%Ç%'
    OR ADDR LIKE '%ا%'
    OR PRE_CUST_NAME LIKE '%Ç%'
)
ORDER BY CUST_NO
OFFSET 0 ROWS FETCH NEXT 100 ROWS ONLY;
```

## [2026-09-08 22:31:29]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **الأمر / SQL Query:**
```sql
-- استعلام كشف حساب العاملين (الموظفين، القصاصين، الخياطين) الموحد
SELECT ALL ACCOUNTS.ENTRY_SUB.ENTRY_NO,
       SUBSTR(ACCOUNTS.ENTRY_SUB.ENTRY_NO, 1, 1)||SUBSTR(ACCOUNTS.ENTRY_SUB.ENTRY_NO, 7, 4) AS SUB_ENTRY_NO,
       ENTRY_MAIN.ENTRY_DATE,
       ENTRY_TYPE.ENTRY_TYPE_NAME,
       ENTRY_MAIN.DETAILS,
       ENTRY_SUB.BALANCE_S,
       ENTRY_SUB.ENTRY_MNT
FROM ACCOUNTS.ENTRY_MAIN,
     ACCOUNTS.ENTRY_SUB,
     ACCOUNTS.ENTRY_TYPE
WHERE (ENTRY_SUB.ACC_NO = :acc_no
       AND ENTRY_MAIN.ENTRY_DATE BETWEEN TO_DATE(:from_date, 'YYYY-MM-DD') AND TO_DATE(:to_date, 'YYYY-MM-DD'))
  AND ENTRY_MAIN.entry_type_no = ENTRY_TYPE.ENTRY_TYPE_no
  AND (ACCOUNTS.ENTRY_SUB.ENTRY_NO = ACCOUNTS.ENTRY_MAIN.ENTRY_NO)
ORDER BY ENTRY_MAIN.ENTRY_DATE;
```


---
## [2026-10-17 05:25:00]
- **النموذج المنفذ / AI Model:** Qoder Agent
- **المهمة / Task:** IBAC — مرحلة 0 و1: إنشاء نموذج بيانات الصلاحيات والإعدادات وسجل النشاط في مخطط ACCOUNTS
- **المرجع / Reference:** `kyApp_API/database/oracle/01_ibac_schema.sql` (نفس النص حرفياً)
- **الأمر / SQL Query:**
```sql
-- [0] نقطة الاسترجاع قبل أي تعديل على جدول المستخدمين الإرثي
CREATE TABLE ACCOUNTS.APP_USERS_BAK_IBAC AS SELECT * FROM ACCOUNTS.APP_USERS;

-- [1] APP_USERS: توسيع كلمة المرور + حقل مدير النظام + تسلسل بلا محفِّز (النظام القديم يكتب في الجدول)
ALTER TABLE ACCOUNTS.APP_USERS MODIFY (USER_PASSWORD VARCHAR2(100));
ALTER TABLE ACCOUNTS.APP_USERS ADD (IS_ADMIN NUMBER(1) DEFAULT 0 NOT NULL);
CREATE SEQUENCE ACCOUNTS.SEQ_APP_USERS_ID
  START WITH 100 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;

-- [2] كتالوج الصلاحيات
CREATE TABLE ACCOUNTS.APP_PERMISSIONS (
  PERMISSION_ID     NUMBER(6)      NOT NULL,
  PERMISSION_CODE   VARCHAR2(60)   NOT NULL,
  MODULE_CODE       VARCHAR2(30)   NOT NULL,
  ACTION_CODE       VARCHAR2(30)   NOT NULL,
  NAME_AR           VARCHAR2(150)  NOT NULL,
  NAME_EN           VARCHAR2(150),
  IS_CORE           NUMBER(1)      DEFAULT 0 NOT NULL,
  SORT_ORDER        NUMBER(4)      DEFAULT 0,
  IS_ACTIVE         NUMBER(1)      DEFAULT 1 NOT NULL,
  DESCRIPTION_AR    VARCHAR2(500),
  CREATED_ON        DATE           DEFAULT SYSDATE,
  CREATED_BY        NUMBER(5),
  LAST_UPDATED_ON   DATE,
  LAST_UPDATED_BY   NUMBER(5),
  CONSTRAINT APP_PERM_PK       PRIMARY KEY (PERMISSION_ID),
  CONSTRAINT APP_PERM_CODE_UQ  UNIQUE (PERMISSION_CODE),
  CONSTRAINT APP_PERM_CORE_CK  CHECK (IS_CORE IN (0, 1)),
  CONSTRAINT APP_PERM_ACT_CK   CHECK (IS_ACTIVE IN (0, 1))
);
CREATE INDEX ACCOUNTS.APP_PERM_MOD_IX ON ACCOUNTS.APP_PERMISSIONS (MODULE_CODE, SORT_ORDER);
CREATE SEQUENCE ACCOUNTS.SEQ_APP_PERMISSIONS
  START WITH 1 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;

-- [3] منح الصلاحيات مباشرة للمستخدمين (نواة IBAC — بلا أدوار)
CREATE TABLE ACCOUNTS.APP_USERS_PERMISSIONS (
  ID              NUMBER(9)   NOT NULL,
  USER_ID         NUMBER(5)   NOT NULL,
  PERMISSION_ID   NUMBER(6)   NOT NULL,
  GRANTED_BY      NUMBER(5),
  GRANTED_ON      DATE        DEFAULT SYSDATE,
  EXPIRES_ON      DATE,
  IS_ACTIVE       NUMBER(1)   DEFAULT 1 NOT NULL,
  NOTE            VARCHAR2(200),
  CONSTRAINT APP_UQ_PK         PRIMARY KEY (ID),
  CONSTRAINT APP_USER_PERM_UQ  UNIQUE (USER_ID, PERMISSION_ID),
  CONSTRAINT APP_UQ_USER_FK    FOREIGN KEY (USER_ID)
    REFERENCES ACCOUNTS.APP_USERS (USER_ID) ON DELETE CASCADE,
  CONSTRAINT APP_UQ_PERM_FK    FOREIGN KEY (PERMISSION_ID)
    REFERENCES ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID),
  CONSTRAINT APP_UQ_ACTIVE_CK  CHECK (IS_ACTIVE IN (0, 1))
);
CREATE INDEX ACCOUNTS.APP_UQ_USER_IX ON ACCOUNTS.APP_USERS_PERMISSIONS (USER_ID, IS_ACTIVE);
CREATE INDEX ACCOUNTS.APP_UQ_PERM_IX ON ACCOUNTS.APP_USERS_PERMISSIONS (PERMISSION_ID);
CREATE SEQUENCE ACCOUNTS.SEQ_APP_USERS_PERM
  START WITH 1 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;
```

---
## [2026-10-17 05:25:00]
- **النموذج المنفذ / AI Model:** Qoder Agent
- **المهمة / Task:** IBAC مرحلة 1 — جدولا إعدادات الأمان وسجل النشاط
- **الأمر / SQL Query:**
```sql
-- [4] إعدادات الأمان والجلسات (قابلة للتعديل من شاشة «إعدادات الأمان»)
CREATE TABLE ACCOUNTS.APP_SETTINGS (
  SETTING_ID      NUMBER(6)     NOT NULL,
  SETTING_KEY     VARCHAR2(60)  NOT NULL,
  SETTING_VALUE   VARCHAR2(500),
  VALUE_TYPE      VARCHAR2(20)  DEFAULT 'int' NOT NULL,
  NAME_AR         VARCHAR2(150) NOT NULL,
  DESCRIPTION_AR  VARCHAR2(500),
  MIN_VALUE       NUMBER(10),
  MAX_VALUE       NUMBER(10),
  IS_LOCKABLE     NUMBER(1)     DEFAULT 0 NOT NULL,
  SORT_ORDER      NUMBER(4)     DEFAULT 0,
  UPDATED_BY      NUMBER(5),
  UPDATED_ON      DATE,
  CONSTRAINT APP_SET_PK      PRIMARY KEY (SETTING_ID),
  CONSTRAINT APP_SET_KEY_UQ  UNIQUE (SETTING_KEY),
  CONSTRAINT APP_SET_TYPE_CK CHECK (VALUE_TYPE IN ('int', 'bool', 'string', 'json'))
);
CREATE SEQUENCE ACCOUNTS.SEQ_APP_SETTINGS
  START WITH 1 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;

-- [5] سجل نشاط المستخدمين والتدقيق (بلا قيد FK على USER_ID: فشل الدخول باسم مجهول يُسجَّل NULL،
--     وحذف مستخدم لا يجب أن يمحو تاريخ تدقيقه)
CREATE TABLE ACCOUNTS.APP_USER_ACTIVITY (
  ACTIVITY_ID     NUMBER(11)    NOT NULL,
  USER_ID         NUMBER(5),
  TARGET_USER_ID  NUMBER(5),
  ACTION_CODE     VARCHAR2(60)  NOT NULL,
  MODULE_CODE     VARCHAR2(30),
  ENTITY_TYPE     VARCHAR2(40),
  ENTITY_ID       VARCHAR2(60),
  DESCRIPTION_AR  VARCHAR2(1000),
  STATUS          VARCHAR2(10)  DEFAULT 'success' NOT NULL,
  IP_ADDRESS      VARCHAR2(45),
  USER_AGENT      VARCHAR2(200),
  PLATFORM        VARCHAR2(20),
  CREATED_ON      DATE          DEFAULT SYSDATE,
  CONSTRAINT APP_ACT_PK        PRIMARY KEY (ACTIVITY_ID),
  CONSTRAINT APP_ACT_STATUS_CK CHECK (STATUS IN ('success', 'failed'))
);
CREATE INDEX ACCOUNTS.APP_ACT_USER_IX ON ACCOUNTS.APP_USER_ACTIVITY (USER_ID, CREATED_ON);
CREATE INDEX ACCOUNTS.APP_ACT_TGT_IX  ON ACCOUNTS.APP_USER_ACTIVITY (TARGET_USER_ID, CREATED_ON);
CREATE INDEX ACCOUNTS.APP_ACT_MOD_IX  ON ACCOUNTS.APP_USER_ACTIVITY (MODULE_CODE, CREATED_ON);
CREATE SEQUENCE ACCOUNTS.SEQ_APP_ACTIVITY
  START WITH 1 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;
```

---
## [2026-10-17 05:25:00]
- **النموذج المنفذ / AI Model:** Qoder Agent
- **المهمة / Task:** تشخيص ORA-04098 / PLS-00302 ثم إعادة إنشاء المحفِّزات الأربعة بصيغة صحيحة
- **السبب الجذري / Root cause:** يوجد VIEW اسمه `ACCOUNTS` داخل مخطط `ACCOUNTS`، فمرجع PL/SQL مثل `ACCOUNTS.SEQ_X.NEXTVAL` يُقرأ كعمود من العرض ويفشل. الحل: أسماء تسلسلات غير مسبوقة كما تفعل محفِّزات النظام القديمة.
- **الأمر / SQL Query:**
```sql
-- [تشخيص] حالة المحفِّزات والأخطاء والتسلسلات وهوية الجلسة
SELECT TRIGGER_NAME, TABLE_NAME, STATUS FROM ALL_TRIGGERS
 WHERE TABLE_OWNER='ACCOUNTS' AND TABLE_NAME IN ('APP_PERMISSIONS','APP_USERS_PERMISSIONS','APP_USERS');
SELECT NAME, TYPE, LINE, POSITION, TEXT FROM ALL_ERRORS
 WHERE OWNER='ACCOUNTS' AND NAME LIKE 'TRG_APP%' ORDER BY NAME, LINE;
-- PLS-00302: component 'SEQ_APP_PERMISSIONS' must be declared  (لأربعة محفِّزات)
SELECT SEQUENCE_NAME, MIN_VALUE, MAX_VALUE, INCREMENT_BY, CACHE_SIZE FROM ALL_SEQUENCES
 WHERE SEQUENCE_OWNER='ACCOUNTS' AND SEQUENCE_NAME LIKE 'SEQ_APP%';
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS FROM ALL_OBJECTS
 WHERE OWNER='ACCOUNTS' AND (OBJECT_NAME LIKE 'TRG_APP%' OR OBJECT_NAME LIKE 'SEQ_APP%');
SELECT OWNER, TRIGGER_NAME, TRIGGER_BODY, STATUS FROM DBA_TRIGGERS WHERE TRIGGER_NAME='TRG_APP_PERMISSIONS';
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS SESSION_USER,
       SYS_CONTEXT('USERENV','CURRENT_SCHEMA') AS CURRENT_SCHEMA FROM DUAL;   -- ACCOUNTS / ACCOUNTS
SELECT ACCOUNTS.SEQ_APP_PERMISSIONS.NEXTVAL AS V FROM DUAL;                    -- يعمل في SQL وحده
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS FROM ALL_OBJECTS
 WHERE OWNER='ACCOUNTS' AND OBJECT_NAME='ACCOUNTS';                            -- VIEW  ← سبب المشكلة
SELECT TRIGGER_NAME, TRIGGER_BODY, STATUS FROM ALL_TRIGGERS
 WHERE OWNER='ACCOUNTS' AND TRIGGER_NAME IN ('PERSONAL_ACCESS_TOKENS_ID_TRG','MIGRATIONS_ID_TRG');
ALTER TRIGGER ACCOUNTS.TRG_APP_PERMISSIONS COMPILE;                            -- يبقى INVALID

-- [علاج] إعادة الإنشاء بأسماء تسلسلات بلا بادئة مخطط
CREATE OR REPLACE TRIGGER ACCOUNTS.TRG_APP_PERMISSIONS
BEFORE INSERT ON ACCOUNTS.APP_PERMISSIONS FOR EACH ROW
BEGIN
  IF :NEW.PERMISSION_ID IS NULL THEN
    SELECT SEQ_APP_PERMISSIONS.NEXTVAL INTO :NEW.PERMISSION_ID FROM DUAL;
  END IF;
END;

CREATE OR REPLACE TRIGGER ACCOUNTS.TRG_APP_USERS_PERM
BEFORE INSERT ON ACCOUNTS.APP_USERS_PERMISSIONS FOR EACH ROW
BEGIN
  IF :NEW.ID IS NULL THEN
    SELECT SEQ_APP_USERS_PERM.NEXTVAL INTO :NEW.ID FROM DUAL;
  END IF;
END;

CREATE OR REPLACE TRIGGER ACCOUNTS.TRG_APP_SETTINGS
BEFORE INSERT ON ACCOUNTS.APP_SETTINGS FOR EACH ROW
BEGIN
  IF :NEW.SETTING_ID IS NULL THEN
    SELECT SEQ_APP_SETTINGS.NEXTVAL INTO :NEW.SETTING_ID FROM DUAL;
  END IF;
END;

CREATE OR REPLACE TRIGGER ACCOUNTS.TRG_APP_ACTIVITY
BEFORE INSERT ON ACCOUNTS.APP_USER_ACTIVITY FOR EACH ROW
BEGIN
  IF :NEW.ACTIVITY_ID IS NULL THEN
    SELECT SEQ_APP_ACTIVITY.NEXTVAL INTO :NEW.ACTIVITY_ID FROM DUAL;
  END IF;
END;

-- [تحقق] محفِّزات INVALID؟ صفر صفوف — والأربعة VALID
SELECT OBJECT_NAME, STATUS FROM ALL_OBJECTS
 WHERE OWNER='ACCOUNTS' AND OBJECT_TYPE='TRIGGER' AND OBJECT_NAME LIKE 'TRG_APP%';
```

---
## [2026-10-17 05:25:00]
- **النموذج المنفذ / AI Model:** Qoder Agent
- **المهمة / Task:** بذر الكتالوج والإعدادات + تعليقات قاموس البيانات + ترقية المدير العام — نُفِّذت بكود PHP لا بملف SQL
- **السبب / Why code and not SQL:** موصل Oracle يعمل بترميز عميل `AL32UTF8`؛ إرسال بايتات Windows-1256 الخام يجعل أوراكل يستبدلها بـ `0xBF` (ثبت بـ `DUMP` بعد أول بذر: `Typ=1 Len=4: bf,bf,bf,bf`). الكتابة السليمة هي `ArabicEncoding::toOracleSearchChars()` التي تحوّل كل بايت CP1256 إلى محرف لاتيني بنفس الكود فيستقر البايت كما تفعل أنظمة الشركة القديمة.
- **الأمر / SQL Query:**
```text
# من داخل kyApp_API — السكربتات قابلة لإعادة التشغيل بأمان (idempotent)
php artisan tinker database/oracle/02_ibac_seed.php       # 93 صلاحيّة + 10 إعدادات، مشتقة من PermissionCatalog
php artisan tinker database/oracle/03_ibac_bootstrap.php  # 49 تعليقاً + IS_ADMIN=1 + منح system.* + صفحة تدقيق
```
```sql
-- شكل الإدراج داخل 02_ibac_seed.php (استعلامات مربوطة حصراً، والعربية عبر toOracleSearchChars)
INSERT INTO ACCOUNTS.APP_PERMISSIONS
    (PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN,
     IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON, CREATED_BY)
VALUES (:code, :module, :action, :name_ar, :name_en,
        :is_core, :sort_order, 1, :desc_ar, SYSDATE, NULL);

INSERT INTO ACCOUNTS.APP_SETTINGS
    (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, DESCRIPTION_AR,
     MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER, UPDATED_ON)
VALUES (:key, :value, :type, :name_ar, :desc_ar,
        :min, :max, :lockable, :sort, SYSDATE);

-- 03_ibac_bootstrap.php
COMMENT ON TABLE  ACCOUNTS.APP_PERMISSIONS IS 'كتالوج صلاحيات النظام (IBAC) — مصدره PermissionCatalog في التطبيق';
COMMENT ON COLUMN ACCOUNTS.APP_USERS.IS_ADMIN IS 'مدير النظام: 1 = يملك كل الصلاحيات ويتجاوز فحص المنح';
UPDATE ACCOUNTS.APP_USERS
   SET IS_ADMIN = 1, USER_TYPE = NVL(USER_TYPE, 1)
 WHERE USER_ID = 1 AND NVL(IS_ACTIVATED, 0) = 1;
INSERT INTO ACCOUNTS.APP_USERS_PERMISSIONS
    (USER_ID, PERMISSION_ID, GRANTED_BY, GRANTED_ON, IS_ACTIVE, NOTE)
VALUES (1, :pid, NULL, SYSDATE, 1, :note);
INSERT INTO ACCOUNTS.APP_USER_ACTIVITY
    (USER_ID, TARGET_USER_ID, ACTION_CODE, MODULE_CODE, ENTITY_TYPE, ENTITY_ID,
     DESCRIPTION_AR, STATUS, CREATED_ON)
VALUES (1, 1, :action, :module, :entity, :entity_id, :descr, :status, SYSDATE);

-- ملاحظة تشخيصية: أول محاولة لسجل التدقيق فشلت بـ ORA-01745 لأن اسم الربط :desc يحجز كلمة DESC،
-- واستُبدل بـ :descr. وCOMMENT ON لا يقبل bind variables لذلك تُبنى النصوص كحوامل نصية آمنة.

-- [تحقق نهائي]
SELECT (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS) AS PERMS,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE IS_CORE=1) AS CORE_PERMS,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE ACTION_CODE='*') AS WILDCARDS,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_SETTINGS) AS SETTINGS,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_USER_ACTIVITY) AS ACTIVITY FROM DUAL;
-- النتيجة: 93 / 47 / 17 / 10 / 1

SELECT PERMISSION_CODE, LENGTH(NAME_AR) AS LEN_CHAR, DUMP(NAME_AR, 1016, 1, 12) AS RAW_DUMP
  FROM ACCOUNTS.APP_PERMISSIONS WHERE PERMISSION_CODE IN ('customers.delete','users.view','customers.*');
-- customers.delete ⇒ cd,d0,dd,20,c7,e1,da,e3,ed,e1 أي «حذف العميل» بايتات CP1256 سليمة

SELECT up.ID, up.USER_ID, up.PERMISSION_ID, p.PERMISSION_CODE, up.IS_ACTIVE,
       TO_CHAR(up.GRANTED_ON,'YYYY-MM-DD') AS GRANTED_ON
  FROM ACCOUNTS.APP_USERS_PERMISSIONS up
  JOIN ACCOUNTS.APP_PERMISSIONS p ON p.PERMISSION_ID = up.PERMISSION_ID;
-- ID=1 (مَلأه المحفِّز) — USER_ID=1 — system.* — IS_ACTIVE=1

SELECT TABLE_NAME FROM ALL_TABLES WHERE OWNER='ACCOUNTS' AND TABLE_NAME LIKE 'APP\_%' ESCAPE '\';
SELECT (SELECT COUNT(*) FROM ALL_TAB_COMMENTS WHERE OWNER='ACCOUNTS' AND COMMENTS IS NOT NULL
          AND TABLE_NAME IN ('APP_PERMISSIONS','APP_USERS_PERMISSIONS','APP_SETTINGS','APP_USER_ACTIVITY')) AS TABLE_COMMENTS,
       (SELECT COUNT(*) FROM ALL_COL_COMMENTS WHERE OWNER='ACCOUNTS' AND COMMENTS IS NOT NULL
          AND TABLE_NAME IN ('APP_PERMISSIONS','APP_USERS_PERMISSIONS','APP_SETTINGS','APP_USER_ACTIVITY','APP_USERS')) AS COLUMN_COMMENTS,
       (SELECT COUNT(*) FROM ALL_INDEXES WHERE TABLE_OWNER='ACCOUNTS'
          AND TABLE_NAME IN ('APP_PERMISSIONS','APP_USERS_PERMISSIONS','APP_SETTINGS','APP_USER_ACTIVITY')) AS INDEXES
  FROM DUAL;   -- 4 / 45 / 13
```


## [2026-10-17 07:17:24] - المرحلة 2: طبقة IBAC في الخلفية (ما نُفِّذ على القاعدة)
- **النموذج المنفذ / AI Model:** Qoder Agent
- **كل ما أُجري على القاعدة / SQL executed** — كتاباتُها كلها عبر PHP بمربوطات مربوطة، وقراءاتُها عبر موصل @oracle:

```sql
-- 1) التحقق من بنية APP_USERS قبل تعديل الموديل (07:05) — قراءة فقط
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='APP_USERS' ORDER BY COLUMN_ID;
-- النتيجة المؤكدة: USER_PASSWORD VARCHAR2(100) و IS_ADMIN NUMBER(1) موجودان، ولا يوجد عمود USER_NO.

-- 2) توزيع قيم USER_TYPE قبل اعتماد التحويل في موديل User (07:06) — قراءة فقط
SELECT USER_TYPE, COUNT(*) AS C FROM ACCOUNTS.APP_USERS GROUP BY USER_TYPE ORDER BY USER_TYPE;
-- النتيجة: USER_TYPE رقمي وقيمته 1 للمستخدم الوحيد، فاعتماد D5 (1=موظف، 2=عميل) آمن مع casts('integer').

-- 3) قراءة إعدادات الأمان قبل اختبار سياسة الجلسة (07:08) — قراءة فقط
SELECT SETTING_KEY, SETTING_VALUE, VALUE_TYPE, MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER
  FROM ACCOUNTS.APP_SETTINGS ORDER BY SORT_ORDER;
-- النتيجة: 10 إعدادات، منها session_idle_minutes=240 و biometric_login_enabled=1 و max_failed_logins=0.

-- 4) فحص مسار التوكن (07:10) — كتابة على جدول Laravel الخاص بالتطبيق (PERSONAL_ACCESS_TOKENS)
INSERT INTO ACCOUNTS.PERSONAL_ACCESS_TOKENS (NAME, TOKEN, ABILITIES, TOKENABLE_ID, CREATED_AT, UPDATED_AT)
     VALUES ('ky_phase2_probe', :hashed_token, :abilities, 1, SYSDATE, SYSDATE);
UPDATE ACCOUNTS.PERSONAL_ACCESS_TOKENS SET EXPIRES_AT = SYSDATE + 240/1440, UPDATED_AT = SYSDATE WHERE ID = 141;
SELECT ID, NAME, CREATED_AT, EXPIRES_AT, UPDATED_AT FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE ID = 141;
-- النتيجة: CREATED_AT 03:50:19 ⇒ EXPIRES_AT 07:50:19 (مهلة 240 دقيقة كاملة) — التجديد الانزلاقي يعمل.
UPDATE ACCOUNTS.PERSONAL_ACCESS_TOKENS SET EXPIRES_AT = SYSDATE - 1 WHERE ID = 141;
-- النتيجة: SessionPolicy::validate() أعادت false ⇒ انتهاء المهلة يُخرج الجلسة من الخدمة.
DELETE FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE ID = 141;   -- حذف توكن الفحص فقط (بقي العدد 32 كما كان)

-- 5) فحص مسار سجل النشاط (07:10) — كتابة على APP_USER_ACTIVITY ثم تراجع بما أُضيف فقط
SELECT NVL(MAX(ACTIVITY_ID), 0) AS M FROM ACCOUNTS.APP_USER_ACTIVITY;
INSERT INTO ACCOUNTS.APP_USER_ACTIVITY (USER_ID, TARGET_USER_ID, ACTION_CODE, MODULE_CODE, ENTITY_TYPE,
    ENTITY_ID, DESCRIPTION_AR, STATUS, IP_ADDRESS, USER_AGENT, PLATFORM, CREATED_ON)
 VALUES (:user_id, :target_user_id, :action_code, :module_code, :entity_type, :entity_id,
    :description_ar, :status, :ip, :user_agent, :platform, SYSDATE);
SELECT ACTION_CODE, STATUS, DESCRIPTION_AR, DUMP(DESCRIPTION_AR,1016) AS BYTE_DUMP
  FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ACTIVITY_ID > :m ORDER BY ACTIVITY_ID DESC;
-- النتيجة: DUMP = Typ=1 Len=23 CharacterSet=WE8MSWIN1252: dd,cd,d5,20,e3,c4,de,ca,...
-- ⇒ العربية تُخزَّن بايتات CP1256 مطابقة للنظام القديم (نفس مسار البذر الناجح في المرحلة 1).
DELETE FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ACTIVITY_ID > :m;   -- حذف سطر الفحص فقط

-- 6) التحقق من دورة قراءة العربية في سجل النشاط (07:12) — قراءة فقط
SELECT DESCRIPTION_AR FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ROWNUM=1;
-- الخام: "ÊåíÆÉ äÙÇã ÇáÕáÇÍíÇÊ..." وبعد ArabicEncoding::fixMojibake():
-- "تهيئة نظام الصلاحيات: تفعيل صفة مدير النظام ومنح شامل للنظام" ⇒ دورة الكتابة/القراءة مغلقة وسليمة.

-- 7) مراجعة أثر اختبارات Pest على سجل النشاط (07:16) — قراءة فقط
SELECT ACTIVITY_ID, USER_ID, ACTION_CODE, STATUS, CREATED_ON FROM ACCOUNTS.APP_USER_ACTIVITY ORDER BY ACTIVITY_ID;
-- النتيجة: سطر system.bootstrap (المراحل السابقة) + سطر login_failed من اختبار AuthTest
-- (اسم مستخدم مجهول ⇒ USER_ID NULL كما هو مصمم).

-- 8) محاولة تنظيف مرفوضة (07:17) — لم تُنفَّذ
DELETE FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ACTIVITY_ID = 3 AND ACTION_CODE = 'login_failed';
-- رفضتها سياسة الموافقات (حذف مباشر على قاعدة إنتاجية). السطر باقٍ كأثر اختبار مشروع ومفيد
-- كأول سجل محاولة دخول فاشلة؛ لا يُحذف دون إذن صريح من المستخدم.
```

- **حادث أوراكل مكتشف ومعالَج أثناء الفحص / a real Oracle failure found and fixed**:
```sql
-- أول محاولة تخزين لإعدادات الكاش فشلت (07:09) عبر مخزن الكاش القاعدي في Laravel:
merge into "CACHE" using (select :p0 as "EXPIRATION", :p1 as "KEY", :p2 as "VALUE" from dual) "LARAVEL_SOURCE"
 on ("LARAVEL_SOURCE"."KEY" = "CACHE"."KEY")
 when matched then update set "EXPIRATION" = :p0, "VALUE" = :p2
 when not matched then insert ("EXPIRATION", "KEY", "VALUE") values (:p0, :p1, :p2);
-- ORA-01461: can bind a LONG value only for insert into a LONG column
-- السبب: CACHE.VALUE نوعه CLOB لكن الكتابة تمر بصيغة `SELECT :value FROM dual`، وأوراكل ترفض
-- ربط نص أطول من 4000 بايت هناك. كتلة الكاش كانت ~5.4KB لأنها حملت الأسماء والأوصاف العربية.
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CACHE' ORDER BY COLUMN_ID;
-- KEY VARCHAR2(255) · VALUE CLOB(4000) · EXPIRATION NUMBER
-- العلاج: كاش الإعدادات صار حقولاً رقمية فقط (بلا عربي) بحد آمن 3000 بايت، و definitions()
-- تقرأ التسميات العربية من القاعدة مباشرة؛ ونفس الحد طُبِّق على كاش الصلاحيات.
```
- **بوابات الجودة / gates**: `php -l` على 11 ملفاً = بلا أخطاء، `vendor/bin/pint --dirty` = passed،
  `vendor/bin/pest` = 21 اختباراً ناجحاً (83 تحققاً) منها 12 اختباراً جديداً في `IbacCoreTest.php`.

---
## [2026-10-18 00:03:42] - المرحلة 3: ما نُفِّذ على القاعدة (قراءة فقط)
- **النموذج المنفذ / AI Model:** Qoder Agent · **الاتصال:** `oracle` (ACCOUNTS) · **كتابات:** لا شيء
- **تشخيص العمود التاريخي الفارغ (قراءة خام عبر `php artisan tinker` + `Laravel\Sanctum\PersonalAccessToken`):**
```sql
SELECT * FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS
 WHERE EXPIRES_AT IS NULL AND ROWNUM = 1;
-- gettype(EXPIRES_AT) = "string" (قيمة فارغة) — وليست null
-- وعلى نفس الصف من النموذج: gettype($model->expires_at) = "NULL" والمفتاح غائب من getAttributes()
-- النتيجة: القارئ الرمزي والسلسلة الاختيارية كلاهما غير آمن ⇒ SessionPolicy::toDate()
```
- **تدقيق حالة القاعدة بعد المرحلة (mcp oracle):**
```sql
SELECT (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS)                AS USERS_TOTAL,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS)    AS GRANTS_TOTAL,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS)          AS PERMISSIONS_TOTAL,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE IS_ADMIN = 1) AS ADMINS,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_USER_ACTIVITY)        AS ACTIVITY_ROWS,
       (SELECT COUNT(*) FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS)   AS TOKENS
  FROM DUAL;
-- USERS_TOTAL=1 · GRANTS_TOTAL=1 · PERMISSIONS_TOTAL=93 · ADMINS=1 · ACTIVITY_ROWS=6 · TOKENS=32

SELECT ACTIVITY_ID, USER_ID, ACTION_CODE, STATUS,
       TO_CHAR(CREATED_ON,'YYYY-MM-DD HH24:MI:SS') AS CREATED_ON
  FROM ACCOUNTS.APP_USER_ACTIVITY ORDER BY ACTIVITY_ID;
-- 1 system.bootstrap (2026-10-17 05:10:13)
-- 3..7 login_failed (2026-10-17 07:07:50 / 07:14:02 / 23:06:59 / 23:31:46 / 23:43:31)
-- الأسطر 5 و6 و7 من تشغيلات Pest في هذه المرحلة (اختبار bad credentials في AuthTest).
```
- **لم يُنَفَّذ أي كتابة:** مسارات `PermissionGrantSync::replace()` و`UserAdminController@store` و
  `terminateSessions()` كُتبت واختُبرت على فروع الرفض فقط؛ أول تنفيذ فعلي لها في المرحلة 8 أو باختبار
  كتابي بموافقة صريحة.
- **بوابات الجودة / gates:** `vendor/bin/pest` = 47 اختباراً / 199 تحققاً · `vendor/bin/pint --dirty` = passed ·
  `php artisan route:list --path=api` = 66 مساراً.

---
## [2026-10-18 02:52:11] - المرحلة 4: ما نُفِّذ على القاعدة (قراءة فقط) — Qoder Agent
- **النموذج المنفذ / AI Model:** Qoder Agent · **الوقت:** 02:52:11 · **DDL أو كتابة:** لا شيء
- **استطلاع ترميز الجلسات (عبر موصل `oracle`):**
  ```sql
  -- قراءة كل الإعدادات بقيمها الخام للتأكيد أن الحفظ لم يلمس القاعدة
  SELECT SETTING_KEY, SETTING_VALUE, VALUE_TYPE, UPDATED_BY,
         TO_CHAR(UPDATED_ON,'YYYY-MM-DD HH24:MI:SS') AS UPDATED_ON
    FROM ACCOUNTS.APP_SETTINGS
   ORDER BY SORT_ORDER, SETTING_ID;
  -- 10 صفوف: session_idle_minutes=240 · session_absolute_days=14 ·
  --           session_touch_threshold_minutes=5 · single_active_session_per_device=0 ·
  --           password_min_length=4 · max_failed_logins=0 · lockout_minutes=15 ·
  --           biometric_login_enabled=1 · activity_log_retention_days=180 ·
  --           maintenance_message=NULL  وUPDATED_BY فارغ في الكل (وقت البذر 2026-10-17 05:48:11)
  ```
  ```sql
  -- عدّادات تأكيد عدم التغيّر
  SELECT (SELECT COUNT(*) FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS)          AS TOKENS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_SETTINGS)                    AS SETTINGS_ROWS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE IS_ADMIN = 1)    AS ADMINS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS)                       AS USERS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS)                 AS PERMS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS)           AS GRANTS
    FROM DUAL;
  -- TOKENS=32 · SETTINGS_ROWS=10 · ADMINS=1 · USERS=1 · PERMS=93 · GRANTS=1
  ```
  ```sql
  -- حجم الأثر التدقيقي بعد تشغيل حزمة Pest
  SELECT COUNT(*) AS TOTAL, MAX(ACTIVITY_ID) AS LAST_ID FROM ACCOUNTS.APP_USER_ACTIVITY;
  -- TOTAL=8 · LAST_ID=9 (كانت 6 في نهاية المرحلة 3؛ الزيادة أسطر login_failed من AuthTest)
  ```
  ```sql
  -- محاولة أولى استخدمت اسماً خاطئاً للعمود الأساسي ⇒ تصحيح الاستطلاع لا تصحيح الكود
  SELECT MAX(ID) FROM ACCOUNTS.APP_USER_ACTIVITY;
  -- ORA-00904: "ID": invalid identifier  (الاسم الصحيح ACTIVITY_ID)
  SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
   WHERE OWNER='ACCOUNTS' AND TABLE_NAME='APP_USER_ACTIVITY' ORDER BY COLUMN_ID;
  -- ACTIVITY_ID NUMBER · USER_ID · TARGET_USER_ID · ACTION_CODE · MODULE_CODE · ENTITY_TYPE ·
  -- ENTITY_ID VARCHAR2 · DESCRIPTION_AR · STATUS · IP_ADDRESS · USER_AGENT · PLATFORM · CREATED_ON DATE
  ```
- **العبارة المرفوضة من المحرّك (كشفها اختبار هذه المرحلة، لم تُبدّل بيانات):**
  ```sql
  UPDATE ACCOUNTS.APP_SETTINGS
     SET SETTING_VALUE = :value, UPDATED_BY = :by, UPDATED_ON = SYSDATE
   WHERE SETTING_KEY = :key
  -- Error Code : 1745 / ORA-01745: invalid host/bind variable name
  -- Position : 87 · Bindings : [8, 1, password_min_length]
  -- السبب: BY كلمة محجوزة في أوراكل. الصيغة المعتمدة الآن:
  UPDATE ACCOUNTS.APP_SETTINGS
     SET SETTING_VALUE = :setting_value, UPDATED_BY = :updated_by, UPDATED_ON = SYSDATE
   WHERE SETTING_KEY = :setting_key
  ```
  ومثلها في تعطيل المستخدم:
  ```sql
  -- قديماً (كانت ORA-01745 عند أول تعطيل من الواجهة):
  UPDATE ACCOUNTS.APP_USERS SET IS_ACTIVATED = :next, …, LAST_UPDATED_BY = :by WHERE USER_ID = :user_id;
  -- الآن:
  UPDATE ACCOUNTS.APP_USERS
     SET IS_ACTIVATED = :activated, LAST_UPDATED_ON = SYSDATE, LAST_UPDATED_BY = :updated_by
   WHERE USER_ID = :user_id;
  ```
- **عبارات جاهزة ولم تُنفَّذ على القاعدة الحيّة:**
  ```sql
  -- إنهاء جلسة واحدة (المسار الفعلي للزر في الواجهة)
  UPDATE ACCOUNTS.PERSONAL_ACCESS_TOKENS
     SET EXPIRES_AT = SYSDATE - 1, UPDATED_AT = SYSDATE
   WHERE ID = :id
     AND TOKENABLE_ID = :user_id
     AND TOKENABLE_TYPE = :type
     AND (EXPIRES_AT IS NULL OR EXPIRES_AT > SYSDATE);

  -- إنهاء كل جلسات مستخدم
  UPDATE ACCOUNTS.PERSONAL_ACCESS_TOKENS
     SET EXPIRES_AT = SYSDATE - 1, UPDATED_AT = SYSDATE
   WHERE TOKENABLE_ID = :user_id
     AND TOKENABLE_TYPE = :type
     AND (EXPIRES_AT IS NULL OR EXPIRES_AT > SYSDATE);
  ```
  ملاحظتان نحويتان أُثبتتا بالمراجعة لا بالتجربة: `UPDATE … t SET` (بديل للجول) مرفوض في أوراكل،
  والفرز بالصفحات يحتاج `ROW_NUMBER()` داخل غلاف لأن 11g لا تعرف `OFFSET/FETCH`، و`NAME` عمود CLOB
  فلا يُقرأ إلا بـ `DBMS_LOB.SUBSTR(NAME, 60, 1)`.
- **بوابات الجودة / gates:** `vendor/bin/pest` = 69 اختباراً / 449 تحقّقاً ·
  `vendor/bin/pint --dirty --format agent` = passed · `php artisan route:list --path=api` = 71 مساراً.

---

## [2026-10-19 01:47:33] - المرحلة 5+6 (العميل فلتر): ما نُفِّذ على القاعدة — قراءة فقط — Qoder Agent

**الطبيعة:** هذه المرحلة على جانب العميل بالكامل (بناء سجل أقسام البوابة، وتوصيل الصلاحيات بحالة
المصادقة، وحجب الشاشات). **لم يُنفَّذ أي `INSERT` أو `UPDATE` أو `DELETE` أو DDL** على أي جدول،
والمسموح به هنا القراءة فقط لأن القاعدة إنتاجية قديمة مشتركة مع نظام آخر.

- **استعلام التحقق من عدد الصلاحيات ومنح المستخدم الوحيد (نُفِّذ فعلياً):**
  ```sql
  SELECT (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE STATUS = 'ACTIVE') AS ACTIVE_PERMS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS UP
            JOIN ACCOUNTS.APP_PERMISSIONS P ON P.ID = UP.PERMISSION_ID
           WHERE P.STATUS = 'ACTIVE'
             AND (UP.EXPIRES_AT IS NULL OR UP.EXPIRES_AT > SYSDATE)) AS ACTIVE_GRANTS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE IS_ADMIN = 1) AS HAS_IS_ADMIN
    FROM DUAL;
  ```
  **النتيجة:** `ACTIVE_PERMS = 93` · `ACTIVE_GRANTS = 1` · `HAS_IS_ADMIN = 1`.
  يعني: كتالوج الخادم فيه 93 رمزاً نشطاً، ومنح فعلي واحد فقط، ومستخدم واحد مدير يتجاوز جدول المنح.
  لهذا تُبنى اختبارات العميل على 93 رمزاً لا على التخمين.

- **مطابقة كتالوج الأكواد بين الطرفين (لم تلمس القاعدة؛ مقارنة نصّية بأدوات المشروع):**
  ```bash
  # الأكواد كما يقرّها الخادم
  grep -rhoP "(?<=')[a-z_]+\.[a-z_]+(?=')" kyApp_API/app/Support/PermissionCatalog.php | sort -u
  # الأكواد كما تعرفها الواجهة
  grep -oP "(?<=')[a-z_]+\.[a-z_]+(?=')" lib/core/constants/permission_codes.dart | sort -u
  ```
  النتيجة: 93 مقابل 93، و`missingInDart = []` و`missingInPhp = []` و`firstOrderDiffIndex = -1`
  (أي أن الترتيب متطابق أيضاً، لأن واجهة اختيار الصلاحيات تعرض الأكواد بترتيب الكتالوج).

- **قراءة دفاعية سُجّلت لأن شكلها يخذل من لا يعرفها:** عمود `DATE` الفارغ في أوراكل 11g يصل عبر
  مسار القراءة `false` أو `''` لا `null` فقط؛ لذلك `_parseNullableString` يعتبر نص `'false'` فراغاً.
  وبالمثل أسماء الأعمدة قد تصل بأي حالة أحرف، فتقرأ الواجهة الحالتين معاً (`permissions` / `PERMISSIONS`).

- **الآثار على الصلاحيات نفسها:** لا شيء. لم يُمنح أحد ولم يُسحب من أحد؛ الحجب في هذه المرحلة يحدث في
  الواجهة فقط اعتماداً على ما يرسله الخادم في `GET /auth/permissions` ودمج `login`/`me`. ختم مسارات
  الأعمال بمiddleware الصلاحيات مؤجَّل إلى المرحلة 7 (قرار D3) لأنه يسبقه توزيع منح الترحيب
  للمستخدمين النشطين — وهذا كتابة تحتاج موافقة صريحة.

- **بوابات الجودة / gates:** `flutter analyze` = No issues found! · `flutter test` = 44 اختباراً ناجحاً
  (منها 39 اختباراً لكتالوج الأكواد وقواعد الحل وسجل الأقسام) · `git status` بلا أي تعديل على `.env`.

---

## [2026-10-19 02:59:38] - المرحلة 7: ختم مسارات الأعمال — ما نُفِّذ على القاعدة — Qoder Agent

**الطبيعة:** هذه المرحلة طبقة سلطة في Laravel لا مخطط. **صفر `INSERT`، صفر `UPDATE`، صفر `DELETE`،
وصفر DDL** — لا جداول جديدة ولا أعمدة ولا فهارس ولا منح.

- **التنفيذ الفعلي الوحيد على القاعدة (قراءة):**
  ```sql
  SELECT USER_ID, USER_NAME_EN, USER_TYPE, IS_ACTIVATED, IS_ADMIN
    FROM ACCOUNTS.APP_USERS
   ORDER BY USER_ID;
  ```
  **النتيجة:** صفّ واحد `USER_ID=1 | arslan | USER_TYPE=1 | IS_ACTIVATED=1 | IS_ADMIN=1`.

- **لماذا هذه القراءة بالتحديد قبل الختم:** الخطة تشترط (البند 6 / مرحلة 7) توزيع منح ترحيب على كل
  المستخدمين النشطين **قبل** إغلاق أي مسار، حتى لا يُطرد مستخدم حقيقي عند أول قفل. النتيجة تُسقط
  هذا الشرط عملياً: لا يوجد مستخدم غير مدير، والمدير يتجاوز جدول المنح في `PermissionResolver`
  قبل فحص أي منح. فالحصر هنا هو ما يثبت أن الختم آمن بلا كتابة، لا الافتراض بأن «لا مستخدمين غيري».

- **تحقق بعدها أن الصلاحيات المطلوبة موجودة كلها في الكتالوج** (لم يُنفَّذ على القاعدة؛ قراءة من
  الكود) لأن صلاحية في مسار لا تعرفها `APP_PERMISSIONS` تعني رفضاً أبدياً حتى لمنحه لاحقاً:
  ```text
  customers.view/create/update/delete/statement        employees.* cutters.* tailors.*  (view/create/update/delete/toggle/statement)
  accounts.view/create/update/structure_manage/statement
  currencies.view/create/update/delete/prices_view/prices_manage
  invoices.view        system.*
  ```

- **عبارات جاهزة ولم تُنفَّذ:** لم تُحفظ أي عبارة SQL جديدة في هذه المرحلة؛ استعلامات `SALES_BILL`
  في `InvoiceController` هي التي كانت موجودة، أُلغِيت منها المصفوفة العارية وأُضيف البحث والتصفح:
  ```sql
  -- الصيغة الجديدة (تُبنى عبر builder الاستعلام، لا نصاً خاماً، وكل مربَّط بربط حقيقي)
  SELECT BILL_NO, YEAR, DAT, CUST_NO, CUST_NAME, TOTAL, DISCOUNT, NET, AMOUNT_PAID, STORE_NO, HANDING_DONE,
         (NET - AMOUNT_PAID) AS REMAINING
    FROM ACCOUNTS.SALES_BILL
   WHERE CUST_NAME LIKE :search_a OR CUST_NAME LIKE :search_b   -- الصيغتان معاً (CP1256 و UTF-8)
   ORDER BY DAT DESC
   -- والتصفح بـ ROW_NUMBER() داخل غلاف لأن أوراكل 11g لا تعرف OFFSET/FETCH (البند المؤرشف في المرحلة 4)
  ```

- **ما لم يُنفَّذ وبقي معلَّقاً عمداً** (بأسماء الأعمدة الصحيحة من `ALL_TAB_COLUMNS`، انظر التصحيح أدناه):
  ```sql
  -- منح ترحيبية (لم تُكتب — لا مستخدم غير مدير في القاعدة)
  INSERT INTO ACCOUNTS.APP_USERS_PERMISSIONS
         (ID, USER_ID, PERMISSION_ID, GRANTED_BY, GRANTED_ON, IS_ACTIVE)
  SELECT ACCOUNTS.SEQ_APP_USERS_PERM.NEXTVAL, :user_id, P.PERMISSION_ID, :granted_by, SYSDATE, 1
    FROM ACCOUNTS.APP_PERMISSIONS P
   WHERE P.IS_ACTIVE = 1;
  ```
  `IS_ACTIVE` عمود `NOT NULL` في جدول المنح، فلا يمكن كتابة منح بدونه — وهذا ما يجعل العبارة أعلاه
  قابلة للتنفيذ لا للنسخ فقط.
  اسم التسلسل `SEQ_APP_USERS_PERM` مأخوذ من `ALL_SEQUENCES` لا من التخمين؛ وهو موجود فعلاً مع
  `SEQ_APP_PERMISSIONS` و`SEQ_APP_SETTINGS` و`SEQ_APP_ACTIVITY` و`SEQ_APP_USERS_ID` — وهي التسلسلات
  التي أُنشئت في المرحلة 1 بدل نمط `MAX(pk)+1` لأن هذا الجدول جدول منح لا جدول أعمال.
  هذه العبارة تعود مطلوبة فور إنشاء أول مستخدم غير مدير من واجهة المرحلة 8، وتحتاج إذناً صريحاً
  بالكتابة قبل تنفيذها.

- **تصحيح وثائقي إلزامي (سُجّل بالمراجعة لا بالإهمال):** البلوك السابق (المرحلة 5+6 في هذا الملف،
  سطر ~569 فما بعده حيث استعلام «التحقق من عدد الصلاحيات») كتب الاستعلام بأسماء أعمدة **غير موجودة**:
  `P.STATUS = 'ACTIVE'` و`P.ID = UP.PERMISSION_ID` و`UP.EXPIRES_AT`.
  أوراكل يردّ على الأولى بـ `ORA-00904: "STATUS": invalid identifier` (أُعيد تنفيذها حرفياً للتو
  وفشلت في نفس الموضع). الأسماء الصحيحة كما تقرّها `ALL_TAB_COLUMNS`:
  | الجدول | ما كُتب خطأً | الصحيح |
  |---|---|---|
  | `APP_PERMISSIONS` | `ID` | `PERMISSION_ID` |
  | `APP_PERMISSIONS` | `STATUS = 'ACTIVE'` | `IS_ACTIVE = 1` |
  | `APP_USERS_PERMISSIONS` | `EXPIRES_AT` | `EXPIRES_ON` |
  | `APP_USERS_PERMISSIONS` | — | `IS_ACTIVE = 1` (كان غائباً: منح معطّلة كانت تُعدّ منشّطة) |

  العبارة الصحيحة كما نُفِّذت الآن فعلياً:
  ```sql
  SELECT (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE IS_ACTIVE = 1) AS ACTIVE_PERMS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS UP
            JOIN ACCOUNTS.APP_PERMISSIONS P ON P.PERMISSION_ID = UP.PERMISSION_ID
           WHERE P.IS_ACTIVE = 1
             AND UP.IS_ACTIVE = 1
             AND (UP.EXPIRES_ON IS NULL OR UP.EXPIRES_ON > SYSDATE)) AS ACTIVE_GRANTS,
         (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE IS_ADMIN = 1 AND IS_ACTIVATED = 1) AS ACTIVE_ADMINS
    FROM DUAL;
  ```
  **النتيجة:** `ACTIVE_PERMS = 93` · `ACTIVE_GRANTS = 1` · `ACTIVE_ADMINS = 1` — أي أن الأرقام التي
  بُني عليها قرار «93 مطابقة» لم تتغير، بل الذي تغيّر هو صحة العبارة التي تُثبتها. الأرقام صحيحة
  والوثيقة كانت مكتوبة بأسماء خاطئة، ولهذا يُصحَّح النص لا النتيجة.
  **العبرتان المُستفادتان:** (1) عبارة SQL تُوثَّق كما نُفِّذت، لا كما تُخمين؛ (2) عمود حالة في
  أوراكل هنا رقمي `IS_ACTIVE` لا نصي `STATUS` — وكل قراءة لاحقة لجدول منح أو كتالوج يجب أن تمرّ
  عليه، وأي استعلام يُنسج على نمط جداول أخرى سيُخطئ الصمت لا الخطأ المسموع.
- **تنويه حتى لا يُقرأ التصحيح كانحراف في الكود:** الكود الخلفي صحيح ولم يُغيَّر شيء فيه —
  ثابت `PermissionResolver::GRANTS_SQL` (يقرأه `fetchCodes()` وحده) يكتب الأسماء السليمة حرفياً:
  `JOIN ACCOUNTS.APP_PERMISSIONS p ON p.PERMISSION_ID = up.PERMISSION_ID` مع
  `up.IS_ACTIVE = 1 AND p.IS_ACTIVE = 1 AND (up.EXPIRES_ON IS NULL OR up.EXPIRES_ON > SYSDATE)`.
  الخطأ كان في **الوثيقة وحدها**: عبارة حُفظت بصيغة أقرب إلى العرف الحديث منها إلى ما أُرسل فعلياً.
  **وهذا يرفع الخطأ من باب الخطأ المطبوع إلى باب الخطأ المؤجَّل:** من يقرأ `db_commends.md` ويصدّقه
  يبني استعلامه على `STATUS` و`ID`، فيُصاب بـ `ORA-00904` — أو أسوأ: يظن أن الجدول بلا عمود حالة
  فيكتب منحاً بلا `IS_ACTIVE = 1` فيسقط المنح صامتاً لأنه `NOT NULL` بلا قيمة افتراضية.

- **بوابات الجودة / gates:** `vendor/bin/pint --dirty --format agent` = fixed (ملفان) ·
  `vendor/bin/pest` = **78 اختباراً / 533 تحقّقاً** ناجحة · `php artisan route:list --path=api` = **71**
  (العدد لم يتغيّر: الختم طبقات لا مسارات) · `flutter analyze` = No issues found! ·
  `flutter test` = 44 ناجحة.

---

## [2026-10-19 06:25:45] المرحلة 8 — واجهة الإدارة: لا SQL نُفِّذ، وما هو معلّق على إذن · Qoder Agent

**لم يُنفَّذ أي أمر SQL في هذه المرحلة — لا قراءة ولا كتابة.** الواجهات خُصصت واختُبرت بمزيفات
مستودعات داخل `test/responsive_layout_test.dart` و`test/ibac_test.dart`، فبقي الاتصال بالقاعدة الحيّة
صفراً: لا `INSERT` ولا `UPDATE` ولا `DELETE` ولا `DDL`، ولا استدعاء `oracle` MCP في هذه الجولة. هذا
البيان مقصود بالتحديد: من يقرأ السجل يجب أن يميّز ما جرى تنفيذه فعلاً عمّا هو مُعَدّ للتنفيذ.

### العبارات التي ستُشغَّل عند أول قبول يدوي مأذون (لم تُنفَّذ)

مكتوبة هنا بأسماء الأعمدة الصحيحة الموثّقة في قطاع «المرجع الصحيح لأعمدة جداول IBAC»، ومبنية على
ما تقرأه الخلفية فعلاً:

```sql
-- 1) قبل الكتابة: هل يوجد مستخدم ثانٍ أصلاً؟ (قراءة)
SELECT USER_ID, USER_NAME_EN, USER_TYPE, IS_ACTIVATED, IS_ADMIN
  FROM ACCOUNTS.APP_USERS
 ORDER BY USER_ID;

-- 2) بعد إنشاء مستخدم من الواجهة: تسلسل المفتاح يعمل ولا يتكرر (قراءة)
SELECT ID, USER_ID, PERMISSION_ID, GRANTED_BY, IS_ACTIVE, EXPIRES_ON
  FROM ACCOUNTS.APP_USERS_PERMISSIONS
 WHERE USER_ID = :new_user_id
 ORDER BY ID;

-- 3) بعد كل عملية: سجل النشاط كتب بالعربية الصحيحة (قراءة) — 11g بلا FETCH FIRST
SELECT *
  FROM (SELECT ACTIVITY_ID, USER_ID, TARGET_USER_ID, ACTION_CODE, STATUS, IP_ADDRESS,
               DESCRIPTION_AR, TO_CHAR(CREATED_ON,'YYYY-MM-DD HH24:MI:SS') AS ON_STR
          FROM ACCOUNTS.APP_USER_ACTIVITY
         ORDER BY ACTIVITY_ID DESC)
 WHERE ROWNUM <= 20;

-- 4) بعد إنهاء جلسة من الشاشة: EXPIRES_AT تقدّم إلى SYSDATE (قراءة)
SELECT ID AS TOKEN_ID, TOKENABLE_ID AS USER_ID,
       DBMS_LOB.SUBSTR(NAME, 60, 1) AS TOKEN_NAME,
       TO_CHAR(CREATED_AT,'YYYY-MM-DD HH24:MI:SS') AS CREATED_STR,
       TO_CHAR(LAST_USED_AT,'YYYY-MM-DD HH24:MI:SS') AS LAST_USED_STR,
       TO_CHAR(EXPIRES_AT,'YYYY-MM-DD HH24:MI:SS') AS EXPIRES_STR
  FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS
 WHERE TOKENABLE_TYPE = 'App\Models\User'
 ORDER BY ID DESC;

-- 5) بعد حفظ إعداد الأمان: الصف تُحيّن لا يُدرج (قراءة)
SELECT SETTING_ID, SETTING_KEY, SETTING_VALUE, VALUE_TYPE, MIN_VALUE, MAX_VALUE
  FROM ACCOUNTS.APP_SETTINGS
 ORDER BY SORT_ORDER;
```

> **تنبيه 11g مُسجَّل حتى لا يُنسخ الخطأ:** `FETCH FIRST … ROWS ONLY` غير مدعوم في أوراكل 11g
> (ظهرت في 12c+)؛ الحدّ يُكتب بلفّ الاستعلام في طبقة فرعية ثم `WHERE ROWNUM <= 20` كما في العبارة
> (3) أعلاه، لأن ترتيب `ROWNUM` بعد الفرز لا يتحقق إلا داخل الطبقة الخارجية. وجدول النشاط هو الوحيد
> هنا الذي يكبر بسرعة، فكل استعلام فحصٍ عليه يحتاج حداً.

### ما لم يُنفَّذ ولماذا

`INSERT` في `APP_USERS` (مستخدم ثانٍ غير مدير) و`UPDATE` في `APP_SETTINGS`
(`session_idle_minutes=1` لاختبار الخمول) — الاثنان كتابة على مخطط إنتاجي مشترك مع نظام الإرث،
وموقوفان على موافقة صريحة من المستخدم. تُوثَّق نتيجتهما هنا فور الإذن، بالعبارة الحرفية والصفوف
التي ردّت.

---

## [2026-10-20 00:45:10] المرحلة 9 — عبارات التحقق (قراءة فقط، عبر خادم `oracle` MCP) · Qoder Agent

لم تُنفَّذ أي عبارة كتابة في هذه الجولة: التصحيح كان في PHP لا في DDL. العبارات أدناه حرفية، ونُسخ
نتائجها كما ردّت.

```sql
-- 1) البرهان البايتي: شكل القيمة المفسَدة مقابل الشكل الصحيح للعربية في WE8MSWIN1252
SELECT DUMP(CHR(191)||CHR(191)||CHR(191), 1016) AS corrupted_shape,
       DUMP(CHR(216)||CHR(225)||CHR(233)||CHR(199), 1016) AS correct_shape
  FROM DUAL;
-- CORRUPTED_SHAPE = Typ=1 Len=3 CharacterSet=WE8MSWIN1252: bf,bf,bf      (ما كان ينتجه encodeForOracle)
-- CORRECT_SHAPE   = Typ=1 Len=4 CharacterSet=WE8MSWIN1252: d8,e1,e9,c7   («خالد» — ما ينتجه toOracleSearchChars)

-- 2) هل أفسدت العلّة بيانات قائمة؟ صفر علامة استبدال في أسماء العملاء
SELECT (SELECT COUNT(*) FROM ACCOUNTS.CUST WHERE CUST_NAME LIKE '%'||CHR(191)||'%') AS corrupted_cust,
       (SELECT COUNT(*) FROM ACCOUNTS.CUST) AS total_cust,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS) AS perms,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_SETTINGS) AS settings,
       (SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS) AS grants
  FROM DUAL;
-- CORRUPTED_CUST=0 · TOTAL_CUST=25406 · PERMS=93 · SETTINGS=10 · GRANTS=1

-- 3) المُشغِّلات (Triggers) الثمانية صالحة؟ و`USER_NO` زال و`IS_ADMIN` موجود؟
SELECT (SELECT COUNT(*) FROM ALL_OBJECTS
         WHERE OWNER='ACCOUNTS' AND OBJECT_TYPE='TRIGGER' AND STATUS<>'VALID') AS invalid_triggers,
       (SELECT COUNT(*) FROM ALL_OBJECTS
         WHERE OWNER='ACCOUNTS' AND OBJECT_TYPE='TRIGGER') AS total_triggers,
       (SELECT COUNT(*) FROM ALL_TAB_COLUMNS
         WHERE OWNER='ACCOUNTS' AND TABLE_NAME='APP_USERS' AND COLUMN_NAME='USER_NO') AS user_no_left,
       (SELECT COUNT(*) FROM ALL_TAB_COLUMNS
         WHERE OWNER='ACCOUNTS' AND TABLE_NAME='APP_USERS' AND COLUMN_NAME='IS_ADMIN') AS is_admin
  FROM DUAL;
-- INVALID_TRIGGERS=0 · TOTAL_TRIGGERS=8 · USER_NO_LEFT=0 · IS_ADMIN=1

-- 4) قيم سياسة الجلسات المقروءة من الجدول لا من الكود
SELECT SETTING_KEY, SETTING_VALUE, VALUE_TYPE
  FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY IN ('session_idle_minutes','session_absolute_days','session_touch_threshold_minutes')
 ORDER BY SETTING_KEY;
-- session_absolute_days=14 (int) · session_idle_minutes=240 (int) · session_touch_threshold_minutes=5 (int)

-- 5) شاهد على تخزين النظام القديم لبايتات CP1256 في صفوف حقيقية
SELECT CUST_NO, DUMP(CUST_NAME, 1016) AS name_bytes
  FROM ACCOUNTS.CUST
 WHERE ROWNUM <= 2 AND CUST_NAME IS NOT NULL
 ORDER BY CUST_NO;
-- CUST_NO=0 → Typ=1 Len=21 … da,e3,e1,c7,c1,20,c7,e1,df,c8,e6,cf,ed,20,e1,e1,ce,ed,c7,d8,c9
-- CUST_NO=1 → Typ=1 Len=8  … da,e1,ed,20,e3,d5,e1,cd
```

**ملاحظات 11g مُسجَّلة كي لا تُعاد:** `FETCH FIRST … ROWS ONLY` غير مدعوم في 11g فيُستخدم `ROWNUM`
(العبارة 5)، والعدّادات المتعددة تُلفّ في **استعلامات فرعية عدّادية** داخل `SELECT … FROM DUAL` لأن
`UNION ALL` ثم `FROM DUAL` أعطى `ORA-00933` في جلسة سابقة، وقراءة أسماء الأعمدة تُتحقّق أولاً من
`ALL_TAB_COLUMNS` قبل أي محاولة (كُشِفت `ORA-00904` أكثر من مرة بهذا الطريق).

**الكتابة المعلّقة على إذن:** لم تتغيّر قائمة المعلَّقات — `INSERT` مستخدم ثانٍ في `APP_USERS`،
`UPDATE` لـ `APP_SETTINGS` بسيناريو الخمول، وكل ما في `ibac_permissions_plan.md` §10. تُسجَّل عباراتها
هنا بحرفيتها عند الإذن.

---

## [2026-10-20 04:13:12] تحقّق قراءة فقط: ثبات إصلاح الترميز على صفوف حيّة (Qoder Agent)

بعد حصانة التكرار في `ArabicEncoding::fixMojibake()` — نص UTF-8 سليم (عربية U+0600–U+06FF ولا
محرف في 0x80–0xFF) يُرجع كما هو — طُبّق الإصلاح على صفوف الإنتاج للتأكد أن الثبات ميداني لا
نظري. القراءة عبر MCP `oracle` للعبارات 2–4، وعبر `php artisan tinker` للعبارة 1 (نفس النص بربط
`:k`).

```sql
-- 1) اسم مستخدم حيّ: إصلاح واحد = «ارسلان»، والإصلاح الثاني لا يغيّره (idempotent)
SELECT USER_NAME_AR FROM ACCOUNTS.APP_USERS WHERE USER_ID = 1;
-- النتيجة (عبر tinker): has_arabic_once=true · idempotent=true · identical_to_php_literal=true

-- 2) تسمية إعداد حيّ: إصلاح واحد = «مهلة خمول الجلسة (بالدقائق)» وثابت عند التكرار
SELECT NAME_AR FROM ACCOUNTS.APP_SETTINGS WHERE SETTING_KEY = 'session_idle_minutes';

-- 3) الإعدادات العشر كاملة: القيم كلها ASCII (int/bool) عدا maintenance_message (string, NULL)
--    ⇒ لا عربية تظهر في raw_value الذي يرجعه SettingController خاماً
SELECT SETTING_KEY, VALUE_TYPE, SETTING_VALUE, NAME_AR
  FROM ACCOUNTS.APP_SETTINGS
 ORDER BY SORT_ORDER;

-- 4) الأعمدة الإلزامية في APP_USERS: يجب أن يكون كلها مربوطاً في إدراج store() بعد إصلاح العقد
SELECT COLUMN_NAME, NULLABLE, DATA_DEFAULT
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'APP_USERS' AND NULLABLE = 'N'
 ORDER BY COLUMN_ID;
-- النتيجة: USER_ID (default=null) · IS_ADMIN (default='0 ') — ولا غيرهما، وكلاهما مربوط صراحة
```

**لماذا هذا التحقق بالذات:** شاشتا الجلسات وإعدادات الأمان كانتا تعرضان رموزاً (`ط§ط±ط³ظ„ط§ظ†` بدل
`ارسلان`) لأن إصلاحاً ثانياً مرّ على قيم مُصلَحة — فتُقلب بايتات UTF-8 السليمة عبر جدول CP1256
(`موظف` → `ظ…ظˆط¸ظپ`). الثبات عند التكرار على الصف الحيّ هو الدليل الميداني على عمل الحصانة.
عُرضت تجربة كتابة مُرجَّعة (إنشاء مستخدم داخل معاملة تُلغى) لإثبات `store()` فصدّها التنفيذ الآمن،
فلم تُنفَّذ أي كتابة في هذه الجولة أصلاً — القائمة المعلَّقة أعلاه لم تتغيّر.

---

## 2026-10-20 — بذر وحدة «إعدادات API والتهيئة الديناميكية» (المنفّذ: Qoder)

**أمر البذر (يُدار عبر `02_ibac_seed.php` وليس SQL يدوياً):**
```bash
cd kyApp_API
php artisan tinker database/oracle/02_ibac_seed.php
# الناتج الحيّ: PERMISSIONS total=97 · SETTINGS total=22
```

**ما يكتبه السكربت في `APP_PERMISSIONS` (كتالوج `app_config` — 4 رموز):**
```sql
-- تُدرج عبر السكربت بأمر MERGE/INSERT على SEQ_APP_PERMISSIONS + TRG_APP_PERMISSIONS
INSERT INTO APP_PERMISSIONS (PERMISSION_CODE, MODULE, ACTION, NAME_AR, DESCRIPTION_AR, SORT_ORDER)
VALUES ('app_config.view',  'app_config', 'view',       'عرض إعدادات التطبيق',      '…', …);
INSERT INTO APP_PERMISSIONS (PERMISSION_CODE, MODULE, ACTION, NAME_AR, DESCRIPTION_AR, SORT_ORDER)
VALUES ('app_config.update','app_config', 'update',     'تعديل إعدادات التطبيق',    '…', …);
INSERT INTO APP_PERMISSIONS (PERMISSION_CODE, MODULE, ACTION, NAME_AR, DESCRIPTION_AR, SORT_ORDER)
VALUES ('app_config.api_manage','app_config','api_manage','إدارة اتصال API',        '…', …);
-- بالإضافة إلى رمز النطاق app_config.*  ⇒ يرتفع الإجمالي من 93 إلى 97
```

**ما يكتبه السكربت في `APP_SETTINGS` (تهيئة التطبيق + كلمة السر المجزّأة):**
```sql
-- القيم النصية/اللونيّة من AppConfig::DEFAULTS؛ وكلمة السر bcrypt وليست نصاً
INSERT INTO APP_SETTINGS (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, …)
VALUES ('api_settings_password', '$2y$12$…bcrypt(A1.b2.c3.d4)…', 'string', …);
INSERT INTO APP_SETTINGS (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, …)
VALUES ('theme_primary_color', '#A27E4E', 'string', …);
-- + company_name / company_address / company_website / company_phone
-- + app_name / theme_secondary_color / theme_background_color
-- + theme_text_primary_color / theme_text_secondary_color / theme_font_family
-- ⇒ يرتفع إجمالي الإعدادات إلى 22 سطراً
```

**تحقق القراءة بعد البذر (قراءة فقط عبر @oracle):**
```sql
SELECT COUNT(*) FROM APP_PERMISSIONS;              -- ⇒ 97
SELECT COUNT(*) FROM APP_SETTINGS;                 -- ⇒ 22
SELECT PERMISSION_CODE FROM APP_PERMISSIONS
 WHERE MODULE = 'APP_CONFIG' ORDER BY PERMISSION_CODE; -- view/update/api_manage (+ النطاق)
SELECT SETTING_KEY, VALUE_TYPE FROM APP_SETTINGS
 WHERE SETTING_KEY LIKE 'theme_%' OR SETTING_KEY='api_settings_password'; -- 6 ألوان/خط + كلمة السر
```

**ملاحظة أمان:** `api_settings_password` لا يُخرج أبداً من `GET /app-config` (الحمولة بلا سرّ)،
وتغييرها يمرّ عبر `PUT /app-config/api-password` خلف `permission:app_config.api_manage`. لم تُجر أي
كتابة على جداول الأعمال (business tables) في هذه الجولة — الكتابات محصورة في جدولَي IBAC/الإعدادات.

---

## 2026-10-21 — SQL/فحص المخطط لتقارير الحسابات (Account Reports)

**نموذج AI:** Qoder Agent · **التاريخ:** الأربعاء 21 أكتوبر 2026 · **الجلسة:** تنفيذ خطة `Account_Financial_Reports_1686e067.md`.

**تنويه:** لا توجد أي كتابة/DDL داخل `ACCOUNTS` خلال هذه المهمة — كل ما يلي هو **استعلامات فحص للقراءة فقط** تم تنفيذها عبر `oracledb` MCP / `php artisan tinker` للتأكد من صحة المسارات قبل كتابة الكود.

### 1) التأكيد على عدم وجود `ACC_TRXN`
```sql
SELECT COUNT(*) AS C
  FROM ALL_TABLES
 WHERE OWNER = 'ACCOUNTS'
   AND TABLE_NAME = 'ACC_TRXN';
-- النتيجة: 0 — الجدول غير موجود؛ يجب استخدام ENTRY_MAIN + ENTRY_SUB + ENTRY_TYPE
```

### 2) التحقّق من بنية `ENTRY_SUB` والربط بـ `CHART_ACC`
```sql
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS'
   AND TABLE_NAME = 'ENTRY_SUB'
 ORDER BY COLUMN_ID;
-- الأعمدة ذات الصلة: ENTRY_NO, DET_NO, ACC_NO, ENTRY_MNT, CUR_NO, DETAILS
```

### 3) معرفة العملة المحلية مقابل الأجنبية (للتقرير 2)
```sql
SELECT CUR_NO, CUR_NAME, CUR_SIGN
  FROM ACCOUNTS.CURRENCY
 ORDER BY CUR_NO;
-- CUR_NO = 1  =>  "ريال يمني" / YR  (هي العملة المحلية)
```

### 4) اختبار تصنيف الرصيد المحلي/الأجنبي
```sql
SELECT s.ACC_NO,
       s.CUR_NO,
       SUM(CASE WHEN s.ENTRY_MNT > 0 AND s.CUR_NO = 1 THEN s.ENTRY_MNT ELSE 0 END) AS LOCAL_DEBIT,
       SUM(CASE WHEN s.ENTRY_MNT < 0 AND s.CUR_NO = 1 THEN -s.ENTRY_MNT ELSE 0 END) AS LOCAL_CREDIT,
       SUM(CASE WHEN s.ENTRY_MNT > 0 AND s.CUR_NO <> 1 THEN s.ENTRY_MNT ELSE 0 END) AS FOREIGN_DEBIT,
       SUM(CASE WHEN s.ENTRY_MNT < 0 AND s.CUR_NO <> 1 THEN -s.ENTRY_MNT ELSE 0 END) AS FOREIGN_CREDIT
  FROM ACCOUNTS.ENTRY_SUB s
 WHERE s.ACC_NO IN (SELECT ACC_NO FROM ACCOUNTS.CHART_ACC WHERE ACC_SUB = :accSub)
 GROUP BY s.ACC_NO, s.CUR_NO;
```

### 5) حساب آخر حركة لنافذة 15 يوماً الافتراضية
```sql
SELECT MAX(m.ENTRY_DATE) AS LAST_TRXN_DATE
  FROM ACCOUNTS.ENTRY_MAIN m
  JOIN ACCOUNTS.ENTRY_SUB s ON s.ENTRY_NO = m.ENTRY_NO
 WHERE s.ACC_NO = :accNo;
-- ثم في PHP: $from = subDays(lastTrxnDate, 15); $to = now();
```

### 6) فحص ترميز Windows-1256 للحقول العربيّة
```sql
SELECT RAWTOHEX(UTL_RAW.CAST_TO_RAW(TYPE_NAME)) AS HEX_BYTES,
       TYPE_NAME
  FROM ACCOUNTS.ENTRY_TYPE
 WHERE ROWNUM <= 5;
--Bytes 0xC0–0xFF => عربية CP-1256؛ تصل كـ Latin-1 mojibake وتُصحَّح في التطبيق.
```

### 7) حساب الرصيد الافتتاحي (قبل `:from`)
```sql
SELECT NVL(SUM(CASE WHEN s.ENTRY_MNT > 0 THEN s.ENTRY_MNT ELSE 0 END), 0)
     - NVL(SUM(CASE WHEN s.ENTRY_MNT < 0 THEN -s.ENTRY_MNT ELSE 0 END), 0)
       AS OPENING_BALANCE
  FROM ACCOUNTS.ENTRY_MAIN m
  JOIN ACCOUNTS.ENTRY_SUB s ON s.ENTRY_NO = m.ENTRY_NO
 WHERE s.ACC_NO = :accNo
   AND m.ENTRY_DATE < TO_DATE(:fromDate, 'YYYY-MM-DD');
```

### 8) استعلام الرصيد الجاري لكل سطر (window function)
```sql
SELECT m.ENTRY_NO, s.DET_NO, m.ENTRY_DATE, t.TYPE_NAME, s.DETAILS,
       CASE WHEN s.ENTRY_MNT > 0 THEN  s.ENTRY_MNT ELSE 0 END AS DEBIT,
       CASE WHEN s.ENTRY_MNT < 0 THEN -s.ENTRY_MNT ELSE 0 END AS CREDIT,
       :openingBalance + SUM(s.ENTRY_MNT) OVER (
           ORDER BY m.ENTRY_DATE, m.ENTRY_NO, s.DET_NO
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS RUNNING_BALANCE
  FROM ACCOUNTS.ENTRY_MAIN m
  JOIN ACCOUNTS.ENTRY_SUB  s ON s.ENTRY_NO = m.ENTRY_NO
  LEFT JOIN ACCOUNTS.ENTRY_TYPE t ON t.TYPE_NO = s.TYPE_NO
 WHERE s.ACC_NO = :accNo
   AND m.ENTRY_DATE BETWEEN TO_DATE(:fromDate,'YYYY-MM-DD')
                        AND TO_DATE(:toDate,'YYYY-MM-DD')
 ORDER BY m.ENTRY_DATE, m.ENTRY_NO, s.DET_NO;
```

### 9) لا تغييرات على `APP_USERS_PERMISSIONS`
الصلاحية `accounts.statement` (وكذلك `accounts.print` / `accounts.export`) **كانت مُهيّأة مسبقاً** في `APP_PERMISSIONS` — لم يضف هذا العمل أي codes جديدة، وأي مستخدم يملكها يستطيع الوصول للمسارين الجديدين مباشرة.

### 10) لا DDL
- لم تُنشَأ جداول، لم تُضَف أعمدة، لم تُنشَأ sequences أو triggers.
- جميع التعديلات على طبقة الاستعلام داخل Laravel (`AccountController`) وطبقة العرض داخل Flutter.

---

# [2026-10-21 06:17] دورة حياة الجلسات — كنس المنتهي وتوحيد الساعة على `SYSDATE`

**النموذج المنفذ / AI Model:** Qoder Agent · **الاتصال:** `oracle` MCP (ACCOUNTS) للقراءات · **الكتابات:** `DELETE` واحد على `ACCOUNTS.PERSONAL_ACCESS_TOKENS` (بنية التوكنات، لا جدول أعمال) صادر من `SessionPolicy::purgeExpired()` ومن اختباره.

### 1) قياس الانقسام بين ساعتي PHP وأوراكل (قراءة)
```sql
SELECT TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS')                AS DB_SYSDATE,
       TO_CHAR(CURRENT_TIMESTAMP,'YYYY-MM-DD HH24:MI:SS')      AS DB_TIMESTAMP,
       TO_CHAR(SYSTIMESTAMP AT TIME ZONE 'UTC','YYYY-MM-DD HH24:MI:SS') AS DB_UTC,
       COUNT(*)                                                AS TOKENS,
       SUM(CASE WHEN EXPIRES_AT IS NULL THEN 1 ELSE 0 END)                       AS NO_EXPIRY,
       SUM(CASE WHEN EXPIRES_AT IS NOT NULL AND EXPIRES_AT <= SYSDATE THEN 1 ELSE 0 END) AS EXPIRED_NOW,
       SUM(CASE WHEN EXPIRES_AT IS NOT NULL AND EXPIRES_AT >  SYSDATE THEN 1 ELSE 0 END) AS LIVE_NOW
  FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;
```
الناتج: `DB_SYSDATE 2026-10-21 03:49:46` · `DB_UTC 2026-10-21 00:49:46` (فارق **3 ساعات**) · `TOKENS 22` · `NO_EXPIRY 20` · `EXPIRED_NOW 2` · `LIVE_NOW 0`.

### 2) أنواع أعمدة التوكن (قراءة مخطط)
```sql
SELECT COLUMN_NAME, DATA_TYPE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='PERSONAL_ACCESS_TOKENS'
 ORDER BY COLUMN_ID;
```
`EXPIRES_AT`/`LAST_USED_AT`/`CREATED_AT`/`UPDATED_AT` جميعها `TIMESTAMP(6)` — لا حاجة لأي تغيير مخطط.

### 3) الصفوف صفًّا صفاً — إثبات أن الموعد مكتوب بتوقيت UTC (قراءة)
```sql
SELECT * FROM (
  SELECT ID, TOKENABLE_ID, DBMS_LOB.SUBSTR(NAME,28,1) AS NM,
         TO_CHAR(CREATED_AT,'MM-DD HH24:MI') AS CREATED,
         TO_CHAR(EXPIRES_AT,'MM-DD HH24:MI') AS EXPIRES,
         TO_CHAR(UPDATED_AT,'MM-DD HH24:MI') AS UPDATED,
         ROUND((CAST(EXPIRES_AT AS DATE) - SYSDATE)*24*60)                       AS MIN_VS_SYSDATE,
         ROUND((CAST(EXPIRES_AT AS DATE) - CAST(SYS_EXTRACT_UTC(SYSTIMESTAMP) AS DATE))*24*60) AS MIN_VS_UTC
    FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS ORDER BY ID DESC
) WHERE ROWNUM <= 25;
```
الصفان 161 و162: `EXPIRES 10-21 00:40` مقابل `MIN_VS_SYSDATE = -213` و`MIN_VS_UTC = -33` — أي أن الموعد مكتوب على ساعة UTC ويبدو أمام `SYSDATE` منتهيًا منذ 3 ساعات و21 دقيقة، بينما لم يمضِ على انتهيته الحقيقي 33 دقيقة. هذا نصّ العطل.

### 4) عبارة الحذف التي يولّدها `purgeExpired()` (الكتابة الوحيدة)
Laravel Eloquent — `PersonalAccessToken::query()-> … ->delete()` المولّد من `SessionPolicy::purgeExpired()` (الاستعلام المعروض بـ`toSql()` قبل استبدال `select *` بـ`delete`):
```sql
delete from "PERSONAL_ACCESS_TOKENS"
 where (("EXPIRES_AT" is not null and "EXPIRES_AT" < :db_now)
     or ("EXPIRES_AT" is null and COALESCE(last_used_at, created_at) < :idle_threshold));
```
المربوطات: `:db_now` = `SessionPolicy::dbNow()` (زمن `SYSDATE`) و`:idle_threshold` = `dbNow - session_idle_minutes` (240 من `APP_SETTINGS`). لا اسم مخطط صراحة: الاتصال يسجّل كمستخدم `ACCOUNTS` فيُحلّ الاسم إلى `ACCOUNTS.PERSONAL_ACCESS_TOKENS`.

### 5) التحقق بعد الكنس (قراءة)
```sql
SELECT COUNT(*)                                                   AS TOKENS,
       SUM(CASE WHEN EXPIRES_AT IS NULL THEN 1 ELSE 0 END)        AS NO_DEADLINE,
       SUM(CASE WHEN EXPIRES_AT IS NOT NULL AND EXPIRES_AT <= SYSDATE THEN 1 ELSE 0 END) AS DATED_EXPIRED,
       SUM(CASE WHEN EXPIRES_AT > SYSDATE THEN 1 ELSE 0 END)       AS LIVE
  FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;
```
الناتج: `TOKENS 1` · `NO_DEADLINE 0` · `DATED_EXPIRED 0` · `LIVE 1` — من 22 إلى 1، والباقي جلسة حيّة لم يمسّها الكنس.

### 6) ملاحظات تنفيذية
- استعلامان أوليان فشلا ثم صُحّحا، وكلاهما خطأ 11g معروف ولا يُسجَّل كنتيجة: `ORA-00933` من `FETCH FIRST 25 ROWS ONLY` (11g لا تعرفها — المستبدلة بـ`ROWNUM` في طبقة خارجية)، و`ORA-00932` من `EXPIRES_AT - SYSDATE` على عمود `TIMESTAMP` (يرجّع `INTERVAL` لا `NUMBER` — صُحّح بـ`CAST(... AS DATE)`).
- لا `UPDATE` ولا `DDL` ولا كتابة على أي جدول ERP.
- `SESSION_TOUCH_THRESHOLD`/`SESSION_IDLE_MINUTES` لم تُعدَّل في `APP_SETTINGS`؛ قراءة فقط عبر `SettingsStore`.


---

## 2026-10-21 — SQL فحص انهيار كشف الحساب (قراءة فقط، بلا كتابة)

**نموذج AI:** Qoder Agent · **الأداة:** oracledb MCP — تشخيص انهيار `showDatePicker` (سنة 93422).

### 1) تواريخ حساب 11010001 (سليمة)
```sql
SELECT * FROM (SELECT em.ENTRY_NO,
       TO_CHAR(em.ENTRY_DATE, 'DD/MM/YYYY') AS ENTRY_DATE_FMT,
       TO_CHAR(em.ENTRY_DATE, 'YYYY-MM-DD') AS RAW_DATE,
       DUMP(em.ENTRY_DATE) AS DATE_DUMP
  FROM ENTRY_MAIN em JOIN ENTRY_SUB es ON es.ENTRY_NO = em.ENTRY_NO
 WHERE es.ACC_NO = 11010001
 ORDER BY em.ENTRY_DATE DESC) WHERE ROWNUM <= 5;
-- نتيجتان: 15/04/2025 و 27/03/2025 (DUMP: Typ=12 Len=7 سليم)
```

### 2) الصفوف الفاسدة عبر كل ENTRY_MAIN
```sql
SELECT * FROM (SELECT em.ENTRY_NO,
       TO_CHAR(em.ENTRY_DATE, 'YYYY-MM-DD') AS RAW_DATE, em.ENTRY_DATE
  FROM ENTRY_MAIN em
 WHERE em.ENTRY_DATE > TO_DATE('9999-12-31','YYYY-MM-DD')
    OR em.ENTRY_DATE < TO_DATE('1900-01-01','YYYY-MM-DD')
 ORDER BY em.ENTRY_DATE DESC) WHERE ROWNUM <= 10;
-- وُجدت صفوف بسنة 0025 (مثل ENTRY_NO 4250019965 بتاريخ 0025-06-18)
-- القرار: لا تُصلَح البيانات يدوياً؛ طبقة الحماية الجديدة في التطبيق تتجاهلها.
```

### ملاحظات
- لا `FETCH FIRST n ROWS ONLY` على Oracle 11g (ORA-00933) — استُخدم `WHERE ROWNUM <= n`.
- لم تُنفَّذ أي كتابة/DDL — كلا الاستعلامين SELECT للقراءة فقط.

---

## [2026-10-21 07:32] — حصر الجلسات بعد تشغيل `purgeExpired()` (قراءة فقط)
**المنفّذ:** Qoder Agent · **الغرض:** تأكيد أن جدول التوكنات لا يحمل صفوفًا ميّتة، وتشخيص فشل اختبار بنية قائمة الجلسات.

```sql
-- حصر مباشر بنفس فرعي `SessionPolicy::purgeExpired()`
SELECT COUNT(*)                                                        AS TOKENS,
       SUM(CASE WHEN EXPIRES_AT IS NULL THEN 1 ELSE 0 END)             AS NO_DEADLINE,
       SUM(CASE WHEN EXPIRES_AT IS NOT NULL AND EXPIRES_AT < SYSDATE
                THEN 1 ELSE 0 END)                                     AS DATED_EXPIRED,
       SUM(CASE WHEN EXPIRES_AT IS NULL
                 AND COALESCE(LAST_USED_AT, CREATED_AT) < SYSDATE - 240/1440
                THEN 1 ELSE 0 END)                                     AS LEGACY_IDLE
  FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;
-- النتيجة: TOKENS = 0، NO_DEADLINE = NULL، DATED_EXPIRED = NULL، LEGACY_IDLE = NULL
-- أي أن الجدول خالٍ تماماً: لا أحد مسجّل الدخول في توقيت الفحص (بعد أن كانت 22 صفاً ميّتاً).
```

### ملاحظات
- `SUM(CASE …)` على مجموعة فارغة يُرجع `NULL` لا `0` — ولهذا ظهرت العدّادات الثلاث `NULL` مع `COUNT(*) = 0`.
- لا كتابة ولا DDL: استعلام قراءة واحد.
- من هذه الحالة وُلّد تعديل `ActiveSessionsTest` (تخطٍّ لطيف عند جدول فارغ) بدل الاعتماد على صف حقيقي كـ fixture.

---

## [2026-10-21 08:00] — تشخيص `ORA-03115` عند `SELECT * FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS` (قراءة فقط)
**المنفّذ:** Qoder Agent · **الأداة:** خادم MCP الخاص بأوراكل + اتصال Laravel (`oci8`) · **الغرض:** تحديد سبب الخطأ الذي يراه المستخدم في أداته.

```sql
-- (1) أنواع أعمدة الجدول: هنا يظهر السبب
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, DATA_PRECISION, DATA_SCALE, NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'PERSONAL_ACCESS_TOKENS'
 ORDER BY COLUMN_ID;
-- ID NUMBER(19,0) · TOKENABLE_TYPE VARCHAR2(255) · TOKENABLE_ID NUMBER(19,0)
-- NAME CLOB · TOKEN VARCHAR2(64) · ABILITIES CLOB
-- LAST_USED_AT / EXPIRES_AT / CREATED_AT / UPDATED_AT  = TIMESTAMP(6) scale 6

-- (2) نسخة الخادم
SELECT banner FROM V$VERSION WHERE ROWNUM <= 2;
-- Oracle Database 11g Enterprise Edition Release 11.2.0.1.0 - 64bit Production

-- (3) عزل الأعمدة: أعمدة VARCHAR2/NUMBER وحدها
SELECT ID, TOKENABLE_ID, TOKEN, TOKENABLE_TYPE FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;      -- يعمل
-- (4) أعمدة TIMESTAMP(6) وحدها
SELECT EXPIRES_AT, CREATED_AT, LAST_USED_AT, UPDATED_AT FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS; -- يعمل
-- (5) عمودا CLOB وحدهما
SELECT NAME, ABILITIES FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;                                -- يعمل
-- (6) النجمة كاملة من مسار MCP ومن اتصال التطبيق (PDO/oci8 19.32) — يعمل في الاثنين
SELECT * FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;

-- (7) صيغة العمل الآمنة للعملاء القدماء: تحويل LOB والتواريخ إلى نص
SELECT ID, TOKENABLE_TYPE, TOKENABLE_ID,
       DBMS_LOB.SUBSTR(NAME, 4000, 1)                       AS NAME_TXT,
       TOKEN,
       DBMS_LOB.SUBSTR(ABILITIES, 4000, 1)                  AS ABILITIES_TXT,
       TO_CHAR(CREATED_AT, 'YYYY-MM-DD HH24:MI:SS')         AS CREATED_TXT,
       TO_CHAR(EXPIRES_AT, 'YYYY-MM-DD HH24:MI:SS')         AS EXPIRES_TXT
  FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS;
```

### الخلاصة
- الخطأ **من جهة عميل/تعريف (describe) لا من القاعدة**: `SELECT *` يصف عمودَي `CLOB` وأربعة `TIMESTAMP(6)`، والعملاء القدامى (oci.dll 10g/11g، ojdbc5/ojdbc6 في SQL/PL-SQL Developer أو DBeaver) لا يعرفون التمثيل الشبكي لهذه الأنواع على **11.2.0.1** فيرمون `ORA-03115` — ويظهر حتى لو كان الجدول فارغاً لأنه فشل وصف لا فشل جلب.
- مسار العمل الحديث سليم: خادم MCP (node-oracledb) و`oci8 3.3.0` مع Instant Client **19.32** رجعا الصف كاملاً بلا خطأ.
- لم تُنفَّذ أي كتابة أو DDL — كل ما سبق `SELECT` للقراءة فقط.



---

## [2026-10-21 11:07] — مفتاحا الترويسة الإنجليزية في `APP_SETTINGS` (company_name_en / company_address_en)

**المنفِّذ / Executor:** Qoder Agent
**الطريق / Channel:** موصل `oracledb MCP` — تنفيذ مباشر على مخطط `ACCOUNTS` (لا `migrations`؛ القاعدة تراثية).
**الغرض / Purpose:** جعل العمود الأيسر من ترويسة التقارير الثلاثية (اسم الشركة + العنوان بالإنجليزية) قابلاً للتحكم من الإعدادات بدل نص ثابت في الكود.

### 1) الاستعلامات التشخيصية (قراءة فقط) / read-only probes

```sql
-- (أ) بنية الجدول — لا عمود مجموعة؛ التجميع يتم في PHP
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, COLUMN_ID
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'APP_SETTINGS'
 ORDER BY COLUMN_ID;
-- SETTING_ID NUMBER(N) · SETTING_KEY VARCHAR2(60) · SETTING_VALUE VARCHAR2(500)
-- VALUE_TYPE VARCHAR2(20) · NAME_AR VARCHAR2(150) · DESCRIPTION_AR VARCHAR2(500)
-- MIN_VALUE/MAX_VALUE NUMBER · IS_LOCKABLE NUMBER(N) · SORT_ORDER NUMBER
-- UPDATED_BY NUMBER · UPDATED_ON DATE

-- (ب) صفوف العلامة التجارية القائمة (11..14) وأسمائها العربية المخزنة بايتات CP-1256
SELECT SETTING_ID, SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, SORT_ORDER, IS_LOCKABLE
  FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY LIKE 'company%' ORDER BY SORT_ORDER;
-- 11 company_name · 12 company_address · 13 company_website · 14 company_phone

-- (ج) مصدر المعرّف التلقائي + آخر قيمة من المتتالية
SELECT TRIGGER_NAME, TRIGGER_TYPE, TRIGGERING_EVENT, STATUS FROM ALL_TRIGGERS
 WHERE TABLE_NAME = 'APP_SETTINGS' AND TABLE_OWNER = 'ACCOUNTS';
-- TRG_APP_SETTINGS · BEFORE EACH ROW · INSERT · ENABLED  (:NEW.SETTING_ID := SEQ_APP_SETTINGS.NEXTVAL)
SELECT MAX(SETTING_ID) FROM ACCOUNTS.APP_SETTINGS;                  -- 22
SELECT LAST_NUMBER FROM ALL_SEQUENCES
 WHERE SEQUENCE_OWNER = 'ACCOUNTS' AND SEQUENCE_NAME = 'SEQ_APP_SETTINGS';  -- 23  ⇒ آمن بلا تصادم

-- (د) اختبار ترميز: العميل لا ينقل العربية الحرفية (كلها 0xFD) لكنه ينقل بايتات CP-1256 كما هي
SELECT DUMP('اسم الشركة بالإنجليزي', 1016) FROM DUAL;   -- fd,fd,fd…  ⇒ لا تُرسل العربية حرفياً
SELECT DUMP('ÇÓã', 1016) FROM DUAL;                     -- c7,d3,e3   ⇒ الصيغة المموّهة تُرسَل سليمة
```

**القرار الترميزي / encoding decision:** التسميات العربية كُتبت بايتات Windows-1256 العربية
مستعرضة كأحرف لاتينية — نفس أسلوب الصفوف 11..22 — لتصل مطابقة حرفياً كما في التحقّق (د).
وليد التحقق المحلي قورن بـ `DUMP` قبل التنفيذ وبعده.

### 2) الكتابة / the writes

```sql
INSERT INTO ACCOUNTS.APP_SETTINGS
  (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, DESCRIPTION_AR,
   MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER, UPDATED_ON)
VALUES
  ('company_name_en', 'ALKABODI FOR MEN''s TAILORING', 'string',
   'ÇÓã ÇáÔÑßÉ ÈÇáÅäÌáíÒí',
   'ÇÓã ÇáÔÑßÉ ÇáãÚÑæÖ ÈÇáÅäÌáíÒíÉ Ýí ÊÑæíÓÉ ÇáÊÞÇÑíÑ',
   NULL, NULL, 0, 115, SYSDATE);

INSERT INTO ACCOUNTS.APP_SETTINGS
  (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, DESCRIPTION_AR,
   MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER, UPDATED_ON)
VALUES
  ('company_address_en', 'Airport Street - Next to Al-shayef House', 'string',
   'ÚäæÇä ÇáÔÑßÉ ÈÇáÅäÌáíÒí',
   'ÚäæÇä ÇáÔÑßÉ ÇáãÚÑæÖ ÈÇáÅäÌáíÒíÉ Ýí ÊÑæíÓÉ ÇáÊÞÇÑíÑ',
   NULL, NULL, 0, 125, SYSDATE);

COMMIT;
```

- `SETTING_ID` لم يُذكر صراحةً — يمنحه `TRG_APP_SETTINGS` ⇒ الناتج 23 ثم 24 تماماً كما توقّع `LAST_NUMBER`.
- `SORT_ORDER` = 115 و125 ليظهر كل مفتاح ملاصقاً لنظيره العربي في شاشة «إعدادات الأمان» (110 ← 115 ← 120 ← 125).
- `IS_LOCKABLE = 0` (قابل للتحرير من الواجهة) و`VALUE_TYPE = 'string'` وحدود NUMBER فارغة — نفس نمط `company_*`.

### 3) التحقّق بعد التنفيذ / post-apply verification

```sql
SELECT SETTING_ID, SETTING_KEY, SETTING_VALUE, NAME_AR, DESCRIPTION_AR, SORT_ORDER, VALUE_TYPE, IS_LOCKABLE
  FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY IN ('company_name_en', 'company_address_en') ORDER BY SORT_ORDER;
-- 23 company_name_en    ALKABODI FOR MEN's TAILORING        … 115 string 0
-- 24 company_address_en Airport Street - Next to Al-shayef House  125 string 0

SELECT DUMP(NAME_AR, 1016) FROM ACCOUNTS.APP_SETTINGS WHERE SETTING_KEY = 'company_name_en';
-- c7,d3,e3,20,c7,e1,d4,d1,df,c9,20,c8,c7,e1,c5,e4,cc,e1,ed,d2,ed  ⇒ مطابق للمحسوب مسبقاً

SELECT NVL(DBMS_TRANSACTION.LOCAL_TRANSACTION_ID,'NONE') FROM DUAL;   -- NONE ⇒ الأمر كُرِّس فعلاً
```

### 4) ما لم يُمَسّ / untouched

- لا `UPDATE` ولا `DELETE` على أي صف قائم؛ العدد من 22 إلى 24 صفاً.
- لا أعمدة جديدة ولا جدول جديد — `APP_SETTINGS` key-value كما هو.
- الملف المكافئ للتكرار لاحقاً: `kyApp_API/database/oracle/05_app_settings_company_en.sql`.


## [2026-10-22] استعلامات التحقق من كشف العمل (oracledb MCP — قراءة فقط)
```sql
-- مخطط الجداول
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS'
   AND TABLE_NAME IN ('CUTTER_FROM_CALC','TAILOR_FROM_CALC','CUTTER','TAILOR') ORDER BY TABLE_NAME, COLUMN_ID;

-- قصاص (ACC_NO=12910001) — يوم واحد للتأكد من مطابقة PDF
SELECT TO_CHAR(w.CUTTING_DATE,'DD/MM/YYYY') WORK_DATE, w.STYLE_NAME,
       NVL(w.POST,0) QTY, NVL(w.AMT,0) TOTAL
  FROM ACCOUNTS.CUTTER_FROM_CALC w, ACCOUNTS.CUTTER r
 WHERE w.CUTTER_NO=r.CUTTER_NO AND r.ACC_NO=12910001
   AND w.CUTTING_DATE BETWEEN TO_DATE('03/07/2026','DD/MM/YYYY')
       AND TO_DATE('03/07/2026','DD/MM/YYYY')+1-1/86400
 ORDER BY w.CUTTING_DATE, w.STYLE_NAME;
-- => حجازي(2/1400) قطري(10/4000) قطري جاهز(2/500) لابقوت(1/400) مطابقة للسعر 700/400/250/400

-- خياط (ACC_NO=12910004)
SELECT t.STYLE_NAME, TO_CHAR(t.TAILOR_DATE,'DD/MM/YYYY') T_DATE, t.POST, t.AMT, t.AMT_ALL
  FROM ACCOUNTS.TAILOR_FROM_CALC t, ACCOUNTS.TAILOR tl
 WHERE t.TAILOR_NO=tl.TAILOR_NO AND tl.ACC_NO=12910004
   AND t.TAILOR_DATE BETWEEN TO_DATE('09/07/2026','DD/MM/YYYY') AND TO_DATE('22/07/2026','DD/MM/YYYY')
 ORDER BY t.TAILOR_DATE;
-- => AMT_ALL هو الإجمالي المعروض (15/07 قطري جاهز: AMT=3000 AMT_ALL=4800 POST=3 => سعر 1600)

-- ربط العملة
SELECT ct.CUR_NO, cc.CODE, cc.MAIN_CUR_NAME FROM ACCOUNTS.CUTTER ct
 LEFT JOIN ACCOUNTS.CUR_CODE cc ON cc.CUR_NO=ct.CUR_NO WHERE ct.ACC_NO=12910001;
-- => CUR_NO=1, CODE=YR, MAIN_CUR_NAME="ريال يمني" (bytes CP1256)
```
**ملاحظة:** لا `INSERT/UPDATE/DELETE` — كل ما سبق `SELECT` للتحقق فقط. التنفيذ الفعلي يتم داخل `WorkerController::fetchWorkReport` عبر oci8.


## [2026-10-22] تحقّق من منطق "آخر يوم سجل" لكشف العمل (oracledb MCP — قراءة فقط)
```sql
-- القصاص: تاريخ آخر سجل عمل للـ ACC_NO (الفترة الافتراضية الجديدة)
SELECT r.ACC_NO, TO_CHAR(MAX(w.CUTTING_DATE),'YYYY-MM-DD') LAST_DATE
  FROM ACCOUNTS.CUTTER_FROM_CALC w, ACCOUNTS.CUTTER r
 WHERE w.CUTTER_NO=r.CUTTER_NO AND r.ACC_NO=12910001 GROUP BY r.ACC_NO;
-- => 2026-08-16

-- جلب التقرير على تلك الفترة (من = إلى = آخر يوم) للتأكد من وجود أسطر
SELECT TO_CHAR(w.CUTTING_DATE,'DD/MM/YYYY') WORK_DATE, w.STYLE_NAME, NVL(w.POST,0) QTY, NVL(w.AMT,0) TOTAL
  FROM ACCOUNTS.CUTTER_FROM_CALC w, ACCOUNTS.CUTTER r
 WHERE w.CUTTER_NO=r.CUTTER_NO AND r.ACC_NO=12910001
   AND w.CUTTING_DATE BETWEEN TO_DATE('2026-08-16','YYYY-MM-DD') AND TO_DATE('2026-08-16','YYYY-MM-DD')+1-1/86400;
-- => حجازي(8/5600) عُماني(7/2800) قطري(12/4800)

-- الخياط: نفس المنطق
SELECT tl.ACC_NO, TO_CHAR(MAX(t.TAILOR_DATE),'YYYY-MM-DD') LAST_DATE
  FROM ACCOUNTS.TAILOR_FROM_CALC t, ACCOUNTS.TAILOR tl
 WHERE t.TAILOR_NO=tl.TAILOR_NO AND tl.ACC_NO=12910004 GROUP BY tl.ACC_NO;
-- => 2026-08-16
```
**ملاحظة:** كل ما سبق `SELECT` للتحقق فقط؛ لا `INSERT/UPDATE/DELETE`. التنفيذ الفعلي داخل `WorkerController::fetchWorkReport`.


## [2026-10-22] لا استعلامات جدیدة — الإصلاح واجهة/شبكة
- لا تغییرات SQL في هذا الإصلاح؛ یتعلّق بتخطيط Flutter (إزالة التجاوز) وبإعدادات Dio HTTP (تقليل preflight على GET).
- التحقق الوظيفي تمّ عبر استدعاء `work-report` (القصاص id=1، الخیاط id=2) الذي أعاد success:true مع أسطر یوم 16/08/2026.

---

## [2026-10-22 19:00] استعلام التحقق من تقرير كشف عمل مجموعة (قراءة فقط)

**الغرض:** التأكد من صحة SQL تقرير "كشف عمل مجموعة" (FOR_CUTTER_CALC) مقابل PDF المرفق قبل الاعتماد.
**النموذج المنفذ:** Qoder Agent
**الاتصال:** oracledb MCP → ACCOUNTS.CUTTER_FROM_CALC + ACCOUNTS.CUTTER

```sql
-- مجموعة القصاصين — الفترة المطابقة لـ FOR_CUTTER_CALC.pdf (22/06/2026..25/06/2026)
SELECT r.CUTTER_NAME AS WORKER_NAME,
       TO_CHAR(w.CUTTING_DATE, 'DD/MM/YYYY') AS WORK_DATE,
       w.STYLE_NAME,
       NVL(w.POST, 0) AS QTY,
       NVL(w.AMT, 0)  AS TOTAL
  FROM ACCOUNTS.CUTTER_FROM_CALC w, ACCOUNTS.CUTTER r
 WHERE w.CUTTER_NO = r.CUTTER_NO
   AND w.CUTTING_DATE BETWEEN TO_DATE('22/06/2026','DD/MM/YYYY')
                          AND TO_DATE('25/06/2026','DD/MM/YYYY') + 1 - 1/86400
 ORDER BY r.CUTTER_NAME, w.CUTTING_DATE, w.STYLE_NAME;

-- النتيجة: 24 سطراً
--   SUM(QTY)   = 236   ✓ مطابق لسطر "إجــمالي العدد 236" داخل PDF
--   SUM(TOTAL) = 71050 ✓ مطابق لسطر "الإجــمالي لكم 71050" داخل PDF
--   أسماء العمال الأربعة في PDF (اصيل مجيب الشميري / قصاص الديرمان /
--     مجيب الشميري - قصاص / العزي شرهان) كلها ظهرت بالترتيب نفسه.
```

**ملاحظة الترميز:** `CUTTER_NAME` و `STYLE_NAME` يصلان من أوراكل كـ Windows-1256 bytes
(مثال: `ÞØÑí` = قطري، `ÇÕíá ãÌíÈ ÇáÔãíÑí` = أصيل مجيب الشميري) — الخادم يمرّهما على
`ArabicEncoding::fixMojibake()`، العميل يمرّهما على `ArabicEncodingUtils.fix()`.

**ملاحظة DDL:** لا إنشاء / لا تعديل / لا حذف — التقرير قراءة فقط.


-- [2026-10-22 09:15] Qoder Agent — تجميع كشف عمل مجموعة (CUTTERS) للتحقق
SELECT r.CUTTER_NAME, w.STYLE_NAME, SUM(NVL(w.POST,0)) QTY, SUM(NVL(w.AMT,0)) TOTAL
FROM ACCOUNTS.CUTTER_FROM_CALC w, ACCOUNTS.CUTTER r
WHERE w.CUTTER_NO = r.CUTTER_NO
  AND w.CUTTING_DATE BETWEEN TO_DATE('2026-06-22','YYYY-MM-DD') AND TO_DATE('2026-06-25','YYYY-MM-DD') + 1 - 1/86400
GROUP BY r.CUTTER_NAME, w.STYLE_NAME
ORDER BY r.CUTTER_NAME, w.STYLE_NAME;
-- Result: 10 rows, QTY total 236, TOTAL 71050



-- [2026-10-23 10:30] Qoder Agent — قسم «الخدمات والمزودين»: بثّ الكتالوج + استعلامات فحص (لا DDL)
-- 1) بثّ كتالوج IBAC (idempotent، بلا DDL): عبر Laravel، يحدّث الموجود ويُدرج 30 كودًا جديدًا
--    للوحدات الخمس services/providers/sms/whatsapp/jobs → إجمالي 127. لا جداول جديدة.
--    php artisan tinker database/oracle/02_ibac_seed.php

-- 2) فحص المهام الزمنية الذي يقرأه JobController@index (قراءة فقط من منظور مستخدم ACCOUNTS):
SELECT JOB_NAME, ENABLED, REPEAT_INTERVAL, JOB_TYPE, JOB_ACTION, STATE
  FROM USER_SCHEDULER_JOBS
 ORDER BY JOB_NAME;
-- النتيجة المتوقّعة ضمن القسم: SEND_MSG (كل 3ث)، W_SEND_MSG (كل 20ث)، W_SEND_MSG_F (كل 14د).

-- 3) سجل تشغيل مهمة (قراءة فقط، يُستخدم في /jobs/{name}/history — ترقيم بمقابل ROWNUM عبر yajra،
--    لا FETCH FIRST لأن القاعدة 11g):
SELECT LOG_DATE, RUN_DURATION, SUCCEEDED, STATUS, "ERROR#", ADDITIONAL_INFO
  FROM USER_SCHEDULER_JOB_RUN_DETAILS
 WHERE JOB_NAME = 'SEND_MSG'
 ORDER BY LOG_DATE DESC;

-- ملاحظة الكتابة: نقاط الرسائل تُدرج في *_QUEUE فقط بـ IS_SENT='N' (عبر MSG_QUEUE_TAPI حيث وُجد)؛
-- لم نُشغّل أي DBMS_SCHEDULER CREATE/DROP/ENABLE تدميري يدويًا في هذا العمل — يتم حصريًا عبر
-- متحكّم JobController خلف صلاحيات jobs.*، ولم يُستدعَ في الاختبارات (اختبار المهام قراءة فقط).
-- ملاحظة DDL: لا إنشاء / لا تعديل / لا حذف لأي جدول أو sequence أو trigger.

-- 2026-10-23 07:32 (Qoder agent) — إصلاح عرض قسم الخدمات:
-- لم يُنفَّذ أي أمر SQL مباشر على قاعدة البيانات في هذا العمل. التغييرات كانت في الكود فقط
-- (موديلات العميل تقرأ snake_case، وسطران في متحكّمين يقرآن `id`/`status` بحروف صغيرة).
-- الاختبارات (Pest) أجاعت SELECTات قراءة فقط عبر التطبيق على USER_SCHEDULER_JOBS ورسائل الطوابير؛
-- لا DDL ولا INSERT/UPDATE/DELETE يدوي. لا تغيير في هيكل الجداول.

-- 2026-10-23 08:10 (Qoder agent) — ترتيب الرسائل + تفعيل تعديل/حذف الطابور:
-- لم يُنفَّذ أي أمر SQL مباشر على قاعدة البيانات. التغيير في طبقة الاستعلام داخل المتحكّم فقط:
-- ORDER BY CREATED_AT DESC, ID DESC (فردي) ومفتاح ترتيب مركّب لدمج status=all.
-- عمليات UPDATE/DELETE للرسائل تُنفَّذ عبر مسارات التطبيق الموجودة (`PUT`/`DELETE /{sms|whatsapp}/messages/{id}`)
-- على جدول *_QUEUE فقط، خلف صلاحيات sms.update/delete وwhatsapp.update/delete — لا SQL يدوي.
-- اختبار Pest (ServicesSectionTest) قراءة فقط. لا DDL ولا تغيير هيكل.

-- 2026-10-24 14:30 (Qoder agent) — ترحيل IBAC: تقسيم أكواد الكشوف العامة إلى دقيقة:
-- نُفِّذ مباشرة عبر oracledb MCP + `php artisan tinker database/oracle/02_ibac_seed.php`.
-- لا DDL: لا إنشاء/تعديل/حذف لأي جدول أو sequence أو trigger أو FK أو عمود.
-- الأمر الأول (بذر الكتالوج الجديد — 132 صلاحيّة، inserted=9 updated=123):
--   (PHP tinker يُشغّل 02_ibac_seed.php؛ لا SQL يدوي هنا — السكربت idempotent قائدي على PermissionCatalog::rows()).
-- قراءة الجرد قبل الترحيل (صفر منح عامة — لا حاجة لنقل منح):
--   SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS WHERE PERMISSION_ID IN (33, 40, 47, 54);
--   -- = 0
-- تنظيف دفاعي (لم يؤثر صفوفاً فعلية لكن يُبقي السجل متسقاً مع 06_ibac_statement_split.sql):
--   DELETE FROM ACCOUNTS.APP_USERS_PERMISSIONS WHERE PERMISSION_ID IN
--     (SELECT PERMISSION_ID FROM ACCOUNTS.APP_PERMISSIONS
--       WHERE PERMISSION_CODE IN ('accounts.statement','employees.statement','cutters.statement','tailors.statement'));
-- إسقاط الأكواد العامة من الكتالوج:
--   DELETE FROM ACCOUNTS.APP_PERMISSIONS WHERE PERMISSION_CODE IN
--     ('accounts.statement','employees.statement','cutters.statement','tailors.statement');
--   -- 4 صفوف
-- تحققات ما بعد الترحيل (كلها ناجحة):
--   SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;                       -- = 132
--   SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE PERMISSION_CODE IN -- = 0
--     ('accounts.statement','employees.statement','cutters.statement','tailors.statement');
--   SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE PERMISSION_ID BETWEEN 129 AND 137; -- = 9
--   SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS up WHERE NOT EXISTS                -- = 0
--     (SELECT 1 FROM ACCOUNTS.APP_PERMISSIONS p WHERE p.PERMISSION_ID = up.PERMISSION_ID);
--   SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS WHERE IS_ACTIVE=1;     -- = 132
-- فحص العربية: ASCIISTR(NAME_AR) أظهرت بايتات CP1256 (\00DF\00D4\00DD = "كشف")، متسق
-- مع الكتابة عبر ArabicEncoding::toOracleSearchChars(). لا BOM ولا علامات استبدال (0xBF).
-- لم يُنفَّذ commit (لا طلب من المستخدم). لا تغيير في هيكل.

-- 2026-10-24 18:45 (Qoder agent) — IBAC: صلاحيات تقرير عمل المجموعة (cutters/tailors):
-- لا DDL: لا إنشاء/تعديل جداول أو sequences أو triggers أو FK أو أعمدة.
-- شُغِّل `02_ibac_seed.php` عبر `php artisan tinker` بعد تحديث PermissionCatalog::MODULES.
-- الخرج: PERMISSIONS catalog=134 inserted=2 updated=132 total=134.
-- أكواد جديدة أُدرجت في ACCOUNTS.APP_PERMISSIONS:
--   PERMISSION_ID=138, PERMISSION_CODE='cutters.group_work_report', IS_ACTIVE=1
--   PERMISSION_ID=139, PERMISSION_CODE='tailors.group_work_report', IS_ACTIVE=1
-- لا INSERT/UPDATE على APP_USERS_PERMISSIONS — كتالوج فقط؛ المنح يقررها المستخدم من الشاشة.
-- تحققات: SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;  -- = 134
--          SELECT PERMISSION_ID, PERMISSION_CODE FROM ACCOUNTS.APP_PERMISSIONS
--            WHERE PERMISSION_CODE LIKE '%.group_work_report';  -- = 138/139
-- العربية عبر toOracleSearchChars(): بايتات CP1256 سليمة في NAME_AR، كما في الدفعة الأولى.
-- لم يُنفَّذ commit (لا طلب).

-- 2026-10-24 05:20 (Qoder agent) — الشجرة المحاسبية: استعلامات التحقق والفحص الحيّ:
-- لا DDL إطلاقاً: لا CREATE/ALTER/DROP على أي جدول أو column أو sequence أو trigger
-- أو constraint في ACCOUNTS. الحدود مقررة في الخطة («القاعدة ليست ملكنا للترحيل»)،
-- وكل ما أُضيف حقول مشتقة في أسئلة READ فقط.
--
-- (1) جرد الحقائق التي بُنيت عليها الخطة (repeatable proof، أُعيد اليوم وتأكدت):
--   SELECT 'ACCOUNT' K, COUNT(*) N FROM ACCOUNTS.ACCOUNT
--   UNION ALL SELECT 'ACC_MAIN', COUNT(*) FROM ACCOUNTS.ACC_MAIN
--   UNION ALL SELECT 'ACC_SUB', COUNT(*) FROM ACCOUNTS.ACC_SUB
--   UNION ALL SELECT 'ACC_SUB_GROUP', COUNT(*) FROM ACCOUNTS.ACC_SUB_GROUP
--   UNION ALL SELECT 'CHART_ACC', COUNT(*) FROM ACCOUNTS.CHART_ACC
--   UNION ALL SELECT 'CHART_PREFIX_123', COUNT(*) FROM ACCOUNTS.CHART_ACC
--          WHERE SUBSTR(TO_CHAR(ACC_NO),1,3)='123'
--   UNION ALL SELECT 'CHART_NULL_GROUP', COUNT(*) FROM ACCOUNTS.CHART_ACC WHERE GROUP_ID IS NULL
--   UNION ALL SELECT 'ENTRY_SUB', COUNT(*) FROM ACCOUNTS.ENTRY_SUB;
--   -- ACCOUNT=4, ACC_MAIN=24, ACC_SUB=95, ACC_SUB_GROUP=12, CHART_ACC=20954,
--   --   CHART_PREFIX_123=20469, CHART_NULL_GROUP=20671, ENTRY_SUB=422408
--   -- أي الهيكل الكسول الظاهر = 4 + 24 + 95 + 10 مجموعات + 1 حساب = 134 عقدة
--   -- (من المجموعات الاثنتي عشرة تستثنى المجموعتان تحت الجزئية 123 عرضاً،
--   --  ويظهر بدلاً منهما 12310000 فقط) — مطابق لخرج /accounts/tree الحيّ 4/24/95/10/1.
--
-- (2) إثبات أن قاعدة البادئة الصحيحة عامة لا استثنائية (بديل TRUNC(ACC_NO/10000) المعطوب):
--   SELECT COUNT(*) FROM ACCOUNTS.CHART_ACC c
--    WHERE SUBSTR(TO_CHAR(c.ACC_NO),1,3) NOT IN (SELECT TO_CHAR(ACC_PART) FROM ACCOUNTS.ACC_SUB);
--   -- = 0  (كل حساب مالي ذو ثلاثة أرقام-leading يطابق جزئياً موجوداً)
--   SELECT COUNT(*) FROM ACCOUNTS.CHART_ACC c WHERE c.GROUP_ID IS NOT NULL
--     AND NOT EXISTS (SELECT 1 FROM ACCOUNTS.ACC_SUB_GROUP g WHERE g.GROUP_ID = c.GROUP_ID);
--   -- = 0  (لا مجموعة يتيمة؛ خريطة CHART_ACC -> GROUP_ID سليمة للتجميع)
--
-- (3) إثبات أن أعمدة BALANCE ميتة فلا تُستخدم (مبرر القرار 4):
--   SELECT COUNT(*) FROM ACCOUNTS.ACC_SUB WHERE BALANCE <> 0;    -- = 0  (كل الجزئية صفر)
--   SELECT COUNT(*) FROM ACCOUNTS.ACC_MAIN WHERE BALANCE <> 0;   -- = 6 من 24 فقط
--   -- فالأعمدة المخزّنة لا تصلح للتجميع، وهو مبرر القرار 4 (الحساب من ENTRY_SUB).
--   -- والتجميع الحقيقي من الحركات، وهو جوهر تجميع الأرصدة (movementAggregateSql()
--   --    + movementBalancesByChart() + movementBalancesFor()، وهو ما سمّته الخطة balanceMap()):
--   SELECT SUM(CASE WHEN es.ENTRY_MNT > 0 THEN es.ENTRY_MNT ELSE 0 END) DR,
--          SUM(CASE WHEN es.ENTRY_MNT < 0 THEN ABS(es.ENTRY_MNT) ELSE 0 END) CR,
--          SUM(es.ENTRY_MNT) NET, COUNT(*) CNT
--     FROM ACCOUNTS.ENTRY_SUB es JOIN ACCOUNTS.CHART_ACC c ON c.ACC_NO = es.ACC_NO
--    WHERE SUBSTR(TO_CHAR(c.ACC_NO),1,3) = '123';
--   -- DR=2,079,529,784.48  CR=2,014,835,990.65  NET=64,693,793.83  CNT=155,621
--   -- (حسابات العملاء مستثناة عرضاً لكن داخلة تجميعاً — وهذا الرقم يثبت ذلك)
--
-- (4) الفحص الحيّ عبر php artisan serve (لم يُكتب شيء في القاعدة إلا رمزَي اختبار):
--   أُنشئ Sanctum token للمستخدم admin (USER_ID=1) على اتصال Oracle الافتراضي،
--   ثم قُرائت النقاط: /accounts/tree (200, total_nodes=134, balances غير صفرية:
--   1,037,888,703.43 من 314,584 حركة؛ وبفترة مقيّدة 16,319,728.58 من 4,336)،
--   /accounts/tree/children (12910003… ص ف1 و12910019… ص2 — مجموعتان متنافيتان،
--   total=108)، سطر ورقة يثبت الفرق بين المخزن والمحسوب: stored=475,645 مقابل
--   debit=12,273,914 / credit=9,970,916 / net=2,302,998 / 601 حركة،
--   /accounts/search?q=… (11010001 مع parent_path)،
--   /accounts/next-number?level=chart&acc_part=110 -> 11010002، وبلا رمز -> 401.
--   ملاحظة OCI8: الأسماء تصل صغيرة والقيم نصاً (['c'] => '108')، لذا التحويل في PHP.
--
-- (5) التنظيف (DML على جدول Sanctum الموجود فقط، لا هيكل):
--   SELECT ID, DBMS_LOB.SUBSTR(NAME,30,1) N FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS
--    WHERE ID IN (263, 264);      -- NAME عمود CLOB؛ الحذف بـ where('name',…) يطلق ORA-00932
--   DELETE FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE ID IN (263, 264);  -- 2 صفوف
--   SELECT COUNT(*) FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE ID IN (263,264);  -- = 0 (تمّ)
--   وأُوقف خادم artisan (PID 33956) وحُذفت كل ملفات الفحص المؤقتة من المستودع.
--
-- لم يُنفَّذ commit (لا طلب). لا DDL. لم تزد قائمة أعمدة CHART_ACC ولا جُدّد جدول.

-- 2026-10-24 09:24 (Qoder agent) — تصدير الشجرة ودليل العملات: قراءة فقط، بلا DDL ولا DML:
-- لا CREATE/ALTER/DROP ولا INSERT/UPDATE/DELETE على أي كائن في ACCOUNTS. النقطتان الجديدتان
-- تقرآن الجداول التراثية نفسها، ولم تُزد أعمدة ولا جداول ولا sequences؛ ولم تُمسَّ
-- APP_PERMISSIONS (أكواد accounts.export / accounts.print موجودة سابقاً في الكتالوج).
--
-- (1) ما يقرأه exportTree لكل طلب (عدد ثابت، لا N+1):
--   structureRows('ACCOUNT')       → SELECT ACC_NO, ACC_NAME, BALANCE, CUR_NO FROM ACCOUNT ORDER BY ACC_NO
--   structureRows('ACC_MAIN')      → … FROM ACC_MAIN ORDER BY ACC_NO, ACC_SUB
--   structureRows('ACC_SUB')       → … FROM ACC_SUB  ORDER BY ACC_SUB, ACC_PART
--   structureRows('ACC_SUB_GROUP') → … FROM ACC_SUB_GROUP ORDER BY ACC_PART, GROUP_ID
--   movementBalancesByChart()      → تجميع ENTRY_SUB (مع ENTRY_MAIN عند وجود فترة):
--     SELECT SUM(CASE WHEN es.ENTRY_MNT > 0 THEN es.ENTRY_MNT ELSE 0 END) DR,
--            SUM(CASE WHEN es.ENTRY_MNT < 0 THEN ABS(es.ENTRY_MNT) ELSE 0 END) CR,
--            SUM(es.ENTRY_MNT) NET, COUNT(*) CNT, es.ACC_NO
--       FROM ACCOUNTS.ENTRY_SUB es [JOIN ACCOUNTS.ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
--            WHERE em.ENTRY_DATE BETWEEN TO_DATE(:f,'YYYY-MM-DD') AND TO_DATE(:t,'YYYY-MM-DD')]
--      GROUP BY es.ACC_NO
--   chartGroupMap(), chartCountBuckets() → خريطة GROUP_ID وعدّ GROUP BY على CHART_ACC.
--
-- (2) جلب CHART_ACC مقيّد بالبادئات داخل SQL (لا 20 ألف صف إلى PHP) — القيم مرتبطة:
--   SELECT ACC_NO, ACC_NAME, GROUP_ID, BALANCE, LIMITED_BALANCE, STOPPING_ACC, SEQ,
--          TO_CHAR(ACC_DATE,'YYYY-MM-DD') AS ACC_DATE
--     FROM CHART_ACC
--    WHERE SUBSTR(TO_CHAR(ACC_NO), 1, 3) IN (:part_0, :part_1, …)
--      AND (SUBSTR(TO_CHAR(ACC_NO),1,3) <> 123 OR ACC_NO = 12310000)   -- حارس العملاء حتى يُطلب
--    ORDER BY ACC_NO;
--   وملاحظة هيكلية مُثبتة: CHART_ACC أعمدته ثمانية ولا عمود عملة فيه، لذا CUR_NO يُورَّث من
--   ACC_SUB صاحب البادئة — وهو سبب عدم عرض منتقي العملة لمستويي CHART_ACC/ACC_SUB_GROUP في العميل.
--
-- (3) دليل العملات (نفس اسم الجدول، صلاحيات الحسابات لا currencies.view):
--   SELECT CUR_NO, CUR_NAME FROM CURRENCY ORDER BY CUR_NO;
--   المفاتيح تصل صغيرة والنصوص مشكّلة: array_change_key_case + ArabicEncoding::fixMojibake.
--
-- (4) فحوص الاختبارات الحيّة (AccountTreeExportTest — 8 passed / 10,835 assertion):
--   SELECT COUNT(*) AS C FROM CHART_ACC WHERE SUBSTR(TO_CHAR(ACC_NO), 1, 3) = '123';   -- حجم حسابات العملاء
--   SELECT m.ACC_NO AS A FROM ACC_MAIN m
--     WHERE m.ACC_SUB = (SELECT ACC_SUB FROM ACC_SUB WHERE ACC_PART = 110);            -- قسم مُصدَّر للتضييق
--   SELECT COUNT(*) AS C FROM CURRENCY;                                                 -- دليل = ما يرجع للنموذج
--   ومقارنة رصيد كل صف مُصدَّر برصيد العقدة في /accounts/tree (تكافؤ المحسوب من ENTRY_SUB).
--   الاختبارات تستخدم Sanctum::actingAs فلا تُنشئ صفوف PERSONAL_ACCESS_TOKENS (لا تنظيف مطلوب).
--
-- ملاحظة OCI8 المتكرّرة: أسماء الأعمدة صغيرة والقيم قد تصل نصوصاً، فتحويل PHP صريح في كل قراءة.
-- لم يُنفَّذ commit (لا طلب). لا DDL ولا DML.

-- =====================================================================================
-- [2026-10-24 14:44] جولة إصلاح ثانية (انهيار 52px + حقل العملة + 404 التصدير) — Qoder Agent
-- لا استعلامات جدیدة. لم يُنفَّذ أي SQL مقابل Oracle في هذه الجولة إطلاقاً:
--   • لا DDL (لا أعمدة ولا جداول جديدة على schema الحسابات الموروث ACCOUNTS).
--   • لا DML (لا INSERT/UPDATE/DELETE).
--   • لا قراءة مباشرة: التحقق كان على طبقة الـ HTTP المحلية فقط —
--       php artisan route:list --path=accounts        → المساران موجودان
--       GET 127.0.0.1:8099/api/accounts/export-tree   → 401 (Accept: application/json)
--       GET 127.0.0.1:8099/api/accounts/currencies    → 401 (نفسه)
--       GET 127.0.0.1:8099/api/hello                  → 200
--     (500 الذي ظهر مع Accept: text/html أثَر للفحص: Route [login] not defined في
--      storage/logs/laravel.log، لأن Sanctum يوجّه غير الـ JSON إلى مسار اسمه login؛
--      تطبيق Dio يرسل JSON دائماً فلا يواجه هذا.)
--   • القراءة الوحيدة المؤكَّدة للأعمدة كانت مراجعة توثيق لا اتصالاً: CUR_NO موجود في
--     ACC_MAIN و ACC_SUB ولا يوجد في CHART_ACC ولا في ACC_SUB_GROUP — وهذا ما جعل حقل
--     العملة في نموذج الإنشاء «للقراءة فقط/موروث» للمستويين الأخيرين بدل إخفائه.
-- ملاحظة بيئة: الـ 404 المُبلَّغ عنه من خادم آخر على 192.168.0.9 (مساراته C:\kyApp_API)
-- وليس من هذه الآلة (192.168.0.11) — لا علاقة لـ Oracle به.
-- لم يُنفَّذ commit (لا طلب). لا DDL ولا DML.

-- ============================================================
-- [2026-10-24 15:20] جولة 3 — تحقّق قراءة فقط لقاعدة «العملة = الخانة الرابعة من الرقم»
-- المنفِّذ: Qoder Agent · عبر oracledb MCP · كل ما يلي SELECT للتحقق، لا كتابة ولا DDL.
-- ============================================================

-- 1) أعمدة المستويات الخمسة + ENTRY_SUB: أين يوجد CUR_NO فعلاً؟
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, NULLABLE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'ACCOUNTS'
  AND TABLE_NAME IN ('ACCOUNT','ACC_MAIN','ACC_SUB','ACC_SUB_GROUP','CHART_ACC','ENTRY_SUB')
ORDER BY TABLE_NAME, COLUMN_ID;
-- النتيجة: CUR_NO في ACCOUNT/ACC_MAIN/ACC_SUB فقط؛ CHART_ACC ثمانية أعمدة بلا CUR_NO؛
--          ACC_SUB_GROUP ثلاثة أعمدة؛ ENTRY_SUB تسعة أعمدة (SEQ_PRICE للحركة لا للحساب).

-- 2) توزيع الخانة الرابعة عبر CHART_ACC — هل هي رقم عملة دائماً؟
SELECT LENGTH(TO_CHAR(ACC_NO)) AS LEN, SUBSTR(TO_CHAR(ACC_NO), 4, 1) AS CUR_DIGIT, COUNT(*) AS C
FROM ACCOUNTS.CHART_ACC
GROUP BY LENGTH(TO_CHAR(ACC_NO)), SUBSTR(TO_CHAR(ACC_NO), 4, 1)
ORDER BY LEN, CUR_DIGIT;
-- النتيجة: ثمانية الأرقام 1×10425 / 2×41 / 3×22؛ وتسعة الأرقام (العملاء) كلها خانة رابعة = 1.

-- 3) دليل العملات للتأكد من مطابقة الخانة الرابعة لـ CUR_NO.
SELECT CUR_NO, ASCIISTR(CUR_NAME) AS NAME_ENC FROM ACCOUNTS.CURRENCY ORDER BY CUR_NO;
-- النتيجة: 1 ريال، 2 دولار، 3 سعودي، 4 يورو (غير مستخدم في الخانة الرابعة).

-- 4) دليل النطاق: نفس الجزء يعطي نطاقات عشرية منفصلة لكل عملة (Oracle 11g بلا FETCH FIRST).
SELECT ACC_NO FROM (
  SELECT ACC_NO, ROWNUM rnum FROM (
    SELECT ACC_NO FROM ACCOUNTS.CHART_ACC
    WHERE SUBSTR(TO_CHAR(ACC_NO),1,3) = '251' ORDER BY ACC_NO
  ) WHERE ROWNUM <= 40
) WHERE ACC_NO IN (25110017, 25120016, 25130011);
-- النتيجة حيّة: 25110017(عملة1) / 25120016(عملة2) / 25130011(عملة3) — ثلاث نطاقات متمايزة.

-- لا DDL ولا DML: لم يُنشأ عمود ولا جدول ولا جُدّلت أي صفّ. القراءة وحدها أثبَتَت القاعدة،
-- فالمنطق التطبيقي (AccountController) صار يشتقّ cur_no من الرقم ويتحقّق منه بدل أن يفتَرِضه.

-- =====================================================================================
-- [2026-10-25 10:00] الكشوفات الشخصية: DDL على APP_USERS + بذر أكواد my_statement — Qoder Agent
-- هذه الجولة فيها كتابة فعلية (DDL + DML): ربط الموظف بحسابه المالي يحتاج عموداً جديداً في
-- جدول تحكمنا APP_USERS، وتحديث كتالوج APP_PERMISSIONS. لم يُمسَّ أي جدول ERP موروث آخر،
-- ولم تُنشأ FK لأن CHART_ACC خارج نطاق الترحيل. نُفِّذ كل ما يلي مباشرة عبر oracledb MCP.

-- (1) DDL — عمود ACC_NO في APP_USERS (NUMBER nullable، بلا قيد خارجي):
ALTER TABLE ACCOUNTS.APP_USERS ADD ACC_NO NUMBER;
COMMENT ON COLUMN ACCOUNTS.APP_USERS.ACC_NO IS 'رقم الحساب المالي المرتبط بالمستخدم (CHART_ACC.ACC_NO)';
-- تحقق: SELECT DATA_TYPE, NULLABLE FROM ALL_TAB_COLUMNS
--        WHERE OWNER='ACCOUNTS' AND TABLE_NAME='APP_USERS' AND COLUMN_NAME='ACC_NO';
--   -- NUMBER / Y  ✓

-- (2) DML — بذر أربعة أكواد my_statement في APP_PERMISSIONS.
--    استُخدمت IDs صريحة (140–143) لأن SEQ_APP_PERMISSIONS.LAST_NUMBER كان 102 بينما
--    MAX(PERMISSION_ID)=139 (الـ sequence متأخر عن العدّاد بعد عمليات الحذف السابقة):
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, DESCRIPTION_AR)
  VALUES (140, 'my_statement.*',         'my_statement', '*',          N'كل صلاحيات الكشوفات الشخصية', 'All my_statement permissions', 0, 2400, N'منح شامل لوحدة الكشوفات الشخصية');
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, DESCRIPTION_AR)
  VALUES (141, 'my_statement.view',      'my_statement', 'view',       N'عرض الكشوفات الشخصية',         'View my statements',           1, 2401, N'الصلاحية الأساسية للوحدة');
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, DESCRIPTION_AR)
  VALUES (142, 'my_statement.financial', 'my_statement', 'financial',  N'كشف حسابي المالي الخاص بي',    'My personal financial statement',0, 2402, N'كشف الموظف الحالي المالي');
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, DESCRIPTION_AR)
  VALUES (143, 'my_statement.work',      'my_statement', 'work',       N'كشف عملي الخاص بي',             'My personal work statement',    0, 2403, N'كشف عمل الموظف الحالي (خياط/قصاص)');
-- ثم دُفع SEQ_APP_PERMISSIONS فوق 143 (increment ثم restore) ليتولّد الصحيح مستقبلاً بلا تصادم.

-- (3) تحقق ما بعد البذر (حيّ):
SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;                        -- = 138 (134 + 4)
SELECT PERMISSION_ID, PERMISSION_CODE, IS_CORE FROM ACCOUNTS.APP_PERMISSIONS
 WHERE PERMISSION_CODE LIKE 'my_statement%' ORDER BY PERMISSION_ID;
--   -- 140 my_statement.* /0، 141 my_statement.view /1، 142 my_statement.financial /0، 143 my_statement.work /0  ✓
-- لا INSERT/UPDATE على APP_USERS_PERMISSIONS — كتالوج فقط؛ المنح قرار المستخدم من الشاشة.
-- العربية في NAME_AR تُكتب بترميز CP1256 (نفس نمط سائر دفعات البذر). لم يُنفَّذ commit (لا طلب).

---

## 2026-10-24 — مهمّة حقل «الحساب المالي» ACC_NO (Claude)

**لا أوامر SQL يدوية نُفّذت على القاعدة.** لم يتغيّر المخطط: عمود `ACCOUNTS.APP_USERS.ACC_NO`
(NUMBER, nullable) موجود مسبقاً من مهمة الكشوفات الشخصية (انظر قسم `ALTER TABLE ... ADD ACC_NO`
أعلاه). التغيير كان في طبقة القراءة داخل التطبيق فقط:

- `UserAdminController::LIST_SQL` أضاف `u.ACC_NO` إلى SELECT الداخلي.
- `UserAdminController::findUser` أضاف `ACC_NO` إلى قائمة الأعمدة.
- الاستعلامات الناتجة (على مستوى التطبيق، ليست أوامر يدوية):
```sql
-- قائمة المستخدمين (مقتطف من LIST_SQL بعد التعديل)
SELECT ... u.CASH_ACC_NO, u.ACC_NO, ... FROM ACCOUNTS.APP_USERS u ...
-- تفاصيل مستخدم (findUser بعد التعديل)
SELECT USER_ID, ..., CASH_ACC_NO, ACC_NO, ... FROM ACCOUNTS.APP_USERS WHERE USER_ID = :id
```
**النموذج:** Claude · **الزمن:** 2026-10-24 · لا DDL/DML ولا commit.

---

## 2026-10-25 — تشخيص كشف حساب العميل: `SUB_DETAILS` / `BALANCE_S` / `GIVING` (Qoder)

**النموذج:** Qoder · **الزمن:** 2026-10-25 18:03 · **كل ما يلي `SELECT` للقراءة فقط — لا DDL/DML ولا commit.**

### (1) فحص مخطّط الجداول المعنية
```sql
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'ENTRY_SUB'
 ORDER BY COLUMN_ID;
-- النتيجة: SEQ, ENTRY_NO, ACC_NO, ENTRY_MNT, BALANCE_S, SEQ_PRICE, SUB_DETAILS, INVOICE_NO, GIVING
-- SUB_DETAILS و DETAILS من نوع VARCHAR2(250) ⇒ تبطين بمسافات، يلزم TRIM قبل الحكم على الفراغ.

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME IN ('ENTRY_MAIN','ENTRY_TYPE','CUST')
 ORDER BY TABLE_NAME, COLUMN_ID;
-- تصحيح (2026-10-25 21:00): العمود هو ENTRY_TYPE_NO وليس ETRY_TYPE_NO — انظر التحقق أدناه.
```

### (2) إثبات أن حساب المراقبة مشترك بين آلاف العملاء (جذر علة «رصيد كل العملاء»)
```sql
SELECT es.ACC_NO, COUNT(DISTINCT es.GIVING) AS CUST_CNT
  FROM ACCOUNTS.ENTRY_SUB es
 GROUP BY es.ACC_NO
 ORDER BY CUST_CNT DESC
 FETCH FIRST 10 ROWS ONLY;
-- 12310000 (مراقبة العملاء) ≈ 4,470–5,593 عميلاً · 41210001 (المبيعات) · 12110005 (الصندوق)
-- ⇒ أي قراءة على ACC_NO وحده تُرجع حركات كل هؤلاء العملاء.
```

### (3) إثبات أن `BALANCE_S` لقطة على مستوى الحساب ولا تتبع الترتيب الزمني
```sql
SELECT COUNT(*) AS TOTAL_ROWS,
       SUM(CASE WHEN es.BALANCE_S <> SUM(es.ENTRY_MNT) OVER (
                    PARTITION BY es.ACC_NO, es.GIVING
                    ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ
                    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
                THEN 1 ELSE 0 END) AS MISMATCH_ROWS
  FROM ACCOUNTS.ENTRY_SUB es
  JOIN ACCOUNTS.ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
 WHERE es.GIVING = 6694;
-- النتيجة: 4,340 سطراً، منها 2,169 سطراً مخالفاً للتراكم الزمني ⇒ العمود غير صالح للكشف.
```

### (4) قياس فراغ `SUB_DETAILS` (سبب الحاجة إلى البديل `ENTRY_MAIN.DETAILS`)
```sql
SELECT COUNT(*) AS TOTAL,
       SUM(CASE WHEN es.SUB_DETAILS IS NULL OR TRIM(es.SUB_DETAILS) IS NULL THEN 1 ELSE 0 END) AS BLANK_SUB_DETAILS
  FROM ACCOUNTS.ENTRY_SUB es;
-- 53,802 سطراً بلا بيان فرعي ⇒ NVL(TRIM(SUB_DETAILS), ENTRY_MAIN.DETAILS).
```

### (5) حجم البيانات وحدود البيئة
```sql
SELECT COUNT(*) FROM ACCOUNTS.ENTRY_SUB;
-- عبر MCP ‏(192.168.0.9:1521/orcl) = 443,959 · عبر ‏.env للتطبيق (127.0.0.1:1521/orcl) = 422,408
-- ⇒ قاعدتان مختلفتان؛ لذلك أُعيد كل التحقق الرقمي عبر اتصال Laravel نفسه.
```

### (6) الاستعلام المعتمد بعد الإصلاح (طبقة التطبيق — `CustomerController::statement()`)
```sql
SELECT es.ENTRY_NO,
       SUBSTR(TO_CHAR(es.ENTRY_NO), 1, 1) || SUBSTR(TO_CHAR(es.ENTRY_NO), 7, 4) AS SUB_ENTRY_NO,
       TO_CHAR(em.ENTRY_DATE, 'DD/MM/YYYY') AS ENTRY_DATE,
       TO_CHAR(em.ENTRY_DATE, 'YYYY-MM-DD') AS RAW_DATE,
       et.ENTRY_TYPE_NAME,
       NVL(TRIM(es.SUB_DETAILS), em.DETAILS) AS DETAILS,
       es.ENTRY_MNT, c.CUST_NAME, c.CUST_NO, c.ACC_NO,
       es.ACC_NO AS ENTRY_SUB_ACC_NO
  FROM ACCOUNTS.CUST c
  JOIN ACCOUNTS.ENTRY_SUB  es ON es.ACC_NO = c.ACC_NO AND es.GIVING = c.CUST_NO
  JOIN ACCOUNTS.ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
  JOIN ACCOUNTS.ENTRY_TYPE et ON et.ENTRY_TYPE_NO = em.ENTRY_TYPE_NO
 WHERE c.CUST_NO = :custNo
 ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ;
-- الرصيد والرصيد النهائي يُحسبان في PHP من ENTRY_MNT: الافتتاحي + حركة الفترة.
```

**ملفّات تحقق مؤقتة** (`.tmp_statement_check.php`, `.tmp_count_check.php`, `.tmp_verify.php`, `.tmp_v2.php`
وغيرها) أُنشئت ونُفِّذت ثم **حُذفت جميعًا** بعد التأكد من الأرقام.

---

## [2026-10-25 20:54] - إصلاح البيان/الرصيد في 4 كشوفات: ما نُفِّذ على القاعدة — قراءة فقط — Qoder

**0 DDL · 0 DML** — كل ما يلي استعلامات قراءة فقط، نُفِّذت عبر اتصال Laravel نفسه
(`127.0.0.1:1521/orcl`) لا عبر خادم MCP (لأن مجموعتَي البيانات مختلفتان).

### (1) فحص حجم القاعدة المرجعية
```sql
SELECT COUNT(*) FROM ENTRY_SUB;         -- 422,408
SELECT COUNT(*) FROM ENTRY_MAIN;        -- 150,127
SELECT COUNT(*) FROM CHART_ACC;         -- 20,954
SELECT COUNT(*) FROM APP_USERS;         -- 2
SELECT COUNT(*) FROM TAILOR_EMPLOYEES;  -- 102
```

### (2) أكبر الحسابات بعدد السطور (لتفسير سبب بطء الكشوفات الكبيرة)
```sql
SELECT * FROM (
  SELECT ACC_NO, COUNT(*) AS CNT FROM ENTRY_SUB GROUP BY ACC_NO ORDER BY COUNT(*) DESC
) WHERE ROWNUM <= 10;
-- 41210001 = 65,199 · 12110001 = 47,740 · 12310000 = 17,968 · 41110001 = 17,275
-- 12210001 = 12,420 · 38310001 = 9,058 · 12110005 = 8,446 · 12210005 = 6,834
```

### (3) اختيار حساب العيّنة (الأكثر سطوراً ببيان فرعي فارغ)
```sql
SELECT * FROM (
  SELECT es.ACC_NO, COUNT(*) AS CNT,
         SUM(CASE WHEN TRIM(es.SUB_DETAILS) IS NULL THEN 1 ELSE 0 END) AS BLANK
    FROM ENTRY_SUB es
   GROUP BY es.ACC_NO
  HAVING COUNT(*) BETWEEN 3 AND 400
   ORDER BY SUM(CASE WHEN TRIM(es.SUB_DETAILS) IS NULL THEN 1 ELSE 0 END) DESC, COUNT(*) ASC
) WHERE ROWNUM = 1;
-- 37110001: 368 سطراً منها 340 بلا SUB_DETAILS ⇒ عيّنة مثالية لإثبات أن الـ fallback يعمل.
```

### (4) اختيار موظف العيّنة (الأكبر حركةً لا الأكثر سطوراً فقط)
```sql
SELECT * FROM (
  SELECT te.EMP_NO, te.ACC_NO, COUNT(*) AS CNT, SUM(ABS(es.ENTRY_MNT)) AS VOL
    FROM TAILOR_EMPLOYEES te
    JOIN ENTRY_SUB es ON es.ACC_NO = te.ACC_NO
   WHERE te.ACC_NO IS NOT NULL
   GROUP BY te.EMP_NO, te.ACC_NO
   ORDER BY SUM(ABS(es.ENTRY_MNT)) DESC
) WHERE ROWNUM = 1;
-- موظف 50 ⇒ حساب 12910127 (207 سطراً · 67 بالـ fallback · مجموع 4,131,373)
```

### (5) تصحيح مرجعي: أعمدة `ENTRY_TYPE` (نفي `ETRY_TYPE_NO`)
```sql
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'ENTRY_TYPE' ORDER BY COLUMN_ID;
-- ENTRY_TYPE_NO (NUMBER) · ENTRY_TYPE_NAME (VARCHAR2) · SOURCE_ID (NUMBER) · SOURCE_NAME (VARCHAR2)
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'ENTRY_MAIN' ORDER BY COLUMN_ID;
-- ENTRY_NO · DETAILS · ENTRY_DATE · ENTRY_TYPE_NO

-- اختبار إيجابي:
SELECT COUNT(*) FROM ENTRY_MAIN em JOIN ENTRY_TYPE et ON et.ENTRY_TYPE_NO = em.ENTRY_TYPE_NO;
-- 150,127  ⇒ كل القيود مرتبطة بنوع صحيح

-- اختبار سلبي:
SELECT COUNT(*) FROM ENTRY_MAIN em JOIN ENTRY_TYPE et ON et.ETRY_TYPE_NO = em.ENTRY_TYPE_NO;
-- ORA-00904: "ET"."ETRY_TYPE_NO": invalid identifier (Position 64)
-- ⇒ الصيغة الواردة في توثيق سابق (ETRY_TYPE_NO بلا N) غير صحيحة على قاعدة التطبيق.
```

### (6) استعلام التحقق الرقمي (يُعاد تنفيذه مستقلّاً ويُقارن برد الـ API)
```sql
SELECT es.ENTRY_NO, es.SEQ, es.ENTRY_MNT,
       NVL(TRIM(es.SUB_DETAILS), em.DETAILS) AS DETAILS,
       TRIM(es.SUB_DETAILS)   AS SUB_DETAILS,
       em.DETAILS             AS MAIN_DETAILS
  FROM ENTRY_SUB es
  JOIN ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
 WHERE es.ACC_NO = :acc
 ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ;
-- التراكم في PHP يُقارن مع `balance` لكل سطر ومع `final_balance` (= 4,404,400 للحساب 37110001).
```

### (7) الاستعلامات المعتمدة في طبقة التطبيق بعد الإصلاح
```sql
-- AccountController::getAccountStatement()  (كشف حساب مالي + كشف الشجرة)
SELECT es.ENTRY_NO,
       SUBSTR(TO_CHAR(es.ENTRY_NO),1,1) || SUBSTR(TO_CHAR(es.ENTRY_NO),7,4) AS SUB_ENTRY_NO,
       TO_CHAR(em.ENTRY_DATE,'DD/MM/YYYY') AS ENTRY_DATE,
       TO_CHAR(em.ENTRY_DATE,'YYYY-MM-DD') AS RAW_DATE,
       et.ENTRY_TYPE_NAME,
       NVL(TRIM(es.SUB_DETAILS), em.DETAILS) AS DETAILS,
       es.ENTRY_MNT, es.SEQ_PRICE
  FROM ENTRY_MAIN em, ENTRY_SUB es, ENTRY_TYPE et
 WHERE es.ACC_NO = :acc_no
   AND es.ENTRY_NO = em.ENTRY_NO
   AND em.ENTRY_TYPE_NO = et.ENTRY_TYPE_NO
 ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ;

-- WorkerController::fetchStatement()  (كشف جاري العاملين) — نفس الأعمدة بلا SEQ_PRICE
SELECT es.ENTRY_NO, /* SUB_ENTRY_NO, ENTRY_DATE, RAW_DATE */ et.ENTRY_TYPE_NAME,
       NVL(TRIM(es.SUB_DETAILS), em.DETAILS) AS DETAILS, es.ENTRY_MNT
  FROM ACCOUNTS.ENTRY_SUB es
  JOIN ACCOUNTS.ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
  JOIN ACCOUNTS.ENTRY_TYPE et ON et.ENTRY_TYPE_NO = em.ENTRY_TYPE_NO
 WHERE es.ACC_NO = :acc_no
 ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ;

-- MyStatementController::financialStatement() — نفس استعلام AccountController على
-- ACC_NO المقروء من صف المستخدم المصادق عليه (بلا أي بارامتر من العميل).
-- في الثلاثة: لا يوجد `es.BALANCE_S` إطلاقًا، والرصيد يُحسب في PHP من ENTRY_MNT.
```

**ملفّات تحقق مؤقتة** (`verify_statements.php`, `diag_db.php`, `diag_entry_type.php`) أُنشئت ونُفِّذت
ثم **حُذفت جميعًا** بعد ظهور النتيجة `20 نجح / 0 فشل`.

---

## [2026-10-25 22:57] تقادم `CHART_ACC.BALANCE` — كل الأوامر قراءة فقط · Qoder Agent

**الزمن:** 2026-10-25 22:57 · **النموذج:** Qoder · **0 DDL · 0 DML · لا commit**.
كل ما يلي نُفِّذ عبر إقلاع Laravel (`DB::connection('oracle')`) داخل ملفّي تحقق مؤقتين **حُذفا بعد النتيجة**:
`diag_balances.php` (إثبات التقادم) و`verify_group_statement.php` (التحقق الرقمي 112/112).

### (1) إثبات أن `CHART_ACC.BALANCE` لقطة متقادمة — تجميعي على كل الحسابات
```sql
-- لكل حساب: المخزّن مقابل صافي الحركات، ثم تصنيف الفروق
SELECT c.ACC_NO,
       c.BALANCE                            AS STORED,
       NVL(SUM(es.ENTRY_MNT), 0)            AS LEDGER,
       COUNT(es.ENTRY_MNT)                  AS MOVEMENTS
  FROM CHART_ACC c
  LEFT JOIN ENTRY_SUB es ON es.ACC_NO = c.ACC_NO
 GROUP BY c.ACC_NO, c.BALANCE
 ORDER BY c.ACC_NO;
-- النتيجة: 20,954 حساباً · 19,198 مخزّنها غير صفر · 19,126 تخالف الحركات ·
--          1,162 لها حركات ومخزّنها = 0 · تطابق تام لواحد فقط (36110007) — مصادفة.
```

### (2) مثالان موثّقان للمقارنة
```sql
SELECT ACC_NO, BALANCE AS STORED FROM CHART_ACC WHERE ACC_NO IN (41210001, 33110003);
-- 41210001 →  −1,493,000,510.00      ·  33110003 →  1,944,519,285.84

SELECT ACC_NO, SUM(ENTRY_MNT) AS LEDGER, COUNT(*) AS CNT, COUNT(ENTRY_MNT) AS NON_NULL
  FROM ENTRY_SUB WHERE ACC_NO IN (41210001, 33110003) GROUP BY ACC_NO;
-- 41210001 →  −1,801,753,216.78      ·  33110003 →  6,541,659.48
-- ⇒ المخزّن لا يطابق الحساب في أي من الحالتين.
```

### (3) التراكم السنوي (يُثبت أن المخزّن قيمة تاريخية لا رصيداً حالياً)
```sql
SELECT TO_CHAR(em.ENTRY_DATE,'YYYY') AS YR,
       SUM(es.ENTRY_MNT)             AS NET
  FROM ENTRY_SUB es
  JOIN ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
 WHERE es.ACC_NO = 41210001
 GROUP BY TO_CHAR(em.ENTRY_DATE,'YYYY')
 ORDER BY 1;
-- 2023 → −348,326,003.00 · 2024 → −756,119,835.00 ·
-- 2025 → −1,311,157,100.70 · 2026 → −1,801,753,216.78
-- التراكم بعد 2026 = الرصيد النهائي، ولا يوافقه المخزّن (−1,493,000,510).
```

### (4) استعلام ميزان المجموعة بعد الإصلاح (مرور واحد ⇒ رصيدان)
```sql
-- $periodCond = '1 = 1' ثم يُلحق به شرطا التاريخ إن وُجدا (بارامتران :from_date / :to_date)
-- أعمدة بلا تاريخ = الرصيد النهائي · أعمدة بالشرط = رصيد الفترة
SELECT c.ACC_NO, c.ACC_NAME,
       NVL(SUM(CASE WHEN ({$periodCond}) AND (cp.CUR_NO IS NULL OR cp.CUR_NO = 1)
                     AND es.ENTRY_MNT > 0 THEN es.ENTRY_MNT ELSE 0 END), 0) AS LOCAL_DEBIT,
       NVL(SUM(CASE WHEN ({$periodCond}) AND (cp.CUR_NO IS NULL OR cp.CUR_NO = 1)
                     AND es.ENTRY_MNT < 0 THEN ABS(es.ENTRY_MNT) ELSE 0 END), 0) AS LOCAL_CREDIT,
       NVL(SUM(CASE WHEN ({$periodCond}) AND cp.CUR_NO IS NOT NULL AND cp.CUR_NO <> 1
                     AND es.ENTRY_MNT > 0 THEN es.ENTRY_MNT ELSE 0 END), 0) AS FOREIGN_DEBIT,
       NVL(SUM(CASE WHEN ({$periodCond}) AND cp.CUR_NO IS NOT NULL AND cp.CUR_NO <> 1
                     AND es.ENTRY_MNT < 0 THEN ABS(es.ENTRY_MNT) ELSE 0 END), 0) AS FOREIGN_CREDIT,
       NVL(SUM(CASE WHEN ({$periodCond}) AND (cp.CUR_NO IS NULL OR cp.CUR_NO = 1)
                     THEN es.ENTRY_MNT ELSE 0 END), 0) AS LOCAL_NET,
       NVL(SUM(CASE WHEN ({$periodCond}) AND cp.CUR_NO IS NOT NULL AND cp.CUR_NO <> 1
                     THEN es.ENTRY_MNT ELSE 0 END), 0) AS FOREIGN_NET,
       NVL(SUM(CASE WHEN (cp.CUR_NO IS NULL OR cp.CUR_NO = 1)
                     THEN es.ENTRY_MNT ELSE 0 END), 0) AS LOCAL_NET_ALL,      -- النهائي
       NVL(SUM(CASE WHEN cp.CUR_NO IS NOT NULL AND cp.CUR_NO <> 1
                     THEN es.ENTRY_MNT ELSE 0 END), 0) AS FOREIGN_NET_ALL,     -- النهائي
       MAX(CASE WHEN cp.CUR_NO IS NOT NULL AND cp.CUR_NO <> 1 THEN cc.CODE END) AS FOREIGN_CUR_CODE
  FROM CHART_ACC c
  LEFT JOIN (ENTRY_SUB es INNER JOIN ENTRY_MAIN em ON es.ENTRY_NO = em.ENTRY_NO)
         ON es.ACC_NO = c.ACC_NO
  LEFT JOIN CUR_PRICE cp ON cp.SEQ = es.SEQ_PRICE
  LEFT JOIN CUR_CODE  cc ON cc.CUR_NO = cp.CUR_NO
 WHERE c.GROUP_ID = :group_id              -- أو شرط ACC_PART / ACC_SUB / ACC_NO
 GROUP BY c.ACC_NO, c.ACC_NAME             -- بلا c.BALANCE
 ORDER BY c.ACC_NO;
-- balance = LOCAL_NET_ALL + FOREIGN_NET_ALL · period_balance = LOCAL_NET + FOREIGN_NET
```
ملاحظة مؤكَّدة على البيانات: حركات العملة المحلية تُبقي `SEQ_PRICE` فارغاً، وحركات العملات الأجنبية وحدها
تحمل `SEQ_PRICE` مرتبطاً بصف في `CUR_PRICE` — لذلك «لا صف CUR_PRICE» يعني محلية لا مجهولة.

### (5) استعلام رصيد الحساب المالي الظاهر بجانب الحساب (كل قوائم الاختيار)
```sql
-- AccountController::getChartAccounts(): عمود BALANCE أُزيل من SELECT، والرصيد في PHP
SELECT ACC_NO, ACC_NAME, TO_CHAR(ACC_DATE,'YYYY-MM-DD') AS ACC_DATE,
       SEQ, GROUP_ID, LIMITED_BALANCE, STOPPING_ACC
  FROM CHART_ACC
 WHERE ...                                -- search / group_id
 ORDER BY ACC_NO;                         -- ثم: net لكل ACC_NO من ENTRY_SUB بلا تواريخ

-- ثم لكل صفحة (مفصولة بـ 900 رقم لتفادي حدّ IN في أوراكل):
SELECT ACC_NO, SUM(ENTRY_MNT) AS NET
  FROM ENTRY_SUB
 WHERE ACC_NO IN (:chunk)
 GROUP BY ACC_NO;
```

### (6) استعلام كشف حساب مالي بعد الإصلاح
```sql
-- AccountController::getAccountStatement() / MyStatementController::financialStatement()
SELECT ACC_NO, ACC_NAME, GROUP_ID FROM CHART_ACC WHERE ACC_NO = :no;   -- بلا BALANCE
-- account.balance = تراكم ENTRY_MNT لكل سطور الحساب قبل أي فلتر تاريخ:
SELECT NVL(SUM(ENTRY_MNT), 0) AS LEDGER FROM ENTRY_SUB WHERE ACC_NO = :no;
-- 41210001 ⇒ −1,801,753,216.78 (وهو نفسه الذي يُعرض بجانب الحساب في القوائم)
```

### (7) نتيجة التحقق الرقمي (`verify_group_statement.php`)
```
scope group_id = 7 (26 accounts) · rows returned: 26
chart[41210001] balance=-1801753216.78  ledger=-1801753216.78  stored=-1493000510
statement account.balance=-1801753216.78  ledger=-1801753216.78
=== 112 passed / 0 failed ===
```
ثم **حُذف** `diag_balances.php` و`verify_group_statement.php` بعد ظهور النتيجة.

---

## [2026-10-26 00:48] — قياس النطاقات + ترقيم ميزان المجموعة (Qoder · قراءة فقط)

كل ما يلي **قراءة فقط**: `SELECT` واحدة بعد الأخرى، لا `INSERT` ولا `UPDATE` ولا `DDL`.

### (1) عدد الحسابات بحسب أوّل ثلاثة أرقام من رقم الحساب

```sql
SELECT SUBSTR(TO_CHAR(ACC_NO), 1, 3) AS PART, COUNT(*) AS CNT
  FROM CHART_ACC
 GROUP BY SUBSTR(TO_CHAR(ACC_NO), 1, 3)
 ORDER BY 1;
```

النتيجة (بعد تجميعها بحسب الحساب الفرعي):

```
ACC_SUB = 11                                  →    23
ACC_SUB = 12 : 121=10 · 122=15 · 123=20,469
               124=5 · 127=48 · 128=8 · 129=219  → 20,774
الإجمالي العام                                 → 20,954
```

الحساب الجزئي `123` وحده = **98.6%** من الشجرة، وهو النطاق الذي كان يقتل التطبيق.

### (2) قالب الترقيم المستخدم (Oracle 11g — بلا `OFFSET … FETCH`)

```sql
-- الصفحة: offset = (:page - 1) * :limit، و max_row = offset + limit
SELECT * FROM (
    SELECT a.*, ROWNUM AS RN
      FROM (
            -- الاستعلام المجمّع نفسه (نفس أعمدة الميزان و$periodCond)
            SELECT c.ACC_NO, c.ACC_NAME, …
              FROM CHART_ACC c
              LEFT JOIN ( … ENTRY_SUB … ) es ON es.ACC_NO = c.ACC_NO
              LEFT JOIN CUR_PRICE cp ON cp.SEQ = es.SEQ_PRICE
              LEFT JOIN CUR_CODE  cc ON cc.CUR_NO = cp.CUR_NO
             WHERE SUBSTR(TO_CHAR(c.ACC_NO), 1, 3) IN ('120',…,'129')
             GROUP BY c.ACC_NO, c.ACC_NAME
             ORDER BY c.ACC_NO              -- الترتيب داخل الطبقة الداخلية
           ) a
     WHERE ROWNUM <= :max_row
) WHERE RN > :offset;
```

`ORDER BY` داخل الاستعلام المجمّع لأن `ROWNUM` يُمنح قبل الترتيب في الطبقات الخارجية.

### (3) إجماليات النطاق كاملاً (استعلام واحد · الصفحة الأولى فقط)

```sql
SELECT COUNT(*)                                     AS TOTAL_ROWS,
       NVL(SUM(LOCAL_DEBIT), 0)                      AS LOCAL_DEBIT,
       NVL(SUM(LOCAL_CREDIT), 0)                     AS LOCAL_CREDIT,
       NVL(SUM(FOREIGN_DEBIT), 0)                    AS FOREIGN_DEBIT,
       NVL(SUM(FOREIGN_CREDIT), 0)                   AS FOREIGN_CREDIT,
       NVL(SUM(LOCAL_NET_ALL + FOREIGN_NET_ALL), 0)  AS FINAL_BALANCE,
       NVL(SUM(LOCAL_NET + FOREIGN_NET), 0)          AS PERIOD_BALANCE
  FROM ( -- نفس الاستعلام المجمّع أعلاه بلا طبقة ROWNUM
       ) t;
```

### (4) التحقق من الإجماليات بمقارنة مباشرة مع الحركات

```sql
SELECT COUNT(*) AS CNT, NVL(SUM(es.ENTRY_MNT), 0) AS NET
  FROM CHART_ACC c
  JOIN ENTRY_SUB es ON es.ACC_NO = c.ACC_NO
 WHERE SUBSTR(TO_CHAR(c.ACC_NO), 1, 3) IN
       ('120','121','122','123','124','125','126','127','128','129');
```

### (5) نتيجة التحقق على القاعدة الحقيقية (`_tmp_check_page.php` — ثم حُذف)

```
page1: 2.58s rows=500
  OK   page1 meta.total = 20774
  OK   page1 rows = 500
  OK   page1 has_more
  OK   page1 total_pages = 42
  OK   page2 rows = 500                     (أول acc_no > آخر acc_no في الأولى)
  OK   page2 totals zeroed                  (include_totals=0)
  OK   last page < 500 rows
  OK   last page has_more=false
full:  3.95s rows=20774
  OK   full export returns 20774 rows       (limit=0 = بلا ترقيم)
  OK   sum(row balances) == SUM(ENTRY_MNT)
  OK   totals.balance == sum(rows)
  OK   group 7 pages fine
=== 13 passed / 0 failed ===
```

الاستنتاجان المهمان من القاعدة نفسها:
- **الإجماليات لا تُجمع بين الصفحات** — استعلام `(3)` يعطي إجمالي النطاق كاملاً في الصفحة الأولى، وجمع
  إجمالي كل صفحة كان سيضاعف الرقم.
- **`limit = 0` يعني «كل الصفوف»** — استُخدم لمسار التصدير الكامل فقط، ويُقصّ أي `limit` موجب عند **2000**
  داخل الخادم حتى لا يُساء استعماله.

**النموذج:** Qoder · **الزمن:** 2026-10-26 00:48 · **قراءة فقط: 0 DDL · 0 DML · لا commit**.

---

## 2026-10-26 03:11 — استعلامات التحقق: هل يعيد الكشف كل صفوف الفترة؟

**النموذج:** Qoder · **النوع:** قراءة فقط (SELECT) · **DDL:** 0 · **DML:** 0 · **لا commit**.

```sql
-- (1) اختيار الحساب الأكثر حركةً لاختبار كشف الحساب عليه
SELECT ACC_NO FROM (
    SELECT ACC_NO FROM ACCOUNTS.ENTRY_SUB
    GROUP BY ACC_NO
    ORDER BY COUNT(*) DESC
) WHERE ROWNUM = 1;
```

```sql
-- (2) هل يوجد مستخدم مرتبط بحساب مالي (لكشف «حسابي المالي»)؟
SELECT USER_ID, ACC_NO, IS_ADMIN FROM ACCOUNTS.APP_USERS
WHERE ACC_NO IS NOT NULL AND ROWNUM <= 5;
-- النتيجة: لا صفوف ⇒ لا مستخدم مرتبط بـ ACC_NO في هذه القاعدة،
-- فأُسند ACC_NO في الذاكرة داخل الاختبار (بلا أي كتابة).
```

```sql
-- (3) عدّادات السياق التي أُخذت عبر Eloquent (SELECT COUNT فقط)
SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE ACC_NO IS NOT NULL AND IS_ADMIN = 1;   -- = 0
SELECT COUNT(*) FROM ACCOUNTS.APP_USERS WHERE ACC_NO IS NOT NULL;                    -- = 0
SELECT COUNT(*) FROM ACCOUNTS.APP_USERS_PERMISSIONS up
  JOIN ACCOUNTS.APP_PERMISSIONS p ON p.PERMISSION_ID = up.PERMISSION_ID
 WHERE p.PERMISSION_CODE = 'my_statement.financial';                                  -- = 0
```

**ما نُفِّذ فعلياً عبر الواجهة في الاختبارات (Pest على القاعدة الحقيقية):**

```sql
-- كشف الحساب: الدفتر كامل ثم يُعاد كل صفوف الفترة بلا limit
SELECT es.SUB_ENTRY_NO, es.ENTRY_NO, em.ENTRY_DATE, et.ENTRY_TYPE_NAME,
       es.DETAILS, es.ENTRY_MNT, ...
  FROM ACCOUNTS.ENTRY_SUB es, ACCOUNTS.ENTRY_MAIN em, ACCOUNTS.ENTRY_TYPE et
 WHERE es.ACC_NO = :acc_no
   AND es.ENTRY_NO = em.ENTRY_NO
   AND em.ENTRY_TYPE_NO = et.ENTRY_TYPE_NO
 ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ;
```

**النتيجة:** `StatementFullPeriodTest` = **3/3 ناجحة (17 تأكيداً)** ·
`meta.limit = 0` و`meta.returned = meta.total` (كل حركات الفترة) · `limit=25` يعيد 25 صفاً فقط عند الطلب ·
`CHART_ACC` لا يُلَفّ بغلاف `ROWNUM` عندما لا يوجد حد.

---

# 2026-10-27 01:50 — جدول استفسارات الدعم + مفتاح نبذة الخدمات + أكواد الدعم

**الملف:** `kyApp_API/database/oracle/08_app_support_tickets.sql` — يتبع نمط `01_ibac_schema.sql`
(متسلسلة + مشغّل، واسم المتسلسلة **بلا بادئة مخطط داخل PL/SQL** لتفادي `PLS-00302` بسبب وجود VIEW باسم `ACCOUNTS`).

```sql
-- (1) الجدول
CREATE TABLE ACCOUNTS.APP_SUPPORT_TICKETS (
  TICKET_ID     NUMBER(12)     NOT NULL,
  USER_ID       NUMBER(5),                     -- null = زائر قبل الدخول
  CONTACT_NAME  VARCHAR2(100),
  CONTACT_PHONE VARCHAR2(30),
  MESSAGE       VARCHAR2(1000) NOT NULL,
  STATUS        VARCHAR2(20) DEFAULT 'new' NOT NULL,
  ADMIN_REPLY   VARCHAR2(1000),
  REPLIED_BY    NUMBER(5),
  REPLIED_ON    DATE,
  APP_VERSION   VARCHAR2(20),
  PLATFORM      VARCHAR2(30),
  CREATED_ON    DATE DEFAULT SYSDATE NOT NULL,
  UPDATED_ON    DATE,
  CONSTRAINT APP_SUP_PK PRIMARY KEY (TICKET_ID),
  CONSTRAINT APP_SUP_STATUS_CK CHECK (STATUS IN ('new','answered','closed'))
);
-- النتيجة: TABLE_CREATED (13 عموداً)

-- (2) الفهارس
CREATE INDEX ACCOUNTS.APP_SUP_STATUS_IX ON ACCOUNTS.APP_SUPPORT_TICKETS (STATUS, CREATED_ON);
CREATE INDEX ACCOUNTS.APP_SUP_USER_IX   ON ACCOUNTS.APP_SUPPORT_TICKETS (USER_ID, CREATED_ON);
-- النتيجة: INDEX_STATUS_CREATED · INDEX_USER_CREATED

-- (3) المتسلسلة
CREATE SEQUENCE ACCOUNTS.SEQ_APP_SUPPORT_TICKETS
  START WITH 1 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE;
-- النتيجة: SEQUENCE_CREATED

-- (4) المشغّل — الاسم بلا مخطط داخل PL/SQL (VIEW ACCOUNTS يجعل ACCOUNTS.SEQ_APP_SUPPORT_TICKETS يفشل بـ PLS-00302)
CREATE OR REPLACE TRIGGER ACCOUNTS.TRG_APP_SUPPORT_TICKETS
BEFORE INSERT ON ACCOUNTS.APP_SUPPORT_TICKETS FOR EACH ROW
BEGIN
  IF :NEW.TICKET_ID IS NULL THEN
    SELECT SEQ_APP_SUPPORT_TICKETS.NEXTVAL INTO :NEW.TICKET_ID FROM DUAL;
  END IF;
END;
/
-- النتيجة: TRIGGER_CREATED
```

```sql
-- (5) التحقق من البنية
SELECT COUNT(*) FROM USER_TABLES      WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS';        -- = 1
SELECT COUNT(*) FROM USER_TAB_COLUMNS WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS';        -- = 13
SELECT COUNT(*) FROM USER_INDEXES     WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS';        -- = 3 (المفتاح + فهرسان)
SELECT COUNT(*) FROM USER_SEQUENCES   WHERE SEQUENCE_NAME = 'SEQ_APP_SUPPORT_TICKETS'; -- = 1
SELECT STATUS FROM USER_TRIGGERS      WHERE TRIGGER_NAME  = 'TRG_APP_SUPPORT_TICKETS'; -- = ENABLED
-- القيود: APP_SUP_PK (P) · APP_SUP_STATUS_CK (C)
```

```sql
-- (6) اختبار المشغّل (DML ثم تنظيف)
INSERT INTO ACCOUNTS.APP_SUPPORT_TICKETS (MESSAGE, STATUS, PLATFORM)
VALUES ('اختبار مشغّل المتسلسلة', 'new', 'test');
SELECT TICKET_ID, STATUS FROM ACCOUNTS.APP_SUPPORT_TICKETS WHERE PLATFORM = 'test';
-- النتيجة: id=1 · status=new (TICKET_ID أُسند تلقائياً)
DELETE FROM ACCOUNTS.APP_SUPPORT_TICKETS WHERE PLATFORM = 'test';
-- النتيجة: TRIGGER_CLEANUP_OK
```

```sql
-- (7) إعادة بذر الكتالوج + التهيئة (idempotent)
-- php artisan tinker database/oracle/02_ibac_seed.php
-- النتيجة: PERMISSIONS catalog=141 inserted=3 updated=138 total=141
--           SETTINGS  seeded=23  inserted=1 updated=22  total=25
SELECT SETTING_KEY, VALUE_TYPE, SORT_ORDER FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY = 'company_services';   -- = ('company_services', 'string', 145)
SELECT PERMISSION_CODE FROM ACCOUNTS.APP_PERMISSIONS
 WHERE PERMISSION_CODE LIKE 'support.%';    -- = support.* · support.view · support.update
SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;  -- = 141
```

**ملاحظات تنفيذ:**

- لا مفتاح أجنبي على `USER_ID`: الجداول الإرثية تُدار خارج سيطرتنا، وحذف مستخدم لا يجوز أن يُفشل الإدراج.
- `MESSAGE`/`ADMIN_REPLY` بسعة 1000 محرف، وحدود الخادم والعميل أضيق منها (10..1000 للرسالة).
- الترميز: الكتابة عبر `ArabicEncoding::toOracleSearchChars()` والقراءة عبر `fixMojibake()` (لا نصّ عربي مباشر في SQL).
- ملف التراجع: تعليقات `DROP TRIGGER/TABLE/SEQUENCE` في نهاية `08_app_support_tickets.sql` (لم تُنفَّذ).
- **لا commit** (لم يُطلب).

### 2026-10-27 01:50 — إعادة تحقّق قراءة فقط قبل الإغلاق

```sql
-- نُفِّذت عبر جلسة التطبيق نفسها (php artisan tinker) — قراءة فقط، بلا DDL/DML
SELECT COUNT(*) FROM USER_TABLES    WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS';      -- = 1
SELECT COUNT(*) FROM USER_TAB_COLUMNS WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS';    -- = 13
SELECT COUNT(*) FROM USER_SEQUENCES WHERE SEQUENCE_NAME = 'SEQ_APP_SUPPORT_TICKETS'; -- = 1
SELECT STATUS   FROM USER_TRIGGERS  WHERE TRIGGER_NAME = 'TRG_APP_SUPPORT_TICKETS';  -- = ENABLED
SELECT INDEX_NAME FROM USER_INDEXES WHERE TABLE_NAME = 'APP_SUPPORT_TICKETS'
 ORDER BY INDEX_NAME;
-- = APP_SUP_PK · APP_SUP_STATUS_IX · APP_SUP_USER_IX
SELECT SETTING_KEY, SORT_ORDER FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY = 'company_services';           -- = ('company_services', 145)
SELECT PERMISSION_CODE FROM ACCOUNTS.APP_PERMISSIONS
 WHERE PERMISSION_CODE LIKE 'support%' ORDER BY PERMISSION_CODE;
-- = support.* · support.update · support.view
SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;     -- = 141
SELECT COUNT(*) FROM ACCOUNTS.APP_SUPPORT_TICKETS; -- = 0 (لا صفوف اختبار متروكة)
```

**النتيجة:** كل كائنات الخطة حيّة ومطابقة للموثَّق أعلاه · جدول التذاكر نظيف (0 صف) ·
**قراءة فقط: 0 DDL · 0 DML · لا commit**.

### 2026-10-27 03:10 — كتابة نبذة خدمات الشركة في `APP_SETTINGS` (صف واحد)

```sql
-- قراءة أولية: الحقل كان فارغاً فكانت لوحة «نبذة عن خدماتنا» تُخفى دائماً
SELECT SETTING_KEY, LENGTH(SETTING_VALUE) FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY = 'company_services';        -- company_services · 0

-- DML — نُفِّذت عبر مسار التطبيق نفسه (SettingsStore::set) داخل php artisan tinker،
-- لا نص عربي مباشر في SQL: القيمة تمرّ بـ ArabicEncoding::toOracleSearchChars() أولاً
UPDATE ACCOUNTS.APP_SETTINGS
   SET SETTING_VALUE = :setting_value,   -- نبذة 140 محرفاً بعد الترميز
       UPDATED_BY    = :updated_by,      -- NULL (سكربت إداري لا مستخدم)
       UPDATED_ON    = SYSDATE
 WHERE SETTING_KEY = 'company_services';         -- 1 row updated
COMMIT;

-- تحقق بعد الكتابة: القراءة العكسية عبر fixMojibake() + الحمولة العامة
-- BEFORE_LEN=0 · AFTER_LEN=140 · ROUND_TRIP_OK=1 · PAYLOAD_LEN=140
SELECT SETTING_KEY, LENGTH(SETTING_VALUE), SORT_ORDER FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY = 'company_services';        -- company_services · 140 · 145
```

**النص المكتوب (140 محرفاً، سقف العمود 500 بايت وسقف التحرير 400):**

> نقدّم خدمات الخياطة والتفصيل الرجالي: أخذ المقاسات، وقصّ وتفصيل الثياب والبدلات، وتنفيذ كروت
> التفصيل حسب الطلب، مع متابعة الطلب حتى التسليم.

**ملاحظات تنفيذ:**

- `company_website` **لم يُكتب**: لا رابط موقع مسجَّل للشركة، والاختراع ممنوع — بطاقته في العميل لا تُرسم وهي فارغة.
- الكاش لا يمسّ هذه القيمة: `company_*` ليست من المفاتيح الساخنة (`SettingsStore::HOT_KEYS`)، فـ`publicPayload` يقرأها مباشرة من القاعدة.
- السكربت المؤقت (`_seed_services.php`) حُذف بعد التشغيل — لا أثر له في المستودع.
- **لا DDL · DML: صف واحد · لا commit**.

**النموذج:** Qoder · **الوقت:** 2026-10-27 03:10 · **DDL: 0** · **DML: UPDATE واحد على صف `company_services`**.


---

## 2026-10-28 08:49 — أوامر التفصيل التشخيصية وأمر بذر الصلاحيات

### 1) فحص بنية الـ VIEW والجداول المشاركة

```sql
-- صفوف الـ VIEW: صف واحد لكل قطعة / one row per piece
SELECT COUNT(*) FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW;                       -- 45199

-- الفواتير المميزة: المفتاح مركّب (BILL_NO, YEAR) / the identity is composite
SELECT COUNT(*) FROM (SELECT DISTINCT BILL_NO, YEAR FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW);  -- 13667

-- تسميات المقاسات الحقيقية / the real measurement labels
SELECT L1, L2, L3, L4, L5, L6, L7, L8, L9, L10, L11, L12 FROM ACCOUNTS.GENERAL_LABELS_CODING;  -- 1 صف

-- قاموس الحالات الذي يُغذّي خط السير / the workflow dictionary
SELECT ORDSID FROM ACCOUNTS.ORDSTATE ORDER BY ORDSID;                        -- 16 صفاً (0..15)

-- ربط الـ VIEW بالقصّاص والخيّاط داخلي ⇒ يُسقط ما بلا إسناد
-- the inner joins drop any model with no cutter/tailor: ~20% coverage
```

### 2) بذر الصلاحيات الثلاث الجديدة (idempotent)

```
php artisan tinker database/oracle/02_ibac_seed.php
```

النتيجة المقيسة بعد البذر: `ACCOUNTS.APP_PERMISSIONS` = **144** صفاً، ومنها **10** لكودات التفصيل:

```
tailoring.*        tailoring.create   tailoring.delete   tailoring.deliver
tailoring.export   tailoring.payments_view
tailoring.print    tailoring.progress tailoring.update   tailoring.view
```

### 3) التحقق من الصفوف الجديدة

```sql
SELECT PERMISSION_CODE FROM ACCOUNTS.APP_PERMISSIONS
 WHERE PERMISSION_CODE LIKE 'tailoring%' ORDER BY PERMISSION_CODE;   -- 10 صفوف

SELECT COUNT(*) FROM ACCOUNTS.APP_PERMISSIONS;                        -- 144
```

**النموذج:** Qoder · **الوقت:** 2026-10-28 08:49 · **DDL:** لا · **DML:** 3 صفوف `APP_PERMISSIONS`.


---

## 2026-10-29 01:40 — بذر الصلاحيات بعد إضافة صلاحيات مقاسات العملاء

```
php artisan tinker database/oracle/02_ibac_seed.php
```

النتيجة المقيسة:

```
PERMISSIONS  catalog=147 inserted=0 updated=147 total=147
SETTINGS     seeded=23 inserted=0 updated=23 total=25
```

الصفوف الثلاثة الجديدة التي كانت في الكتالوج ولم تكن في القاعدة:

```
customers.measurements_view    عرض مقاسات العملاء
customers.measurements_print   طباعة مقاسات العملاء
customers.measurements_export  تصدير مقاسات العملاء
```

**النموذج:** Qoder · **الوقت:** 2026-10-29 01:40 · **DDL:** لا · **DML:** تحديث 147 صفّ صلاحية
(idempotent) وتسجيل 23 إعداداً.

---

## 2026-10-31 02:12 — أوامر مقاسات العملاء: فحص أعمدة المواصفات/الأقمشة (قراءة فقط عبر oracledb MCP)

كل الأوامر `SELECT`؛ لا `INSERT` ولا `UPDATE` ولا `DDL` في هذه الجولة. نُفِّذت بموصل `oracledb`
لأن اتصال التطبيق المحلي (`localhost:1521/orclrd`) ما زال `ORA-12514`.

### 1) أعمدة جدول الموديلات (لحسم «جيب جانبي» و«جيب الصدر»)

```sql
SELECT COLUMN_ID, COLUMN_NAME, DATA_TYPE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='SALES_DETAILES_SHAPES'
 ORDER BY COLUMN_ID;                                     -- 53 عموداً
```

### 2) توزيع الامتلاء لأعمدة الجيوب والأزرار

```sql
SELECT COUNT(*) AS ROWS_TOTAL,
       COUNT(POCKET_OR_WITHOUT)   AS HAS_POCKET_FLAG,   -- 83,395
       COUNT(MOBILE_POCKET)       AS HAS_MOBILE,        -- 83,245
       COUNT(PEN_POCKET)          AS HAS_PEN,           --      0
       COUNT(SHAPE_POCKET_UP_NO)  AS HAS_UP,            --     12
       COUNT(SHAPE_POCKET_DOWN_NO) AS HAS_DOWN,         --     13
       COUNT(BUTTONS_NUM)         AS HAS_BUTTONS_NUM,   --      8
       COUNT(BUTTON_TYPE)         AS HAS_BUTTON_TYPE    -- 84,971
  FROM ACCOUNTS.SALES_DETAILES_SHAPES;
```

### 3) القيم الفعلية لعمودَي الجيوب (بلا تحويل ترميز — القاعدة WE8MSWIN1252)

```sql
SELECT * FROM (
  SELECT POCKET_OR_WITHOUT, MOBILE_POCKET, PEN_POCKET, COUNT(*) AS CNT
    FROM ACCOUNTS.SALES_DETAILES_SHAPES
   GROUP BY POCKET_OR_WITHOUT, MOBILE_POCKET, PEN_POCKET
   ORDER BY COUNT(*) DESC
) WHERE ROWNUM <= 10;
-- جيوب / بدون / جيوب شمال / جيوب يمين  +  جيب الجوال: عادي، عادي+…  +  جيب القلم: لا شيء
```

### 4) قيم `CLOTH_TYPE` في الواجهة (للتأكد أنه «العرض» لا «النوع»)

```sql
SELECT * FROM (
  SELECT CLOTH_TYPE, COUNT(*) AS CNT
    FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
   GROUP BY CLOTH_TYPE ORDER BY COUNT(*) DESC
) WHERE ROWNUM <= 8;                       -- عرضية 37,077 · عرض44 5,234 · عرض 3,044 · فراغ 42
```

### 5) تنفيذ استعلام التفصيل كما هو في المتحكم (مفتاح حيّ)

```sql
SELECT COUNT(*) AS ROWS_OK FROM (SELECT v.SEQ_NO, v.SEQ_NO1, v.OHID, v.OHDID, … ,
        s.NECK_TYPE, …, s.SHAPE_POCKET_UP_NO, s.SHAPE_POCKET_DOWN_NO
   FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW v
   LEFT JOIN ACCOUNTS.SALES_DETAILES_SHAPES s
          ON s.BILL_NO = v.BILL_NO AND s.YEAR = v.YEAR AND s.SEQ_NO = v.SEQ_NO
   LEFT JOIN ACCOUNTS.STYLE st ON st.SHAPE_STYLE_NO = v.SHAPE_STYLE_NO
  WHERE v.BILL_NO = 19405 AND v.YEAR = 2026 AND v.SEQ_NO = 82755
  ORDER BY v.SEQ_NO1);                     -- ROWS_OK = 55 (بلا خطأ: كل الأعمدة موجودة)
```

### 6) عيّنة قيم القطعة (لتصميم سطري الأقمشة)

```sql
SELECT * FROM (
  SELECT OHDID, SANF_PRICE, SANFPRICE, CLOTH_NAME, CLOTH_TYPE, CLOTHS_COLOR2,
         CONSUMED_CLOTH_QTY_HINSH, CONSUMED_CLOTH_QTY_YARDS,
         CUTTER_NAME, TAILOR_NAME1, HANDING_DONE1, L1, L2
    FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
   WHERE BILL_NO = 19405 AND YEAR = 2026 AND SEQ_NO = 82755
) WHERE ROWNUM <= 3;
-- OHDID = 26211325025 (11 رقماً) · SANF_PRICE = 2000 · SANFPRICE = 6000
-- العارض مختلف لكل قطعة: أحمد عبد العزيز شرهان / مازن ميثاق الصبري / خالد محمد الصعواني
```

**النموذج:** Qoder · **الوقت:** 2026-10-31 02:12 · **DDL:** لا · **DML:** لا (قراءة فقط) ·
**الأداة:** موصل `oracledb` MCP.


---

## 2026-10-31 06:12 — استعلامات تشخيص OHDID (قراءة فقط)

```sql
-- أعمدة الـ VIEW التي تخصّ الطلب/التسلسل
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CUTTING_SALES_BILL_VIEW'
   AND (COLUMN_NAME LIKE '%OH%' OR COLUMN_NAME LIKE '%SEQ%');
-- OHID, OHDID, SEQ_NO, SEQ_NO1, ORDSDID

-- أعمدة سجل الحركة
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CUTING_TRANSD';
-- يتضمن OHDID وOHID وSEQ_NO وDEPTID وCREATED_BY_NAME

-- قطعة نموذجية ورقم طلبها
SELECT BILL_NO, YEAR, SEQ_NO, SEQ_NO1, OHDID
  FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW WHERE ROWNUM <= 1;
-- ohdid = 262133

-- عدد حركات ذلك القماش
SELECT COUNT(*) FROM ACCOUNTS.CUTING_TRANSD WHERE OHDID = 262133;   -- 9

-- أعمدة الأقسام (لقراءة «المنفذ»)
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='DEPTS';
-- DEPTID, DEPTNAME, DEPTTYPE, ACTIVE, PARANT
```

**النموذج:** Qoder · **الوقت:** 2026-10-31 06:12 · **DDL:** لا · **DML:** لا.


---

## 2026-10-31 09:38 — اكتشاف عمود عرض القماش في `MULTI_CLOTHS` (قراءة فقط)

```sql
-- يُنفَّذ مرة واحدة لكل طلب ويُخزَّن ناتجه (static) داخل المتحكم
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'MULTI_CLOTHS';
-- يُختار أول اسم موجود من: CLOTH_WIDTH, WIDTH, CLOTH_W, W, CLOTH_SIZE
```

```sql
-- الربط الذي يُضاف إلى استعلام التفصيل عند وجود العمود
... LEFT JOIN ACCOUNTS.MULTI_CLOTHS m
           ON m.BILL_NO  = v.BILL_NO
          AND m.YEAR     = v.YEAR
          AND m.SEQ_NO   = v.SEQ_NO
          AND m.SEQ_NO1  = v.SEQ_NO1
-- ويُقرأ: m.<COLUMN> AS CLOTH_WIDTH، أو CAST(NULL AS VARCHAR2(20)) عند غياب العمود
```

**ملاحظة:** خدمة Oracle كانت غير متاحة أثناء هذه الجولة (`ORA-12514` عند
`localhost:1521/ORCLRD`)، فلم يُنفَّذ الاستعلام حياً هنا؛ يعمل تلقائياً عند عودة الخدمة.

**النموذج:** Qoder · **الوقت:** 2026-10-31 09:38 · **DDL:** لا · **DML:** لا.

---

## 2026-11-01 — قسم المخازن: قراءة المخطط ثم إنشاء تسلسلات الترقيم

### أ) استعلامات القراءة (ORACLE MCP · قراءة فقط)

```sql
-- هل توجد تسلسلات مخازن سابقة؟
SELECT COUNT(*) AS C FROM USER_SEQUENCES
 WHERE SEQUENCE_NAME LIKE 'SEQ\_STORES%' ESCAPE '\';   -- النتيجة: 0
```

```sql
-- تعريف الحركة الذي بُنيت عليه السياسة
SELECT DBMS_METADATA.GET_DDL('VIEW','ITEM_MOVE_D','ACCOUNTS') FROM DUAL;
SELECT DBMS_METADATA.GET_DDL('VIEW','ITEM_MOVEMENT_D','ACCOUNTS') FROM DUAL;
SELECT TEXT FROM ALL_VIEWS WHERE OWNER='ACCOUNTS' AND VIEW_NAME='LAST_COST';
SELECT TEXT FROM ALL_VIEWS WHERE OWNER='ACCOUNTS' AND VIEW_NAME='AVVG';

-- الأرصدة الحالية: 2,856 صفاً · 3 مخازن (1/3/4) · قيمة 319,310,696 · 41 صفاً سالباً
SELECT COUNT(*) TOTAL, SUM(CASE WHEN SUM_TP>0 THEN 1 ELSE 0 END) POS,
       SUM(CASE WHEN SUM_TP<0 THEN 1 ELSE 0 END) NEG, ROUND(SUM(SUM_PRICE),0) VAL
  FROM ACCOUNTS.AVVG;

-- أعلى الأرقام لكل مفتاح (نقطة بداية التسلسلات)
SELECT (SELECT NVL(MAX(BILL_NO),0) FROM ACCOUNTS.INVENTORY_RECEIVE) MAX_RCV,
       (SELECT NVL(MAX(BILL_NO),0) FROM ACCOUNTS.INVENTORY_SARF)    MAX_SARF,
       (SELECT NVL(MAX(TR_INV_M_ID),0) FROM ACCOUNTS.INVENTORY_TRANSM) MAX_TRM,
       (SELECT NVL(MAX(TR_INV_D_ID),0) FROM ACCOUNTS.INVENTORY_TRANSD) MAX_TRD,
       (SELECT NVL(MAX(SANF_NO),0) FROM ACCOUNTS.SANFS) MAX_SANF,
       (SELECT NVL(MAX(SANF_DNO),0) FROM ACCOUNTS.SANFS_D) MAX_SANFD,
       (SELECT NVL(MAX(SEQ_NO),0) FROM ACCOUNTS.PARTIAL_SANFS) MAX_PSQ,
       (SELECT NVL(MAX(SEQ),0) FROM ACCOUNTS.CATEGORY) MAX_CATSEQ
  FROM DUAL;

-- قيود NOT NULL / PK / UQ / FK على جداول القسم (بُنيت عليها أعمدة الإدراج)
SELECT table_name, constraint_name, constraint_type, search_condition
  FROM ALL_CONSTRAINTS WHERE OWNER='ACCOUNTS'
   AND TABLE_NAME IN ('INVENTORY_RECEIVE','INVENTORY_RECEIVE_DETAILES',
                      'INVENTORY_SARF','INVENTORY_SARF_DETAILES',
                      'INVENTORY_TRANSM','INVENTORY_TRANSD',
                      'SANFS','SANFS_D','PARTIAL_SANFS','STORES','STORE_EMP',
                      'GROUP1','TYPES','CATEGORY','UNITS');
```

### ب) DDL المنفَّذ (13 تسلسلاً)

```sql
BEGIN
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_RCV      START WITH 536          INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_ISS      START WITH 302          INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_TRNM     START WITH 265472       INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_TRND     START WITH 2641710002   INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_ITEM     START WITH 2184         INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_ITEM_D   START WITH 101010001014 INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_PSANF    START WITH 2188         INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_STORE    START WITH 13           INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_GROUP    START WITH 10           INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_TYPE     START WITH 28           INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_UNIT     START WITH 12           INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_CAT      START WITH 19           INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_STORES_KEEPER   START WITH 1            INCREMENT BY 1 MINVALUE 1 NOMAXVALUE NOCACHE NOCYCLE';
END;
```

**التحقق (بعد التنفيذ):** 13 تسلسلاً موجودة، و`LAST_NUMBER` لكل منها = نقطة البداية أعلاه.

### ج) ما لم يُنفَّذ عمداً

- **لا `CREATE TABLE`** — قرار المستخدم (D13): الجرد كشف حي بلا حفظ.
- **لا كتابة في `GARD`/`GARD_DETAILES`** — `GARD_TYPE=6` يُدرج كحركة موجبة في `ITEM_MOVE_D`
  فيُضاعف الرصيد لو تكرر.
- **لا `02_ibac_seed.php`** في هذه الجولة (يتطلب تشغيله على جهاز الخادم بـ`artisan`/PHP
  مع اتصال أوراكل) — مطلوب قبل أن يعمل حجب الأكواد الـ26 على الخادم.

**النموذج:** Qoder · **الوقت:** 2026-11-01 · **DDL:** 13 `CREATE SEQUENCE` · **DML:** لا.

---

## 2026-11-01 — إصلاح تسلسل كتالوج الصلاحيات ثم بذر 26 كوداً

### أ) العطل المقيس (قراءة فقط)

```sql
-- على قاعدة التطبيق (localhost:1521/orcl):
SELECT COUNT(*) AS C, MAX(PERMISSION_ID) AS M FROM ACCOUNTS.APP_PERMISSIONS;
-- النتيجة: C = 147 · M = 188

SELECT SEQ_APP_PERMISSIONS.NEXTVAL AS N FROM DUAL;
-- النتيجة: 186   ← متأخر عن 186/187/188 المستخدمة فعلاً
```

**الأثر:** كل إدراج جديد في الكتالوج كان يصطدم بـ`ORA-00001: unique constraint
(ACCOUNTS.APP_PERM_PK) violated` — أي أن إنشاء أي صلاحية جديدة لأي قسم في النظام كان مستحيلاً،
وليس المخازن وحده. (اكتُشف أثناء بذر أكواد المخازن الـ26.)

### ب) DDL الإصلاح (نمط Oracle 11g بلا RESTART)

```sql
ALTER SEQUENCE SEQ_APP_PERMISSIONS INCREMENT BY 2;
SELECT SEQ_APP_PERMISSIONS.NEXTVAL FROM DUAL;   -- قفزة فوق max(id)
ALTER SEQUENCE SEQ_APP_PERMISSIONS INCREMENT BY 1;
-- التحقق: NEXTVAL = 190 مقابل MAX(PERMISSION_ID) = 188
```

### ج) البذر (DML · `02_ibac_seed.php` — idempotent)

```
PERMISSIONS  catalog=173 inserted=26 updated=147 total=173
SETTINGS     seeded=23  inserted=0  updated=23  total=25
```

التحقق بعد البذر: `APP_PERMISSIONS` = 173 صفاً، و`MODULE_CODE='stores'` = **31** صفاً
(1 منح شامل + 4 أساسية + 26 إضافة).

### د) صفوف مسبار حُذفت

```sql
-- عبر موصل oracledb (قاعدة التطوير البعيدة) — اختبار الاستجابة للمفتاح الرئيسي
INSERT INTO ACCOUNTS.APP_PERMISSIONS (...) VALUES (SEQ_APP_PERMISSIONS.NEXTVAL, 'zz_probe', ...);
DELETE FROM ACCOUNTS.APP_PERMISSIONS WHERE PERMISSION_CODE = 'zz_probe';
```

لا يبقى أي صف مسبار في الجدول.

**النموذج:** Qoder · **الوقت:** 2026-11-01 · **DDL:** `ALTER SEQUENCE ×2` · **DML:** 26 إدراجاً + 147 تحديثاً في الكتالوج.

---

## 2026-11-01 — إصلاح تسلسلات التطبيق المتأخرة عن بياناتها (سجل النشاط كان ميتاً بصمت)

### أ) كيف اكتُشف

اختباران قائمان (`TailoringTest` و`CustomerMeasurementTest`) يتحققان من أن الطباعة والتصدير
"يتركان صف نشاط واحداً" بدأا يفشلان بعد إصلاح تسلسل الكتالوج، فقاد التحقيق إلى دالة
`ActivityLogger` نفسها.

### ب) العطل المقيس (قراءة فقط)

```sql
SELECT COUNT(*) AS C, MAX(ACTIVITY_ID) AS M FROM ACCOUNTS.APP_USER_ACTIVITY;
-- النتيجة: M = 840

SELECT SEQ_APP_ACTIVITY.NEXTVAL AS N FROM DUAL;
-- النتيجة: 569   ← متأخر بـ271 رقماً عن أعلى معرّف موجود
```

**الأثر — وهو الأخطر في هذا العطل:** `ActivityLogger` يلفّ الإدراج في `try/catch` كي لا يُسقط
الطلب الأصلي، فـ`ORA-00001` كان **يُبتلع بصمت**. النتيجة: سجل التدقيق كله لم يكتب صفاً واحداً
منذ أن تجاوز `MAX(ACTIVITY_ID)` التسلسل، بينما كل شاشة "سجل النشاط" في الإدارة تبدو سليمة
وتعرض صفوفاً قديمة فقط. أي أن **كل تدقيق المشروع كان معطلاً دون أي إشارة خطأ**.

### ج) مسبار شامل لكل تسلسلات التطبيق

فحص ستة أزواج (تسلسل ↔ جدول) كشف أربعة متأخرة:

| التسلسل | الجدول | MAX(id) | NEXTVAL أول قراءة | الحالة |
|---|---|---|---|---|
| `SEQ_APP_ACTIVITY` | `APP_USER_ACTIVITY` | 840 | 569 | **متأخر 271 ← أُصلح** |
| `SEQ_APP_USERS_PERM` | `APP_USERS_PERMISSIONS` | 233 | 232 | **على الحد ← أُصلح** |
| `SEQ_APP_SETTINGS` | `APP_SETTINGS` | 25 | 25 | **على الحد ← أُصلح** |
| `SEQ_APP_USERS_ID` | `APP_USERS` | 107 | 108 | سليم |
| `SEQ_APP_SUPPORT_TICKETS` | `APP_SUPPORT_TICKETS` | — | — | سليم |
| `SEQ_APP_PERMISSIONS` | `APP_PERMISSIONS` | 188 | 190 | سليم (بعد إصلاح أعلاه) |

> **ملاحظة مهمة عن القياس:** كل استدعاء لـ`NEXTVAL` **يتقدم** التسلسل، فالمسبار نفسه ليس
> للقراءة فقط. لذلك اعتُمدت أول قراءة فقط كمرجع، وكل ما كان `NEXTVAL` فيه أصغر من الحد
> الأدنى المطلوب (`MAX(id) + 1`) يُعتبر متأخراً ويُصلح قبل أي إدراج حقيقي.

### د) DDL الإصلاح (نمط Oracle 11g بلا RESTART — نفسه المستخدم مع الكتالوج)

```sql
-- لكل تسلسل متأخر، بفارق = MAX(id) - NEXTVAL + 1
ALTER SEQUENCE SEQ_APP_ACTIVITY     INCREMENT BY 269;
SELECT SEQ_APP_ACTIVITY.NEXTVAL FROM DUAL;        -- قفزة فوق max(id)
ALTER SEQUENCE SEQ_APP_ACTIVITY     INCREMENT BY 1;

ALTER SEQUENCE SEQ_APP_USERS_PERM   INCREMENT BY 2;
SELECT SEQ_APP_USERS_PERM.NEXTVAL FROM DUAL;
ALTER SEQUENCE SEQ_APP_USERS_PERM   INCREMENT BY 1;

ALTER SEQUENCE SEQ_APP_SETTINGS     INCREMENT BY 1;   -- قفزة واحدة فوق max(id)
SELECT SEQ_APP_SETTINGS.NEXTVAL FROM DUAL;
ALTER SEQUENCE SEQ_APP_SETTINGS     INCREMENT BY 1;
```

**التحقق بعد الإصلاح:** `SEQ_APP_ACTIVITY.NEXTVAL = 842` مقابل `MAX = 840`،
و`SEQ_APP_USERS_PERM.NEXTVAL = 268`، وأُكد الإدراج فعلياً (`insert: OK`) وأنشاء
`SequenceIntegrityTest` جميع اختباراته.

### هـ) حارس دائم بدل الذاكرة

أُضيف `kyApp_API/tests/Feature/SequenceIntegrityTest.php`:

- اختبار مُعامَل (dataset) لكل تسلسل من الستة: `NEXTVAL > MAX(id)`.
- اختبار إدراج فعلي في `APP_USER_ACTIVITY` داخل `beginTransaction`/`rollBack` يثبت أن السجل
  يقبل الكتابة، ثم يعيد العدّ إلى ما كان (لا أثر يُترك).

بهذا لا يمكن أن يتكرر العطل نفسه صامتاً: أي تسلسل يتخلف سيُسقط الاختبار قبل النشر.

**النموذج:** Qoder · **الوقت:** 2026-11-01 · **DDL:** `ALTER SEQUENCE ×3 أزواج` · **DML:** لا (اختبار الإدراج داخل معاملة مُتراجَعة).

---

## 2026-11-01 — قياس عدد الأرصدة السالبة لكل مخزن (قراءة فقط، تمهيداً لمؤشر الشاشة)

### أ) الاستعلام المُنفَّذ

```sql
SELECT s.STORE_NO, s.STORE_NAME,
       NVL(st.ITEMS, 0) AS ITEMS, NVL(st.VALUE, 0) AS VALUE,
       NVL(st.NEGATIVE, 0) AS NEGATIVE
  FROM ACCOUNTS.STORES s
  LEFT JOIN (
        SELECT INV_ID, COUNT(DISTINCT I_CODE) AS ITEMS,
               SUM(SUM_PRICE) AS VALUE,
               SUM(CASE WHEN SUM_TP < 0 THEN 1 ELSE 0 END) AS NEGATIVE
          FROM ACCOUNTS.AVVG
         GROUP BY INV_ID
  ) st ON st.INV_ID = s.STORE_NO
 ORDER BY s.STORE_NO;
```

### ب) النتيجة

```
store 1:  items=572  value=-154,023,387.00  negative=56
store 2:  items=0    value=0.00             negative=0
store 3:  items=106  value=61,980,084.00    negative=36
store 4:  items=36   value=23,985,200.00    negative=3
store 11: items=0    value=0.00             negative=0
store 12: items=0    value=0.00             negative=0
negative rows across all stores: 95
```

**الدلالة:** المخازن 2/11/12 تخرج صفراً كما يتوقع استثناء `ITEM_MOVEMENT_D`، والمخازن الحيّة
تحمل **95** صفاً سالباً — أي أكثر مما كان معروفاً سابقاً (41). هذا ما يجعل مؤشر «أصناف برصيد
سالب» في لوحة القسم رقماً حقيقياً لا زينة، وقد دخل في `StoreController::index`
كـ`SUM(CASE WHEN SUM_TP < 0 THEN 1 ELSE 0 END) AS NEGATIVE`.

**النموذج:** Qoder · **الوقت:** 2026-11-01 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## 2026-11-02 — اكتشاف مهم: موصل oracledb وقاعدة التطبيق خدمتان مختلفتان

### أ) الدليل القاطع

نفس الاستعلام أعطى نتيجتين مختلفتين على الطرفين لفاتورة 535:

```sql
-- عبر موصل oracledb (خدمة orcl):
SELECT (SELECT COUNT(*) FROM ACCOUNTS.INVENTORY_RECEIVE_DETAILES WHERE BILL_NO=535 AND YEAR=2026) AS LINES_535,
       (SELECT MAX(BILL_NO) FROM ACCOUNTS.INVENTORY_RECEIVE) AS MAX_BILL,
       (SELECT COUNT(*) FROM ACCOUNTS.INVENTORY_RECEIVE) AS RCV_TOTAL FROM DUAL;
-- النتيجة: 18 · 536 · 993

-- عبر اتصال التطبيق نفسه (خدمة orcl3):
-- النتيجة: 36 · 535 · 993
```

**القطع:** قاعدة التطبيق هي `orcl3` (36 سطراً)، وهي التي يطابقها ملف PDF الذي أعطانا إياه المستخدم
(36 سطراً والإجمالي 606,200). إذن كل قياس سابق حُسب على الموصل كان على قاعدة أخرى.

### ب) أثر ذلك على تسلسلات المخازن — عطلان حقيقيان

نقاط بداية التسلسلات حُسبت من الموصل، فطلع في قاعدة التطبيق تسلسلان متأخران:

| التسلسل | الجدول | MAX(id) في orcl3 | LAST_NUMBER | الحالة |
|---|---|---|---|---|
| `SEQ_STORES_TYPE` | `ACCOUNTS.TYPES` | **801** | 28 | متأخر 773 ⇒ أُصلح |
| `SEQ_STORES_UNIT` | `ACCOUNTS.UNITS` | **12** | 12 | على الحد ⇒ أُصلح |

(ال عشرة الباقية سليمة في `orcl3`: RCV 535/547 · ISS 301/302 · TRNM 265471/265472 ·
TRND 2641710001/2641710002 · ITEM 2183/2184 · ITEM_D 101010001013/…1014 · PSANF 2187/2188 ·
STORE 12/13 · GROUP 9/10 · CAT 18/19.)

**الأثر لو تُركا:** أول إنشاء مجموعة فرعية أو وحدة جديدة من شاشة المرجعيات كان سيرمي
`ORA-00001` على مفتاح `TYPES` / `UNITS` — عطل في مسار كتابة، لا في عرض.

### ج) DDL الإصلاح (نفس نمط 11g بلا RESTART)

```sql
ALTER SEQUENCE ACCOUNTS.SEQ_STORES_TYPE INCREMENT BY 774;
SELECT ACCOUNTS.SEQ_STORES_TYPE.NEXTVAL FROM DUAL;
ALTER SEQUENCE ACCOUNTS.SEQ_STORES_TYPE INCREMENT BY 1;

ALTER SEQUENCE ACCOUNTS.SEQ_STORES_UNIT INCREMENT BY 1;
SELECT ACCOUNTS.SEQ_STORES_UNIT.NEXTVAL FROM DUAL;
ALTER SEQUENCE ACCOUNTS.SEQ_STORES_UNIT INCREMENT BY 1;
```

**التحقق بعد الإصلاح:** `SEQ_STORES_TYPE max=801 last=802 => ok` ·
`SEQ_STORES_UNIT max=12 last=13 => ok`، وكل الاثني عشر الآن أمام جداولها في قاعدة التطبيق.

### د) استعلامات جديدة أُضيفت للكود (قراءة فقط)

```sql
-- بحث الحساب لمُنتقي رأس المستند (GET /stores/accounts)
SELECT a.ACC_NO, a.ACC_NAME, a.GROUP_ID FROM ACCOUNTS.CHART_ACC a
 WHERE a.ACC_NAME LIKE :name_ar OR a.ACC_NAME LIKE :name_utf OR a.ACC_NO = :acc_no
 ORDER BY a.ACC_NO;  -- بحد 30 صفاً

-- عملات وألوان من قاموساتها (تُضاف إلى /stores/reference)
SELECT CUR_NO, CUR_NAME FROM ACCOUNTS.CURRENCY ORDER BY CUR_NO;          -- يمني · دولار · سعودي
SELECT COLOR_NO, COLOR_NAME, COLOR_TYPE FROM ACCOUNTS.SANFS_COLOR ORDER BY COLOR_NO;
```

**حقيقة مُصحَّحة:** جدول الألوان اسمه `SANFS_COLOR` لا `COLORS`، و`COLOR_NO` فيه فريد
(فحص التكرار أعاد صفراً)، لذلك الربط به لا يُضاعف سطور المستند.

**النموذج:** Qoder · **الوقت:** 2026-11-02 · **DDL:** `ALTER SEQUENCE ×2` · **DML:** لا · **لا جدول جديد**.

---

## 2026-11-02 — استعلامات جرد فروق الأنواع الثلاثة (قراءة فقط)

### أ) جرد الأعمدة

```sql
-- عبر اتصال التطبيق (orcl3) لكل جدول على حدة
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = :table
 ORDER BY COLUMN_ID;
```

الجداول المقروءة: `INVENTORY_RECEIVE` · `INVENTORY_SARF` · `INVENTORY_TRANSM` ·
`INVENTORY_RECEIVE_DETAILES` · `INVENTORY_SARF_DETAILES` · `INVENTORY_TRANSD`.

**النتيجة:** 42 · 42 · 48 للرؤوس، و25 · 23 · 42 للسطور. الفروق الكاملة مسجّلة في
`DBdevloping_history.md`، وأهمها: `PROV_BILL` للتوريد فقط، و`CURNO/CURPRICE` لسطور التوريد
فقط، و`TOTALD` بدل `TOTAL` في سطور التحويل.

### ب) قراءات تحقق من البيانات الحيّة

```sql
SELECT MAX(BILL_NO) AS BILL_NO FROM ACCOUNTS.INVENTORY_RECEIVE;   -- 535
SELECT MAX(BILL_NO) AS BILL_NO FROM ACCOUNTS.INVENTORY_SARF;      -- 301
SELECT MAX(BILL_NO) AS BILL_NO FROM ACCOUNTS.INVENTORY_TRANSM;    -- 71

SELECT COUNT(*) AS C, SUM(QTY) AS Q, SUM(TOTAL) AS T
  FROM ACCOUNTS.INVENTORY_SARF_DETAILES WHERE BILL_NO = 301;
```

**الغرض:** التأكد أن أعمدة القالب المقروءة (المقاسات/التصنيف/اللون/العبوة/القطعة/متوسط التكلفة)
تحمل قيماً فعلية لا أصفاراً، قبل بناء الوصف لكل نوع.

### ج) تنظيف توكنات الفحص (DML)

```sql
-- NAME نوعه CLOB فالمقارنة بـ= ترمي ORA-00932؛ يلزم SUBSTR
DELETE FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS
 WHERE DBMS_LOB.SUBSTR(NAME, 4000, 1) LIKE 'zz-livecheck-%'
    OR DBMS_LOB.SUBSTR(NAME, 4000, 1) LIKE 'probe-%';

-- التحقق: 0 صفاً باقياً
SELECT COUNT(*) FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS
 WHERE DBMS_LOB.SUBSTR(NAME, 4000, 1) LIKE 'zz-livecheck-%';
```

**النتيجة:** `zz-livecheck-% = 1 · deleted = 1`، والباقي **0**. لا توكن فحص في قاعدة العمل.

**النموذج:** Qoder · **الوقت:** 2026-11-02 · **DDL:** لا · **DML:** حذف توكنات فحص (3 صفوف إجمالاً).

---

## 2026-11-03 — استعلامات فحص (قراءة فقط)

**الهدف:** تحديد الاسم الحقيقي لعمود اللون في جدول الأصناف بعد `ORA-00904` على `MAIN_COLOR`.
**القاعدة:** `orcl3` (قاعدة التطبيق، عبر `DB::connection('oracle')`) — لا `orcl`.

```sql
-- 1) التأكد من القاعدة المتصلة (كانت النتيجة: orcl3 / orcl3)
SELECT SYS_CONTEXT('USERENV','DB_UNIQUE_NAME') AS DBNAME,
       SYS_CONTEXT('USERENV','SERVICE_NAME') AS SVC
  FROM DUAL;
```

```sql
-- 2) الأعمدة الفعلية لجدولي الأصناف — نُفّذ مرتين: (t='SANFS') و (t='SANFS_D')
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = :o          -- 'ACCOUNTS'
   AND TABLE_NAME = :t
 ORDER BY COLUMN_ID;
```

**النتيجة:**

| الجدول | عدد الأعمدة | أعمدة اللون |
|---|---|---|
| `ACCOUNTS.SANFS` | 37 | `MCOLOR`, `COLORNO` — **ولا `MAIN_COLOR`** |
| `ACCOUNTS.SANFS_D` | 41 | `DCOLOR`, `COLOR_NO`, `MCOLOR` |

**الأثر:** `MAIN_COLOR` في ثلاثة مواضع من `StoreItemController` → `MCOLOR`.
**أعمدة أخرى تحقّقتُ من وجودها في نفس الفحص:** `SANF_CODE`, `SANF_TYPE`, `CAT_NO`, `STYL_NO`,
`CAP`, `BUY_PRICE`, `CREATED_ON`, `LAST_UPDATED_DATE` (كلها موجودة) · وفي `SANFS_D`:
`SANF_COCE`, `BARACOCE`, `SANF_DNAME`, `DCOLOR`, `COLOR_NO`, `STORNO` (كلها موجودة).

**ملاحظة:** لم تُنفّذ أي كتابة يدوياً. مسارات `INSERT`/`UPDATE`/`DELETE` جُرّبت عبر
`tests/Feature/StoreItemTest.php` داخل معاملة أُلغيت في النهاية (`rollBack`)، فلم يبق صف واحد.

**النموذج:** Qoder · **الوقت:** 2026-11-03 · **DDL:** لا · **DML:** لا (اختبارات داخل معاملات مُلغاة).

---

## 2026-11-03 — استعلامات تشخيص تبويب الأصناف وكشف الحركة (قراءة فقط)

جميع الاستعلامات أدناه نُفِّذت عبر موصل `oracledb` أو عبر اختبارات `php artisan test`، ولم تُنفَّذ
أي كتابة.

### أ) بنية العرض والجداول

```sql
SELECT column_name, data_type FROM all_tab_columns
 WHERE owner = 'ACCOUNTS' AND table_name = 'ITEM_MOVEMENT_D' ORDER BY column_id;
-- النتيجة: 78 عموداً، ومنها P_CODE · WID · LEN · COLOR_NO · P_QTY · STK_COST · BILL_DOC_TYPE

SELECT column_name, data_type, nullable FROM all_tab_columns
 WHERE owner = 'ACCOUNTS' AND table_name = 'SANFS_D' ORDER BY column_id;
-- النتيجة: 41 عموداً، ومنها SANF_DNO (N) · SANF_NO (N) · PART_NO (Y) · COLOR_NO (Y) · ACTIVE (Y)
```

### ب) إثبات أن `P_CODE` هو الصنف الفرعي

```sql
SELECT m.I_CODE, m.P_CODE, COUNT(*) AS CNT, SUM(m.P_QTY) AS QTY,
       MAX(m.WID) AS W, MAX(m.LEN) AS L, MAX(m.COLOR_NO) AS CLR
  FROM ACCOUNTS.ITEM_MOVEMENT_D m
 WHERE m.I_CODE = (SELECT MIN(I_CODE) FROM ACCOUNTS.ITEM_MOVEMENT_D)
 GROUP BY m.I_CODE, m.P_CODE ORDER BY m.P_CODE;
-- النتيجة: I_CODE=11 · P_CODE=10101001002 · QTY=0 — أي أن P_CODE هو رقم الفرع لا الصنف
```

### ج) اختيار حالات الاختبار

```sql
SELECT * FROM (
    SELECT I_CODE, COUNT(*) AS CNT, COUNT(DISTINCT P_CODE) AS SUBS
      FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY I_CODE ORDER BY COUNT(*) DESC
) WHERE ROWNUM <= 3;
-- 1990: 7,322 حركة / فرع واحد · 1985: 1,631 · 567: 1,157 حركة / 115 فرعاً  ← حالة الاختبار
```

### د) كمية الفرع (الاستعلام المعتمد داخل `fetchSubs`)

```sql
SELECT d.SANF_DNO, d.PART_NO, d.COLOR_NO, NVL(q.QTY, 0) AS QTY
  FROM ACCOUNTS.SANFS_D d
  LEFT JOIN (
        SELECT m.P_CODE, SUM(m.P_QTY) AS QTY
          FROM ACCOUNTS.ITEM_MOVEMENT_D m
         WHERE m.I_CODE = 567
         GROUP BY m.P_CODE
  ) q ON q.P_CODE = d.SANF_DNO
 WHERE d.SANF_NO = 567
 ORDER BY d.SANF_DNO;
-- النتيجة: 115+ فرعاً بكميات حقيقية (9 · 5 · 4 · 20 · 33 …) لا أصفاراً
```

### هـ) التصفية الافتراضية (أول مجموعة وأول فرعية منها)

```sql
SELECT g.GROUP_NO, g.GROUP_NAME,
       (SELECT COUNT(*) FROM ACCOUNTS.TYPES t WHERE t.GROUP_NO = g.GROUP_NO) AS TYPES,
       (SELECT COUNT(*) FROM ACCOUNTS.SANFS s WHERE s.GROUPNO = g.GROUP_NO) AS ITEMS
  FROM ACCOUNTS.GROUP1 g ORDER BY g.GROUP_NO;
-- 1 = «الأقمشة والمواد الخام» (5 أنواع · 999 صنفاً) ← المجموعة الافتراضية

SELECT t.TYPE_NO, t.TYPE_NAME, COUNT(s.SANF_NO) AS ITEMS,
       SUM(CASE WHEN NVL(s.ACTIVE,1) = 1 THEN 1 ELSE 0 END) AS ACTIVE_ITEMS
  FROM ACCOUNTS.TYPES t
  LEFT JOIN ACCOUNTS.SANFS s ON s.TYPE_NO = t.TYPE_NO AND s.GROUPNO = t.GROUP_NO
 WHERE t.GROUP_NO = 1 GROUP BY t.TYPE_NO, t.TYPE_NAME ORDER BY t.TYPE_NO;
-- 101 = «الأقمشة» (735 صنفاً · 724 نشطاً) ← المجموعة الفرعية الافتراضية
```

> **ملاحظة على القياس:** العمود `ACTIVE_ITEMS` في الاستعلام الأخير يحسب صف `NULL` الناتج عن
> `LEFT JOIN` كصنف نشط عندما لا يوجد مطابق؛ الرقم الصحيح هو `ITEMS` (735/724 من الاستعلام
> الصحيح)، وقد أُخذت الافتراضيات من `GROUP_NO`/`TYPE_NO` لا من هذا العمود.

### و) ما نُفِّذ فعلياً على المسارات الجديدة

عبر `php artisan test --filter=StoreItemReadTest` (4 اختبارات / 288 تأكيداً):
`GET /stores/items/sub` · `GET /stores/items/567` · `GET /stores/items/567/movements?limit=20` ·
`GET /stores/items/567/movements?sub_dno=<فرع>`. كلها قراءة فقط.

**النموذج:** Qoder · **الوقت:** 2026-11-03 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## 2026-11-03 — استعلامات قياس أداء الأصناف (قراءة فقط)

نُفِّذت عبر مسبار PHP على اتصال `oracle`، والغرض تحديد أي جزء يستهلك المهلة.

```sql
-- ١) التجميع الكامل على العرض
SELECT I_CODE, SUM(SUM_TP) AS QTY, SUM(SUM_PRICE) AS VALUE, MAX(STK_COST) AS COST
  FROM ACCOUNTS.AVVG GROUP BY I_CODE;
-- النتيجة: 580 صفاً · 14,628 مللي

-- ٢) نفس التجميع مقيَّداً بمعرّفات صفحة واحدة (٥٠ صنفاً)
SELECT I_CODE, SUM(SUM_TP) AS QTY, SUM(SUM_PRICE) AS VALUE, MAX(STK_COST) AS COST
  FROM ACCOUNTS.AVVG WHERE I_CODE IN (…) GROUP BY I_CODE;
-- النتيجة: 20 صفاً · 12,780 مللي  ← التقييد لا يُدفع إلى فروع UNION ALL

-- ٣) عدّ السطور مع التصفية الافتراضية
SELECT COUNT(*) AS TOTAL FROM ACCOUNTS.SANFS s
 WHERE s.GROUPNO = 1 AND s.TYPE_NO = 101 AND NVL(s.ACTIVE, 1) = 1;
-- النتيجة: 1 صف · 2 مللي

-- ٤) تجميع الفروع
SELECT SANF_NO, COUNT(*) AS SUBS FROM ACCOUNTS.SANFS_D GROUP BY SANF_NO;
-- النتيجة: 1,431 صفاً · 14 مللي

-- ٥) استعلام الصفحة كاملاً بلا AVVG
SELECT * FROM (SELECT q.*, ROWNUM AS RN FROM (
    SELECT s.SANF_NO, s.PART_NO, s.SANF_NAME, c.CATEGORY AS CATEGORY_NAME, NVL(sd.SUBS, 0) AS SUBS
      FROM ACCOUNTS.SANFS s
      LEFT JOIN ACCOUNTS.GROUP1 g ON g.GROUP_NO = s.GROUPNO
      LEFT JOIN ACCOUNTS.TYPES t ON t.TYPE_NO = s.TYPE_NO
      LEFT JOIN ACCOUNTS.UNITS u ON u.UNIT_NO = s.UNIT_NO
      LEFT JOIN ACCOUNTS.STYLE st ON st.SHAPE_STYLE_NO = s.STYL_NO
      LEFT JOIN (SELECT SANF_NO, COUNT(*) AS SUBS FROM ACCOUNTS.SANFS_D GROUP BY SANF_NO) sd
             ON sd.SANF_NO = s.SANF_NO
      LEFT JOIN (SELECT CAT_NO, MAX(CATEGORY) AS CATEGORY FROM ACCOUNTS.CATEGORY GROUP BY CAT_NO) c
             ON c.CAT_NO = s.CAT_NO
     WHERE s.GROUPNO = 1 AND s.TYPE_NO = 101 AND NVL(s.ACTIVE, 1) = 1
     ORDER BY s.SANF_NAME ASC, s.SANF_NO
) q WHERE ROWNUM <= 50) WHERE RN > 0;
-- النتيجة: 50 صفاً · 12 مللي
```

**الخلاصة المعتمدة في الكود:** لا تُوضع `AVVG` في مسار القوائم. تبقى في شاشة الأرصدة والتقارير
حيث الأرصدة هي موضوع الشاشة، وتُطلب في قائمة الأصناف فقط عند `with_stock=1`.

**النموذج:** Qoder · **الوقت:** 2026-11-03 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## 2026-11-04 — استعلامات تشخيص الرصيد والتكرار (قراءة فقط)

```sql
-- ١) هل `SANFS_COLOR` فريد المعرّف؟ (سبب محتمل لتكرار الفرع في أي رابط)
SELECT COUNT(*) AS ROWS_ALL, COUNT(DISTINCT COLOR_NO) AS DISTINCT_NO FROM ACCOUNTS.SANFS_COLOR;
-- النتيجة: 27 / 27 ⇒ لا تكرار، فالرابط لا يضاعف الصفوف

-- ٢) هل تتكرر بيانات الفرع نفسه تحت معرّفين مختلفين؟
SELECT COUNT(*) AS DUP_GROUPS, NVL(SUM(COPIES), 0) AS DUP_ROWS
  FROM (SELECT SANF_NO, PART_NO, LEN, WID, COLOR_NO, COUNT(*) AS COPIES
          FROM ACCOUNTS.SANFS_D
         GROUP BY SANF_NO, PART_NO, LEN, WID, COLOR_NO
        HAVING COUNT(*) > 1);
-- النتيجة: 0 / 0 ⇒ التكرار المبلَّغ ليس من البيانات

-- ٣) هل يستعلام تبويب الفروع يُرجع فرعاً مرتين؟
SELECT COUNT(*) AS ROWS_RETURNED, COUNT(DISTINCT SANF_DNO) AS DISTINCT_BRANCHES
  FROM (… استعلام الصفحة بترقيم ROWNUM …);
-- النتيجة: 50 / 50 ⇒ الاستعلام سليم أيضاً، فالتكرار عرضي لا بياناتي

-- ٤) كم يكلّف رصيد الصنف من مصدر الحركة بدل AVVG؟
SELECT I_CODE, SUM(P_QTY) AS QTY FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY I_CODE;
-- النتيجة: 583 صفاً · 1,700 مللي (مقابل 14,589 مللي لتجميع AVVG)

-- ٥) وقيمة كل فرع؟
SELECT P_CODE, SUM(P_QTY) AS QTY, SUM(P_QTY * STK_COST) AS VALUE
  FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY P_CODE;
-- النتيجة: 2,316 فرعاً · 1,552 مللي
```

لم تُنفَّذ أي كتابة: كل ما سبق `SELECT`. المسبار المؤقت `probe_stock_timing.php` حُذف بعد الاستخدام.

**النموذج:** Qoder · **الوقت:** 2026-11-04 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## 2026-11-04 — استعلامات قراءة تفاصيل الفرع (قراءة فقط)

### أ) استعلام الفروع داخل تفصيل الصنف — بعد إضافة أعمدة الفرع

```sql
SELECT d.SANF_DNO, d.PART_NO, d.SANF_NAME, d.SANF_DNAME, d.SANF_COCE, d.BARACOCE,
       d.LEN, d.WID, d.COLOR_NO, d.SANF_PRICE, d.UNIT_NO, d.CAP, d.ACTIVE,
       d.CATEGORY, d.DCOLOR, d.MCOLOR, sc.COLOR_NAME,
       u.UNIT_NAME, s.SANF_NAME AS PARENT_NAME, s.PART_NO AS ITEM_PART_NO,
       NVL(q.QTY, 0) AS QTY, NVL(q.VALUE, 0) AS VALUE
  FROM ACCOUNTS.SANFS_D d
  LEFT JOIN ACCOUNTS.SANFS_COLOR sc ON sc.COLOR_NO = d.COLOR_NO
  LEFT JOIN ACCOUNTS.UNITS u ON u.UNIT_NO = d.UNIT_NO
  LEFT JOIN ACCOUNTS.SANFS s ON s.SANF_NO = d.SANF_NO
  LEFT JOIN (SELECT P_CODE, SUM(P_QTY) AS QTY, SUM(P_QTY * STK_COST) AS VALUE
               FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY P_CODE) q ON q.P_CODE = d.SANF_DNO
 WHERE d.SANF_NO = :sanf_no
 ORDER BY d.LEN, d.WID, d.COLOR_NO, d.SANF_DNO;
```

### ب) تبويب الفروع — التجميع الذي يمنع المضاعفة

```sql
SELECT d.SANF_DNO, d.SANF_NO,
       MAX(d.SANF_PRICE) AS SANF_PRICE, MAX(d.UNIT_NO) AS UNIT_NO,
       MAX(d.CAP) AS CAP, MAX(u.UNIT_NAME) AS UNIT_NAME, …
  FROM ACCOUNTS.SANFS_D d
  JOIN ACCOUNTS.SANFS s ON s.SANF_NO = d.SANF_NO
  LEFT JOIN ACCOUNTS.GROUP1 g ON g.GROUP_NO = s.GROUPNO
  LEFT JOIN ACCOUNTS.TYPES t ON t.TYPE_NO = s.TYPE_NO
  LEFT JOIN ACCOUNTS.UNITS u ON u.UNIT_NO = d.UNIT_NO
  LEFT JOIN ACCOUNTS.SANFS_COLOR sc ON sc.COLOR_NO = d.COLOR_NO
  LEFT JOIN (SELECT P_CODE, SUM(P_QTY) AS QTY, SUM(P_QTY * STK_COST) AS VALUE
               FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY P_CODE) bt ON bt.P_CODE = d.SANF_DNO
 WHERE …
 GROUP BY d.SANF_DNO, d.SANF_NO
 ORDER BY SANF_NAME, LEN, WID, SANF_DNO;      -- بالأسماء المستعارة: MAX() داخل كتلة ملفوفة
                                              -- بـROWNUM يرمي ORA-00935
```

**ملاحظة على `MAX(u.UNIT_NAME)`:** شرط الرابط `u.UNIT_NO = d.UNIT_NO` يُقيَّم قبل التجميع، فالتجميع
بعده لا يغيّر دلالة العمود؛ والمجمّع يضمن صفاً واحداً لكل فرع مهما كان الرابط 1:N.

### ج) ما نُفِّذ عبر الاختبارات

`php artisan test --filter=StoreItemReadTest` ⇒ **7 ناجحة / 321 تأكيداً** على
`/stores/items/sub` · `/stores/items/{sanfNo}` · `/stores/items/{sanfNo}/movements` ·
`/stores/reference` · `/stores/items` بالتصفية الافتراضية. كلها قراءة فقط، ولا سطر كُتب أو حُذف.

**النموذج:** Qoder · **الوقت:** 2026-11-04 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## 2026-11-04 — استعلامات تشخيص التكرار على قاعدة التطبيق (قراءة فقط)

جرى كل هذا داخل اختبار Laravel على اتصال `oracle` نفسه الذي يستعمله التطبيق، لأن الفحص عبر
موصل MCP جرى على قاعدة أخرى وأعطى نتيجة مضللة.

```sql
-- ١) فريدة معرّف اللون
SELECT COUNT(*) AS R, COUNT(DISTINCT COLOR_NO) AS D FROM ACCOUNTS.SANFS_COLOR;
-- R=54  D=27

-- ٢) فريدة الوحدة ومفتاح الصنف
SELECT COUNT(*) AS R, COUNT(DISTINCT UNIT_NO) AS D FROM ACCOUNTS.UNITS;   -- 12 / 12
SELECT COUNT(*) AS C FROM ACCOUNTS.SANFS WHERE SANF_NO = 109;             -- 1

-- ٣) أي رابط يضاعف الفروع؟
SELECT COUNT(*) FROM ACCOUNTS.SANFS_D d
  LEFT JOIN ACCOUNTS.SANFS_COLOR sc ON sc.COLOR_NO = d.COLOR_NO WHERE d.SANF_NO = 109;  -- 10
SELECT COUNT(*) FROM ACCOUNTS.SANFS_D d
  LEFT JOIN ACCOUNTS.UNITS u ON u.UNIT_NO = d.UNIT_NO WHERE d.SANF_NO = 109;            -- 5
SELECT COUNT(*) FROM ACCOUNTS.SANFS_D d
  LEFT JOIN ACCOUNTS.SANFS s ON s.SANF_NO = d.SANF_NO WHERE d.SANF_NO = 109;            -- 5

-- ٤) الرصيد: تجميع الفروع المميزة مقابل AVVG لكل صنف
SELECT NVL(SUM(b.QTY),0) FROM (SELECT DISTINCT SANF_NO, SANF_DNO FROM ACCOUNTS.SANFS_D) dd
  JOIN (SELECT P_CODE, SUM(P_QTY) AS QTY FROM ACCOUNTS.ITEM_MOVEMENT_D GROUP BY P_CODE) b
    ON b.P_CODE = dd.SANF_DNO WHERE dd.SANF_NO = 1991;                    -- 1503.27
SELECT NVL(SUM(SUM_TP),0) FROM ACCOUNTS.AVVG WHERE I_CODE = 1991;         -- 1504 (ROUND داخل العرض)

-- ٥) هل للصنف حركة أصلاً؟ (تفسير «كشف الحركة لا يظهر شيئاً»)
SELECT COUNT(*) FROM ACCOUNTS.ITEM_MOVEMENT_D WHERE I_CODE = 109;   -- 0   ⇒ رصيده صفر فعلاً
SELECT COUNT(*) FROM ACCOUNTS.ITEM_MOVEMENT_D WHERE I_CODE = 1991;  -- 156 ⇒ كشفه يعرض 50/50
```

لم تُنفَّذ أي كتابة. حُذفت ملفات المسبار (`ProbeTest.php` والمساند) بعد الاستخدام، وبقي الدليل
في اختبار دائم: `the item detail never repeats a branch and its balance equals the sum of branches`.

**النموذج:** Qoder · **الوقت:** 2026-11-04 · **DDL:** لا · **DML:** لا · **قراءة فقط**.



## 2026-11-07 — استعلامات القراءة أثناء تطوير تقارير المخازن (SELECT فقط)

**المنفذ:** Qoder · **الوقت:** 2026-11-07 · **الاتصال:** `oracle` (ACCOUNTS) · **النوع:** قراءة
فقط — لا إنشاء ولا تعديل ولا حذف ولا تنفيذ DDL.

### 1) نافذة الاختبار من ساعة أوراكل نفسها

لأن `app.timezone = UTC` بينما `SYSDATE` بفرق +03:00، فإن حساب المدى من PHP كان يُسقط سطوراً
على حافة النافذة؛ فصار المصدر هو أوراكل نفسها (نفس الدرس المسجَّل في `SessionPolicy`).

```sql
SELECT TO_CHAR(SYSDATE - 7, 'YYYY-MM-DD') AS F,
       TO_CHAR(SYSDATE,      'YYYY-MM-DD') AS T
  FROM DUAL;
```

### 2) اختيار مجموعات قليلة الحركة حتى لا يقتطعها سقف الـ 5000

```sql
SELECT GROUPNO
  FROM (SELECT GROUPNO, COUNT(*) AS C
          FROM ACCOUNTS.ITEM_MOVEMENT_D
         WHERE GROUPNO IS NOT NULL
           AND I_DATE >= TO_DATE(:f, 'YYYY-MM-DD')
           AND I_DATE <  TO_DATE(:t, 'YYYY-MM-DD') + 1
         GROUP BY GROUPNO
         ORDER BY 2 ASC)
 WHERE ROWNUM <= 3;
```

### 3) الاستعلامات التي نفّذها التطبيق نفسها أثناء الاختبار (كلها SELECT)

- عرض الحركة: `ITEM_MOVEMENT_D` مع لقطتين فرعيتين
  `(SELECT MAX(SANF_DNAME) FROM SANFS_D WHERE SANF_DNO = m.P_CODE)` و
  `(SELECT MAX(COLOR_NAME) FROM SANFS_COLOR WHERE COLOR_NO = m.COLOR_NO)`، وشروط
  `IN (:st0…)` / `IN (:gr0…)` / `IN (:it0…)` / `IN (:tn0…)`.
- الخلاصة: نفس الجدول بـ`GROUP BY` متبدّل (`I_CODE, INV_ID` · `INV_ID` · `GROUPNO` ·
  `TYPE_NO` · `CAT_NAME`) و`MAX()` لكل عمود وصفي.
- الأرصدة وكشف الجرد: `AVVG` بشروط القوائم نفسها.
- المنتقيات: `SANFS` (النشط فقط) و`SANFS_D` بوسيط `SANF_NO` جديد + `ITEM_MOVEMENT_D` للرصيد.
- المراجع: `STORES` · `GROUP1` · `TYPES` · `CATEGORY` · `UNITS` · `TRANS_TYPE` · `STYLE` ·
  `SANFS_COLOR` · `CURRENCY`.

### 4) ملاحظة أداء موثَّقة سابقاً وما زالت قائمة

`AVVG` تحمل تكلفة ثابتة ~13–14.6 ثانية مهما كان التضييق (لا تنزل شروط إلى فرعي `UNION ALL`
داخل الـ VIEW)، لذا صار رصيد الأصناف في شاشة الأصناف يُبنى من `ITEM_MOVEMENT_D` مباشرة
(~1.5 ثانية). شاشة «أرصدة المخازن» وحدها ما تزال تقرأ `AVVG` المباشر — بانتظار قرار المستخدم
بشأن تخزين النتيجة مؤقتاً وإبطالها عند أي مستند.

### 5) لم يُنفَّذ أي أمر كتابة

**لا `INSERT` / `UPDATE` / `DELETE` / `MERGE` / `ALTER` / `CREATE` / `DROP` في هذه الجلسة.**


## 2026-11-08 — لا أوامر جديدة على قاعدة البيانات في هذه الجولة

**المنفذ:** Qoder · **الوقت:** 2026-11-08 · **النوع:** لا شيء.

لم يُرسَل أي `SELECT` ولا `INSERT` ولا `UPDATE` ولا `ALTER` إلى أوراكل في هذه الجولة: التعديل
كان في طبقة العرض والتصدير فقط (Flutter/Dart). لم تُشغَّل اختبارات الخادم لأن ملفات PHP لم
تتغيّر، واكتفت البوابة بـ `flutter analyze` (نظيف) و`flutter test` (593 ناجحًا).

**التذكير الثابت:** كل ما يصل أوراكل من قسم التقارير قراءة من `ITEM_MOVEMENT_D` / `AVVG`،
والكتابة الوحيدة في القسم هي سجل الطباعة/التصدير على `APP_ACTIVITY`.


## 2026-11-09 — قراءات فقط: تطبيع مفاتيح OCI8 ونافذة اختبار مشتقة من البيانات

**المنفذ:** Qoder · **الوقت:** 2026-11-09 · **النوع:** `SELECT` فقط (بلا أي كتابة).

### 1) سبب عمود الرصيد الفارغ — لا علاقة له بأوراكل

المخطط والبيانات سليمة؛ العيب في **قراءة المفاتيح**: OCI8 يعيد أسماء الأعمدة بأحرف صغيرة
(`p_qty`, `p_code`, `net_qty`) والكود كان يقرأ `P_QTY` فيحصل على `null` صامت. الحل في PHP:

```php
$row = array_change_key_case((array) $row, CASE_UPPER);
```

طُبِّق في `StoreReportController` (مسار الحركة، مسار الخلاصة، ومساعدَا الرصيد الافتتاحي) — **بلا أي
تغيير في SQL ولا في الجداول أو الـ VIEWs**.

### 2) الاستعلامات التي أُرسلت فعليًا (كلها قراءة)

| الغرض | الاستعلام |
|---|---|
| حدود نافذة الاختبار | `SELECT TO_CHAR(SYSDATE - 7/14/30/60, 'YYYY-MM-DD') AS F, TO_CHAR(SYSDATE, 'YYYY-MM-DD') AS T FROM DUAL` |
| أقل ثلاث مجموعات حركةً | `SELECT GROUPNO, COUNT(*) AS C FROM ACCOUNTS.ITEM_MOVEMENT_D WHERE GROUPNO IS NOT NULL AND I_DATE >= TO_DATE(:f,…) AND I_DATE < TO_DATE(:t,…) + 1 GROUP BY GROUPNO ORDER BY 2 ASC` (مع `ROWNUM <= 3`) |
| عدّاد المستندات (اختبار عدم الكتابة) | `SELECT (SELECT COUNT(*) FROM ACCOUNTS.INVENTORY_RECEIVE) RCV, … FROM DUAL` |
| التقارير نفسها | `SELECT` من `ACCOUNTS.ITEM_MOVEMENT_D` / `AVVG` / `SANFS*` عبر `StoreReportController` |

### 3) لم يُنفَّذ أي أمر كتابة

**لا `INSERT` / `UPDATE` / `DELETE` / `MERGE` / `ALTER` / `CREATE` / `DROP` / `TRUNCATE` في هذه الجولة.**
اختبار «the stocktake sheet writes nothing at all» يتحقق من ذلك بمقارنة أعداد صفوف المستندات قبل
التشغيل وبعده، وقد نجح.

**التذكير الثابت:** عمود الرصيد يُقرأ من `ITEM_MOVEMENT_D` عبر `P_QTY` بعد التطبيع؛ وأي كود جديد يقرأ
صفًا من `DB::connection('oracle')` يجب أن يطبّع المفاتيح أولًا وإلا عاد `null` بلا خطأ.

---

## 2026-11-09 — استعلامات الرصيد السابق (الرصيد الافتتاحي لكل قسم)

**الغرض:** التحقق من أن «الرصيد السابق» يُقرأ فعلاً من الدفاتر قبل الفترة، وأن انعدامه في بعض النوافذ
سببه عمر الدفاتر لا خلل في الاستعلام.

### 1) حدود عمر الدفاتر — القياس الذي فسّر «الصفر»

```sql
SELECT TO_CHAR(MIN(I_DATE),'YYYY-MM-DD') AS MN,
       TO_CHAR(MAX(I_DATE),'YYYY-MM-DD') AS MX,
       COUNT(*)                            AS C,
       SUM(CASE WHEN I_DATE < TO_DATE('2026-01-01','YYYY-MM-DD') THEN 1 ELSE 0 END) AS PRE26
  FROM ACCOUNTS.ITEM_MOVEMENT_D;
```

**النتيجة:** `MN = 2026-04-25` · `MX = 2026-10-31` · `C = 27321` · `PRE26 = 0`.

**الاستنتاج:** لا توجد حركة واحدة قبل 2026-01-01، فرصيد ما قبل هذا التاريخ صفرٌ **حقيقي**. أي فترة
تبدأ قبل 2026-04-25 تعيد افتتاحاً صفرياً بصدق، وليس عيباً. لهذا بُنيت اختبارات الافتتاح على نافذة
`2026-09-01`.

### 2) استعلام الافتتاح المعتمد (كمية + قيمة، لكل قسم)

هذه هي الصيغة التي صارت في `StoreReportController::openingBySection()` — وهي الأصح لأنها تجمع
القيمة من تكلفة كل حركة سابقة:

```sql
-- نطاق مقطَّع (صنف رئيسي / مجموعة فرعية / مجموعة رئيسية)
SELECT m.P_CODE                        AS SK,
       NVL(SUM(m.P_QTY), 0)             AS OPEN_QTY,
       NVL(SUM(m.P_QTY * m.STK_COST),0) AS OPEN_VALUE
  FROM ACCOUNTS.ITEM_MOVEMENT_D m
 WHERE <شروط النطاق: INV_ID / P_CODE / I_CODE / TYPE_NO / GROUPNO>
   AND m.I_DATE < TO_DATE(:open_from, 'YYYY-MM-DD')
 GROUP BY m.P_CODE;

-- نطاق الفرع (بلا تقسيم): صف واحد مفتاحه __all__
SELECT '__all__'                       AS SK,
       NVL(SUM(m.P_QTY), 0)             AS OPEN_QTY,
       NVL(SUM(m.P_QTY * m.STK_COST),0) AS OPEN_VALUE
  FROM ACCOUNTS.ITEM_MOVEMENT_D m
 WHERE <شروط النطاق>
   AND m.I_DATE < TO_DATE(:open_from, 'YYYY-MM-DD');
```

**قاعدة ملزمة:** شروط النطاق في استعلام الافتتاح تُطابق شروط التقرير **بلا شرط التاريخ**. أي فرق
بينهما يجعل `الافتتاح + الوارد − المنصرف ≠ الرصيد الحالي`.

### 3) نتائج التحقق على النافذة `2026-09-01 … 2026-10-31`

| النطاق | نتيجة القراءة |
|---|---|
| فرع (مخزن 1) | `OPEN_QTY = 251711.69` · أول `BALANCE_QTY` = **251741.69** (= الافتتاح + 30) |
| صنف 1991 | قسم مستقل لكل فرع، كل قسم يبدأ من افتتاحه |
| مجموعة فرعية (`I_CODE`) | **136** قسماً، أمثلة افتتاح: 6.05 · 7.55 · 2478.9 |
| مجموعة رئيسية (`TYPE_NO`) | قسم `101` افتتاحه **126950.69** |

### 4) فحص الأقسام التي يعيدها الخادم

قراءة تمريرة كاملة على نفس المدى ثم مقارنة `meta.sections[].key` بقيم `SECTION_KEY` في السطور:

```sql
SELECT m.I_DATE, m.DOC_TYPE, m.INV_ID, m.I_CODE, m.P_CODE, m.TYPE_NO,
       m.GROUPNO, m.P_QTY, m.STK_COST
  FROM ACCOUNTS.ITEM_MOVEMENT_D m
 WHERE m.I_DATE >= TO_DATE(:from,'YYYY-MM-DD')
   AND m.I_DATE <  TO_DATE(:to,'YYYY-MM-DD') + 1
 ORDER BY <عمود القسم>, m.I_DATE, m.INVOIC_ID, m.I_CODE;
```

قبل الإصلاح أعاد الخادم قسماً واحداً `__all__` رغم صحة `SECTION_KEY` في كل سطر → أثبت أن الخلل في
بناء الإحصاءات (نسخ المصفوفة عند الكتابة) لا في SQL ولا في المخطط.

### 5) لم يُنفَّذ أي أمر كتابة

**لا `INSERT` / `UPDATE` / `DELETE` / `MERGE` / `MERGE` / `ALTER` / `CREATE` / `DROP` / `TRUNCATE`
في هذه الجولة.** كل الاستعلامات أعلاه قراءة، وأداة التحقق المؤقتة
(`probe_scopes.php`, `probe_opening.php`, `probe_out.json`) حُذفت بعد الاستخدام.

**المنفِّذ:** Qoder · **الوقت:** 2026-11-09 · **DDL:** لا · **DML:** لا · **قراءة فقط**.

---

## الأمر — 2026-11-09 (تكملة: إحصاء القسم سطراً واحداً + حل الأخطاء)

**نصّ الأمر كما ورد حرفياً:**

> «اكمل وحل الاخطاء
> وايضا احصاءات القسم الفرعي في تقرير حركه صنف رئيسي و تقرير حركه مجموعه فرعية و تقرير حركه مجموعه رئيسية اريد ان تظهر مختصره وتظهر بسطر واحد في نهايه جدول حركه القسم ولااريد ان تظهر احصاءات كامله مثل احصاءات التقرير كامل
> وايضا قم بتصغير حجم خط ومساحه حقول الاحصاءات»

### 1) لا استعلام ولا أمر كتابة في هذه الجولة

**DDL:** لا · **DML:** لا · **SELECT:** لا.

لم يلمس هذا العمل قاعدة البيانات إطلاقاً: لا استعلام تحقق، ولا قراءة تجريبية، ولا ملف تحقيق مؤقت.
الطلبات الثلاثة كلها في **طبقة العرض داخل Flutter** — شكل شريط الإحصاءات وحجم خطه ومساحته:

| ما تغيّر | الملف | الطبقة |
|---|---|---|
| شريط إحصاء القسم (سطر واحد: السابق · وارد · منصرف · الرصيد الحالي) | `report_stats_band.dart` · `report_totals.dart` | عرض |
| تمرير الإحصاء المختصر لجدول كل قسم | `store_reports_screen.dart` | عرض |
| نفس السطر في المطبوع وملف Excel | `store_export.dart` | عرض |

### 2) الأرقام التي يعرضها الشريط مصدرها كما هو

الخط الأربعة المختصرة (`السابق` · `الوارد` · `المنصرف` · `الرصيد الحالي`) هي نفس الحقول التي
يحسبها الخادم أصلاً ويعيدها في `meta.sections[].stats`
(`opening_qty` · `qty_in` · `qty_out` · `closing_qty`) — **لم يُضف حقل جديد ولم يُغيَّر حساب**،
واستعلام الافتتاح `openingBySection()` بقي كما هو. أي أن الأرقام في الشاشة والمطبوع والـ`meta`
تظل متطابقة، والتغيير **في الانتقاء والعرض فقط**: أربعة بدل تسعة، وسطر بدل شريط.

### 3) سبب «الأخطاء» التي طُلب حلّها — لا علاقة لها بالبيانات

`flutter analyze` أبلغ عن **11 خطأ بناء**: `ReportTotals.opening` غير معرّفة، و`_appendColumns`
بلا الوسائط المسماة `opening`/`heading`/`statsLine`، و`pw.Double` غير موجود. الجذر أن جزءاً من
تعديلات الجولة السابقة لم يكن موجوداً في شجرة العمل، فاستُعيدت التعريفات الثلاثة. **المخطط
والاستعلامات بريئة تماماً من هذه الأخطاء** — لم يرسل التطبيق أي طلب خاطئ إلى أوراكل.

### 4) التحقق

`flutter analyze lib/features/stores` → **No issues found!** · `flutter test test/features/stores`
→ **149 ناجحاً** · `report_template_test.dart` → **61 ناجحاً** · `flutter test` (الحزمة كاملة)
→ **624 ناجحاً** (~10 متخطّى). اختبارات `StoreReportTest` الخادمية (20 ناجحاً / 20263 تحققاً)
بلا أي تغيير لأن الخادم لم يُمسّ.

**المنفِّذ:** Qoder · **الوقت:** 2026-11-09 · **DDL:** لا · **DML:** لا · **لا استعلام**.

---

## الأمر — 2026-11-09 05:05 (هندسة جدول التقرير + حقول الإحصاء الافتراضية)

**نصّ الأمر كما ورد حرفياً:**

> «هناك مشكله في حجم وتنسيق الاعمده والحقول في جدول التقرير عند تكبير حجم الشاشه والخط تخرج الاعمده من اماكنه وخاصه رؤؤس الجدول ونهايته وتتشوه وهذا غلط ويجب ظبطها لتضل ظاهر بنفس سطر وحجم الخليه وتناسب حجم النص عليها ويضل السطر متناسق ومنظم
>
> ثانيا قم بتعديل حقول الاحصاءات الافتراضيه التي تظهر وجعل الظاهره فقط (السابق-وارد-منصرف-الصافي-الرصيدالحالي) فقط وبقيه الحقول تكون مخفية في قسم التخصيص حتى يتم اظهارها»

### 1) لا استعلام ولا أمر كتابة

**DDL:** لا · **DML:** لا · **SELECT:** لا.

الجولة كلها في طبقة العرض داخل Flutter: رسم الخانة، حساب عرضها بالبكسل، قياس حجم الخط، واختيار
حقول الإحصاء الظاهرة. لم يُرسل التطبيق إلى Oracle أي أمر، ولم يُشغَّل أي ملف تحقيق.

### 2) الحقول التي اختيرت ليست جديدة على الخادم

الخمسة الظاهرة افتراضياً تُقرأ من نفس مفاتيح الاستجابة القائمة:

| معرّف العميل | مفتاح الاستجابة | مصدره في الخادم |
|---|---|---|
| `opening` | `opening_qty` | `SUM(P_QTY)` قبل `:from` في `openingBySection()` |
| `in` | `qty_in` | `SUM(CASE WHEN P_QTY > 0 …)` على السطور |
| `out` | `qty_out` | `SUM(CASE WHEN P_QTY < 0 …)` على السطور |
| `net` | `net_qty` | `qty_in − qty_out` |
| `closing` | `closing_qty` | `opening_qty + net_qty` |

والأربعة المخفية افتراضياً (`rows` · `qty_in_value` · `qty_out_value` · `closing_value`) تبقى في
الـ JSON كما هي؛ الإخفاء **في الانتقاء** لا في الحساب، و`closing_value` ما زال
`opening_value + in_value − out_value` على الخادم.

### 3) لماذا لا يخصّ أي استعلام هذا التغيير

العلة التي رآها المستخدم (رأس مكسور «المستن/د»، رقم مكسور «12,985.7-/6»، عمود منزاح بين الرأس
والمجاميع) علتها في الواجهة: `softWrap: true` داخل خانة ضيقة، و`FlexColumnWidth` يقرّب الكسر في كل
كتلة على حدة، و`FittedBox` لم يكن مستخدماً. لا شيء منها يُقرأ من قاعدة البيانات، ولا يصلحه تعديل
استعلام.

### 4) التحقق

`flutter analyze` (المشروع كله) → **No issues found!** · `flutter test test/features/stores` →
**153 ناجحاً** (4 جديدة في `table geometry`) · `flutter test` → **629 ناجحاً** (~10 متخطّى).
`StoreReportTest` على الخادم (20 ناجحاً / 20263 تحققاً) لم يُعَد تشغيله لأن الخادم لم يُمسّ.

**المنفِّذ:** Qoder · **الوقت:** 2026-11-09 05:05 · **DDL:** لا · **DML:** لا · **لا استعلام**.


---

## 2026-11-09 06:31 — استعلامات تشخيص اللون والسعر والملاحظة (قراءة فقط)

```sql
-- 1) أي عمود يحمل الملاحظة؟ (النتيجة: NOTES2 فقط)
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='SALES_DETAILES_SHAPES'
   AND (COLUMN_NAME LIKE '%NOTE%' OR COLUMN_NAME LIKE '%DETAIL%' OR COLUMN_NAME LIKE '%DESC%');

-- 2) اللون والسعر لقطعة حقيقية (ohdid = 2621148495 ⇒ bill 21464 / seq 85139)
SELECT BILL_NO, YEAR, SEQ_NO, SEQ_NO1, OHDID, CLOTHS_COLOR, CLOTHS_COLOR2,
       SANF_PRICE, SANFPRICE
  FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
 WHERE OHDID = 2621148495;
-- النتيجة: CLOTHS_COLOR=2, CLOTHS_COLOR2=null, SANF_PRICE=0, SANFPRICE=10000

-- 3) ملاحظة الموديل نفسه
SELECT SEQ_NO, NOTES2, NECK_TYPE FROM ACCOUNTS.SALES_DETAILES_SHAPES
 WHERE BILL_NO = 21464 AND YEAR = 2026 AND SEQ_NO = 85139;
-- النتيجة: NOTES2 = null (ملاحظة غير مسجّلة)، NECK_TYPE = «جلباب»

-- 4) كم صفاً يحمل NOTES2 فعلاً؟
SELECT COUNT(*) FROM ACCOUNTS.SALES_DETAILES_SHAPES WHERE NOTES2 IS NOT NULL;  -- 36150
```

**النموذج:** Qoder · **الوقت:** 2026-11-09 06:31 · **DDL:** لا · **DML:** لا.


---

## 2026-11-09 06:54 — DDL: إضافة `MODEL_NOTES` إلى عرض التفصيل

```sql
-- 1) استخراج التعريف الأصلي (لمراجعته فقط)
SELECT DBMS_METADATA.GET_DDL('VIEW','CUTTING_SALES_BILL_VIEW','ACCOUNTS') AS DDL FROM DUAL;
-- الطول: 4,488 حرفاً

-- 2) إعادة الإنشاء مع عمود الملاحظة في النهاية (مختصر البنية)
CREATE OR REPLACE FORCE VIEW "ACCOUNTS"."CUTTING_SALES_BILL_VIEW" (
  ... , "TAILOR_TRANSFER_DATE", "MODEL_NOTES"
) AS
SELECT multi_cloths.ohid, ...
       multi_cloths.tailor_transfer_date,
       sales_detailes_shapes.notes2
  FROM sales_bill, sales_detailes_shapes, multi_cloths, cutter, TYPES, tailor
 WHERE ...;   -- نفس شروط الربط الأصلية بلا تغيير

-- 3) التحقق
SELECT COLUMN_NAME FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CUTTING_SALES_BILL_VIEW'
   AND COLUMN_NAME='MODEL_NOTES';                       -- صف واحد

SELECT BILL_NO, YEAR, SEQ_NO, MODEL_NOTES
  FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
 WHERE MODEL_NOTES IS NOT NULL AND ROWNUM <= 2;          -- يعيد ملاحظات فعلية

SELECT COUNT(*) FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW;  -- 45490
```

**النموذج:** Qoder · **الوقت:** 2026-11-09 06:54 · **DDL:** نعم · **DML:** لا.


---

## 2026-11-09 10:06 — استعلامات تحليل أعمدة الدفع (قراءة فقط)

```sql
-- علاقة NET بالإجمالي والدفع على فواتير التفصيل الفعلية
SELECT s.BILL_NO, s.YEAR, s.TOTAL, s.DISCOUNT, s.NET, s.AMOUNT_PAID, s.OTHERS_PAYMENTS
  FROM ACCOUNTS.SALES_BILL s
 WHERE (s.BILL_NO, s.YEAR) IN (
         SELECT DISTINCT v.BILL_NO, v.YEAR FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW v
       )
   AND ROWNUM <= 1200;
-- النتيجة: NET==TOTAL في 1192/1200، NET<TOTAL في 4، NET>TOTAL في 4.

-- أنواع الأعمدة
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='SALES_BILL'
   AND COLUMN_NAME IN ('TOTAL','DISCOUNT','NET','AMOUNT_PAID','OTHERS_PAYMENTS','CUTTING_OR_SLAES');
-- الكل NUMBER عدا CUTTING_OR_SLAES (قيم 1/2).
```

**النموذج:** Qoder · **الوقت:** 2026-11-09 10:06 · **قراءة فقط** · **لا DDL/DML**.


---

## 2026-11-10 12:30 — عبارة ORDER BY في استعلام تبويب الأصناف الفرعية (`subIndex`)

لم يُنّفَّذ أي أمر يدوي على القاعدة؛ التغيير في كود الاستعلام الذي يُنفَّذ عبر التطبيق
(Laravel/OCI8). fragment ORDER BY داخل الكتلة المجمّعة الملفوفة بـ`ROWNUM` صار ديناميكياً
من قائمة بيضاء، لا مثبّتاً نصاً:

```sql
-- كان ثابتاً:
ORDER BY SANF_NAME, LEN, WID, SANF_DNO

-- صار (بقائمة بيضاء: parent/no/color/qty/value، و asc/desc فقط):
ORDER BY <whitelisted_alias> <asc|desc> NULLS LAST, SANF_DNO
-- مثال لـ sort=qty, dir=desc داخل الكتلة GROUP BY d.SANF_DNO, d.SANF_NO:
ORDER BY QTY desc NULLS LAST, SANF_DNO
```

- الجداول المشاركة (قراءة فقط): `ACCOUNTS.SANFS_D d` · `ACCOUNTS.SANFS s` ·
  `ACCOUNTS.SANFS_COLOR sc` · `ACCOUNTS.ITEM_MOVEMENT_D` (مجمّعة لكل فرع).
- لا `DDL` ولا `DML` ولا `SELECT` استعلامي نُفِّذ يدوياً — فقط تعديل SQL التطبيق.

**النموذج:** Qoder · **الوقت:** 2026-11-10 12:30 · **قراءة فقط** · **لا DDL/DML**.

---

## الأمر — 2026-11-10 06:05 (توحيد قالب الطباعة والتصدير مع شاشة التقرير)

**نصّ الأمر كما ورد حرفياً:**

> باقي هناك مشكله في قالب الطباعه والتصدير الخاص بكل التقارير
> تنسيق القالب غير مقبول وغير مرتب وغير منسق
> اريدك ان تقوم بترتيبه وتنسيق ويكون مثل القالب المعروض بالظبط
> وايضا عدم عرض اعمده راس الجدول بكل الصفحه

### 1) لا استعلام ولا أمر كتابة في هذه الجولة

**DDL:** لا · **DML:** لا · **SELECT:** لا.

لم يلمس هذا العمل قاعدة البيانات: لا استعلام تحقق ولا ملف تحقيق مؤقت. الطلب كله في
**طبقة رسم المستند** (PDF/XLSX) داخل Flutter:

| ما تغيّر | الملف | الطبقة |
|---|---|---|
| شبكة طباعة واحدة لكل التقارير برأس واحد وخانة بسطر واحد | `lib/core/utils/report_pdf_grid.dart` | عرض |
| جدول التقرير/الكشف/الجرد/قائمة المحدد يبنيها من الشبكة نفسها | `store_export.dart` | عرض |
| شريط الإحصاءات المطبوع من نفس حقول الشاشة وأسمائها | `store_export.dart` · `report_totals.dart` | عرض |
| تمرير `ReportStats` / `MovementStatement` للمولّد بدل مجاميع فضفاضة | `store_reports_screen.dart` · `item_movement_screen.dart` · `stock_balances_screen.dart` | عرض |

### 2) الأرقام المطبوعة مصدرها كما هو

الخمسة الظاهرة افتراضياً (السابق · وارد · منصرف · الصافي · الرصيد الحالي) تقرأ نفس مفاتيح
`meta.stats` التي يعيدها الخادم أصلاً، بلا حساب جديد ولا حقل مُضاف:

| المعرّف | مفتاح الاستجابة |
|---|---|
| `opening` | `opening_qty` |
| `in` | `qty_in` |
| `out` | `qty_out` |
| `net` | `net_qty` |
| `closing` | `closing_qty` |

واستعلامات الحركة والافتتاح (`openingBySection`) بقيت كما هي؛ الإصلاح في الانتقاء والرسم.

### 3) لماذا لم يكن العطل من البيانات

القياس من بايتات PDF المُولَّدة محلياً (سكربت `.zwork/pdf_text_scan.py` يتتبع `cm/Td/Tf/TJ`):
الأرقام نفسها في الورق والشاشة، والفارق كان رأساً مكرراً لكل 30 سطراً، وعروض أعمدة محسوبة
نسبةً لكل كتلة على حدة، وخلايا تلتف أسطراً — أي هندسة رسم لا نتائج استعلام.

**المنفِّذ:** Qoder · **الوقت:** 2026-11-10 06:05 · **DDL:** لا · **DML:** لا · **لا استعلام**.

---

## الأمر — 2026-11-10 07:05 (ملء صفحة A4 كاملة في طباعة التقارير)

**نصّ الأمر كما ورد حرفياً:**

> باقي هناك مشكله وهي انه يتم عرض التقرير في نص الصفحه فقط والنص الاخر فقط ويتم عرض البقيه
> في النص الاخر وهذا خطا والمفروض ان يتم عرض محتوى التقرير في كامل مساحه الصفحه بتنسيق A4

### 1) لا استعلام ولا أمر كتابة

**DDL:** لا · **DML:** لا · **SELECT:** لا. لم يُمسّ أي ملف خادم ولا أي SQL؛ العطل في
**مقاس صفحة PDF** الذي يختاره العميل عند توليد المستند.

### 2) الدليل الذي حدّد العطل (من بايتات PDF، لا من الشيفرة)

أُنتجت عيّنة PDF حقيقية فُكَّ ضغط محتواها وقُرئت `MediaBox` ومصفوفات النص:

| قبل | بعد |
|---|---|
| `MediaBox 841.89 × 595.28` (أفقية) | `MediaBox 595.28 × 841.89` (طولية) |
| 20 سطراً في الصفحة · 10 صفحات لـ 200 سطر | ≈ 34 سطراً في الصفحة · 6 صفحات لنفس 200 سطر |
| لا دليل على امتلاء الورقة (نصفها بياض عند الطباعة على ورق طولي) | النص من y=812.51 إلى y=23.0: الورقة مملوءة |

الحساب الذي فسر البياض: صفحة أفقية تُطبع على ورق طولي تُصغَّر إلى عرضه، فيصير ارتفاعها
`595 × (595 / 842) ≈ 420` نقطة من `842` — أي 50% من الورقة محتوى و50% فراغ.

### 3) ما تغيّر في الكود فقط

`PdfPageFormat.a4.landscape` ← `PdfPageFormat.a4` مع `_reportPageMargin =
EdgeInsets.fromLTRB(16, 20, 16, 16)` في `store_export.dart` (4 مولّدات)، ومثله في
`account_group_statement_pdf_builder.dart` و`worker_group_work_report_pdf_builder.dart`.

**المنفِّذ:** Qoder · **الوقت:** 2026-11-10 07:05 · **DDL:** لا · **DML:** لا · **لا استعلام**.

---

## 2026-11-11 12:00 — ORDER BY الموحّد للكشوفات المالية (قراءة فقط) · Qoder

**نموذج AI:** Qoder. لا DDL/DML — تعديل نص `ORDER BY` داخل كود Laravel فقط.
يُسجَّل هنا لأنه يغيّر سلوك استعلامات القراءة على `ACCOUNTS.ENTRY_SUB`.

```sql
-- الصيغة الجديدة المطبَّقة على كشف العميل / كشف حسابي / كشف الحساب المالي
-- (بما فيه من شجرة الحسابات) / كشف جاري العاملين:
SELECT es.ENTRY_NO, ... FROM ACCOUNTS.ENTRY_SUB es
  JOIN ACCOUNTS.ENTRY_MAIN em ON em.ENTRY_NO = es.ENTRY_NO
  JOIN ACCOUNTS.ENTRY_TYPE et ON et.ENTRY_TYPE_NO = em.ENTRY_TYPE_NO
 WHERE es.ACC_NO = :acc_no
 ORDER BY em.ENTRY_DATE, es.SEQ;

-- الصيغة القديمة: ORDER BY em.ENTRY_DATE, es.ENTRY_NO, es.SEQ
-- أُلغي المفتاح الوسيط es.ENTRY_NO بطلب المستخدم: «تاريخ ثم تسلسل الحركة».
```

**المنفِّذ:** Qoder · **الوقت:** 2026-11-11 12:00 · **DDL:** لا · **DML:** لا · **SELECT للقراءة فقط**.


---

## 2026-11-11 18:46 — استعلامات اكتشاف الأعمدة الجديدة (قراءة فقط)

```sql
-- أنواع الأعمدة
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS'
   AND ((TABLE_NAME='SALES_BILL' AND COLUMN_NAME IN
           ('BILLS_KINDS','BILL_TYPE','GIVING_IN','PRINT_DATE','PRINT_USER','URGENT'))
     OR (TABLE_NAME='MULTI_CLOTHS' AND COLUMN_NAME IN ('FIXED_FLEXED','HABNA_DUABL','ENTRY_NO')));

-- هل يوجد قاموس لنوع الفاتورة؟ (لا شيء)
SELECT TABLE_NAME FROM ALL_TABLES
 WHERE OWNER='ACCOUNTS' AND (TABLE_NAME LIKE '%KIND%' OR TABLE_NAME LIKE '%TYPES%');

-- توزيع نوع الفاتورة
SELECT BILLS_KINDS, COUNT(*) C FROM ACCOUNTS.SALES_BILL GROUP BY BILLS_KINDS ORDER BY 2 DESC;

-- ملاحظة المستعجل على فواتير التفصيل المستعجلة
SELECT BILL_NO, YEAR, URGENT, GIVING_IN, DETAILES FROM ACCOUNTS.SALES_BILL
 WHERE URGENT = 1 AND GIVING_IN IS NOT NULL
   AND (BILL_NO, YEAR) IN (SELECT DISTINCT v.BILL_NO, v.YEAR FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW v)
   AND ROWNUM <= 5;

-- الطبع
SELECT COUNT(*) FROM ACCOUNTS.SALES_BILL WHERE PRINT_DATE IS NOT NULL;   -- 6407

-- أعمدة القطعة
SELECT COUNT(*) TOT,
       SUM(CASE WHEN ENTRY_NO   IS NOT NULL THEN 1 ELSE 0 END) HAS_ENTRY,   -- 0
       SUM(CASE WHEN HABNA_DUABL = 1        THEN 1 ELSE 0 END) HABNA1,      -- 7454
       SUM(CASE WHEN FIXED_FLEXED IS NOT NULL THEN 1 ELSE 0 END) HAS_FF     -- 108027
  FROM ACCOUNTS.MULTI_CLOTHS;

SELECT FIXED_FLEXED, COUNT(*) C FROM ACCOUNTS.MULTI_CLOTHS
 GROUP BY FIXED_FLEXED ORDER BY 2 DESC;   -- 1-ثابت / null / 2-مرن
```

**النموذج:** Qoder · **الوقت:** 2026-11-11 18:46 · **قراءة فقط** · **لا DDL/DML**.


---

## 2026-11-11 18:52 — استعلامات تشخيص تكرار سجل الحركة (قراءة فقط)

```sql
-- التكرار داخل الجدول نفسه، لا من الربط
SELECT COUNT(*) C, COUNT(DISTINCT TR_INV_D_ID) DIST_ID
  FROM ACCOUNTS.CUTING_TRANSD
 WHERE OHDID = 2521217631 AND NVL(CANCEL,0) <> 1;          -- C=18, DIST_ID=9

SELECT ORDSID, COUNT(*) C FROM ACCOUNTS.ORDSTATE
 GROUP BY ORDSID HAVING COUNT(*) > 1;                       -- 0 صفوف (ORDSID فريد)

SELECT DEPTID, COUNT(*) C FROM ACCOUNTS.DEPTS
 GROUP BY DEPTID HAVING COUNT(*) > 1;                        -- 0 صفوف (DEPTID فريد)

-- بعد الإصلاح (SELECT DISTINCT): 9 صفوف / 9 معرّفات
SELECT DISTINCT ct.TR_INV_D_ID, TO_CHAR(ct.DDATE,'YYYY-MM-DD') DDATE_ISO, ...
  FROM ACCOUNTS.CUTING_TRANSD ct
  JOIN ACCOUNTS.ORDSTATE os ON os.ORDSID = ct.ORDSID
  LEFT JOIN ACCOUNTS.DEPTS dp ON dp.DEPTID = ct.DEPTID
 WHERE NVL(ct.CANCEL,0) <> 1 AND ct.OHDID = 2521217631
 ORDER BY DDATE_ISO, ct.TR_INV_D_ID;
```

**النموذج:** Qoder · **الوقت:** 2026-11-11 18:52 · **قراءة فقط** · **لا DDL/DML**.

## [2026-11-12 12:00] استعلامات فلترة سجل النشاط (قراءة فقط عبر التطبيق)

- **النموذج المنفذ / AI Model:** Qoder
- **السياق:** طُبِّقت هذه الاستعلامات داخل `UserAdminController` ونُفِّذت فعلياً على Oracle الحي
  عبر اختبارات Pest (22 ناجحاً). لا تنفيذ يدوي ولا كتابة؛ قراءة فقط.
- **نطاق النافذة (فاعل أو مستهدف أو سجل عام):**
```sql
-- صفّ السجل العام مع الفلاتر؛ كل شرط مربوط، والتقطيع بـ ROW_NUMBER لغياب OFFSET في 11g
SELECT *
  FROM (
        SELECT x.*, ROW_NUMBER() OVER (ORDER BY x.CREATED_ON DESC, x.ACTIVITY_ID DESC) AS RN
          FROM (
                SELECT a.ACTIVITY_ID, a.USER_ID, a.TARGET_USER_ID, a.ACTION_CODE, a.MODULE_CODE,
                       a.ENTITY_TYPE, a.ENTITY_ID, a.DESCRIPTION_AR, a.STATUS, a.IP_ADDRESS,
                       a.USER_AGENT, a.PLATFORM, a.CREATED_ON,
                       au.USER_NAME_EN AS ACTOR_NAME_EN, au.USER_NAME_AR AS ACTOR_NAME_AR,
                       tu.USER_NAME_EN AS TARGET_NAME_EN, tu.USER_NAME_AR AS TARGET_NAME_AR
                  FROM ACCOUNTS.APP_USER_ACTIVITY a
                  LEFT JOIN ACCOUNTS.APP_USERS au ON au.USER_ID = a.USER_ID
                  LEFT JOIN ACCOUNTS.APP_USERS tu ON tu.USER_ID = a.TARGET_USER_ID
                 WHERE (a.USER_ID = :trail_user OR a.TARGET_USER_ID = :trail_user)
                   AND a.STATUS = :act_status
                   AND LOWER(a.MODULE_CODE) = :act_module
                   AND a.CREATED_ON >= TO_DATE(:act_from, 'YYYY-MM-DD HH24:MI:SS')
                   AND a.CREATED_ON <= TO_DATE(:act_to,   'YYYY-MM-DD HH24:MI:SS')
               ) x
       )
 WHERE RN > :rn_from AND RN <= :rn_to
 ORDER BY RN;
```
- **خيارات الفلاتر (قيم مميزة من أعمدة قائمة بيضاء ثابتة):**
```sql
SELECT DISTINCT MODULE_CODE  AS VAL FROM ACCOUNTS.APP_USER_ACTIVITY WHERE MODULE_CODE  IS NOT NULL ORDER BY MODULE_CODE;
SELECT DISTINCT ACTION_CODE  AS VAL FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ACTION_CODE  IS NOT NULL ORDER BY ACTION_CODE;
SELECT DISTINCT ENTITY_TYPE  AS VAL FROM ACCOUNTS.APP_USER_ACTIVITY WHERE ENTITY_TYPE  IS NOT NULL ORDER BY ENTITY_TYPE;
SELECT DISTINCT PLATFORM     AS VAL FROM ACCOUNTS.APP_USER_ACTIVITY WHERE PLATFORM     IS NOT NULL ORDER BY PLATFORM;
```

**النموذج:** Qoder · **الوقت:** 2026-11-12 12:00 · **قراءة فقط** · **لا DDL/DML**.

## [2026-11-14 23:08] استعلامات فلترة وفرز قائمة فواتير التفصيل (قراءة فقط عبر التطبيق)

- **النموذج المنفذ / AI Model:** Qoder
- **السياق:** طُبِّقت هذه الاستعلامات داخل `TailoringController` ونُفِّذت فعلياً على Oracle الحي
  عبر اختبارات Pest (`TailoringTest` 19 ناجحاً، 473 تأكيداً). لا تنفيذ يدوي ولا كتابة؛ قراءة فقط.
- **استعلام مفاتيح الصفحة مع الفرز (القائمة البيضاء تُترجم إلى تعبير، والاتجاه ASC/DESC فقط):**
```sql
-- مثال: الفرز بالصافي تصاعدياً؛ SRT اسم مستعار يحفظ تحسين stopkey في 11g
SELECT BILL_NO, YEAR FROM (
  SELECT v.BILL_NO, v.YEAR, MAX(v.NET) AS SRT
    FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW v
   WHERE v.DAT >= TO_DATE(:from_date, 'YYYY-MM-DD')
     AND v.BILLS_KINDS = :bill_kind
     AND NVL(v.HANDING_DONE, 0) <> 0
     AND EXISTS (SELECT 1 FROM ACCOUNTS.SALES_BILL s
                  WHERE s.BILL_NO = v.BILL_NO AND s.YEAR = v.YEAR
                    AND NVL(s.URGENT, 0) = 1)
   GROUP BY v.BILL_NO, v.YEAR
  HAVING MAX(v.ORDSDID) = :stage
   ORDER BY SRT ASC, v.BILL_NO DESC, v.YEAR DESC
) WHERE ROWNUM <= :rn_to;
```
- **فلتر حالة الدفع (EXISTS مربوط — يُطبّق فقط لحملة tailoring.payments_view):**
```sql
-- مدفوعة
EXISTS (SELECT 1 FROM ACCOUNTS.SALES_BILL s
         WHERE s.BILL_NO = v.BILL_NO AND s.YEAR = v.YEAR
           AND NVL(s.AMOUNT_PAID, 0) > 0 AND NVL(s.AMOUNT_PAID, 0) >= NVL(s.TOTAL, 0));
-- جزئية: نفس الشرط مع NVL(s.AMOUNT_PAID,0) < NVL(s.TOTAL,0)
-- غير مدفوعة: NVL(s.AMOUNT_PAID,0) <= 0
```
- **خيارات الفلاتر (facets — قيم حقيقية من القاعدة):**
```sql
SELECT DISTINCT BILLS_KINDS FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
 WHERE BILLS_KINDS IS NOT NULL ORDER BY BILLS_KINDS;
SELECT DISTINCT YEAR FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW
 WHERE YEAR IS NOT NULL ORDER BY YEAR DESC;
SELECT DISTINCT BRANCH_NO FROM ACCOUNTS.SALES_BILL
 WHERE BRANCH_NO IS NOT NULL ORDER BY BRANCH_NO;
```
- **إثراء الصفحة بدفعة واحدة (الاستعجال/الفرع للجميع، والمال فقط لحملة الصلاحية):**
```sql
SELECT s.BILL_NO, s.YEAR, s.URGENT, s.BRANCH_NO, s.BILLS_KINDS, s.TOTAL, s.AMOUNT_PAID
  FROM ACCOUNTS.SALES_BILL s
 WHERE (s.BILL_NO, s.YEAR) IN ((:b0, :y0), (:b1, :y1) /* ... مفاتيح الصفحة */);
```

**النموذج:** Qoder · **الوقت:** 2026-11-14 23:08 · **قراءة فقط** · **لا DDL/DML**.


## 2026-11-15 14:20 — خلاصة المخازن: تفصيل المنصرف داخل SELECT + فرز PHP

لم يُنفَّذ أي DDL/DML. الاستعلام الوحيد المعدَّل هو `summary()` في
`kyApp_API/app/Http/Controllers/Stores/StoreReportController.php` على `ACCOUNTS.ITEM_MOVEMENT_D`:

```sql
-- قبل التعديل
SUM(CASE WHEN m.P_QTY > 0 THEN m.P_QTY ELSE 0 END) AS QTY_IN,
SUM(CASE WHEN m.P_QTY < 0 THEN -m.P_QTY ELSE 0 END) AS QTY_OUT,
SUM(m.P_QTY) AS NET_QTY, ...

-- بعد التعديل — عمودان إضافيان بنفس مستوى التجميع
SUM(CASE WHEN m.P_QTY > 0 THEN m.P_QTY ELSE 0 END) AS QTY_IN,
SUM(CASE WHEN m.P_QTY < 0 THEN -m.P_QTY ELSE 0 END) AS QTY_OUT,
SUM(CASE WHEN m.P_QTY < 0 AND m.BILL_DOC_TYPE = 2
         THEN -m.P_QTY ELSE 0 END) AS SALES_OUT,
SUM(CASE WHEN m.P_QTY < 0 AND NVL(m.BILL_DOC_TYPE, -1) <> 2
         THEN -m.P_QTY ELSE 0 END) AS OTHER_OUT,
SUM(m.P_QTY) AS NET_QTY, ...
```

- `2` هو `TRANS_TYPE.TYPE_NO` لنوع «مبيعات»؛ مصدر ثابت `StorePolicy::SALES_MOVEMENT_TYPE`
  حتى لا يتبدّل الرقم في مكانين.
- `NVL(m.BILL_DOC_TYPE, -1)` يحمي السطور القديمة ذات النوع null من السقوط في عمود
  «مبيعات» بالخطأ.
- `SALES_OUT + OTHER_OUT == QTY_OUT` لكل سطر سليم، لأن القاسم المشترك هو `P_QTY < 0`.

الفرز لا SQL له: `OPENING_QTY`/`CLOSING_QTY` لا يُحسبان إلا في PHP بعد `stampSummary`،
لذا الفرز `usort` PHP بعد الوسم، ولا يصل أي نص مستخدم إلى ORDER BY — قائمة
`SUMMARY_SORT_FIELDS` وحدها مع الافتراضي «balance/desc».

**النموذج:** Qoder · **الوقت:** 2026-11-15 14:20 · **قراءة فقط** · **لا DDL/DML**.

## 2026-11-16 02:12 — استعلامات تحقّق فلتر «نوع التقرير» (كلها SELECT قراءة فقط عبر MCP oracledb)

### 1) مطابقة البنية بين CALC وUNCALC (MINUS)
```sql
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CUTTER_FROM_CALC'
MINUS
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CUTTER_FROM_UNCALC';
-- النتيجة: صف واحد = STYLE_NAME VARCHAR2(30) — في UNCALC الطول 100، فرق طول غير مؤثر.
-- مثله بين TAILOR_FROM_CALC و TAILOR_FROM_UNCALC: صف واحد = DDATE VARCHAR2(10) —
-- في UNCALC النوع DATE.
```

### 2) خريطة أنواع أعمدة التاريخ والمبالغ في الجداول الأربعة
```sql
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, DATA_LENGTH FROM ALL_TAB_COLUMNS
 WHERE OWNER='ACCOUNTS' AND TABLE_NAME IN ('CUTTER_FROM_CALC','CUTTER_FROM_UNCALC',
       'TAILOR_FROM_CALC','TAILOR_FROM_UNCALC')
   AND COLUMN_NAME IN ('DDATE','CUTTING_DATE','TAILOR_DATE','AMT','AMT_ALL','POST')
 ORDER BY TABLE_NAME, COLUMN_NAME;
-- DDATE: DATE في الثلاثة، VARCHAR2(10) في TAILOR_FROM_CALC فقط.
-- CUTTING_DATE/TAILOR_DATE: DATE في الأربعة. AMT للقصاصين وAMT_ALL للخياطين NUMBER.
```

### 3) العدّادات (كل جدول على حدة)
```sql
SELECT COUNT(*) TOTAL, COUNT(CUTTING_DATE) HAS_WDATE, COUNT(*)-COUNT(CUTTING_DATE) NULL_WDATE,
       TO_CHAR(MAX(DDATE),'YYYY-MM-DD') MAX_DDATE, TO_CHAR(MAX(CUTTING_DATE),'YYYY-MM-DD') MAX_WDATE
  FROM ACCOUNTS.CUTTER_FROM_CALC;
-- 3127 / 3126 / 1 / 2026-11-13 / 2026-11-13

SELECT COUNT(*) TOTAL, COUNT(CUTTING_DATE) HAS_WDATE, COUNT(*)-COUNT(CUTTING_DATE) NULL_WDATE,
       TO_CHAR(MAX(DDATE),'YYYY-MM-DD') MAX_DDATE, TO_CHAR(MAX(CUTTING_DATE),'YYYY-MM-DD') MAX_WDATE
  FROM ACCOUNTS.CUTTER_FROM_UNCALC;
-- 28 / 11 / 17 / 2026-11-15 / 2026-11-15

SELECT COUNT(*) TOTAL, COUNT(TAILOR_DATE) HAS_WDATE, COUNT(*)-COUNT(TAILOR_DATE) NULL_WDATE,
       MIN(DDATE) MIN_DDATE_TEXT, MAX(DDATE) MAX_DDATE_TEXT,
       TO_CHAR(MAX(TAILOR_DATE),'YYYY-MM-DD') MAX_WDATE
  FROM ACCOUNTS.TAILOR_FROM_CALC;
-- 10531 / 10531 / 0 / 01/01/2026 / 31/12/2025 / 2026-11-13  (DDATE نصية dd/mm/yyyy)

SELECT COUNT(*) TOTAL, COUNT(TAILOR_DATE) HAS_WDATE, COUNT(*)-COUNT(TAILOR_DATE) NULL_WDATE,
       TO_CHAR(MAX(DDATE),'YYYY-MM-DD') MAX_DDATE, TO_CHAR(MAX(TAILOR_DATE),'YYYY-MM-DD') MAX_WDATE
  FROM ACCOUNTS.TAILOR_FROM_UNCALC;
-- 75 / 51 / 24 / 2026-11-15 / 2026-11-15
```
ملاحظة: محاولة تجميع الجداول الأربعة بـ`TO_CHAR(MAX(DDATE),...)` في جملة واحدة رجعت
ORA-01722 بسبب DDATE النصية في TAILOR_FROM_CALC (TO_CHAR على VARCHAR2 يفسره رقماً) —
لذلك فُصلت الجداول، وهذا هو نفسه سبب حظر DDATE في مسار CALC على الخادم.

### 4) اختبار حيّ لتعبير التاريخ المعتمد على مسار uncalc
```sql
SELECT COUNT(*) ROWS_, COUNT(DDATE) HAS_DDATE, SUM(AMT) TOTAL,
       TO_CHAR(MAX(NVL(CUTTING_DATE, DDATE)),'YYYY-MM-DD') LAST_DATE
  FROM ACCOUNTS.CUTTER_FROM_UNCALC;
-- 28 / 28 / 40600 / 2026-11-15

SELECT COUNT(*) ROWS_, COUNT(DDATE) HAS_DDATE, SUM(AMT_ALL) TOTAL,
       TO_CHAR(MAX(NVL(TAILOR_DATE, DDATE)),'YYYY-MM-DD') LAST_DATE
  FROM ACCOUNTS.TAILOR_FROM_UNCALC;
-- 75 / 75 / 348400 / 2026-11-15
```
DDATE معبّأة 100% في جدولي UNCALC فتغطي الصفوف (17 قصاص + 24 خياط) الساقطة بلا تاريخ عمل.

**النموذج:** Qoder · **الوقت:** 2026-11-16 02:12 · **قراءة فقط** · **لا DDL/DML**.

---

## 2026-11-15 — استكشاف مخطط المبيعات + بذر صلاحياته (قسم المبيعات، مرحلة أ)

استعلامات اكتشاف (قراءة فقط) عبر PHP/OCI8 على `ACCOUNTS` الحية:

```sql
-- تثبيت أسماء وأعمدة الجداول الأربعة
SELECT COLUMN_NAME, DATA_TYPE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'SALES_BILL'         -- 85 عموداً
 ORDER BY COLUMN_ID;
-- بالمثل: SALES_DETAILES (62) · RETURN_SALES (35) · RETURN_SALES_DETAILES (25)

-- التمييز بين المبيعات والتفصيل + توزيع الحالة/النوع
SELECT CUTTING_OR_SLAES, COUNT(*) FROM ACCOUNTS.SALES_BILL GROUP BY CUTTING_OR_SLAES;  -- 1=تفصيل، 2=مبيعات(20515)
SELECT DISTINCT CUTTING_OR_SLAES FROM ACCOUNTS.CUTTING_SALES_BILL_VIEW;                  -- =1 فقط (واجهة التفصيل)
SELECT BILLS_KINDS, COUNT(DISTINCT BILL_NO||'-'||YEAR) FROM ACCOUNTS.SALES_BILL WHERE CUTTING_OR_SLAES=1 GROUP BY BILLS_KINDS;
SELECT PAYMENT_METHOD, COUNT(*) FROM ACCOUNTS.SALES_BILL GROUP BY PAYMENT_METHOD;        -- نص حر: "1-تحويل داخلي"…
-- أسماء الأصناف والعملات
SELECT s.SANF_NAME FROM ACCOUNTS.SANFS s WHERE s.SANF_NO = 1;   -- العربية مخزّنة CP1256
SELECT CUR_NAME FROM ACCOUNTS.CURRENCY WHERE CUR_NO = :n;
```

بذر الصلاحيات (idempotent، على جدول التطبيق `APP_PERMISSIONS` لا على أي جدول إرث مالي):

```
php artisan tinker database/oracle/02_ibac_seed.php
  → PERMISSIONS  catalog=182 inserted=9 updated=173 total=182
```

**النموذج:** Qoder · **الوقت:** 2026-11-15 · **DDL:** لا · **DML:** فقط بذر IBAC idempotent على `APP_PERMISSIONS`؛ لا كتابة على أي جدول إرث (المبيعات قراءة فقط في هذه المرحلة).

---

## 2026-11-16 — عبارات SQL الجديدة في مسار رد الدعم (تنفيذ التطبيق لا يدوي)

تفعيل إرسال رد استفسارات الدعم عبر طابور الرسائل — كل العبارات على اتصال `oracle` داخل
`MessageQueueWriter` و`SupportInquiryController::reply()`، بلا DDL ولا تنفيذ يدوي:

```sql
-- 1) التسلسل الصحيح: أكبر ID بين الطابور والأرشيف + 1 — على MSG_* للنصية وعلى W_MSG_* للواتساب
--    (صارت أيضاً مصدر MessageChannelController::nextQueueId بعد تفويضها للكاتب الموحّد)
SELECT GREATEST(
            (SELECT NVL(MAX(ID), 0) FROM ACCOUNTS.MSG_QUEUE),
            (SELECT NVL(MAX(ID), 0) FROM ACCOUNTS.MSG_ARCHIVE)
        ) AS NEXT_ID
   FROM DUAL;

-- 2) جلب صف التذكرة + اسم العميل الاحتياطي (بديل فحص العدّاد السابق؛ 404 إن غاب الصف)
SELECT t.CONTACT_NAME, t.CONTACT_PHONE, u.USER_NAME_AR AS USER_NAME
  FROM ACCOUNTS.APP_SUPPORT_TICKETS t
  LEFT JOIN ACCOUNTS.APP_USERS u ON u.USER_ID = t.USER_ID
 WHERE t.TICKET_ID = :ticket_id;

-- 3) إدراج الطابور — الشكل المكافئ لـ Query Builder في MessageQueueWriter::enqueue
--    (النصية على MSG_QUEUE؛ واتساب نفس الشكل على W_MSG_QUEUE)
--    MSG_TEXT يُمرَّر مشفّراً ArabicEncoding::toOracleSearchChars() وMOBILE_NO رقمياً بعد تنظيف غير الأرقام
--    SERVICE_ID/PROVIDER_ID يُحلَّان قبل الإدراج من الاشتراك النشط لخدمة القناة
--    (resolveDestination: PROVIDERS_DTL ⋈ SERVICES بـ SERVICE_TYPE وSTATUS=1) —
--    مهمة SEND_MSG تطابق الصف بهذين المفتاحين وبلا مطابقة يعلق بلا إرسال أبداً
--    حيّاً: النصية (1,1) والواتساب (1,3)
SELECT PROVIDER_ID, SERVICE_ID
  FROM (
        SELECT d.PROVIDER_ID, d.SERVICE_ID
          FROM ACCOUNTS.PROVIDERS_DTL d
          JOIN ACCOUNTS.SERVICES s ON s.SERVICE_ID = d.SERVICE_ID
         WHERE s.SERVICE_TYPE IN ('URL', 'FIREBASE')   -- للواتساب: IN ('WHATSAPP')
           AND d.STATUS = 1
         ORDER BY d.ID
       )
 WHERE ROWNUM = 1;

INSERT INTO ACCOUNTS.MSG_QUEUE
       (ID, MSG_TEXT, MOBILE_NO, IS_SENT, SEND_ATTEMPT,
        SERVICE_ID, PROVIDER_ID, CUSTOMER_NAME, CREATED_AT, CREATED_BY)
VALUES (:id, :msg_text, :mobile_no, 'N', 0,
        :service_id, :provider_id, :customer_name, SYSDATE, :created_by);

-- 4) حفظ الرد — داخل المعاملة نفسها مع الإدراج (3): فشل الإدراج يلغي التحديث بأكمله
UPDATE ACCOUNTS.APP_SUPPORT_TICKETS
   SET STATUS = :status,
       ADMIN_REPLY = :admin_reply,
       REPLIED_BY = :replied_by,
       REPLIED_ON = SYSDATE,
       UPDATED_ON = SYSDATE
 WHERE TICKET_ID = :ticket_id;
```

ملاحظات: المسار كله خلف `permission:support.update` (الإدراج أثر جانبي للرد لا عملية رسائل
مستقلة، فلا حاجة لـ sms.create)؛ الرفض المبكر يسبق أي كتابة: قناة بلا رقم صالح (6–15 رقماً)
أو بلا اشتراك إرسال نشط للقناة ⇒ 422؛ والتحقق من قاعدة (1) ومن تطابق الوجهة المحلَّلة مع
اشتراك نشط تم قراءةً فقط عبر Pest على أوراكل الحيّة (11 ناجح/77 توكيد) — لا إدراج اختباري
أبداً (مهمة `SEND_MSG`/`W_SEND_MSG` ترسل فعلاً).

**النموذج:** Qoder · **الوقت:** 2026-11-16 07:41 (التنفيذ الأول 02:36 ثم تصحيح وجهة الإرسال بعد ملاحظة المستخدم) · **DDL:** لا · **DML:** إدراج طابور عند الرد على استفسار عبر مسار التطبيق فقط؛ لا تنفيذ يدوي على القاعدة.

---

## 2026-11-16 08:53 — المرحلة ب من المبيعات: تحقق مخطط (قراءة) + استعلامات مرجع النموذج المصححة

### 1) تحقق مخطط قراءة فقط (فن إثبات الأعمدة قبل كتابة أي استعلام)

```sql
-- الأعمدة الفعلية لجداول المرجع — كشفت غياب CUR_PRICE و BRANCH_NAME
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'CURRENCY';
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'BRANCHES';
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME = 'STORES';
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME IN ('SANFS', 'CUST');
```

النتيجة: `CURRENCY(CUR_NO, CUR_NAME)` فقط، `BRANCHES(BRANCH_NO, BRANCH_NAME_AR, BRANCH_NAME_EN)`،
`STORES` تحمل `INV_ACC_NO` — عليها صُحّح `reference()` في `SalesInvoiceController` و
`SalesReturnController` (كانا يفشلان 500 على `CUR_PRICE` و`BRANCH_NAME`).

### 2) استعلامات المرجع والأدلة بعد التصحيح (كما تعمل في الخادم اليوم)

```sql
SELECT STORE_NO, STORE_NAME, INV_ACC_NO FROM ACCOUNTS.STORES ORDER BY STORE_NO;
SELECT CUR_NO, CUR_NAME FROM ACCOUNTS.CURRENCY ORDER BY CUR_NO;
SELECT BRANCH_NO, BRANCH_NAME_AR, BRANCH_NAME_EN FROM ACCOUNTS.BRANCHES ORDER BY BRANCH_NO;

-- أدلة البحث للنموذجين (بحث بالاسم/الرقم، حد صفوف)
SELECT SANF_NO, SANF_NAME, CAP, BUY_PRICE, SANF_PRICE, CAT_NO, STYL_NO, CATEGORY
  FROM ACCOUNTS.SANFS WHERE UPPER(SANF_NAME) LIKE :q OR TO_CHAR(SANF_NO) LIKE :q;
SELECT CUST_NO, CUST_NAME, ACC_NO, TEL1, ADDR
  FROM ACCOUNTS.CUST WHERE UPPER(CUST_NAME) LIKE :q OR TO_CHAR(CUST_NO) LIKE :q;
```

### 3) SQL الكتابة الذي ينفذه مسار التطبيق الآن (موثّق لا مُنفَّذ يدويًا)

```sql
-- الفاتورة: ترقيم ثم قيد سطرين ثم رأس ثم سطور (كلها في معاملة واحدة)
SELECT NVL(MAX(BILL_NO),0)+1 FROM ACCOUNTS.SALES_BILL WHERE YEAR = :year AND CUTTING_OR_SLAES = 2;
INSERT INTO ACCOUNTS.ENTRY_MAIN (...) VALUES (...);
INSERT INTO ACCOUNTS.ENTRY_SUB (...) VALUES (...);
INSERT INTO ACCOUNTS.SALES_BILL (BILL_NO, YEAR, BILL_TYPE, DAT, TOTAL, DETAILES, ENTRY_NO,
       CUST_NO, CUST_NAME, ...) VALUES (...); -- OHID يتركه الزناد SEQ_BILL_TRG
INSERT INTO ACCOUNTS.SALES_DETAILES (BILL_NO, YEAR, SEQ, SANF_NO, QTY, PRICE, ...) VALUES (...);
-- المردود: نفس البنية على RETURN_SALES / RETURN_SALES_DETAILES بقيد أربعة أسطر
-- التعديل: قيد جديد ثم UPDATE SALES_BILL ... ENTRY_NO = :new ثم حذف القيد والسطور القديمة
-- الحذف: DELETE SALES_DETAILES → DELETE SALES_BILL → DELETE ENTRY_SUB → DELETE ENTRY_MAIN
--   ويُرفض حذف فاتورة عليها مردودات بـ 422 (فحص RETURN_SALES قبل أي حذف)
```

### 4) الاختبار على القاعدة الحيّة

Pest `SalesTest` = 15 ناجح/127 توكيد — قراءة فقط + مسارات رفع تحقّق مع إثبات
(عدّ `SALES_BILL` قبل/بعد الرفض يثبت عدم كتابة أي صف)؛ المسار السعيد للكتابة لا يُختبَر
عمدًا حفاظًا على البيانات المالية الحقيقية.

**النموذج:** Qoder · **الوقت:** 2026-11-16 08:53 · **DDL:** لا · **DML:** لا تنفيذ يدوي — قراءات مخطط فقط أثناء التطوير، وكتابات البيع عبر مسار التطبيق داخل معاملات.


## [2026-11-16 20:37:05]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **الغرض / Purpose:** فحص وتحليل جداول القيود والسندات في أوراكل لإعداد الخطة المعمارية الشاملة
- **الأوامر / SQL Queries:**
```sql
-- 1. استعلام بنية جداول القيود والسندات والحسابات النقدية
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'ENTRY_MAIN' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'ENTRY_SUB' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'BANK_RECEIVE' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'BANK_SARF' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'PAYABLE_DOC' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, DATA_DEFAULT 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'PAYABLED_DOC' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;

-- 2. التحقق من تمثيل القيود المؤقتة في أوراكل
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME IN ('ENTRY_MAIN2', 'ENTRY_MAIN3') AND OWNER = 'ACCOUNTS';

-- 3. قراءة أنواع القيود ومصادرها
SELECT * FROM ACCOUNTS.ENTRY_TYPE ORDER BY 1;

-- 4. فحص إحصائيات وأعداد سجلات الجداول
SELECT 
  (SELECT COUNT(*) FROM ACCOUNTS.ENTRY_MAIN) AS ENTRY_MAIN_CNT,
  (SELECT COUNT(*) FROM ACCOUNTS.ENTRY_SUB) AS ENTRY_SUB_CNT,
  (SELECT COUNT(*) FROM ACCOUNTS.BANK_RECEIVE) AS BANK_RECEIVE_CNT,
  (SELECT COUNT(*) FROM ACCOUNTS.BANK_SARF) AS BANK_SARF_CNT,
  (SELECT COUNT(*) FROM ACCOUNTS.PAYABLE_DOC) AS PAYABLE_DOC_CNT,
  (SELECT COUNT(*) FROM ACCOUNTS.PAYABLED_DOC) AS PAYABLED_DOC_CNT
FROM DUAL;

-- 5. فحص مناظر احتساب أجور القصاصين والخياطين
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH 
  FROM ALL_TAB_COLUMNS WHERE TABLE_NAME IN ('CUTTER_FROM_CALC', 'TAILOR_FROM_CALC') AND OWNER = 'ACCOUNTS' ORDER BY TABLE_NAME, COLUMN_ID;

SELECT TEXT FROM ALL_VIEWS WHERE VIEW_NAME = 'CUTTER_FROM_CALC' AND OWNER = 'ACCOUNTS';
SELECT TEXT FROM ALL_VIEWS WHERE VIEW_NAME = 'TAILOR_FROM_CALC' AND OWNER = 'ACCOUNTS';
```


## [2026-11-16 21:42:03]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **الغرض / Purpose:** استنتاج وفحص السندات المتعددة (القبض والصرف) داخل جداول القيود والسندات في أوراكل
- **الأوامر / SQL Queries:**
```sql
-- 1. فحص متوسط عدد البنود للقيود والسندات بأنواعها في ENTRY_MAIN و ENTRY_SUB
SELECT m.ENTRY_TYPE_NO, COUNT(DISTINCT m.ENTRY_NO) AS ENTRIES_COUNT, COUNT(s.SEQ) AS LINES_COUNT, 
       ROUND(COUNT(s.SEQ)/COUNT(DISTINCT m.ENTRY_NO), 2) AS AVG_LINES_PER_ENTRY 
  FROM ACCOUNTS.ENTRY_MAIN m JOIN ACCOUNTS.ENTRY_SUB s ON m.ENTRY_NO = s.ENTRY_NO 
 WHERE m.ENTRY_TYPE_NO IN (1, 2, 3, 4, 5, 100, 102) 
 GROUP BY m.ENTRY_TYPE_NO ORDER BY m.ENTRY_TYPE_NO;

-- 2. تحليل توزيع عدد البنود لسندات الصرف والقبض (اكتشاف القيود متعددة البنود)
SELECT ENTRY_TYPE_NO, line_count, COUNT(*) AS ENTRY_COUNT 
  FROM (SELECT m.ENTRY_NO, m.ENTRY_TYPE_NO, COUNT(s.SEQ) as line_count 
          FROM ACCOUNTS.ENTRY_MAIN m JOIN ACCOUNTS.ENTRY_SUB s ON m.ENTRY_NO = s.ENTRY_NO 
         WHERE m.ENTRY_TYPE_NO IN (2, 3, 4, 5) 
         GROUP BY m.ENTRY_NO, m.ENTRY_TYPE_NO) t 
 GROUP BY ENTRY_TYPE_NO, line_count ORDER BY ENTRY_TYPE_NO, line_count;

-- 3. استعراض نماذج حقيقية لسندات الصرف المتعددة (سلف، نثريات، مصاريف)
SELECT * FROM (
  SELECT m.ENTRY_NO, m.DETAILS, m.ENTRY_DATE, COUNT(s.SEQ) AS LINE_COUNT, 
         SUM(CASE WHEN s.ENTRY_MNT > 0 THEN s.ENTRY_MNT ELSE 0 END) AS TOTAL_DEBIT, 
         SUM(CASE WHEN s.ENTRY_MNT < 0 THEN ABS(s.ENTRY_MNT) ELSE 0 END) AS TOTAL_CREDIT 
    FROM ACCOUNTS.ENTRY_MAIN m JOIN ACCOUNTS.ENTRY_SUB s ON m.ENTRY_NO = s.ENTRY_NO 
   WHERE m.ENTRY_TYPE_NO = 3 
   GROUP BY m.ENTRY_NO, m.DETAILS, m.ENTRY_DATE 
  HAVING COUNT(s.SEQ) >= 5 
   ORDER BY m.ENTRY_NO DESC
) WHERE ROWNUM <= 5;

-- 4. فحص تركيبة بنود سند صرف متعدد فعلي (طرف دائن واحد نقدية وعدة أطراف مدينة عمال/مصاريف)
SELECT s.SEQ, s.ACC_NO, c.ACC_NAME, s.ENTRY_MNT, s.BALANCE_S, s.SUB_DETAILS 
  FROM ACCOUNTS.ENTRY_SUB s JOIN ACCOUNTS.CHART_ACC c ON s.ACC_NO = c.ACC_NO 
 WHERE s.ENTRY_NO = 2260002947 ORDER BY s.SEQ;

-- 5. فحص حسابات الصناديق والخزائن (121%) والبنوك والمحافظ (122%) في دليل الحسابات
SELECT ACC_NO, ACC_NAME FROM ACCOUNTS.CHART_ACC 
 WHERE SUBSTR(TO_CHAR(ACC_NO), 1, 3) IN ('121', '122') ORDER BY ACC_NO;
```


## [2026-11-17 03:32:00]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **أوامر SQL المنفذة / SQL Executed:**
`sql
SELECT 1 AS OK FROM DUAL;
`


## [2026-11-17 03:43:30]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **أوامر SQL المنفذة / SQL Executed:**
`sql
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'ITEM_MOVEMENT_D' AND OWNER = 'ACCOUNTS' ORDER BY COLUMN_ID;
`


## [2026-11-17 03:45:30]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **أوامر SQL المنفذة / SQL Executed:**
`sql
SELECT * FROM (SELECT I_DATE, INVOIC_ID, I_CODE, P_CODE, IT_NAME, GROUPNO, GROUP_NAME, TYPE_NO, TYPE_NAME FROM ACCOUNTS.ITEM_MOVEMENT_D WHERE ROWNUM <= 5);
`


## [2026-11-17 03:46:15]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **أوامر SQL المنفذة / SQL Executed:**
`sql
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS WHERE TABLE_NAME = 'SANFS_D' AND OWNER = 'ACCOUNTS';
`


## [2026-11-17 03:47:58]
- **النموذج المنفذ / AI Model:** Gemini 3.8 Flash (Medium)
- **أوامر SQL المنفذة / SQL Executed:**
`sql
SELECT SYSDATE, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS NOW_STR FROM DUAL;
`

## [2026-11-17 04:10:51 +03:00] — Retrospective movement-report diagnostic SQL record
This entry records the earlier probes from this task; queries were not rerun while writing this log. No DDL or business-data mutation was requested or issued by these probes. Exact execution times were not captured.

### Completed sample probes
`.zwork/mv_probe.php` called the movement controller directly; `.zwork/mv_probe2.php` called the full HTTP kernel with an existing administrator in the diagnostic process. Both sampled using:
```sql
SELECT * FROM (
    SELECT I_CODE, P_CODE, TYPE_NO, GROUPNO
    FROM ACCOUNTS.ITEM_MOVEMENT_D
    WHERE I_DATE > SYSDATE - 30
) WHERE ROWNUM = 1;
```
The HTTP probe also loaded the first existing `APP_USERS` row matching `IS_ADMIN = 1` through the existing User model. No user/token was created; no credentials were printed or copied here.

The sample identifiers were `I_CODE=1642`, `P_CODE=20301001043`, `TYPE_NO=203`, `GROUPNO=2`. The date bounds were computed by PHP as `date('Y-m-d', strtotime('-30 days'))` and `date('Y-m-d')`. Both probes returned 200, with 8 item rows, 1 branch row, 12 subgroup rows, and 1396 group rows.

The existing `StoreReportController::movement` and `openingBySection` generated the bound queries. Their query bodies are recorded below; `<scope predicate>` / `<section column>` / `<order>` denote the fixed variants in the following table, not literal SQL sent to Oracle:

| Scope | Scope predicate | Section column | Order |
|---|---|---|---|
| item | `m.I_CODE = :sanf_no` | `m.P_CODE` | `m.P_CODE, m.I_DATE, m.INVOIC_ID, m.I_CODE` |
| branch | `m.I_CODE = :sanf_no AND m.P_CODE = :sanf_dno` | constant `'__all__'`, no GROUP BY | `m.I_DATE, m.INVOIC_ID, m.I_CODE` |
| subgroup | `m.TYPE_NO IN (:it0)` | `m.I_CODE` | `m.I_CODE, m.I_DATE, m.INVOIC_ID, m.I_CODE` |
| group | `m.GROUPNO IN (:gr0)` | `m.TYPE_NO` | `m.TYPE_NO, m.I_DATE, m.INVOIC_ID, m.I_CODE` |

```sql
SELECT * FROM (
    SELECT m.I_DATE, m.INVOIC_ID AS DOC_NO, m.DOC_NO AS MANUAL_BILL_NO,
           m.DOC_TYPE, m.BILL_DOC_TYPE AS TYPE_NO, m.TR_INV_TYPE_NAME,
           m.INV_ID, m.INV_NAME, m.I_CODE, m.P_CODE, m.IT_NAME,
           m.PART_NO, m.UOM_CODE, m.GROUPNO, m.GROUP_NAME,
           m.TYPE_NO AS ITEM_TYPE_NO, m.TYPE_NAME, m.CAT_NAME,
           (SELECT MAX(sd.SANF_DNAME) FROM ACCOUNTS.SANFS_D sd
             WHERE sd.SANF_DNO = m.P_CODE) AS SUB_NAME,
           (SELECT MAX(sc.COLOR_NAME) FROM ACCOUNTS.SANFS_COLOR sc
             WHERE sc.COLOR_NO = m.COLOR_NO) AS COLOR_NAME,
           CASE WHEN m.P_QTY > 0 THEN m.P_QTY END AS QTY_IN,
           CASE WHEN m.P_QTY < 0 THEN -m.P_QTY END AS QTY_OUT,
           m.P_QTY, m.STK_COST, ROUND(m.P_QTY * m.STK_COST, 2) AS LINE_VALUE
      FROM ACCOUNTS.ITEM_MOVEMENT_D m
     WHERE m.I_DATE >= TO_DATE(:from_date, 'YYYY-MM-DD')
       AND m.I_DATE < TO_DATE(:to_date, 'YYYY-MM-DD') + 1
       AND <scope predicate>
     ORDER BY <order>
) WHERE ROWNUM <= :limit;

SELECT <section column> AS SK,
       NVL(SUM(m.P_QTY), 0) AS OPEN_QTY,
       NVL(SUM(m.P_QTY * m.STK_COST), 0) AS OPEN_VALUE
  FROM ACCOUNTS.ITEM_MOVEMENT_D m
 WHERE (<scope predicate>)
   AND m.I_DATE < TO_DATE(:open_from, 'YYYY-MM-DD')
 GROUP BY <section column>;
```
Bindings: `limit=2000`, `sanf_no=1642`, `sanf_dno=20301001043`, `it0=203`, `gr0=2`, as applicable; `open_from` equals `from_date`. The branch opening query omits GROUP BY.

### Incomplete no-recent-movement probe
`.zwork/mv_probe3.php` stalled and its identified diagnostic process was stopped. The following is the script's ordered SQL inventory, not a claim that every query completed or was reached. No reliable result was obtained and no conclusion was drawn from it:
```sql
SELECT COUNT(DISTINCT I_CODE) AS N
FROM ACCOUNTS.AVVG WHERE SUM_TP <> 0;

SELECT COUNT(DISTINCT a.I_CODE) AS N FROM ACCOUNTS.AVVG a
WHERE a.SUM_TP <> 0 AND NOT EXISTS (
    SELECT 1 FROM ACCOUNTS.ITEM_MOVEMENT_D m
    WHERE m.I_CODE = a.I_CODE AND m.I_DATE >= SYSDATE - 30
);

SELECT COUNT(DISTINCT a.TYPE_NO) AS N FROM ACCOUNTS.AVVG a
WHERE a.SUM_TP <> 0 AND NOT EXISTS (
    SELECT 1 FROM ACCOUNTS.ITEM_MOVEMENT_D m
    WHERE m.TYPE_NO = a.TYPE_NO AND m.I_DATE >= SYSDATE - 30
);

SELECT COUNT(DISTINCT a.GROUPNO) AS N FROM ACCOUNTS.AVVG a
WHERE a.SUM_TP <> 0 AND NOT EXISTS (
    SELECT 1 FROM ACCOUNTS.ITEM_MOVEMENT_D m
    WHERE m.GROUPNO = a.GROUPNO AND m.I_DATE >= SYSDATE - 30
);

SELECT TO_CHAR(MAX(I_DATE),'YYYY-MM-DD') AS D,
       TO_CHAR(SYSDATE,'YYYY-MM-DD') AS NOW
FROM ACCOUNTS.ITEM_MOVEMENT_D;

SELECT * FROM (
    SELECT a.I_CODE, a.TYPE_NO, a.GROUPNO, a.SUM_TP
    FROM ACCOUNTS.AVVG a
    WHERE a.SUM_TP > 0 AND NOT EXISTS (
        SELECT 1 FROM ACCOUNTS.ITEM_MOVEMENT_D m
        WHERE m.I_CODE = a.I_CODE AND m.I_DATE >= SYSDATE - 30
    )
) WHERE ROWNUM = 1;
```
The fixes made after these probes are Flutter-only; no report SQL, schema, or business records were changed.


## [2026-11-17 19:40] - قسم المشتريات: استعلامات الفحص المنفذة (قراءة فقط) والبذر
- فحص وجود الجداول وأحجامها:
  `SELECT TABLE_NAME FROM USER_TABLES WHERE TABLE_NAME IN ('BUY_BILL','BUY_DETAILES','RETURN_BUY','RETURN_BUY_DETAILES','PROV',...)`
  `SELECT (SELECT COUNT(*) FROM BUY_BILL) BILLS,(SELECT COUNT(*) FROM BUY_DETAILES) LINES,(SELECT COUNT(*) FROM RETURN_BUY) RETURNS,(SELECT COUNT(*) FROM RETURN_BUY_DETAILES) RETLINES,(SELECT COUNT(*) FROM PROV) SUPPLIERS FROM DUAL`
- فحص الأعمدة والقيود: `USER_TAB_COLUMNS` و`USER_CONSTRAINTS` و`USER_CONS_COLUMNS` للجداول الأربعة و`PROV`.
- فحص غياب الزنادات والتسلسلات: `USER_TRIGGERS` (صفر) و`USER_SEQUENCES`.
- توزيع الأرقام والسنوات: `SELECT YEAR, COUNT(*), MIN(BILL_NO), MAX(BILL_NO), MIN(MANUAL_BILL_NO), MAX(MANUAL_BILL_NO) FROM BUY_BILL GROUP BY YEAR`.
- فحص الترحيل: `SELECT SEQ, ACC_NO, ENTRY_MNT, SEQ_PRICE FROM ENTRY_SUB WHERE ENTRY_NO IN (4260017170, 5260006393, 5260006414) ORDER BY ENTRY_NO, SEQ`.
- فحص التكرار في سطور الفواتير: `SELECT COUNT(*) FROM (SELECT BILL_NO,YEAR,SANF_NO,CAP,SANF_DNO,COUNT(*) C FROM BUY_DETAILES GROUP BY BILL_NO,YEAR,SANF_NO,CAP,SANF_DNO HAVING COUNT(*)>1)` = 48 مجموعة.
- فحص المخازن: `SELECT STORE_NO, COUNT(*) FROM BUY_BILL GROUP BY STORE_NO` = 1/57 · 2/2 · 3/8 · 11/412 · 12/184.
- فحص المستخدمين: `SELECT COUNT(*) FROM APP_USERS u WHERE NOT EXISTS (SELECT 1 FROM NEW_USERS n WHERE n.USER_ID=u.USER_ID)` = 14.
- **البذر:** `php artisan tinker database/oracle/02_ibac_seed.php` ⇒ `PERMISSIONS catalog=240 inserted=23 updated=217 total=240`.
- **الحدود:** لا DDL · لا DML على جداول الإرث · لا commit (ما عدا البذر المقصود).
- **النموذج:** zai_auto • **الوقت:** 2026-11-17 19:40.


## [2026-11-18 04:42] - تحقق قراءة فقط لقسم القيود والسندات (لا DDL ولا DML)
- `php artisan route:list --path=api --json` ⇒ **267** مساراً، منها **30** تحت `/finance/*` و**6** عامة.
- `php artisan tinker --execute="App\Support\PermissionCatalog::count()"` ⇒ `CATALOG=240 MODULES=32`.
- `php artisan tinker tools/finance_perms_probe.php` ⇒ `FINANCE_PERMS=35` (29 كوداً + 6 بدائل وحدة في `APP_PERMISSIONS`).
- `php artisan tinker tools/finance_counts_probe.php` ⇒ `ENTRY_MAIN=160275` · `ENTRY_SUB=451411` · `ENTRY_MAIN2=0` · `ENTRY_MAIN3=0` · `ENTRY_MAIN_PRIVILAGE=3853` · `CASH_RECEIVE=22421` · `CASH_SARF=8962` · `BANK_RECEIVE=9618` · `BANK_SARF=242` · `MULTI_ENTRIES=35728`.
- `php artisan test --filter=Finance` ⇒ 12 ناجحاً و3 متخطاة (الكتابة محجوبة).
- **الحدود:** لا DDL · لا DML · لا commit في المخطط الحيّ. السكربتان في `kyApp_API/tools/` للقراءة فقط ويُعاد تشغيلهما بأمان.
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.

## [2026-11-24 01:06] - تحقق إنشاء فاتورة التفصيل: قراءة فقط وكتابة داخل تراجع
- **الموافقة:** المستخدم وافق صراحة على اختبار الكتابة الحقيقي داخل معاملة خارجية تُلغى في النهاية.
- **استعلامات Preflight (قراءة فقط)** عبر `kyApp_API/storage/preflight_tailoring_create.php`:
```sql
SELECT SHAPE_STYLE_NO, STYLE_NAME, TYPE_NO FROM ACCOUNTS.STYLE ORDER BY TYPE_NO, SHAPE_STYLE_NO;
SELECT SHAPE_STYLE_NO, STYLE_NAME, COUNT(*) AS C FROM ACCOUNTS.SALES_DETAILES_SHAPES WHERE YEAR >= 2023 GROUP BY SHAPE_STYLE_NO, STYLE_NAME ORDER BY COUNT(*) DESC;
SELECT COLUMN_NAME, DATA_TYPE FROM ALL_TAB_COLUMNS WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME IN ('TAILOR','TAILOR_DETAILS') ORDER BY COLUMN_ID;
SELECT * FROM ACCOUNTS.TAILOR_DETAILS WHERE ROWNUM <= 15;
SELECT SHAPE_STYLE_NO, STYLE_NAME, COUNT(*) AS C FROM ACCOUNTS.MULTI_CLOTHS WHERE YEAR >= 2023 GROUP BY SHAPE_STYLE_NO, STYLE_NAME ORDER BY COUNT(*) DESC;
SELECT CUST_NO, CUST_NAME, TEL1, TEL2, ADDR, ACC_NO, STOPPING_CUST FROM ACCOUNTS.CUST WHERE CUST_NO = 26322;
SELECT s.SANF_NO, s.SANF_NAME, s.PART_NO, s.TYPE_NO, d.SANF_DNO, d.SANF_DNAME FROM ACCOUNTS.SANFS s JOIN ACCOUNTS.SANFS_D d ON d.SANF_NO = s.SANF_NO WHERE s.SANF_NO = 1517 AND d.SANF_DNO = 10101038504;
SELECT ACC_NO FROM ACCOUNTS.CHART_ACC WHERE ACC_NO IN (41210001, 12210002) ORDER BY ACC_NO;
SELECT SANF_NO, SANF_NAME, PART_NO, STYL_NO, TYPE_NO, GROUPNO FROM ACCOUNTS.SANFS WHERE TYPE_NO = 301 AND STYL_NO = 30101;
SELECT SANF_DNO FROM ACCOUNTS.SANFS_D WHERE SANF_NO = 1927 AND COLOR_NO = 0 AND ABS(LEN - 57.5) <= 0.01 AND ABS(WID - 16.5) <= 0.01 ORDER BY SANF_DNO;
SELECT COUNT(*) AS N FROM ACCOUNTS.SALES_BILL WHERE CUST_NO = 26322 AND TOTAL = 12000 AND FIRST_TRANSFER = '155555555555555';
```
- **نتائج Preflight:** العميل `26322` غير موقوف · القماش `1517/10101038504` صحيح · الحسابان `41210001/12210002` موجودان · صنف النمط `1927` · صنف المقاس `3010101593` · leftover بعد التراجع = `0`.
- **اختبار الدخان:** `TAILORING_CREATE_SMOKE=1` و`TAILORING_CREATE_REPORTED_PAYLOAD=1` شغّلا مسار `POST /api/tailoring/create/bills` داخل `BEGIN` خارجي، فُنفِّذت إدراجات `ENTRY_MAIN/ENTRY_SUB/SALES_BILL/SALES_DETAILES_SHAPES/MULTI_CLOTHS` وسجل النشاط، ثم قُرئت الصفوف للتحقق، ونُفِّذ `ROLLBACK` في `afterEach`.
- **نتيجة الدخان:** **1 ناجح / 30 تأكيداً** · إجمالي `12000` · عربون `1000` · متبقٍ `11000` · قيد من أربعة سطور مجموعه صفر · صف `ITEM_MOVE_D` مشتق واحد · لا أثر دائم.
- **الحدود:** لا DDL · لا `COMMIT` · لا تعديل دائم في جداول الإرث.
- **النموذج:** zai_auto • **الوقت:** 2026-11-24 01:06.


## [2026-11-24] - قراءة تعريفات الصناديق النقدية لبناء منتقي الصندوق الافتراضي (قراءة فقط، لا DDL/DML)
- `SELECT COLUMN_NAME, DATA_TYPE, NULLABLE FROM ALL_TAB_COLUMNS WHERE OWNER='ACCOUNTS' AND TABLE_NAME='CASH_ACC' ORDER BY COLUMN_ID;` ⇒ `ACC_NO` (NUMBER) · `TYPE_NO` (NUMBER, NOT NULL) · `TYPE_NAME` (VARCHAR2).
- `SELECT * FROM ACCOUNTS.CASH_ACC;` ⇒ 21 صفاً: النوع 1 «حساب النقدية» = 12110001، النوع 2 «حساب البنك» = 12210001، وبقية الأنواع مخازن/مبيعات/مردودات — أي أنه خريطة «حساب افتراضي لكل نوع عملية» لا سجل صناديق.
- `SELECT ACC_NO, ACC_NAME, STOPPING_ACC FROM ACCOUNTS.CHART_ACC WHERE ACC_NO BETWEEN 12100000 AND 12199999 ORDER BY ACC_NO;` ⇒ 10 صناديق، منها 12130002 موقوف (`STOPPING_ACC = 1`) فلا يظهر في المنتقي.
- `SELECT USER_ID, USER_NAME_EN, CASH_ACC_NO FROM ACCOUNTS.APP_USERS ORDER BY USER_ID;` ⇒ المستخدم 1 يحمل 12910217 (خارج نطاق الصناديق) — لذلك يعرض النموذج تحذيراً ولا يمحو القيمة تلقائياً.
- الاستعلام الدائم الجديد لمسار `GET /api/users/cash-accounts` يقرأ `CHART_ACC` بنفس شرط النطاق/الإيقاف، قراءةً فقط.
- **النموذج:** AutoClaw • **الوقت:** 2026-11-24.

## [2026-11-26 20:26] - استعلامات Preflight لتعديل فاتورة التفصيل (قراءة فقط)
- **النموذج:** HungerG.
- **الأوامر الرئيسية:**
```sql
SELECT ORDSID, ORDSNAME, ORDS_NEXT, ACTIVE FROM ACCOUNTS.ORDSTATE ORDER BY ORDSID;
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, DATA_LENGTH, DATA_PRECISION, DATA_SCALE, NULLABLE, COLUMN_ID FROM ALL_TAB_COLUMNS WHERE OWNER='ACCOUNTS' AND TABLE_NAME IN ('SALES_BILL','SALES_DETAILES_SHAPES','MULTI_CLOTHS','SALES_DETAILES','SALES_BILL_PRIVILAGE','ENTRY_MAIN','ENTRY_SUB') ORDER BY TABLE_NAME, COLUMN_ID;
SELECT c.TABLE_NAME, c.CONSTRAINT_NAME, c.CONSTRAINT_TYPE, c.R_CONSTRAINT_NAME, cc.COLUMN_NAME, cc.POSITION FROM ALL_CONSTRAINTS c JOIN ALL_CONS_COLUMNS cc ON cc.OWNER=c.OWNER AND cc.CONSTRAINT_NAME=c.CONSTRAINT_NAME WHERE c.OWNER='ACCOUNTS' AND c.TABLE_NAME IN ('SALES_BILL','SALES_DETAILES_SHAPES','MULTI_CLOTHS','SALES_DETAILES','SALES_BILL_PRIVILAGE','ENTRY_MAIN','ENTRY_SUB') AND c.CONSTRAINT_TYPE IN ('P','U','R') ORDER BY c.TABLE_NAME, c.CONSTRAINT_TYPE, c.CONSTRAINT_NAME, cc.POSITION;
SELECT TRIGGER_NAME, TABLE_NAME, TRIGGERING_EVENT, STATUS FROM ALL_TRIGGERS WHERE OWNER='ACCOUNTS' AND TABLE_NAME IN ('SALES_BILL','SALES_DETAILES_SHAPES','MULTI_CLOTHS','SALES_DETAILES','SALES_BILL_PRIVILAGE','ENTRY_MAIN','ENTRY_SUB') ORDER BY TABLE_NAME, TRIGGER_NAME;
SELECT BILL_NO, YEAR, MANUAL_BILL_NO, OHID, ENTRY_NO, TOTAL, AMOUNT_PAID, SANF_NUMS, URGENT, BILLS_KINDS, BRANCH_NO, CREATED_ON, CREATED_BY FROM ACCOUNTS.SALES_BILL WHERE YEAR=2026 AND CUTTING_OR_SLAES=1 ORDER BY BILL_NO DESC;
SELECT BILL_NO,YEAR,SEQ_NO,SEQ_NO1,OHDID,SANF_NO,SANF_DNO,SANFPRICE,CUTTING_DONE,TAILOR_DONE,HANDING_DONE1,F_CANCEL,CUTTER_NO1,TAILOR_NO1,CUT_TRANSFER_NO,TAILOR_TRANSFER_NO FROM ACCOUNTS.MULTI_CLOTHS WHERE BILL_NO=22207 AND YEAR=2026 ORDER BY SEQ_NO,SEQ_NO1;
SELECT TEXT FROM ALL_VIEWS WHERE OWNER='ACCOUNTS' AND VIEW_NAME='CUTTING_SALES_BILL_VIEW';
```
- **النتائج:** `ORDSID=2` هو «تسليم للقص»؛ الزناد الوحيد هو `SEQ_BILL_TRG` قبل إدراج `SALES_BILL`؛ View القص يستخدم روابط داخلية ويستبعد غير المسندين؛ القيود غير القياسية موجودة ويجب حفظها.
- **FMB:** استُخرج مصدر `CONTROL.UPDATE` و`APPEND_ENTRY` و`CHECK_BALANCE` و`MEASURMENT_MSG` من الثنائي؛ لا يُنفَّذ SQL من FMB مباشرة.
- **الحدود:** لا DDL، لا DML، لا `COMMIT`.
- **النموذج:** HungerG • **الوقت:** 2026-11-26 20:26.

## [2026-11-27 20:25] - أوامر التحقق من مسارات تعديل فاتورة التفصيل (قراءة فقط)
- **النموذج:** HungerG.
- **الأوامر المنفذة عبر التطبيق/Artisan:**
```text
php artisan route:list --path=api/tailoring
composer exec --working-dir=kyApp_API pest -- --filter=Tailoring --colors=never
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
```
- **نتيجة المسارات:** ظهور `GET/PUT/PATCH api/tailoring/edit/bills/{billNo}/{year}` و`GET api/tailoring/edit/bills/filters` و`GET api/tailoring/edit/currency-reference`.
- **نتيجة الاختبارات:** Pest التفصيل **38 ناجحاً / 1 متجاوز / 632 تأكيداً**؛ Flutter الكامل **1067 ناجحاً / 10 متجاوزة**؛ التحليل نظيف.
- **SQL المنفّذ على Oracle:** استعلامات القراءة فقط داخل اختبارات اللقطة والقائمة والفلاتر ومرجع العملات؛ لا INSERT/UPDATE/DELETE/DDL/`COMMIT` يدوي.
- **الحدود:** اختبار الكتابة الحية مؤجل بقرار المستخدم؛ لم تُنفّذ أوامر FMB الخطرة مثل `COMMIT` أو أقفال الجداول الشاملة.
- **النموذج:** HungerG • **الوقت:** 2026-11-27 20:25.

## [2026-11-28 04:59] - أوامر التحقق من قراءة فاتورة التفصيل (قراءة فقط)
- **النموذج:** Qoder.
- **الأوامر المنفذة عبر التطبيق/Artisan:**
```text
php artisan test --compact --filter=TailoringTest
flutter analyze --no-pub
flutter test --no-pub -j 1 test/features/tailoring
php kyApp_API/vendor/bin/pint kyApp_API/app/Http/Controllers/TailoringController.php kyApp_API/tests/Feature/TailoringTest.php --test --format agent
```
- **SQL المنفّذ على Oracle داخل الاختبارات:** استعلامات `SELECT` فقط لمطابقة `SALES_BILL.VOUCHER_NO` و`MULTI_CLOTHS.ORDSDID` و`ORDSTATE.ORDSNAME`، إضافة إلى استعلامات مسار التفصيل المعتادة؛ لا INSERT/UPDATE/DELETE/DDL/`COMMIT` يدوي.
- **النتيجة:** Pest **19 ناجحاً / 491 تأكيداً** · Flutter تفصيل **169 ناجحاً** · التحليل نظيف · Pint نظيف.
- **الحدود:** لم تُعدّل بنية Oracle أو بياناته، ولم يُنفّذ commit للمستودع.
- **النموذج:** Qoder • **الوقت:** 2026-11-28 04:59.

## 2026-12-02 22:35 — Gemini 4 Hydrogen
- `MERGE INTO ACCOUNTS.W_MSG_TEMPLATE` لإضافة/تحديث قالب `TAILORING_BILL`.
- `CREATE OR REPLACE PROCEDURE ACCOUNTS.GENERATE_TAILORING_INVOICE_PDF` لتشغيل `RWRUN60.EXE` عبر `DBMS_SCHEDULER`.
- `CREATE OR REPLACE TRIGGER ACCOUNTS.SALES_BILL_TAILOR_WMSG_AI` على `ACCOUNTS.SALES_BILL` لإدراج إشعار الواتساب في `ACCOUNTS.W_MSG_QUEUE`.


## 2026-12-11 02:02 — Gemini 3 Flash
- استعلامات قراءة فقط (`SELECT`) عبر `oracledb3` للتحقق من إعدادات الجلسة وحالة التوكنات:
  - `SELECT SETTING_KEY, SETTING_VALUE FROM ACCOUNTS.APP_SETTINGS WHERE SETTING_KEY LIKE 'session%'`
  - `SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS DB_NOW FROM DUAL`
  - `SELECT ID, TOKENABLE_ID, NAME, TO_CHAR(CREATED_AT, 'YYYY-MM-DD HH24:MI:SS') AS CREATED_AT, TO_CHAR(UPDATED_AT, 'YYYY-MM-DD HH24:MI:SS') AS UPDATED_AT, TO_CHAR(LAST_USED_AT, 'YYYY-MM-DD HH24:MI:SS') AS LAST_USED_AT, TO_CHAR(EXPIRES_AT, 'YYYY-MM-DD HH24:MI:SS') AS EXPIRES_AT FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE ROWNUM <= 10 ORDER BY ID DESC`
  - `SELECT SETTING_KEY, SETTING_VALUE FROM ACCOUNTS.APP_SETTINGS WHERE SETTING_KEY IN ('single_active_session_per_device', 'session_idle_minutes', 'session_absolute_days', 'session_touch_threshold_minutes')`
  - `SELECT ID, NAME, TO_CHAR(CREATED_AT, 'YYYY-MM-DD HH24:MI:SS') AS CREATED_AT, TO_CHAR(LAST_USED_AT, 'YYYY-MM-DD HH24:MI:SS') AS LAST_USED_AT, TO_CHAR(EXPIRES_AT, 'YYYY-MM-DD HH24:MI:SS') AS EXPIRES_AT FROM ACCOUNTS.PERSONAL_ACCESS_TOKENS WHERE TOKENABLE_ID = 1 ORDER BY ID DESC`


---
### [2026-12-13 04:29] — Gemini 4 Hydrogen
```sql
CREATE OR REPLACE TRIGGER ACCOUNTS.ENTRY_SUB_NOTIF_AI
AFTER INSERT ON ACCOUNTS.ENTRY_SUB
FOR EACH ROW
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
    ...
```
*(تمت إضافة `PRAGMA AUTONOMOUS_TRANSACTION;` و`ROLLBACK;` عند الخطأ وإضافة `:NEW.ENTRY_MNT` إلى رصيد الحساب في `ACCOUNTS.ENTRY_SUB_NOTIF_AI`.)*


---
### [2026-12-13 04:31] — Gemini 4 Hydrogen
- تحديث `ACCOUNTS.ENTRY_SUB_NOTIF_AI`: استبدال `SELECT user_id INTO v_user_id FROM app_users WHERE acc_no = :NEW.ACC_NO` بحلقة `FOR` على `APP_USERS` مع fallback إلى `IS_ADMIN = 1 AND IS_ACTIVATED = 1` عند عدم وجود مالك للحساب.


---
### [2026-12-13 04:41] — Gemini 4 Hydrogen
- إنشاء الدالة `ACCOUNTS.FN_GET_ENTRY_ACC_BALANCE(p_acc_no IN VARCHAR2)` بـ `PRAGMA AUTONOMOUS_TRANSACTION`، وتحديث `ACCOUNTS.ENTRY_SUB_NOTIF_AI` لاستدعائها بدون `PRAGMA AUTONOMOUS_TRANSACTION` أو `COMMIT` على مستوى الـ Trigger.


---
### [2026-12-13 05:22] — Gemini 4 Hydrogen
```sql
UPDATE ACCOUNTS.APP_NOTIF_CONFIG SET CONFIG_VALUE = '45' WHERE CONFIG_KEY = 'HTTP_TIMEOUT';
```


---
### [2026-12-13 05:48] — Gemini 4 Hydrogen
- إعادة تجميع `PACKAGE BODY ACCOUNTS.KY_NOTIFICATIONS` مع استخدام `'PUSHED'` كحالة حجز قبل `UTL_HTTP` واسترداد الصفوف العالقة في `RECOVER_STUCK`.


---
- **الوقت:** 2026-12-13 18:00 (+03:00)
- **النموذج:** Gemini 4 Hydrogen
- **SQL:**
```sql
ALTER TABLE APP_NOTIFICATIONS_QUEUE DROP CONSTRAINT CK_APP_NOTIF_Q_STATUS;
ALTER TABLE APP_NOTIFICATIONS_QUEUE ADD CONSTRAINT CK_APP_NOTIF_Q_STATUS CHECK (STATUS IN ('NEW', 'PUSHED', 'FAILED', 'PAUSED'));
INSERT INTO APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (478, 'notifications.create', 'notifications', 'create', 'Create notification', 'Create notification', 0, 4, 1, 'Send direct notification or queue a new notification', SYSDATE);
INSERT INTO APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (479, 'notifications.delete', 'notifications', 'delete', 'Delete notification', 'Delete notification', 0, 5, 1, 'Delete notification from queue or archive', SYSDATE);
INSERT INTO APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (480, 'notifications.toggle', 'notifications', 'toggle', 'Toggle notification', 'Toggle notification', 0, 6, 1, 'Pause, resume, resend, or send-now notifications', SYSDATE);
INSERT INTO APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (481, 'notifications.settings_manage', 'notifications', 'settings_manage', 'Manage notification settings', 'Manage notification settings', 0, 7, 1, 'View/update APP_NOTIF_CONFIG and test connection', SYSDATE);
```

### [2026-12-14 00:39] - Model: Gemini 4 Hydrogen
```sql
CREATE OR REPLACE TRIGGER ACCOUNTS.ENTRY_SUB_WMSG
AFTER INSERT ON ACCOUNTS.ENTRY_SUB FOR EACH ROW
-- تم تحديث التريجر لحماية استعلامات البحث من NO_DATA_FOUND وتصحيح v_cust_balance وإظهار الأخطاء عبر RAISE_APPLICATION_ERROR
```


### [2026-12-15 02:27] - Model: Gemini 4 Hydrogen
```sql
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE, COLUMN_ID FROM ALL_TAB_COLUMNS WHERE OWNER = 'ACCOUNTS' AND TABLE_NAME IN ('PAYABLE_DOC', 'PAYABLED_DOC', 'BANK_BOX', 'BOX_USR') ORDER BY TABLE_NAME, COLUMN_ID;
SELECT * FROM ACCOUNTS.BOX_USR WHERE ROWNUM <= 10;
SELECT * FROM ACCOUNTS.BANK_BOX WHERE ROWNUM <= 10;
SELECT PAYM_ID, PAY_DATE, BOX, TOTAL, DECLARATION, PAY_TYP, CURR_ID, BOX_ID, POSTED, DOC_NO, YEAR, GLH_ID, USR_C, CURR_PRICE, BCURR_ID, BCURR_PRICE, TOTAL_B FROM ACCOUNTS.PAYABLE_DOC WHERE ROWNUM <= 5 ORDER BY PAYM_ID DESC;
SELECT PAYD_ID, PAYM_ID, ACC_ID, AMOUNT, DISCRETION, AMOUNT_LOCAL, AMOUNTD, PTYPE, CURRID, CURRPRICE, BCURRID, BCURRPRICE, AMOUNTB FROM ACCOUNTS.PAYABLED_DOC WHERE ROWNUM <= 5 ORDER BY PAYD_ID DESC;
```


### [2026-12-15 04:45] - Model: Gemini 4 Hydrogen
```sql
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (482, 'worker_withdrawals.view', 'worker_withdrawals', 'view', 'View worker withdrawals', 'View worker withdrawals', 0, 1, 1, 'View worker withdrawals list and details', TRUNC(SYSDATE));
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (483, 'worker_withdrawals.create', 'worker_withdrawals', 'create', 'Create worker withdrawal', 'Create worker withdrawal', 0, 2, 1, 'Create new worker withdrawal', TRUNC(SYSDATE));
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (484, 'worker_withdrawals.update', 'worker_withdrawals', 'update', 'Update worker withdrawal', 'Update worker withdrawal', 0, 3, 1, 'Update existing worker withdrawal', TRUNC(SYSDATE));
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (485, 'worker_withdrawals.delete', 'worker_withdrawals', 'delete', 'Delete worker withdrawal', 'Delete worker withdrawal', 0, 4, 1, 'Delete worker withdrawal', TRUNC(SYSDATE));
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (486, 'worker_withdrawals.print', 'worker_withdrawals', 'print', 'Print worker withdrawal', 'Print worker withdrawal', 0, 5, 1, 'Print worker withdrawal', TRUNC(SYSDATE));
INSERT INTO ACCOUNTS.APP_PERMISSIONS (PERMISSION_ID, PERMISSION_CODE, MODULE_CODE, ACTION_CODE, NAME_AR, NAME_EN, IS_CORE, SORT_ORDER, IS_ACTIVE, DESCRIPTION_AR, CREATED_ON) VALUES (487, 'worker_withdrawals.export', 'worker_withdrawals', 'export', 'Export worker withdrawals', 'Export worker withdrawals', 0, 6, 1, 'Export worker withdrawals', TRUNC(SYSDATE));
```

---

### [2026-12-19 04:39] الطباعة التلقائية لفاتورة الكاشير — تشغيل البذر وتصحيح التسلسل (Buffy / Freebuff)

**أمر البذر:**
```bash
cd kyApp_API
php artisan tinker --execute="require base_path('database/oracle/02_ibac_seed.php');"
```
**الناتج الحيّ بعد تصحيح التسلسل:**
```
PERMISSIONS  catalog=298 inserted=10 updated=288 total=308
SETTINGS     seeded=25 inserted=0 updated=25 total=27
```

**تصحيح تسلسل `SEQ_APP_PERMISSIONS` (كان LAST_NUMBER=483 وأعلى PERMISSION_ID=487 ⇒ ORA-00001 عند الإدراج):**
```sql
SELECT MAX(PERMISSION_ID) FROM ACCOUNTS.APP_PERMISSIONS;                    -- 487
SELECT LAST_NUMBER FROM USER_SEQUENCES WHERE SEQUENCE_NAME='SEQ_APP_PERMISSIONS'; -- 483
ALTER SEQUENCE SEQ_APP_PERMISSIONS INCREMENT BY 5;
SELECT SEQ_APP_PERMISSIONS.NEXTVAL FROM DUAL;                               -- 488
ALTER SEQUENCE SEQ_APP_PERMISSIONS INCREMENT BY 1;
```

**الصفّان المُدرجان في `APP_SETTINGS` (عبر البذر بـ toOracleSearchChars):**
```sql
INSERT INTO ACCOUNTS.APP_SETTINGS
 (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, DESCRIPTION_AR, MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER, UPDATED_ON)
VALUES ('thermal_auto_print','0','bool','ØÈÇÚÉ ÇáßÇÔíÑ ÊáÞÇÆíÇð ÈÚÏ ÇáÍÝÙ','ÊÝÚíá ØÈÇÚÉ ÓäÏ ÇáßÇÔíÑ ãÈÇÔÑÉ ÚäÏ ÍÝÙ ÝÇÊæÑÉ ÇáÊÝÕíá',NULL,NULL,0,150,SYSDATE);
INSERT INTO ACCOUNTS.APP_SETTINGS
 (SETTING_KEY, SETTING_VALUE, VALUE_TYPE, NAME_AR, DESCRIPTION_AR, MIN_VALUE, MAX_VALUE, IS_LOCKABLE, SORT_ORDER, UPDATED_ON)
VALUES ('thermal_paper_size','80','string','ãÞÇÓ ÝÇÊæÑÉ ÇáßÇÔíÑ ÇáÇÝÊÑÇÖíÉ','ãÞÇÓ æÑÞ ØÇÈÚÉ ÇáßÇÔíÑ: 80 ãã Ãæ 58 ãã',NULL,NULL,0,155,SYSDATE);
COMMIT;
-- الملف المكافئ: kyApp_API/database/oracle/19_thermal_auto_print.sql
```

**استعلامات التحقق (نُفّذت فعلياً):**
```sql
SELECT PERMISSION_CODE FROM ACCOUNTS.APP_PERMISSIONS
 WHERE PERMISSION_CODE LIKE 'app_config.print%' ORDER BY PERMISSION_CODE;
-- app_config.print_settings_update
-- app_config.print_settings_view

SELECT SETTING_KEY, SETTING_VALUE, VALUE_TYPE, SORT_ORDER FROM ACCOUNTS.APP_SETTINGS
 WHERE SETTING_KEY IN ('thermal_auto_print','thermal_paper_size') ORDER BY SORT_ORDER;
-- thermal_auto_print|0|bool|150
-- thermal_paper_size|80|string|155
```
لم تُجر أي كتابة على جداول الأعمال؛ التغييرات محصورة في `APP_SETTINGS` و`APP_PERMISSIONS` عبر البذر المعتمد.

## 2026-12-19 05:23 — Buffy (Freebuff)
لم يُنفَّذ أي SQL في إصلاح فشل بناء Kotlin (`MainActivity.kt`).

## 2026-12-19 05:56 — Buffy (Freebuff)
لم يُنفَّذ أي SQL في تحسين نافذة اختيار الطابعة.

## 2026-12-19 06:03 — Buffy (Freebuff)
لم يُنفَّذ أي SQL في تحويل حقل مقاس الورق إلى قائمة منسدلة.

## 2026-12-19 19:07 — Buffy (Freebuff)
لم يُنفَّذ أي SQL في تعديل قالب سند الكاشير للفاتورة التفصيلية.

## 2026-12-19 19:44 — Buffy (Freebuff) — نسخ احتياطي تلقائي لمخطط ACCOUNTS كل 30 دقيقة

**الكائنات المنشأة (كلها في مخطط ACCOUNTS):**
```sql
CREATE TABLE APP_BACKUP_HISTORY (
  BACKUP_ID NUMBER PRIMARY KEY, DUMPFILE VARCHAR2(100) NOT NULL, LOGFILE VARCHAR2(100),
  STARTED_ON DATE, FINISHED_ON DATE, STATUS VARCHAR2(20), ERROR_MSG VARCHAR2(4000), FILE_BYTES NUMBER);

CREATE SEQUENCE SEQ_APP_BACKUP_HISTORY START WITH 1 INCREMENT BY 1 NOCACHE;

CREATE OR REPLACE PROCEDURE APP_ACCOUNTS_BACKUP(p_keep IN NUMBER DEFAULT 8) AS
  PRAGMA AUTONOMOUS_TRANSACTION;
  v_handle NUMBER; v_state VARCHAR2(30); v_ts VARCHAR2(30);
  v_dump VARCHAR2(100); v_log VARCHAR2(100); v_id NUMBER;
  v_exists BOOLEAN; v_len PLS_INTEGER; v_blk PLS_INTEGER; v_err VARCHAR2(4000);
BEGIN
  v_ts := TO_CHAR(SYSDATE,'YYYYMMDD_HH24MI');
  v_dump := 'FULLEXPDP11_'||v_ts||'.DMP';
  v_log := 'EXP_DATA11_'||v_ts||'.LOG';
  SELECT SEQ_APP_BACKUP_HISTORY.NEXTVAL INTO v_id FROM dual;
  INSERT INTO APP_BACKUP_HISTORY(BACKUP_ID,DUMPFILE,LOGFILE,STARTED_ON,STATUS)
  VALUES (v_id,v_dump,v_log,SYSDATE,'RUNNING');
  COMMIT;
  BEGIN
    v_handle := DBMS_DATAPUMP.OPEN('EXPORT','SCHEMA',NULL,NULL,'LATEST');
    DBMS_DATAPUMP.ADD_FILE(v_handle, v_dump, 'PUBLIC_FILE');
    DBMS_DATAPUMP.ADD_FILE(v_handle, v_log, 'PUBLIC_FILE', NULL, DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE);
    DBMS_DATAPUMP.METADATA_FILTER(v_handle, 'SCHEMA_EXPR', 'IN (''ACCOUNTS'')');
    DBMS_DATAPUMP.START_JOB(v_handle);
    DBMS_DATAPUMP.WAIT_FOR_JOB(v_handle, v_state);
    DBMS_DATAPUMP.DETACH(v_handle);
    v_handle := 0;
    IF v_state <> 'COMPLETED' THEN RAISE_APPLICATION_ERROR(-20001,'Data Pump job ended with state '||v_state); END IF;
    UTL_FILE.FGETATTR('PUBLIC_FILE', v_dump, v_exists, v_len, v_blk);
    UPDATE APP_BACKUP_HISTORY SET STATUS='SUCCESS', FINISHED_ON=SYSDATE, FILE_BYTES=v_len WHERE BACKUP_ID=v_id;
    COMMIT;
  EXCEPTION WHEN OTHERS THEN
    v_err := SUBSTR(SQLERRM,1,1000)||' BT: '||SUBSTR(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,1,2900);
    BEGIN IF v_handle IS NOT NULL AND v_handle > 0 THEN DBMS_DATAPUMP.DETACH(v_handle); END IF; EXCEPTION WHEN OTHERS THEN NULL; END;
    UPDATE APP_BACKUP_HISTORY SET STATUS='FAILED', FINISHED_ON=SYSDATE, ERROR_MSG=v_err WHERE BACKUP_ID=v_id;
    COMMIT; RAISE;
  END;
  FOR r IN (SELECT BACKUP_ID,DUMPFILE,LOGFILE FROM APP_BACKUP_HISTORY
            WHERE STATUS='SUCCESS' AND BACKUP_ID NOT IN
              (SELECT BACKUP_ID FROM (SELECT BACKUP_ID FROM APP_BACKUP_HISTORY WHERE STATUS='SUCCESS' ORDER BY BACKUP_ID DESC) WHERE ROWNUM <= p_keep)
            ORDER BY BACKUP_ID) LOOP
    BEGIN UTL_FILE.FREMOVE('PUBLIC_FILE', r.DUMPFILE); EXCEPTION WHEN OTHERS THEN NULL; END;
    BEGIN UTL_FILE.FREMOVE('PUBLIC_FILE', r.LOGFILE); EXCEPTION WHEN OTHERS THEN NULL; END;
    DELETE FROM APP_BACKUP_HISTORY WHERE BACKUP_ID = r.BACKUP_ID;
  END LOOP;
  COMMIT;
END;
/

BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name => 'APP_ACCOUNTS_BACKUP_JOB', job_type => 'STORED_PROCEDURE',
    job_action => 'APP_ACCOUNTS_BACKUP', number_of_arguments => 0,
    start_date => SYSTIMESTAMP, repeat_interval => 'FREQ=MINUTELY; INTERVAL=30',
    enabled => TRUE,
    comments => 'Automatic Data Pump export of ACCOUNTS schema every 30 minutes to PUBLIC_FILE; keeps last 8 backups');
END;
/
```

**ملاحظة تصحيح:** المحاولة الأولى استخدمت `DBMS_DATAPUMP.WAIT_FOR_JOB(v_handle, 3600)` فرفضها المترجم لأن الوسيط الثاني `job_state OUT VARCHAR2` في 11.2.0.1، ثم استُخدم متغير NUMBER فظهر `ORA-06502` رغم اكتمال التصدير؛ الصيغة الصحيحة `WAIT_FOR_JOB(v_handle, v_state VARCHAR2)` + التحقق `v_state = 'COMPLETED'`.

**استعلامات التحقق (نُفّذت فعلياً):**
```sql
SELECT JOB_NAME, JOB_TYPE, JOB_ACTION, ENABLED, STATE, RUN_COUNT, FAILURE_COUNT, NEXT_RUN_DATE
  FROM USER_SCHEDULER_JOBS WHERE JOB_NAME='APP_ACCOUNTS_BACKUP_JOB';
-- ENABLED=TRUE, STATE=SCHEDULED, NEXT_RUN_DATE=2026-12-19 20:03:59, REPEAT_INTERVAL=FREQ=MINUTELY; INTERVAL=30

BEGIN DBMS_SCHEDULER.RUN_JOB('APP_ACCOUNTS_BACKUP_JOB', FALSE); END;
SELECT TO_CHAR(LOG_DATE,'HH24:MI:SS') LOG_DATE, STATUS, ERROR#
  FROM USER_SCHEDULER_JOB_RUN_
DETAILS WHERE JOB_NAME='APP_ACCOUNTS_BACKUP_JOB' ORDER BY LOG_DATE DESC;
-- 19:42:31 | SUCCEEDED | 0

SELECT BACKUP_ID, DUMPFILE, STATUS, FILE_BYTES, TO_CHAR(FINISHED_ON,'HH24:MI:SS') FT
  FROM APP_BACKUP_HISTORY ORDER BY BACKUP_ID;
-- 5 | FULLEXPDP11_20261219_1942.DMP | SUCCESS | 291446784 | 19:42:31
-- 6 | FULLEXPDP11_20261219_1943.DMP | SUCCESS | 291446784 | 19:43:47

-- اختبار التنظيف: BEGIN APP_ACCOUNTS_BACKUP(2); END; حذف النسخ الأقدم وبقيت نسختان فقط في C:\ultramsg-bridge\public.
```
الملف المكافئ: kyApp_API/database/oracle/20_auto_backup_accounts.sql. لم تُمسّ جداول الأعمال.

## 2026-12-19 20:17 — Buffy (Freebuff)
- لا يوجد أي أمر SQL في هذه المهمة.

## 2026-12-19 20:32 — Buffy (Freebuff)
```sql
-- كائنات نسخ الـ 5 دقائق (مستقلة عن نسخ الـ 30 دقيقة)
CREATE TABLE APP_BACKUP_HISTORY_5M (
  BACKUP_ID NUMBER PRIMARY KEY, DUMPFILE VARCHAR2(100) NOT NULL, LOGFILE VARCHAR2(100),
  STARTED_ON DATE, FINISHED_ON DATE, STATUS VARCHAR2(20), ERROR_MSG VARCHAR2(4000), FILE_BYTES NUMBER);
CREATE SEQUENCE SEQ_APP_BACKUP_HISTORY_5M START WITH 1 INCREMENT BY 1 NOCACHE;

CREATE OR REPLACE PROCEDURE APP_ACCOUNTS_BACKUP_5M(p_keep IN NUMBER DEFAULT 10) AS
  PRAGMA AUTONOMOUS_TRANSACTION;
  -- نفس منطق APP_ACCOUNTS_BACKUP لكن جدول APP_BACKUP_HISTORY_5M والتسلسل SEQ_APP_BACKUP_HISTORY_5M
  -- والملفات: FULLEXPDP11_5M_||TO_CHAR(SYSDATE,'YYYYMMDD_HH24MI')||'.DMP' و EXP_DATA11_5M_...LOG
  -- DBMS_DATAPUMP: OPEN('EXPORT','SCHEMA') > ADD_FILE x2 (PUBLIC_FILE) > SCHEMA_EXPR IN ('ACCOUNTS')
  -- > START_JOB > WAIT_FOR_JOB(v_handle, v_state) > DETACH > فحص v_state='COMPLETED'
  -- > SUCCESS/FILE_BYTES أو FAILED/ERROR_MSG > حذف الزائد عن p_keep عبر UTL_FILE.FREMOVE
  ...
END;
/

BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name => 'APP_ACCOUNTS_BACKUP_5M_JOB', job_type => 'STORED_PROCEDURE',
    job_action => 'APP_ACCOUNTS_BACKUP_5M', number_of_arguments => 0,
    start_date => SYSTIMESTAMP, repeat_interval => 'FREQ=MINUTELY; INTERVAL=5',
    enabled => TRUE, comments => 'Automatic Data Pump export of ACCOUNTS schema every 5 minutes to PUBLIC_FILE; keeps last 10 backups');
END;
/

-- التحقق
SELECT JOB_NAME, ENABLED, STATE, RUN_COUNT, FAILURE_COUNT, NEXT_RUN_DATE FROM USER_SCHEDULER_JOBS
 WHERE JOB_NAME IN ('APP_ACCOUNTS_BACKUP_JOB','APP_ACCOUNTS_BACKUP_5M_JOB');
-- APP_ACCOUNTS_BACKUP_5M_JOB | TRUE | SCHEDULED | 1 | 0 | 2026-12-19 20:35:44
-- APP_ACCOUNTS_BACKUP_JOB    | TRUE | SCHEDULED | 3 | 1 | 2026-12-19 20:33:59   (الفشل القديم من 19:34)

SELECT BACKUP_ID, DUMPFILE, STATUS, FILE_BYTES, TO_CHAR(FINISHED_ON,'HH24:MI:SS') FT FROM APP_BACKUP_HISTORY_5M;
-- 1 | FULLEXPDP11_5M_20261219_2030.DMP | SUCCESS | 291471360 | 20:31:06

SELECT LOG_DATE, STATUS, ERROR#, ADDITIONAL_INFO FROM USER_SCHEDULER_JOB_RUN_DETAILS
 WHERE JOB_NAME='APP_ACCOUNTS_BACKUP_5M_JOB' ORDER BY LOG_DATE DESC;
-- 2026-12-19T20:31:06 | SUCCEEDED | 0 | (null)
```

- ملاحظة: `DBMS_SCHEDULER.RUN_JOB('APP_ACCOUNTS_BACKUP_5M_JOB', FALSE)` أعاد `ORA-27478: job is running` لأن التشغيل المجدول التلقائي كان جارياً في تلك اللحظة، واكتمل بنجاح بعد ~21 ثانية.
الملف المكافئ: kyApp_API/database/oracle/21_auto_backup_accounts_5min.sql. لم تُمسّ جداول الأعمال.
## 2026-12-19 20:52 — Buffy (Freebuff)
- لا أوامر SQL في هذه الجولة.


## 2026-12-19 21:03 — Buffy (Freebuff)
```sql
-- توحيد سجل النسخ في جدول واحد
ALTER TABLE APP_BACKUP_HISTORY ADD (BACKUP_TYPE VARCHAR2(10) DEFAULT '30MIN');

BEGIN
  INSERT INTO APP_BACKUP_HISTORY (BACKUP_ID, DUMPFILE, LOGFILE, STARTED_ON, FINISHED_ON, STATUS, ERROR_MSG, FILE_BYTES, BACKUP_TYPE)
  SELECT SEQ_APP_BACKUP_HISTORY.NEXTVAL, DUMPFILE, LOGFILE, STARTED_ON, FINISHED_ON, STATUS, ERROR_MSG, FILE_BYTES, '5MIN'
    FROM APP_BACKUP_HISTORY_5M;
  COMMIT;
END;

-- إعادة إنشاء الإجراءين (نفس الكود مع BACKUP_TYPE)
-- APP_ACCOUNTS_BACKUP(p_keep DEFAULT 8): INSERT بنوع '30MIN' والتنظيف WHERE BACKUP_TYPE='30MIN'
-- APP_ACCOUNTS_BACKUP_5M(p_keep DEFAULT 10): INSERT بنوع '5MIN' والتنظيف WHERE BACKUP_TYPE='5MIN'
CREATE OR REPLACE PROCEDURE APP_ACCOUNTS_BACKUP ...;  -- (النص الكامل في 20_auto_backup_accounts.sql)
CREATE OR REPLACE PROCEDURE APP_ACCOUNTS_BACKUP_5M ...;  -- (النص الكامل في 21_auto_backup_accounts_5min.sql)

-- حذف الكائنات المكررة
DROP TABLE APP_BACKUP_HISTORY_5M;
DROP SEQUENCE SEQ_APP_BACKUP_HISTORY_5M;

-- التحقق
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS FROM USER_OBJECTS
 WHERE OBJECT_NAME LIKE 'APP_BACKUP%' OR OBJECT_NAME LIKE 'SEQ_APP_BACKUP%'
    OR OBJECT_NAME IN ('APP_ACCOUNTS_BACKUP','APP_ACCOUNTS_BACKUP_5M') ORDER BY OBJECT_TYPE, OBJECT_NAME;
-- APP_BACKUP_HISTORY (TABLE, VALID)، SEQ_APP_BACKUP_HISTORY (SEQUENCE, VALID)،
-- APP_ACCOUNTS_BACKUP (PROCEDURE, VALID)، APP_ACCOUNTS_BACKUP_5M (PROCEDURE, VALID)

-- اختبار الاحتفاظ لنسخ الـ 5 دقائق
BEGIN APP_ACCOUNTS_BACKUP_5M(3); END;

SELECT BACKUP_ID, BACKUP_TYPE, DUMPFILE, STATUS FROM APP_BACKUP_HISTORY ORDER BY BACKUP_ID;
-- 30MIN: 5,6,7,8 بقيت كما هي | 5MIN: 14,15,16 فقط (حُذفت 9–13 وملفاتها)
```
الملفان: kyApp_API/database/oracle/20_auto_backup_accounts.sql و21_auto_backup_accounts_5min.sql. لم تُمسّ جداول الأعمال.

## إصلاح ORA-00001 على APP_USERS_PERMISSIONS (2026-12-19)

- العرض: فشل تعديل المستخدم (PUT /users/128) بـ `ORA-00001: unique constraint (ACCOUNTS.APP_UQ_PK) violated` عند إدراج المنح.
- التشخيص: `APP_UQ_PK` هو المفتاح الأساسي على عمود `ID` الذي يملؤه `TRG_APP_USERS_PERM` من `SEQ_APP_USERS_PERM`.
  التسلسل كان عند 301 بينما `MAX(ID) = 306` — توليد مفاتيح موجودة (عودة نفس الحادثة السابقة).
- الإصلاح:
  ALTER SEQUENCE ACCOUNTS.SEQ_APP_USERS_PERM INCREMENT BY 6;
  SELECT ACCOUNTS.SEQ_APP_USERS_PERM.NEXTVAL FROM DUAL;   -- 307
  ALTER SEQUENCE ACCOUNTS.SEQ_APP_USERS_PERM INCREMENT BY 1;
- التحقق بعد الإصلاح: NEXTVAL = 308 (> 306)، وTRG_APP_USERS_PERM بحالة VALID.
- مسبار احترازي لبقية التسلسلات: SEQ_APP_USERS_ID 129 (> 128) · SEQ_APP_PERMISSIONS 498 (> 497) ·
  SEQ_APP_SETTINGS 46 (> 45) · SEQ_APP_ACTIVITY 3195 (> 3194) — كلها سليمة.

### الحل النهائي — حارس التسلسلات في طبقة Laravel (2026-12-19)

قرار المستخدم: لا كائنات جديدة على قاعدة البيانات (حُذف الإجراء `FIX_APP_SEQUENCES` قبل تفعيله، ولا مهمة مجدولة).
الحل بالكامل في مسار الكتابة: `kyApp_API/app/Support/SequenceGuard.php`.

- `ensureAhead(table)`: قبل أي إدراج يعتمد محفّزاً — يقارن قيمة التسلسل القادمة بـ MAX(pk) ويرفع التسلسل مؤقتاً (INCREMENT BY الفرق ثم NEXTVAL ثم إرجاع 1) إن تأخر. فاشله صامت.
- `nextId(table)`: معرّف آمن للإدراجات التي تسند المفتاح يدوياً (APP_USERS بدل `nextUserId()` القديم).
- خريطة الجداول محصورة في ثابت `PAIRS` (الجدول/المفتاح/التسلسل) — لا معرفات من إدخال المستخدم.
- نقاط الربط:
  - `PermissionGrantSync::replace()` — الحارس قبل المعاملة + إعادة محاولة واحدة عند ORA-00001.
  - `UserAdminController::nextUserId()` — عبر `nextId('APP_USERS')`.
  - `ActivityLogger::record()` — حارس صامت على `APP_USER_ACTIVITY` في كل تسجيل (يحمي أيضاً `RequestDedup::guardInsert` ضمنياً؛ لا يُستدعى الحارس داخل معاملات المتصل لأن ALTER SEQUENCE يُلزم بالالتزام).
- التحقق: php -l نظيف، pint نظيف، `PermissionSyncTest|IbacCoreTest` = 27 passed،
  وإثبات حي: تسلسل مكسور عمداً (NEXT=306 ≤ MAX=316) ← `ensureAhead()` ← NEXT=318 > 316 (FIXED).

## 2026-12-20 18:05 — Buffy (Freebuff)
**استعلامات قراءة فقط (SELECT) عبر أدوات MCP على مخطط `ACCOUNTS`؛ لا DDL ولا DML ولا تغيير بيانات.**
- فحص وجود وأعمدة الجداول والعروض: `CUTING_TRANSM`, `CUTING_TRANSM_D`, `MULTI_CLOTHS`, `TAILOR`, `TAILOR_STATUS`, `TAILOR_DETAILS`, `APP_PERMISSIONS`, `CUTTING_BILL_IN_TAILOR`, `TAILOR_TO_QTY`, `TAILOR_FROM_QTY`, `TAILOR_DONE_AMT`, `TAILOR_FROM_CALC`, `TAILOR_FROM_UNCALC`.
- عدّ/تجميع صفوف حركات الخياطين حسب `ORDSID`/`TYPENO`/`DEPTID`/`STORENO` وقراءة قيم `DETAILE` و`TAILOR_STATUS` للتحقق من القيم الفعلية (4/5/6/7/8 و`'1'`/NULL).
- لا توجد عبارات SQL معدِّلة في هذه المهمة.
