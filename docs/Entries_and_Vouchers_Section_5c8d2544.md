# خطة قسم «القيود والسندات»

## 1. ما تحققت منه في قاعدة البيانات (oracledb MCP)
- **القيود المرحلة**: `ENTRY_MAIN` وفيه 160,348 قيداً، ومفتاحه `ENTRY_NO`. أعمدته `DETAILS` (V250) و`ENTRY_DATE` و`ENTRY_TYPE_NO` (مفتاح أجنبي إلى `ENTRY_TYPE`). سطورها في `ENTRY_SUB` وفيه 451,592 سطراً، ومفتاحه (SEQ, ENTRY_NO). قيمة `ENTRY_MNT` موجبة للمدين وسالبة للدائن. `BALANCE_S` رصيد لحظي للحساب، و`GIVING` هو رقم العميل.
- **القيود المؤقتة**: `ENTRY_MAIN2` للرأس، وأعمدته `DETAILS` (CHAR200، تحتاج RTRIM) و`PERIODIC_ENTRY`، ولا يوجد فيه عمود نوع. سطورها في `ENTRY_MAIN3` بأعمدة `ACC` (اسم الحساب) و`ENTRY_MNT1` مدين و`ENTRY_MNT2` دائن و`FORGN_MNT` و`SEQ_PRICE` و`SUB_DETAILS` و`CUST_NO`. الجدولان فارغان حالياً. الـ view `ENTRY_MAIN_ALL` يدمج الجدولين، أي أن المؤقت والمرحل يتشاركان نفس سلسلة أرقام ENTRY_NO.
- **سجل التدقيق القديم**: `ENTRY_MAIN_PRIVILAGE` بأعمدة SEQ_NO وENTRY_NO (مفتاح أجنبي إلى ENTRY_MAIN) وCREATED_ON/BY/BY_NAME وLAST_UPDATED_ON/BY/BY_NAME.
- **السندات**: `CASH_RECEIVE` (C_NO, YEAR) فيه 22,421 سنداً، و`CASH_SARF` فيه 8,963، و`BANK_RECEIVE` (B_NO, YEAR) فيه 9,620، و`BANK_SARF` فيه 242. لكل سند قيد واحد عبر `ENTRY_NO`، ولم أجد أي ENTRY_NO مكرراً. حقل التفقيط هو `TYPE` في سندات الصندوق و`TAFKEET` في سندات البنك. سندات البنك تشترط CHEQ_NO وBANK_NAME وCHEQ_DATE وCHEQ_TYPE، ويشترط `BANK_SARF` أيضاً NAME_IN_CHEQ.
- **أنواع القيود** (`ENTRY_TYPE`):
  - 1 قيد يومية، 2 سند قبض، 3 سند صرف، 4 قبض صرافة (بنكي)، 5 تحويل صرافة (صرف بنكي).
  - 100 قيد يومي: موجود ولم يُستخدم بعد، وسيكون لقيد الإقفال.
  - باقي الأنواع (6، 10–51، 102) تأتي من أنظمة أخرى.
  - `SOURCE_NAME` يحدد مصدر القيد.
- **الترقيم**:
  - رقم القيد = البادئة + YY + 7 أرقام، ويُحسب بـ MAX+1 كما في `SalesPolicy::nextEntryNo`. الـ sequences الموجودة لا تطابق الأرقام الفعلية فلن نستخدمها.
  - البادئات: قبض نقدي 1، صرف نقدي 2، قبض بنكي 1 (مع 3 أحياناً عند بعض المستخدمين)، صرف بنكي 3، يومية/مؤقت/إقفال 4.
  - رقم السند = MAX(C_NO أو B_NO)+1 لكل YEAR.
- **صناديق النقد والبنوك**: `CASH_ACC`، النوع 1 هو الصندوق 12110001 والنوع 2 هو البنك 12210001. حسابات النقد والبنوك تبدأ بـ 121 أو 122. العملة هي الخانة الرابعة من رقم الحساب: `SUBSTR(ACC_NO,4,1)`.
- **قاعدة السند المتعدد (تُستنتج تلقائياً)**: السند متعدد إذا كان لقيده أكثر من سطرين في ENTRY_SUB. في هذه الحالة يحمل رأس السند أول حساب مقابل، و`AMOUNT` يساوي المجموع، ولكل سطر بيانه الخاص. مثال: CASH_SARF 3655/2025، وفي 2026 يوجد 363 سند صرف متعدد.
- قيود الأنواع 2/3/4 التي ليس لها صف سند (مثل سلف العاملين المولدة آلياً، 8077 قيداً) تظهر في القيود العامة فقط، كقيود للعرض فقط تحمل اسم مصدرها.
- لم أجد triggers على جداول الحسابات.

