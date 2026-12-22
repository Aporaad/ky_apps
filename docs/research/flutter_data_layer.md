# تحليل طبقة بيانات خط الإنتاج (production_line) — أساس واجهات الخياطين

> تاريخ التحليل: 2026-12-19. الهدف: توثيق الوحدات الموجودة في `lib/features/production_line/` بدقة كافية لإنشاء نسخة خياطين مطابقة سلوكياً (تسليم للخياط / استلام من الخياط / تحويل بين الخياطين) كملفات جديدة منفصلة تماماً. هذا تحليل فقط — لم يُعدَّل أي كود.

---

## 1. النماذج — `data/models/production_models.dart`

كل النماذج مكتوبة يدوياً (بدون codegen)، تقرأ **المفاتيح المزدوجة** (`'lower' ?? 'UPPER'`)، وتستخدم دوال مساعدة خاصة `_int / _intOrNull / _double / _text / _textOrNull` — النصوص تمر إجبارياً على `ArabicEncodingUtils.fix()`، والأرقام تتحمل قيم Oracle النصية (`'5'`).

| الكلاس | الحقول (النوع) | ملاحظات fromJson |
|---|---|---|
| **ProductionCount** | `pieces:int, invoices:int` | `pieces/PIECES`, `invoices/INVOICES` |
| **ProductionSummary** | `sections: Map<String, ProductionCount>` | يلف كل قيمة Map؛ `of(section)` يعيد صفر افتراضي |
| **ProductionInvoice** | `ohid:int, billNo:int, year:int, manualBillNo:int?, dateTxt:String? (`dat_txt`), dateIso:String? (`dat_iso`), custNo:int?, custName:String, telNo1:String?, beneficiaryName:String?, groupNo:int?, billsKinds:int=1, isUrgent:bool (`urgent`==1), ordsid:int, ordsName:String?, pieces:int, pendingPieces:int, gabzorCount:int, tatryzCount:int, total:double, net:double, amountPaid:double, billType:int=2, deliveredIso:String?, oldestDays:int?, cutterNo:int?, printedAt:String?, printedBy:String?, createdByName:String?, createdOn:String?, updatedByName:String?, updatedOn:String?` | `printedBy` يقرأ بالحالات: `printed_by ?? print_user ?? PRINT_USER ?? printed_by_name ?? PRINTED_BY`؛ `updatedByName/updatedOn` تقرأ أيضاً `last_updated_by_name/on` |
| **ProductionPiece** | `ohdid:int, ohid:int, billNo:int, year:int, seqNo1:int, seqNo:int, sanfNo:int?, sanfDno:int?, clothName/clothType:String?, color:int? (`cloths_color`), color2:String? (`cloths_color2`), hinsh:double? (`consumed_cloth_qty_hinsh`), yards:double? (`consumed_cloth_qty_yards`), qty:int=1, shapeStyleNo:int?, styleName:String?, ordsDid:int, cutterNo:int? (**`cutter_no1`**), cuttingDateIso/Txt:String?, time:String? (`time1`), gabzorHand:bool, gabzorHandAmt:double?, tatryzIn:bool, tatryzAmt:double?, fixedFlexed:String?, l1/l5:double?, beneficiaryName:String? | getters: `colorLabel`, `measurements` (طول/عرض من l1/l5) |
| **ProductionWorker** | `no:int, name:String, phone:String?, status:String?, pieces:int, invoices:int, oldestDays:int?` | مفاتيح ثلاثية: `cutter_no/CUTTER_NO/no/NO`، `cutter_name/…/name/NAME`، `cutter_phone1/…/phone`، `cutter_status/…/status` — **جاهزة أصلاً لاستقبال خياط** إن أعاد الخادم `tailor_*` فقط لا غير |
| **ProductionPage<T>** | `items, total, page, limit=20, pages` | يدوي بلا fromJson |
| **ProductionActionResult** | `documentNo:int?, pieces:int, invoices:int` | `document_no/DOCUMENT_NO` |
| **ProductionCutReportRow** (CUTTING_TO_DET / CUTTING_TO_UN) | `ohdid, ohid:int, cutterNo:int? (**cutter_no1**), cutterName:String, deliveryDate (`ddate/DDATE`), billDate (`dat/DAT`), styleName, qty:int, manualBillNo, custName, post:int?, statusName (`ordstat_name/ORDSTAT_NAME`), time (`time1`), calcCutter:double? (`calc_cutter`)` | getter `isUnposted => post == 0` |
| **ProductionCutQtyRow** (CUTTING_TO_QTY / _QTY_ONE) | `cutterNo, cutterName, date (`ddate`), styleName, qty:int (يقرأ `sqty/SQTY ?? qty/QTY`)` | |
| **ProductionCutQtyOneRow** (CUTTING_FROM_QTY_ONE) | `isCarry:bool (`d/D`==1 → رصيد مرحّل، وإلا حركات الفترة), cutterNo, cutterName, date, pal:int, styleName, qty (`sqty`), posted:int, un:int, accNo:String?` | |
| **ProductionDistributedFabric** | `ohdid, ohid:int, billNo/year/seqNo1/seqNo:int?, styleName, clothName, color (`cloths_color`:نص هنا), hinsh/yards:double? (مفاتيح قصيرة `HINSH`/`YARDS`), qty:int, manualBillNo, custName, beneficiaryName, dateTxt/dateIso, deliveredTxt/deliveredIso, cancelled:bool (`cancel/CANCEL`==1), cancelNote, cancelDate (`cancel_date_txt`), l1/l5, billsKinds, groupNo, **customerGroupId** (`customer_group_id` — من `CHART_ACC.GROUP_ID` وليس `SALES_BILL.GROUP_NO`), urgent:bool` | getter `cancelLabel` يدمج السبب مع التاريخ |
| **ProductionApiException** | `message, statusCode:int?, data` | يُرمى من المستودع عند فشل non-cancel |

⚠️ بالنسبة للخياطين: كل ما يحمل `cutter` في الاسم (`cutterNo`, `cutterNo1`, `cutterName`, `calc_cutter`) سيحتاج نسخة/إعادة تسمية في ملفات الخياطين الجديدة.

## 2. المستودع — `data/repositories/production_line_repository.dart`

`ProductionLineRepository` (`client: DioClient`) — الطبقة الوحيدة التي تلمس Dio. كل GET يفكّ الغلاف `{success:true}` ويحلل `data`/`meta`؛ كل فشل DioException (غير إلغاء) يتحول إلى `ProductionApiException` برسالة الخادم (`message`) أو رسالة عربية افتراضية. الإلغاء (`CancelToken.isCancel`) يُعاد رفعه كما هو.

| الدالة | المسار | الطريقة | مفاتيح الطلب |
|---|---|---|---|
| `_invoicesPath(section)` | approval→`/production/approval/invoices` · to_cut→`/production/cut-delivery/invoices` · from_cut→`/production/cut-receipt/invoices` | — | خريطة القسم |
| `_piecesPath(section, ohid)` | نفس الأقسام + `/invoices/{ohid}/pieces` | — | |
| `_workersPath(section)` | to_cut→`/production/cut-delivery/cutters` · from_cut→`/production/cut-receipt/cutters` | — | |
| `fetchSummary` | `/production/summary` | GET | — |
| `fetchWorkers(section)` | مسار العمال حسب القسم | GET | — |
| `fetchInvoices(section, search, workerNo, kind, status, classification, sort, page, limit)` | مسار الفواتير حسب القسم | GET | `search`, **`cutter_no`**, و(three filters) `status`/`classification`/`sort` لكل الأقسام الثلاثة, `page`, `limit` |
| `fetchPieces(section, ohid, workerNo)` | مسار القطع | GET | `cutter_no` فقط عند `from_cut` |
| `approve(items, pieces?)` | `/production/approval/approve` | POST | `{'pieces': pieces}` أو `{'items': items}` |
| `unapprove(items)` | `/production/approval/unapprove` | POST | `{items}` |
| **deliver(cutterNo, items, date?)** | `/production/cut-delivery/deliver` | POST | `{cutter_no, date?, items}` |
| **receive(cutterNo, date, items)** | `/production/cut-receipt/receive` | POST | `{cutter_no, date, items}` |
| `undoDelivery(items, reason?)` | `/production/cut-delivery/undo` | POST | `{items, reason?}` |
| **transferFabric(ohdid, newCutterNo, reason)** | `/production/cut-transfer/transfer` | POST | `{ohdid, new_cutter_no, reason}` — دون تعديل سجل الحركات السابقة |
| `undoReceipt(items, reason?)` | `/production/cut-receipt/undo` | POST | `{items, reason?}` |
| `fetchDeliveryInvoices(search, status, classification, sort, page, limit)` | `/production/cut-delivery/invoices` | GET | يحدد الفلاتر صراحة (status الافتراضي `all` هنا) |
| `fetchCutReportDet(from, to)` | `/production/cut-delivery/reports/det` | GET | `{from,to}` — CUTTING_TO_DET |
| `fetchCutReportUn(to, cutterNo?)` | `/production/cut-delivery/reports/un` | GET | `{to, cutter_no?}` — CUTTING_TO_UN |
| `fetchCutQtyReport(from, to, cutterNo?)` | `/production/cut-delivery/reports/qty` | GET | `{from,to,cutter_no?}` — CUTTING_TO_QTY/-QTY_ONE |
| `fetchDistributedFabrics(cutterNo)` | `/production/cut-delivery/distributed` | GET | `{cutter_no}` — الأقمشة الموزعة مع حالة الإلغاء |
| `fetchReceivedFabrics(cutterNo)` | `/production/cut-receipt/received` | GET | `{cutter_no}` — المسلَّم من القص ولم ينتقل |
| `recordPrinted(billNo, year)` | `/production/cut-delivery/{billNo}/{year}/printed` | POST | جسم `{}` — يسجل الطباعة في حقول الفاتورة |
| `fetchCutReceiptReportDet(from,to)` | `/production/cut-receipt/reports/det` | GET | — CUTTING_TO_DET (استلام كلي) |
| `fetchCutReceiptQtyReport(from,to,cutterNo?)` | `/production/cut-receipt/reports/qty` | GET | — CUTTING_TO_QTY |
| `fetchCutReceiptQtyOneReport(from,to,cutterNo)` | `/production/cut-receipt/reports/qty-one` | GET | `{from,to,cutter_no}` — CUTTING_FROM_QTY_ONE |
| `fetchCutReceiptDoneReport(from,to,cutterNo?)` | `/production/cut-receipt/reports/done` | GET | — CUTTING_FROM_DONE_AMT |
| `fetchCutReceiptUnReport(to,cutterNo?)` | `/production/cut-receipt/reports/un` | GET | — CUTTING_TO_UN |

مساعدات خاصة: `_get/_post`, `_envelope` (يرمي عند `success != true`), `_dataMap`, `_list<T>`, `_metaInt`, `_messageFrom`.

## 3. المزودات — `presentation/providers/production_line_providers.dart`

| المزود | النوع | الحالة/المفتاح |
|---|---|---|
| `productionLineRepositoryProvider` | `Provider<ProductionLineRepository>` | يراقب `(isAuthenticated, user?.id)` من `authNotifierProvider` ويعيد البناء عند تغيّر الجلسة؛ `client: dioClientProvider` (المعلن في auth_notifier.dart) |
| `productionSummaryProvider` | `FutureProvider.autoDispose<ProductionSummary>` | CancelToken يُلغى في `onDispose` |
| `productionWorkersProvider` | `FutureProvider.autoDispose.family<List<ProductionWorker>, String section>` | نفس نمط الإلغاء |
| `productionListProvider` | `NotifierProvider.autoDispose.family<ProductionListNotifier, ProductionListState, ProductionListArgs>` | انظر أدناه |
| `productionPiecesProvider` | `FutureProvider.autoDispose.family<List<ProductionPiece>, ProductionPiecesArgs{section, ohid, workerNo}>` | |
| `productionMutationsProvider` | `NotifierProvider.autoDispose<ProductionMutations, AsyncValue<ProductionActionResult?>>` | حالة الكتابة — يجب أن تراقبها الشاشة كي لا تُفرَّغ قبل اكتمال الحفظ |

**ProductionListArgs** (مفتاح family، == وhash كاملان): `{section, workerNo?, kind='active', status='unapproved', classification='all', sort='asc'}`.
**ProductionListState**: `items, isLoading, isLoadingMore, error (closure-trick copyWith), search, page, total, hasMore` + `isEmpty`.
**ProductionListNotifier**: `build()` يرجع حالة أولية `isLoading:true` ويقحم التحميل بـ `Future.microtask`؛ `search()` مؤجّل **300ms**؛ `_fetch(page, append)` يلغي الطلب السابق بـ CancelToken ويحمي من السباق بمتغير تصاعدي `_searchVersion`؛ الدمج بالـ `ohid` (خريطة)؛ `loadMore()` بشرط `hasMore`؛ `removeInvoices(Set<int> ohids)` لإزالة فواتير عولجت فوراً؛ `_cancelWork()` عند الإفراغ. `pageSize = 20`.

## 4. سجل الأقسام — `domain/production_sections.dart`

`ProductionSectionKind { approval, delivery, receipt, transfer, planned }`. كلاس `ProductionSection`: `{id, title, subtitle, icon, viewCode, actionCode, actionLabel, kind, available=false}` + getters: `needsWorker` (تسليم/استلام)، `filtersByWorker` (الاستلام فقط)، `needsDate` (الاستلام فقط).

قائمة `productionSections` الثابتة (8 محطات؛ المنفّذة الأربعة الأولى `available:true`):

| id | العنوان | kind | viewCode | actionCode | available |
|---|---|---|---|---|---|
| `approval` | اعتماد الطلبات | approval | `prod_approval.view` | `prod_approval.approve` | ✔ |
| `to_cut` | التسليم إلى القص | delivery | `prod_to_cut.view` | `prod_to_cut.deliver` | ✔ |
| `from_cut` | استلام من القص | receipt | `prod_from_cut.view` | `prod_from_cut.receive` | ✔ |
| `cut_transfer` | التحويل بين القصاصين | transfer | `prod_cut_transfer.view` | `prod_cut_transfer.transfer` | ✔ |
| `to_tailor` | التسليم إلى الخياطين | planned | `prod_to_tailor.view` | `prod_to_tailor.deliver` | ✖ |
| `from_tailor` | استلام من الخياط | planned | `prod_from_tailor.view` | `prod_from_tailor.receive` | ✖ |
| `tailor_transfer` | التحويل بين الخياطين | planned | `prod_tailor_transfer.view` | `prod_tailor_transfer.transfer` | ✖ |
| `ready` | التجهيز النهائي | planned | `prod_ready.view` | `prod_ready.finish` | ✖ |

+ `productionSectionById(id)`. أكواد الصلاحيات في `Perm` (permission_codes.dart:88–153): لكل وحدة wildcard `.*` وعرض وعرض-عملية (undo/print/export للتسليم والاستلام)، `prod_tailor_transfer` فيها print بلا undo/print-export كاملة مثل القص. `Perm.productionViewCodes` هي الأكواد الثمانية التي تفتح البطاقة والمنتقي. **ملاحظة مهمة:** أكواد الخياطين (`prod_to_tailor.*`, `prod_from_tailor.*`, `prod_tailor_transfer.*`) موجودة أصلاً في الكتالوج — لا حاجة لإنشاء صلاحيات جديدة.

## 5. مولدات PDF

### `cutting_reports_pdf_builder.dart` (تسليم القص — 4 قوالب أوراكلية)
- `buildCuttingToDetPdf` — «كشف الطلبات المسلمة للقصاصين في تاريخ» (CUTTING_TO_DET، بلا وقت).
- `buildCuttingToUnPdf` — «كشف الطلبات الغير منجزه عند القصاصين في تاريخ» (CUTTING_TO_UN، مع وقت التسليم).
- كلاهما عبر `cuttingDetStyleReport`: A4، RTL، ترويسة/تذييل مشتركة (`buildReportPdfHeader/Footer`، `kReportPdfMaxPages`)، تجميع في كتل باسم القصاص («اسم القصاص: …») مع جدول أعمدة: العدد | البند | الحالة | تاريخ التسليم [- وقت التسليم] | المورد | تاريخ الفاتورة | اسم القصاص | الفاتورة | رقم الطلب + صف «المجموع». الأعمدة تُعكس بـ `reversedCells` لأن `pw.Table` يتجاهل اتجاه الصفحة.
- `buildCuttingToQtyPdf` / `buildCuttingToQtyOnePdf` عبر `cuttingQtyReport` — «خلاص تسليم للقصاصين حسب الموديل» / «خلاص تسليم لقصاص» (CUTTING_TO_QTY / _QTY_ONE): جدول ضيق 260px يتوسط الصفحة لكل قصاص، أعمدة العدد | تاريخ | الموديل، إجمالي عام، ومربع توقيع «توقيع القصاص» (220×70) للقصاص الواحد.

### `cut_receipt_reports_pdf_builder.dart` (استلام القص — 5 قوالب)
- `buildCuttingReceiptDetPdf` — «كشف الطلبات المستلمة من القصاصين في تاريخ» (يعيد استخدام `cuttingDetStyleReport`).
- `buildCuttingReceiptQtyPdf` — «خلاص استلام من القصاصين حسب الموديل» (يعيد `cuttingQtyReport`).
- `buildCuttingReceiptQtyOnePdf` — «خلاص استلام لقصاص حسب الموديل» (CUTTING_FROM_QTY_ONE): جدولان 320px — «رصيد مرحّل من ما قبل الفترة» ثم «حركات الفترة» (الشق `d==1/2`)، أعمدة العدد | غير منجز | تاريخ | الموديل، وثلاثية أسفل الصفحة (رصيد مرحّل / إجمالي الفترة / الإجمالي العام) + مربع توقيع القصاص.
- `buildCuttingFromDonePdf` — «كشف الطلبات المنجزه للقصاصين في تاريخ» (CUTTING_FROM_DONE_AMT): كتل قصاص مع عمود «المحتسب للقصاص» (`calc_cutter`) ومجاميع «إجمالي العدد العام» و«إجمالي المحتسب للقصاصين».
- `buildCuttingReceiptUnPdf` — «كشف الطلبات الغير منجزه عند القصاصين في تاريخ» (عبر `cuttingDetStyleReport` مع وقت).

## 6. الودجت المشتركة و الأقسام

- **`production_sections_shortcut.dart`**: `ProductionSectionsShortcut` (زر IconButton بمفتاح `production-sections-shortcut` يفتح المنتقي)، `ProductionSectionsBackGuard` (`PopScope` يعترض الرجوع ويعرض نافذة الأقسام بدل دفع شاشة)، `ProductionSectionExitMixin` (خروج صريح من القسم بـ `exitProductionSection` ثم `Navigator.pop`).
- **`section_picker_dialog.dart`**: `showProductionSectionPicker` تُرجع `ProductionSectionPickerResult` (قسم مختار أو `exit()` خروج للتفصيل). نافذة `Dialog` تعرض فقط الأقسام التي يملك المستخدم `viewCode` لها (`auth.can`)، شبكة 1/2/4 أعمدة حسب العرض، مع عداد `productionSummaryProvider.of(id)` («n قطعة · m فاتورة») وشارة «قريباً» (`ProductionSoonChip`) للغير منفّذة (`available:false`) وزر «الخروج من القسم».
- **الشاشات**: `production_line_launcher_screen.dart` تفتح المنتقي تلقائياً عند الدخول ثم `pushReplacement` إلى `ApprovalWorkspaceScreen` (قسم approval) أو `ProductionSectionScreen(section:)`. بقية الشاشات: `cutting_delivery_screen.dart`, `cutting_receipt_screen.dart`, `cutting_transfer_screen.dart`, `production_section_screen.dart`, `production_pieces_sheet.dart`, `approval/approval_workspace_screen.dart` + `approval_pieces_dialog.dart`؛ ودجت: `cutter_picker_dialog.dart`, `production_widgets.dart`, `transfer_reason_dialog.dart`.

## 7. التسجيل ونقاط الدخول

- **البوابة**: قسم التفصيل في `portal_sections.dart` لا يستورد خط الإنتاج مباشرة؛ دخول الإنتاج من شاشة **لوحة التفصيل** `lib/features/tailoring/presentation/screens/tailoring_dashboard_screen.dart` (~سطر 213): `Navigator.push(MaterialPageRoute(builder: (_) => const ProductionLineLauncherScreen()))`.
- **الشاشة الرئيسية**: `lib/features/home/domain/home_shortcut_catalog.dart` (~858–867): اختصار `HomeShortcut(id: 'production.line', title: 'خط الإنتاج', icon: Icons.alt_route_rounded, sectionId: 'tailoring', target: ScreenTarget(ProductionLineLauncherScreen.new), codes: Perm.productionViewCodes)` — يظهر لأي من أكواد العرض الثمانية.
- **بوابة الموظف** (`portal_sections.dart`): السجل المركزي للأقسام (`PortalSection{id,title,icon,builder,viewCodes,showInBottomBar}`) — خط الإنتاج **ليس** قسماً هناك، بل يُدخل من قسم التفصيل/الشاشة الرئيسية كما أعلاه.

## 8. الاختبارات المتعلقة بـ production_line (`test/features/production_line/`)

| الملف | ما يغطيه |
|---|---|
| `production_models_test.dart` | fromJson بكل الحالتين (lower/UPPER وأرقام Oracle نصية)، إصلاح العربي، `isBlocked/kindLabel/displayBillNo/measurements/cancelLabel/auditLabel/isPrinted`، نماذج التقارير الثلاثة، مرآة الصلاحيات (أكواد فريدة + عنوان لكل وحدة)، وسجل الأقسام (8 فريدة/4 منفّذة، كل viewCode وactionCode داخل الكتالوج، انتقال `needsWorker/filtersByWorker/needsDate`) |
| `section_picker_test.dart` | النافذة تعرض المحطات الممنوحة فقط مع العدادات، عبر `_FakeAuthNotifier` و`productionSummaryProvider.overrideWith` |
| `cutting_delivery_screen_test.dart` | شاشة التسليم بمستودع وهمي `_FakeDeliveryRepo extends ProductionLineRepository` (بيانات ثابتة بلا شبكة) — نمط الاختبار الذي يجب نسخه |
| `cutting_transfer_screen_test.dart` | شاشة التحويل بنفس النمط |
| `approval_workspace_screen_test.dart` | شاشة الاعتماد |
| خارج المجلد: `test/home_notifier_test.dart`, `test/home_catalog_test.dart`, `test/core/network_error_retry_test.dart` | إشارات لـ production داخل الاختصارات/الأخطاء |

## 9. ما يجب استنساخه كملفات جديدة للخياطين (بدل المشاركة)

خطة الاستنساخ الكاملة للملفات الجديدة (مقترح مجلد `lib/features/tailoring_line/` أو ما يعادله):

1. **نموذج جديد** `tailor_models.dart` (نسخة من `production_models.dart`) — إعادة تسمية `cutterNo/cutter_no1/cutterName/calc_cutter` إلى نظيرات الخياط، مع الحفاظ على المفاتيح المزدوجة وإصلاح العربي كما هو.
2. **مستودع جديد** `tailor_line_repository.dart` — مسارات موازية `/tailoring/…` (أو ما يقرره الخادم) لنقاط: قائمة الفواتير، القطع، العمال (`tailors` بدل `cutters`)، deliver/receive/undo/transfer، التقارير، و`distributed/received`.
3. **مزودات جديدة** `tailor_line_providers.dart` — نسخة كاملة بجميع الأنماط (Repository provider يراقب الجلسة، summary/workers، List notifier بمفتاح Args مع 300ms debounce + `_searchVersion` + CancelToken، pieces، mutations).
4. **سجل أقسام جديد** `tailor_sections.dart` — ثلاث محطات فقط (تسليم/استلام/تحويل) مستفيدة من أكواد `prod_to_tailor.*` الموجودة، بـ `available:true`.
5. **مولدات PDF جديدة** `tailor_reports_pdf_builder.dart` (+ استلام) — نفس القوالب مع «اسم الخياط» / «توقيع الخياط».
6. **شاشات وودجت جديدة** — launcher منتقي، شاشات التسليم/الاستلام/التحويل، `tailor_picker_dialog.dart`, `transfer_reason_dialog`, shortcut/back-guard/mixin، نافذة اختيار الأقسام.
7. **اختبارات جديدة** بنفس النماذج الثلاثة: نماذج، منتقي، شاشات بمستودع وهمي يمتد المستودع الجديد.
8. **نقاط الدخول**: بطاقة/اختصار جديد في لوحة التفصيل (`tailoring_dashboard_screen.dart`) واختصار في `home_shortcut_catalog.dart` يشير إلى الـ launcher الجديد — مع **عدم** لمس سجل `production_sections.dart` الحالي (الإدخالات المخططة `to_tailor/from_tailor/tailor_transfer` فيه قد تُترك أو تُزال بقرار منفصل لأنها الآن «قريباً»).

> خارج النطاق (اقتراح): الطرف الخلفي لمسارات `/tailoring/…` غير موجود في العميل بالطبع ولم يُفحص هنا في `kyApp_API`؛ يجب التأكد من أنه سيُبنى موازياً لمسارات القص قبل اعتماد المسارات أعلاه.
