# -*- coding: utf-8 -*-
"""Appends the finance-module completion records to the project logs (scratch doc tool)."""
import io
import os

STAMP = '2026-11-18 04:42'
MODEL = 'zai_auto'


def append(path, block):
    text = io.open(path, encoding='utf-8', newline='').read()
    ending = '\r\n' if '\r\n' in text else '\n'
    if not text.endswith(ending):
        text += ending
    text += ending + block.replace('\n', ending) + ending
    io.open(path, 'w', encoding='utf-8', newline='').write(text)
    print('appended', path)


append('todo.md', u'''## [2026-11-18 04:42] - قسم القيود والسندات: مراجعة الخطة وإكمال التنفيذ من اللوحة إلى PDF
- [x] مراجعة خطة القسم (`docs/Entries_and_Vouchers_Section_5c8d2544.md`) ومطابقتها مع ما نُفّذ فعلاً في الشجرة.
- [x] تشخيص الفجوة: الخادم (30 مساراً) والكتالوج (240 كوداً / 32 وحدة) والنماذج والمستودع والمزوّدات وقوائم القيود والسندات كانت مكتملة، لكن `lib/features/finance/` لم يكن يستورده أي ملف في التطبيق ولا قسم في البوابة — فالقسم غير قابل للوصول إطلاقاً.
- [x] لوحة القسم: ست بطاقات قراءة وخمسة أزرار إدخال، كلٌّ خلف صلاحيته، مع شاشة «لا تملك أي صلاحية» عند غياب المنح.
- [x] شاشة عرض القيد على ورقة A4: ترويسة الشركة، بطاقة بيانات، جدول سطور، شريط مجاميع، تفقيط، سطر تدقيق، توقيعات — مع تكبير وتخصيص وطباعة وتصدير.
- [x] شاشة عرض السند بقالبين «سند» و«قيد» قابلين للتبديل، مع بيانات الشيك والحوالة وتفقيط السند.
- [x] نموذج القيد: مؤقت / مرحل / إقفال × إنشاء / تعديل، محرّر سطور بمجاميع حيّة، وموازنة تلقائية للسطر الأخير.
- [x] نموذج السند: نقدي / بنكي، مفرد / متعدد، حقول الشيك ونوعه، وتفقيط حيّ يتغيّر مع كل مبلغ.
- [x] المخرجات: PDF القيد، PDF السند بقالبيه، Excel للقيد والسند، وطباعة/تصدير القوائم من كل الصفحات بنفس الفلاتر المجمّدة (لا من البطاقات الظاهرة).
- [x] البحث عن عملية مالية (نافذة من اللوحة وشاشة لاختصار الرئيسية) واحتساب الأجور (نافذة تفتح كشف المجموعة بالمرحل/الغير مرحل بنفس الفترة).
- [x] وصل القسم بالبوابة (`finance` بعد الحسابات، بلا دخول للشريط السفلي) وبالرئيسية (10 اختصارات، منها بطاقتان افتراضيتان: القسم والبحث).
- [x] إصلاح عيب حقيقي: `financeMutationsProvider` (autoDispose) كان يُغلق فور قراءته داخل النموذج فيعود الحفظ بلا نتيجة ولا رسالة؛ صار النموذجان يراقبانه ما دام مفتوحين.
- [x] إصلاح تخطيط PDF: `pw.Row` لا يعرف اتجاه الصفحة، فشريط المجاميع صار يعكس خلاياه ليقع «إجمالي المدين» في أقصى اليمين كالشاشة.
- [x] الاختبارات: 22 اختباراً جديداً (`finance_documents_test` 16 · `finance_screens_test` 6) — حزمة المالية 75 ناجحاً، والملف الكامل 933 ناجحاً.
- [x] البوابات: `flutter analyze` بلا ملاحظات · `flutter test` 933 ناجحاً (10 متخطاة سابقة) · Pint 11 ملفاً · Pest للمالية 12 ناجحاً و3 متخطاة (فحص الكتابة محجوب).
- [ ] فحص الكتابة الحيّ `FINANCE_WRITE_SMOKE=1` — يحتاج موافقة صريحة لأنه ينشئ ويحذف في مخطط Oracle الحيّ.
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.''')