## 2. قرارات المستخدم المعتمدة
- **تعديل وحذف القيد المرحل**: مسموح للقيود اليدوية فقط، أي النوع 1، والنوع 100 الذي ينشئه هذا القسم. قيد السند يفتح محرر سنده. أما قيود الأنظمة الأخرى فللعرض فقط مع شارة المصدر.
- **قيد الإقفال**: في نموذج الإضافة محدد «يومية / إقفال». قيد الإقفال يُحفظ مرحلاً مباشرة بالنوع 100، والقيد المؤقت يُرحل بالنوع 1. لا حاجة لأي DDL.

## 3. الصلاحيات (IBAC): 29 كوداً جديداً، فيصبح المجموع 176 كوداً في 31 وحدة
أضيفها في `kyApp_API/app/Support/PermissionCatalog.php` داخل `MODULES`، وفي النسخة المقابلة بالتطبيق `lib/core/constants/permission_codes.dart` (ثوابت `Perm.*` و`permModuleOrder` والعناوين العربية).

| الوحدة | العنوان | الأكواد |
|---|---|---|
| `journal` | القيود المرحلة | view, create, update, delete, closing_create, print, export |
| `journal_temp` | القيود المؤقتة | view, create, update, delete, post, print, export |
| `receipts` | سندات القبض | view, create, update, delete, print, export |
| `payments` | سندات الصرف | view, create, update, delete, print, export |
| `fin_search` | البحث عن عملية مالية | view |
| `wages` | احتساب الأجور | view, calculate |

- التطبيق في القاعدة: أعيد تشغيل seed الحالي `php database/oracle/02_ibac_seed.php`، وهو upsert آمن من الكتالوج. لا حاجة لسكربت SQL جديد. أوثق ذلك في db_commends.md.
- تعديل قيد إقفال (النوع 100) يحتاج `journal.update` و`journal.closing_create` معاً.
- مسارات كشف عمل المجموعة الحالية تقبل الصلاحية الجديدة أيضاً، أي `permission:cutters.group_work_report,wages.view` ومثلها للخياطين.

## 4. الخادم (kyApp_API)
**أصناف دعم جديدة** في `app/Support/Finance/`. لن ألمس `SalesPosting`:
- `FinancePolicy`:
  - ثوابت الأنواع (1، 2، 3، 4، 5، 100).
  - خريطة البادئات، مع بادئة القبض البنكي في `config/finance.php` (الافتراضي 1).
  - الأنواع القابلة للتعديل.
  - `nextJournalNo()`: أكبر رقم في نطاق البادئة 4 عبر `ENTRY_MAIN` و`ENTRY_MAIN2` معاً، ثم +1.
  - `nextVoucherNo(table, year)`.
- `EntryLedger`:
  - `insertHeader` و`insertLines`، وتحسب SEQ عبر `SalesPolicy::nextEntrySeq` وBALANCE_S بالرصيد اللحظي + المبلغ، و`GIVING = CUST_NO`.
  - `replaceLines` و`deleteEntry`: تحذف سطور SUB، ثم صفوف PRIVILAGE، ثم MAIN.
  - `validateBalanced`: سطران على الأقل، وكل سطر مدين أو دائن لا الاثنان، وتساوي المجموعين مقرباً لخانتين، والحساب موجود في CHART_ACC.
- `EntryAudit`: تكتب في `ENTRY_MAIN_PRIVILAGE` (`SEQ_NO = MAX+1`) عند الإنشاء والتعديل، باسم المستخدم مخزناً بـ CP1256.
- `VoucherRepository`: يربط 4 جداول × مصدرين. يصنف السند (single/multi) باستعلام `GROUP BY ENTRY_NO HAVING COUNT(*) > 2` محصور بنطاق تاريخ الصفحة.
- `ArabicTafkeet`: نقل لـ `StoreFormat.amountInWords` إلى PHP لكتابة TYPE/TAFKEET، مع اختبار تطابق للنسختين.
- كل عملية كتابة داخل `DB::connection('oracle')->transaction`، وعند تعارض ORA-00001 في رقم القيد أو السند أعيد المحاولة حتى 3 مرات.

