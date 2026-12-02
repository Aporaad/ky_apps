# خطة تنفيذية: إشعارات ورسائل الواتساب التلقائية بعد إنشاء فاتورة التفصيل (Oracle Procedure & Trigger)

## الهدف (Goal Description)
أتمتة إرسال إشعار واتساب للعميل مع ملف فاتورة التفصيل (PDF) تلقائياً على مستوى قاعدة بيانات أوراكل فور إدراج أي فاتورة تفصيل جديدة في جدول `ACCOUNTS.SALES_BILL`:
1. إضافة قالب رسالة جديد في جدول `ACCOUNTS.W_MSG_TEMPLATE`.
2. إنشاء **Procedure** في أوراكل يقوم باستدعاء تقرير أوراكل الجاهز `CUST_INVOICES_GROUP.rep` عبر `RWRUN60.EXE` وحفظ ملف الفاتورة في المسار المحدد في `ACCOUNTS.CORP.FILE_PATH` (`\\192.168.0.9\public\`) بالاسم:
   `cut_<YEAR><MANUAL_BILL_NO>.pdf`
3. إضافة **Trigger** على جدول `ACCOUNTS.SALES_BILL` (بعد الإدراج `AFTER INSERT`) لفواتير التفصيل يقوم بـ:
   - استدعاء الـ Procedure لتوليد وحفظ ملف الفاتورة.
   - قراءة القالب من `ACCOUNTS.W_MSG_TEMPLATE` وتعويض المتغيرات وإدراجه في طابور الواتساب `ACCOUNTS.W_MSG_QUEUE`.

---

## التغييرات المقترحة (Proposed Changes)

### 1. إضافة قالب الرسالة في `ACCOUNTS.W_MSG_TEMPLATE`
إدراج سجل جديد في `ACCOUNTS.W_MSG_TEMPLATE` (مثلاً `CODE = 'TAILORING_BILL'`, `ACTIVE = 'Y'`) بالنص التالي (مع المتغيرات القابلة للاستبدال):
```text
الاخوة {CUST_NAME} {TEL_NO1} ,تهديكم {CORP_NAME} اطيب التحايا, ونود افادتكم بانه تم تسجيل فاتورة تفصيل خاصه بكم برقم {MANUAL_BILL_NO} بتاريخ {DAT}
بقيمة: {TOTAL} YER
المبلغ المدفوع: {AMOUNT_PAID} YER
المبلغ المتبقي: {NET_AMOUNT} YER
 سيتم ابلاغكم فور اكتمال التفصيل , شكرا لتعاملكم معنا
```

---

### 2. إنشاء Procedure لاستدعاء تقرير أوراكل (`ACCOUNTS.GENERATE_TAILORING_INVOICE_PDF`)
إنشاء إجراء مخزن في أوراكل يقوم بتشغيل `C:\dev6i\bin\RWRUN60.EXE` لتوليد ملف PDF وحفظه في `ACCOUNTS.CORP.FILE_PATH`:
- **المعاملات المدخلة للـ Procedure**:
  - `p_acc_no`
  - `p_cust_no`
  - `p_manual_bill_no`
  - `p_year`
- **معاملات التقرير الممررة لـ `RWRUN60.EXE`**:
  - `report=...\CUST_INVOICES_GROUP.rep`
  - `destype=file`
  - `desformat=pdf`
  - `desname=<CORP.FILE_PATH>cut_<p_year><p_manual_bill_no>.pdf`
  - `batch=yes paramform=no`
  - `ACC_NO_VAR=<p_acc_no>`
  - `CUST_NO_VAR=<p_cust_no>`
  - `ST="AND SALES_BILL.MANUAL_BILL_NO = <p_manual_bill_no> AND SALES_BILL.CUST_NO = <p_cust_no>"`

> [!NOTE]
> في Oracle 11g، يتم تنفيذ أوامر نظام التشغيل من داخل PL/SQL عبر `DBMS_SCHEDULER` (نوع `EXECUTABLE`) أو Java Stored Procedure. سيتم استخدام `DBMS_SCHEDULER` لتشغيل `RWRUN60.EXE` بشكل نظيف وآمن.

---

### 3. إضافة Trigger على جدول `ACCOUNTS.SALES_BILL`
إنشاء `AFTER INSERT` Trigger على جدول `ACCOUNTS.SALES_BILL` (مقيد بفواتير التفصيل فقط):
1. استدعاء `ACCOUNTS.GENERATE_TAILORING_INVOICE_PDF(...)` لتوليد الملف `cut_<YEAR><MANUAL_BILL_NO>.pdf`.
2. جلب `CORP_NAME_V` من `ACCOUNTS.CORP`.
3. جلب نص القالب من `ACCOUNTS.W_MSG_TEMPLATE` وتعويض القيم:
   - `{CUST_NAME}` ← `:NEW.CUST_NAME`
   - `{TEL_NO1}` ← `:NEW.TEL_NO1`
   - `{CORP_NAME}` ← `CORP_NAME_V`
   - `{MANUAL_BILL_NO}` ← `:NEW.MANUAL_BILL_NO`
   - `{DAT}` ← `TO_CHAR(:NEW.DAT, 'YYYY-MM-DD')`
   - `{TOTAL}` ← `:NEW.TOTAL`
   - `{AMOUNT_PAID}` ← `:NEW.AMOUNT_PAID`
   - `{NET_AMOUNT}` ← `:NEW.NET_AMOUNT`
4. إدراج السجل في `ACCOUNTS.W_MSG_QUEUE`:
   - `ID`: `NVL(MAX(ID), 0) + 1`
   - `MOBILE_NO`: `:NEW.TEL_NO1`
   - `MSG_TEXT`: النص الناتج
   - `IS_SENT`: `'N'`
   - `SERVICE_ID`: `3`
   - `PROVIDER_ID`: `1`
   - `CUSTOMER_NAME`: `:NEW.CUST_NAME`
   - `FILE_PATH`: `'cut_' || :NEW.YEAR || :NEW.MANUAL_BILL_NO || '.pdf'`
   - `FILE_NAME`: `'cut_' || :NEW.YEAR || :NEW.MANUAL_BILL_NO || '.pdf'`
   - `FILE_TYPE`: `'DOCUMENT'`
   - `REF_TYPE`: `'TAILORING_BILL'`
   - `REF_ID`: `:NEW.YEAR || '-' || :NEW.MANUAL_BILL_NO`

---

## خطة التحقق (Verification Plan)
1. **التحقق من القالب**: التأكد من وجود السجل في `ACCOUNTS.W_MSG_TEMPLATE`.
2. **اختبار الـ Procedure مباشرة**: استدعاء `ACCOUNTS.GENERATE_TAILORING_INVOICE_PDF` لفاتورة تفصيل موجودة والتأكد من إنشاء ملف `cut_<YEAR><MANUAL_BILL_NO>.pdf` داخل `\\192.168.0.9\public\`.
3. **اختبار الـ Trigger**: إنشاء فاتورة تفصيل جديدة والتأكد من:
   - إنشاء ملف PDF في `\\192.168.0.9\public\`.
   - إدراج سجل الرسالة في `ACCOUNTS.W_MSG_QUEUE` بجميع البيانات الصحيحة.