append('devloping_history.md', u'''## [2026-11-18 04:42] - القيود والسندات: إكمال العميل (لوحة، عرض، نماذج، PDF/Excel، بحث، أجور) ووصل القسم بالبوابة
- **الحالة قبل الجلسة:** الخادم مكتمل (`app/Http/Controllers/Finance/*` خمسة متحكمات · `app/Support/Finance/*` أربعة أصناف · 30 مساراً · كتالوج 240 كوداً/32 وحدة)، ونماذج Flutter والمستودع والمزوّدات وقوائم القيود/المؤقتة/السندات موجودة، لكن **لا ملف واحد خارج `lib/features/finance/` يستوردها** — لا لوحة ولا شاشة عرض ولا نموذج ولا PDF/Excel ولا قسم في السجل ولا اختصار.
- **ملفات جديدة (العميل):**
  - `data/…` لم تتغيّر (كانت مكتملة).
  - `presentation/screens/`: `finance_dashboard_screen.dart` (ست بطاقات + خمسة أزرار إدخال) · `finance_links.dart` (تنقّل واحد + أهداف الكتالوج + مشغّل طباعة/تصدير القوائم) · `entry_view_screen.dart` · `voucher_view_screen.dart` · `entry_form_screen.dart` · `voucher_form_screen.dart` · `finance_search_dialog.dart` (لوحة + نافذة + شاشة) · `wages_dialog.dart`.
  - `presentation/utils/`: `finance_document_layout.dart` (ترويسة/شبكة بيانات/جدول/مجاميع/تفقيط/تدقيق/توقيع في PDF) · `entry_pdf_builder.dart` · `voucher_pdf_builder.dart` (قالبان) · `finance_list_pdf_builder.dart` (كشفا القوائم) · `finance_excel_builder.dart` (أربعة مصنّفات) · `finance_export.dart` (مشاركة PDF/XLSX وطابع اسم الملف) · `finance_format.dart` (سطر التدقيق، مصدر واحد للشاشة والطباعة).
  - `presentation/widgets/finance_document_view_parts.dart` (شبكة بيانات، شريط مجاميع، صندوق تفقيط، سطر تدقيق، خانات توقيع، سطر إصدار).
  - `test/features/finance/finance_documents_test.dart` (16) و`finance_screens_test.dart` (6).
- **تعديلات:**
  - `lib/features/employee_portal/domain/portal_sections.dart` + `portal_section_titles.dart`: قسم `finance` بعنوان «القيود والسندات» بعد الحسابات، وأكواد ظهوره الستة.
  - `lib/features/home/domain/home_shortcut_catalog.dart`: عشر بطاقات، منها `finance.section` و`finance.search` مفعّلتان افتراضياً (25 ← 27)، وبقية بطاقات المالية اختيارية.
  - `lib/features/workers/presentation/screens/worker_group_work_report_screen.dart`: معاملات اختيارية `initialGroup/initialType/initialFrom/initialTo` — بلا معاملات يبقى السلوك القديم حرفياً.
  - `test/home_catalog_test.dart`: تثبيت العدد الجديد (27) وتوضيح مصدره.
  - `test/features/purchases/purchase_pdf_test.dart`: حذف `const` زائد على `recentDocuments` كان يمنع «No issues found» في التحليل.
- **قرارات:**
  1. عرض المستند يقرأ نفس نموذج الطباعة (سطور/مجاميع/تفقيط/تدقيق)، فلا يفترق المستندان.
  2. الطباعة والتصدير يعيدان جلب كل الصفحات بنفس الاستعلام المجمّد؛ البطاقات الظاهرة ليست مصدر الكشف.
  3. جدول PDF يُبنى بترتيب منطقي ثم تُعكس خلاياه: `pw.Table`/`pw.Row` يرسمان يسار→يمين دائماً.
  4. السند المتعدد ليس نوعاً جديداً: مفتاحه يفتح جدول الحسابات ويسمح بالإضافة، والتصنيف الحقيقي من عدد سطور القيد.
  5. عملة السند هي عملة الصندوق/البنك لا اختياراً مستقلاً؛ والسطر الأجنبي يرفض عملة ثالثة.
  6. قيد الإقفال يحتاج منحته الخاصة في الإنشاء والتعديل، والنموذج يقرأ نوعه من القيد المحمَّل لا من حالة التبويب.
- **بوابات الجودة:** `flutter analyze --no-pub` ⇒ **No issues found** · `flutter test --no-pub` ⇒ **933 ناجحاً / 10 متخطاة** (الزيادة 24 اختباراً عن 909) · `vendor/bin/pint --test app/Support/Finance app/Http/Controllers/Finance config/finance.php` ⇒ 11 ملفاً PASS · `php artisan test --filter=Finance` ⇒ 12 ناجحاً و3 متخطاة (فحص الكتابة خلف `FINANCE_WRITE_SMOKE=1`، لم يُشغَّل لأنه يكتب في المخطط الحيّ).
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.''')