**المتحكمات** (التحقق داخل المتحكم، وبنية الرد هي envelope المعتاد مع meta `{total,page,limit,pages}`):
- `FinanceReferenceController`:
  - `GET /finance/reference`: أنواع القيود، صناديق النقد والبنوك، العملات.
  - `GET /finance/accounts?q=`: البحث عن حساب برقمه أو اسمه.
- `JournalEntryController`:
  - `GET /finance/entries` مع الفلاتر: type[]، source (accounts أو other)، from/to، acc_no، q، min/max، user، sort، page.
  - `GET/PUT/DELETE /finance/entries/{entryNo}`، و`POST /finance/entries` (الحقل kind يكون journal أو closing).
  - `POST /finance/entries/{entryNo}/activity`.
  - التعديل والحذف يرفضان بـ 422 أي نوع غير مسموح، أو أي قيد مرتبط بسند، ويوجه الرد إلى السند.
- `TempEntryController`:
  - CRUD على `/finance/temp-entries` عبر ENTRY_MAIN2/3، مع activity.
  - `POST /finance/temp-entries/{entryNo}/post`: في معاملة واحدة ينقل القيد بنفس الرقم إلى ENTRY_MAIN (النوع 1) وENTRY_SUB، ويحذف سطوره من 3/2، ويكتب PRIVILAGE.
- `VoucherController`:
  - مسارات منفصلة لـ `/finance/receipts` و`/finance/payments`، كل منها بصلاحيته.
  - `GET ?kind=all|cash|bank|multi`، و`GET/PUT/DELETE /{source}/{no}/{year}` حيث source هو cash أو bank، و`POST`، و`POST .../activity`.
  - إنشاء السند في معاملة واحدة: صف السند + القيد + PRIVILAGE + التفقيط.
    - القبض: مدين الصندوق أو البنك، ودائن الحساب أو الحسابات المقابلة.
    - الصرف: العكس.
  - حذف السند يحذف صف السند، ثم القيد كاملاً.
  - السند المرتبط بفاتورة (`BILL_NO` غير فارغ) للعرض فقط.
- `FinancialSearchController`:
  - `GET /finance/search` بحقول: no، account، customer، phone (TEL_NO في CASH_RECEIVE ورقم هاتف العميل عبر CUST_NO)، details، date، amount، مع types[].
  - يشترط وجود نطاق تاريخ أو قيمة رقمية، وأقصى عدد للنتائج 50، والنتائج موحدة (kind, no, year, date, amount, account, details).
- عدد المسارات الجديدة نحو 30، وكلها تحت `auth:sanctum` و`permission:`. المسارات الحرفية أسجلها قبل المسارات التي فيها `{param}`.

**سجل النشاط**: كل عملية تُسجل عبر `ActivityLogger::success/failed`. قيمة `MODULE_CODE` هي اسم الوحدة، و`ACTION_CODE` يأخذ create/update/delete/post/print/export/search. قيمة `ENTITY_TYPE` تكون entry أو temp_entry أو cash_receive أو bank_receive أو cash_sarf أو bank_sarf. `ENTITY_ID` هو رقم القيد أو «رقم/سنة». عند الحذف أحفظ لقطة نصية مختصرة في DESCRIPTION_AR.

**الترميز**: كل نص عربي يُكتب عبر `ArabicEncoding` ويُقص بطول البايتات عبر clip (250 أو 200 أو 150 حسب العمود). أطبق RTRIM على أعمدة CHAR.

## 5. التطبيق: `lib/features/finance/`
- **data/models**:
  - `finance_parse.dart`
  - `journal_entry_model.dart`: ملخص + تفاصيل + سطر، وحقول isPosted وisEditable وsourceName.
  - `voucher_model.dart`: VoucherDirection وVoucherSource وisMulti وحقول الشيك وlines.
  - `finance_reference_model.dart`
  - `finance_search_result_model.dart`
  - `finance_form_models.dart`
  - كلها بقراءة المفاتيح بالحالتين و`ArabicEncodingUtils.fix()`.
