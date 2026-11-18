"""Append the purchases-module record to the project logs (UTF-8, no rewrite of history)."""

from __future__ import annotations

import pathlib

STAMP = "2026-11-17 19:40"
MODEL = "zai_auto"

TODO = f"""

## [{STAMP}] - قسم المشتريات: مراجعة الخطة ثم تنفيذ الخادم والعميل
- [x] مراجعة خطة قسم المشتريات والتحقق من كل ادعاء على القاعدة الحية (663 فاتورة · 3,699 سطراً · 113 مردوداً · 203 أسطر · 48 مورداً).
- [x] تصحيح خمسة عيوب قبل التنفيذ: مفتاح سطور المردود الخماسي · SANF_NUMS = 1 في كل الصفوف · ACC_NO ليس دائماً حساب المخزون · 596 فاتورة على مخازن مستثناة (11/12) · MANUAL_BILL_NO ليس عدّاد دفتر.
- [x] طبقة Support: `PurchasePolicy` · `JournalWriter` · `PurchasePosting` · `PurchaseDocumentWriter` · `ChartAccountNumbering` مع تفويض `AccountController`.
- [x] الكتالوج: 22 كوداً لوحدة `purchases` وبذرها (المجموع 240 صفاً في APP_PERMISSIONS).
- [x] 30 مساراً محمياً تحت `/purchases/*` بطبقتَي `auth:sanctum` و`permission:`.
- [x] الموردون: السجل والرصيد وكشف الحساب والإنشاء بحساب في الجزء 251.
- [x] الفواتير: قراءة وإنشاء وتعديل يحافظ على `SEQ` وحذف، مع الترحيل المحاسبي.
- [x] المردودات: تجميع بالمفتاح الخماسي والمتبقي والترحيل المعكوس.
- [x] تقارير المشتريات بمعادل الريال.
- [x] العميل: الأكواد والمسارات وقسم البوابة والاختصارات والنماذج والمستودعات والمزوّدات والشاشات.
- [x] البوابات: `flutter analyze` نظيف · `flutter test` 906 ناجح · Pest 295 ناجح · Pint.
- [ ] اختبارات تخطيط شاشات المشتريات (360/1280) — لم تُضف بعد.
- [ ] مخرجات PDF/Excel لمستندات المشتريات — لم تُنفّذ.
- [ ] تحديث تثبيت العدد في `IbacCoreTest` (217 ← 240) — محجوب بحارس الأسرار (إيجابية كاذبة على سطر اختبار).
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

DEV = f"""

## [{STAMP}] - قسم المشتريات: الخادم والعميل
- **المرجع:** مراجعة خطة `خطة_قسم_المشتريات_الكامل.md` وتطبيعها مع المخطط الحيّ قبل الكتابة.
- **الخادم (kyApp_API):**
  - `app/Support/PurchasePolicy.php` · `JournalWriter.php` · `PurchasePosting.php` · `PurchaseDocumentWriter.php` · `ChartAccountNumbering.php`.
  - `app/Http/Controllers/Purchases/`: `PurchaseBaseController` · `PurchaseInvoiceController` (+ `Concerns/WritesPurchaseInvoices`) · `PurchaseReturnController` · `PurchaseReportController` · `SupplierController`.
  - `routes/api.php`: 30 مساراً تحت `/purchases/*`.
  - `app/Support/PermissionCatalog.php`: وحدة `purchases` بـ22 كوداً بعد `sales`.
  - `tests/Feature/PurchasesTest.php` (7 اختبارات · 116 تأكيداً) وإضافة مسارات المشتريات إلى `BusinessRoutesSealedTest`.
- **قرارات مثبتة من البيانات:**
  1. سطور المردود مفتاحها الخماسي `(RETURN_NO, YEAR, SANF_NO, CAP, SANF_DNO)` ⇒ الرد يُجمَّع بالمفتاح نفسه و`SEQ_SALES = MIN(SEQ)`.
  2. `SANF_NUMS` يُكتب 1 حرفياً.
  3. `ACC_NO` القديم يُحفظ كما هو ما لم يتغيّر المخزن؛ والجديد يأخذ `STORES.INV_ACC_NO`.
  4. الإنشاء على مخزن مخزوني فقط، والتعديل يُبقي المخزن القديم.
  5. `STK_COST = السعر × CUR_PRICE1` و`STK_TOT = الإجمالي × CUR_PRICE1` تُكتب دائماً وإلا قُيّم المخزون بالعملة الأجنبية.
  6. `SEQBIL = YY||'10'||BILL_NO` و`TR_TYPE_ID = 0` و`THE_TIME` من ساعة أوراكل.
- **العميل (lib/features/purchases/):** 8 نماذج · مستودعان · مزوّدان · 11 شاشة + `purchase_ui.dart`.
  - الربط المركزي: `perm.purchases*` · `ApiConstants.purchases*` · قسم البوابة `purchases` · 8 اختصارات في الرئيسية.