append('DBdevloping_history.md', u'''## [2026-11-18 04:42] - جداول القيود والسندات كما يكتبها هذا القسم (بلا أي تغيير في البنية)
- **أعداد مقيسة الآن (2026-11-18، قراءة فقط):** `ENTRY_MAIN` 160,275 · `ENTRY_SUB` 451,411 · `ENTRY_MAIN2` 0 · `ENTRY_MAIN3` 0 · `ENTRY_MAIN_PRIVILAGE` 3,853 · `CASH_RECEIVE` 22,421 · `CASH_SARF` 8,962 · `BANK_RECEIVE` 9,618 · `BANK_SARF` 242. الأعداد تزيد مع عمل النظام المكتبي، فلا تُثبَّت في كود.
- **القيود المرحلة:** `ENTRY_MAIN (ENTRY_NO, DETAILS V250, ENTRY_DATE, ENTRY_TYPE_NO)` و`ENTRY_SUB (SEQ, ENTRY_NO, ACC_NO, ENTRY_MNT, BALANCE_S, SEQ_PRICE, SUB_DETAILS, INVOICE_NO, GIVING)`.
- **قاعدة الإشارة:** `ENTRY_MNT` موجب مدين وسالب دائن، بعملة الحساب (الخانة الرابعة من `ACC_NO`). الأجنبي يحمل `SEQ_PRICE` إلى `CUR_PRICE`، والمحلي بلا سعر؛ فالتوازن يُقاس بالمعادل المحلي Σ(ENTRY_MNT × السعر).
- **`GIVING` = رقم العميل** على سطر حسابه، و`BALANCE_S` لقطة رصيد جارية تُحدَّث كالنظام القديم (`MAX(BALANCE_S) KEEP` + المبلغ).
- **لا فهرس على `ENTRY_SUB(ENTRY_NO)`** — لذلك كل قوائم القسم تجمع السطور باستعلام واحد (`IN (...)` + `GROUP BY`) لا باستعلام مترابط لكل صف.
- **القيود المؤقتة:** `ENTRY_MAIN2 (ENTRY_NO, DETAILS CHAR200 ⇒ RTRIM, ENTRY_DATE, PERIODIC_ENTRY)` بلا عمود نوع، و`ENTRY_MAIN3 (ENTRY_NO, ACC NO?, ACC اسم الحساب, ENTRY_MNT1 مدين, ENTRY_MNT2 دائن, FORGN_MNT, SEQ_PRICE, SEQ 1..n, SUB_DETAILS, CUST_NO)`. المؤقت والمرحل يتشاركان سلسلة الأرقام (`ENTRY_MAIN_ALL`) ⇒ الترقيم يقرأ الأكبر من الجدولين.
- **التدقيق القديم:** `ENTRY_MAIN_PRIVILAGE (SEQ_NO MAX+1, ENTRY_NO FK → ENTRY_MAIN, CREATED_ON/BY/BY_NAME, LAST_UPDATED_*)` — صف واحد لكل قيد، ولا صف للمؤقت لأن `ENTRY_NO` مفتاح أجنبي.
- **السندات:** لكل سند `ENTRY_NO` واحد وفريد في جدوله. التفقيط في `TYPE` لسندات الصندوق و`TAFKEET` لسندات البنك. سندات البنك تشترط `CHEQ_NO` و`BANK_NAME` و`CHEQ_DATE` و`CHEQ_TYPE`، و`BANK_SARF` تشترط `NAME_IN_CHEQ` كذلك.
- **السند المتعدد ليس جدولاً:** هو سند لقيده أكثر من سطرين في `ENTRY_SUB` (35,728 قيداً بكل الأنواع حالياً). رأسه يحمل أول حساب مقابل و`AMOUNT` = المجموع، ولكل سطر بيانه.
- **الترقيم:** بادئة + سنة(Y Y) + عدّاد 7 أرقام بـ`MAX+1` — 1 قبض نقدي · 2 صرف نقدي · 3 صرف بنكي · 1 (أو 3 حسب الإعداد `finance.bank_receive_prefix`) قبض بنكي · 4 يومية/مؤقت/إقفال. الـsequences الموجودة لا تطابق الأرقام الفعلية فلا تُستخدم.
- **الأنواع:** 1 يومية · 2 قبض · 3 صرف · 4 قبض بنكي · 5 صرف بنكي · 100 إقفال (كان موجوداً وغير مستخدم، ويُخصَّص لقيد الإقفال).
- **الحدود:** لا DDL ولا DML في هذه الجلسة؛ القراءة وحدها (عدّ الجداول، عدّ أكواد الصلاحيات، `route:list`).
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.''')