- **data/repositories**: `finance_repository.dart`، وهو وحده يستخدم Dio، مع CancelToken.
- **providers**:
  - مزودات Notifier للقوائم: (status) للقيود، و(direction, kind) للسندات، مع ترقيم صفحات وتحميل كسول، و`_searchVersion`، وتأخير بحث 300ms.
  - مزودات التفاصيل والمراجع والبحث.
  - `financeDocPrefsProvider` لخيارات التخصيص، في الذاكرة خلال الجلسة.
- **screens**:
  - `finance_dashboard_screen.dart`: بطاقات الأقسام الستة على نمط `sales_section_card.dart`، وكل بطاقة داخل `PermissionGate`.
  - `journal_entries_screen.dart`: تبويبان (المرحلة/المؤقتة)، ويظهر كل تبويب حسب صلاحيته.
  - `temp_entries_screen.dart`: تعيد استخدام جسم تبويب المؤقتة نفسه.
  - `vouchers_screen.dart`: تأخذ direction، وفيها 4 تبويبات.
  - `entry_view_screen.dart` و`voucher_view_screen.dart`: تبنيان على `ReportZoomView` (التكبير بالإصبعين) و`ReportA4Sheet` و`ReportLetterheadBranding` و`ReportSignatureFooter`.
  - `entry_form_screen.dart`: أوضاعه مؤقت/مرحل/إقفال × إنشاء/تعديل. محرر السطور فيه رقم الحساب واسمه والعملة والمدين والدائن والبيان الفرعي ورقم العميل، مع مجاميع حية ومؤشر توازن.
  - `voucher_form_screen.dart`: مفتاح نقدي/بنكي، ومفتاح «متعدد» يفتح جدول سطور، وحقول الشيك للبنكي، وتفقيط حي.
- **widgets**:
  - `entry_card.dart` و`voucher_card.dart`: أيقونات تعديل/ترحيل (للمؤقت)/حذف، كل منها داخل `PermissionGate`، والحذف بحوار تأكيد.
  - `finance_filter_sheet.dart` و`finance_sort_sheet.dart`: فترة جاهزة، النوع، الحساب، المصدر، المبلغ، المستخدم. الترتيب بالتاريخ أو الرقم أو المبلغ.
  - `entry_lines_table.dart`
  - `account_picker_sheet.dart`
  - `finance_search_dialog.dart`: نافذة منبثقة تفتح العرض المناسب من النتيجة.
  - `wages_dialog.dart`
  - `doc_customize_sheet.dart`: الترويسة، التوقيعات، عمود البيان الفرعي، حجم الخط، A4 أو A5.
- **utils**:
  - `entry_pdf_builder.dart`: قالب القيد.
  - `voucher_pdf_builder.dart`: قالب السند.
  - `finance_excel_builder.dart`
  - شاشة عرض السند تعرض خيار القالبين (سند/قيد) للطباعة والتصدير، وتسجل كل طباعة أو تصدير عبر activity.
- **التفقيط**: أنقل `amountInWords` إلى `lib/core/utils/arabic_tafkeet.dart`، ويبقى `StoreFormat` يستدعيه، فلا يتغير سلوك المخازن.
- **حالات الشاشة**: كل شاشة بيانات لها 4 حالات: تحميل، نجاح، فارغ، خطأ.
- **ظهور النصوص**: النصوص لا تُقص أبداً. أستخدم `Wrap` و`softWrap` و`FittedBox(scaleDown)` للأرقام، ولا أستخدم `TextOverflow.ellipsis`. أحترم التخطيط حسب `Responsive` وحد تحجيم الخط العام. الألوان من `AppColors` فقط.
- **احتساب الأجور**:
  - `wages_dialog.dart` فيه: فترة (الافتراضي اليوم)، مجموعة (قصاصين/خياطين)، وزرّا «عرض المرحل» و«عرض الغير مرحل».
  - الزران يفتحان `WorkerGroupWorkReportScreen` بمعاملات اختيارية جديدة: initialGroup وinitialType وinitialFrom وinitialTo. السلوك الحالي يبقى هو الافتراضي.
  - زر «احتساب الأجور» يظهر بمظهر عادي وتعامله فارغ (no-op)، بلا تلميح ولا شارة ولا رسالة.