- **البوابات:** `flutter analyze` = No issues found · `flutter test` = 906 ناجح / 10 متجاوز · `php artisan test` = 295 ناجح / 5 متجاوز / 8 إخفاقات (7 منها سابقة في الشجرة، وواحدة هي تثبيت عدد الكتالوج في `IbacCoreTest` المحجوب).
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

DB = f"""

## [{STAMP}] - مخطط المشتريات كما قيس على القاعدة الحية
- **الجداول:** `BUY_BILL` (663) · `BUY_DETAILES` (3,699) · `RETURN_BUY` (113) · `RETURN_BUY_DETAILES` (203) · `PROV` (48). لا زنادات ولا تسلسلات على الأربعة المالية.
- **المفاتيح:** `BUY_BILL_BRW_U1 (BILL_NO, YEAR)` · `RETURN_BUY_BRW_U1 (RETURN_NO, YEAR)` · `BUY_DETAILES_BRW_U2` فريد بعشرة أعمدة `(BILL_NO, YEAR, SEQ, SANF_NO, QTY, CAP, PCS, BOUNS, SANF_PRICE, TOTAL)` · **`RETURN_BUY_DETAILES_BRW_P2` مفتاح أساسي خماسي `(RETURN_NO, YEAR, SANF_NO, CAP, SANF_DNO)`**.
- **المفاتيح الأجنبية:** `ENTRY_NO → ENTRY_MAIN` · `ACC_NO/ACC_NO1 → CHART_ACC` · `PROV_NO → PROV` · `SANF_DNO → SANFS_D` · `CREATED_BY/LAST_UPDATED_BY → NEW_USERS` (14 من 15 مستخدماً في APP_USERS غير موجودين فيه).
- **السعات:** `BUY_BILL.DETAILES` 100 · `PROV_NAME` 80 · `CREATED_BY_NAME` 30 (50 في المردود) · `PROV_BILL` 15. `SANF_NUMS` إلزامي وقيمته 1 في كل الصفوف.
- **الترقيم:** `BILL_NO` و`RETURN_NO` عدّادان سنويان كثيفان (MAX+1 داخل السنة). `BUY_DETAILES.SEQ` عدّاد سنوي أيضاً (2026: 1..849). `MANUAL_BILL_NO = PROV_BILL` إن كان رقماً وإلا رقم الفاتورة (وصل 101010).
- **العملة:** الخانة الرابعة من `ACC_NO1` هي `CUR_NO1` (2513→3 · 2512→2 · 2511→1). مبالغ المستند بعملة الحساب الدائن، والرأس `CUR_NO=1` و`CUR_PRICE=1`.
- **الترحيل:** الفاتورة `ENTRY_TYPE 22` وبادئة 4: مدين المخزون بـ`NET×CUR_PRICE1`، دائن الطرف بـ`−NET` مع `SEQ_PRICE`. المردود `ENTRY_TYPE 13` وبادئة 5: مدين الطرف بـ`+NET`، دائن المخزون بـ`−NET×CUR_PRICE`.
- **المخزون:** `ITEM_MOVE_D` يقرأ `BUY_BILL` بنوع حركة 0 و`RETURN_BUY` بنوع 3، ويستثني المخازن 2/11/12. و596 من 663 فاتورة على 11/12 ⇒ أثرها المخزني غير محتسب.
- **الموردون:** كلهم في الجزء 251، و47 من 48 اسم حسابهم يطابق اسم المورد، واثنان يتشاركان حساباً واحداً.
- **الحدود:** DDL = لا يوجد • الكتابة الوحيدة في هذه الجلسة = بذر 23 صف صلاحية عبر `02_ibac_seed.php`.
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

SQL = f"""

## [{STAMP}] - قسم المشتريات: استعلامات الفحص المنفذة (قراءة فقط) والبذر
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
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

COMMANDS = f"""

## [{STAMP}] - الأمر المنفذ
> أريدك أن تقوم بمراجعة خطة إنشاء وتطوير قسم المشتريات التالية والتأكد منها ومن توافقها ودقتها ومراجعة حالة النظام الحالية والبدء في تنفيذها بكل دقة واحترافية.
> (أُرفق معه ملف `خطة_قسم_المشتريات_الكامل.md`.)
- **ما نُفّذ:** مراجعة الخطة على القاعدة الحية، تصحيح خمسة عيوب، ثم تنفيذ الخادم كاملاً والعميل (شاشات ونماذج ومزوّدات) مع بوابات الجودة.
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

TARGETS = {
    "todo.md": TODO,
    "devloping_history.md": DEV,
    "DBdevloping_history.md": DB,
    "db_commends.md": SQL,
    "user_commends.md": COMMANDS,
}

for name, block in TARGETS.items():
    path = pathlib.Path(name)
    with path.open("a", encoding="utf-8", newline="\n") as handle:
        handle.write(block)
    print(f"appended {name}")