append('user_commends.md', u'''## [2026-11-18 04:42] - الأمر المنفذ
> اريدك ان تقوم بمراجعه خطة انشاء وتطوير قسم القيود والسندات ومراجعه ماتم تنفيذه منها والى  اين وصلت ومراجعه حاله المشروع الحاليه
> والبدء في اكمال تنفيذ القسم على اكمل   بكل دقه واخترافيه
> (أُرفق معه ملف `Entries_and_Vouchers_Section_5c8d2544.md`.)
- **ما نُفّذ:** مراجعة الخطة على الشجرة والقاعدة الحية، ثم إكمال ما تبقّى من العميل: لوحة القسم، شاشات العرض بقالبيها، نموذجا القيد والسند، مخرجات PDF/Excel وطباعة القوائم، البحث، احتساب الأجور، ووصل القسم بالبوابة والرئيسية — مع البوابات والاختبارات والتوثيق.
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.''')

append('db_commends.md', u'''## [2026-11-18 04:42] - تحقق قراءة فقط لقسم القيود والسندات (لا DDL ولا DML)
- `php artisan route:list --path=api --json` ⇒ **267** مساراً، منها **30** تحت `/finance/*` و**6** عامة.
- `php artisan tinker --execute="App\\Support\\PermissionCatalog::count()"` ⇒ `CATALOG=240 MODULES=32`.
- `php artisan tinker tools/finance_perms_probe.php` ⇒ `FINANCE_PERMS=35` (29 كوداً + 6 بدائل وحدة في `APP_PERMISSIONS`).
- `php artisan tinker tools/finance_counts_probe.php` ⇒ `ENTRY_MAIN=160275` · `ENTRY_SUB=451411` · `ENTRY_MAIN2=0` · `ENTRY_MAIN3=0` · `ENTRY_MAIN_PRIVILAGE=3853` · `CASH_RECEIVE=22421` · `CASH_SARF=8962` · `BANK_RECEIVE=9618` · `BANK_SARF=242` · `MULTI_ENTRIES=35728`.
- `php artisan test --filter=Finance` ⇒ 12 ناجحاً و3 متخطاة (الكتابة محجوبة).
- **الحدود:** لا DDL · لا DML · لا commit في المخطط الحيّ. السكربتان في `kyApp_API/tools/` للقراءة فقط ويُعاد تشغيلهما بأمان.
- **النموذج:** zai_auto • **الوقت:** 2026-11-18 04:42.''')