## 6. التسجيل في البوابة والاختصارات
- `lib/features/employee_portal/domain/portal_sections.dart`: أضيف قسم `id: 'finance'` بعنوان «القيود والسندات» من `PortalSectionTitles`. موضعه بعد الحسابات، ولا يظهر في الشريط السفلي. `viewCodes` هي أكواد view للوحدات الست وwages.view.
- `lib/features/home/domain/home_shortcut_catalog.dart`:
  - SectionTarget للقسم بنفس viewCodes حرفياً.
  - ScreenTarget/FlowTarget لكل من: القيود العامة، قيد جديد (journal_temp.create)، سند قبض جديد، سند صرف جديد، البحث عن عملية مالية (fin_search.view)، احتساب الأجور (wages.view).
  - `defaultOn` للقسم والبحث فقط.

## 7. الاختبارات
- **Pest**:
  - مطابقة الكتالوج (176/31) في `PermissionSyncTest`.
  - 403 بدون صلاحية لكل مسار.
  - `FinancePolicy::nextJournalNo` مع وجود MAIN2.
  - رفض قيد غير متوازن.
  - منع تعديل نوع غير مسموح، ومنع تعديل سند مرتبط بفاتورة.
  - تصنيف multi.
  - تفقيط بحالات ثابتة.
- **flutter_test**:
  - تحليل النماذج (الحالتان ونص بترميز مشوه).
  - توازن نموذج القيد.
  - إظهار وإخفاء الأيقونات حسب الصلاحية.
  - `home_catalog_test.dart` مع الاختصارات الجديدة.
  - تطابق `permission_codes` مع الكتالوج.
  - golden/overflow لبطاقة القيد والسند على عرض 320.
- **بوابات الجودة**: `flutter analyze` بلا مشاكل، و`flutter test`، و`vendor/bin/pint --dirty --format agent`، و`php artisan test`.

## 8. ترتيب التنفيذ
0. فحوص قراءة فقط عبر MCP قبل الكتابة: فهرس على `ENTRY_SUB(ENTRY_NO)`، وعمود مستوى الحساب القابل للترحيل في CHART_ACC، وتعيين CREATED_BY (N3) إلى user_id، ونمط سطور العملة الأجنبية (SEQ_PRICE/FORGN_MNT). إذا لم يتأكد نمط العملة الأجنبية، تبدأ النسخة الأولى بالعملة المحلية فقط.
1. الكتالوج والـ seed والنسخة المقابلة في Dart.
2. أصناف الدعم والمتحكمات والمسارات وPest.
3. نماذج Flutter والمستودع والمزودات.
4. القوائم والبطاقات والفلاتر.
5. شاشات العرض وPDF وExcel والتخصيص.
6. النماذج (قيد، إقفال، سند متعدد).
7. البحث والأجور والتسجيل في البوابة والاختصارات.
8. الاختبارات والوثائق.

## 9. الوثائق (إضافة في نهاية كل ملف مع الوقت، بلا حذف لأي شيء سابق)
- `todo.md`: قائمة المهام.
- `devloping_history.md`: تغييرات Flutter وAPI.
- `DBdevloping_history.md`: توثيق الجداول والقواعد المكتشفة، ولا تغيير في البنية.
- `user_commends.md`: نص الطلب حرفياً مع الوقت واسم النموذج المنفذ.
- `db_commends.md`: استعلامات التحقق وتشغيل الـ seed.
- تحديث الأعداد في `AGENTS.md` و`kyApp_API/AGENTS.md`: عدد الأكواد والوحدات والمسارات وقائمة الميزات.

## 10. افتراضات
- بادئة القبض البنكي هي 1، قابلة للتغيير من `config/finance.php`.
- قيود السندات التي ليس لها صف سند تظهر في القيود العامة فقط، للعرض.
- القيد المؤقت يحتفظ بنفس رقمه بعد الترحيل.
- تعديل قيد مرحل يعيد إدراج سطوره بأرقام SEQ جديدة، كما يفعل تعديل المبيعات، ولا تُعاد حسابات BALANCE_S للسطور اللاحقة.
- خيارات تخصيص الطباعة تُحفظ في الذاكرة خلال الجلسة، بلا أي اعتمادية جديدة.
