# إعادة بناء واجهة «استلام من القص» + قوالب تقاريرها

## Context
قسم خط الإنتاج لديه واجهة «تسليم للقص» مخصصة (`cutting_delivery_screen.dart`) و«اعتماد الفواتير»، لكن «استلام من القص» لا يزال يعمل عبر الواجهة العامة `ProductionSectionScreen`. نهايات الاستلام الخلفية (`cut-receipt/cutters|invoices|pieces|receive|undo`) موجودة بالفعل في `CutReceiptController`. المطلوب: واجهة مخصصة مطابقة لواجهة التسليم مع تبديل التقارير إلى تقارير الاستلام (5 قوالب من ملفات RDF في `REPORTS/التفصيل/خط الانتاج`)، وحقول التدقيق في الشريط السفلي.

قرارات مؤكدة من المستخدم: «خلاص استلام لقصاص» (CUTTING_FROM_QTY_ONE) = زر ثالث في بطاقة القصاص؛ «كشف المنجز» يُطبق خلال المدى المختار + فلتر القصاص الحالي. ملف `CUTTING_FROM_DONE.rdf` غير موجود في المجلد — سنستخدم `CUTTING_FROM_DONE_AMT.rdf` (نفس التقرير، `CUTTING_BILL_CUT_DONE` مع `CALC_CUTTER`/`SUM_AMT_CUT`).

## أولاً: الخلفية (kyApp_API)

### 1. `app/Support/Production/ProductionQuery.php` — إضافة 5 قراءات (بنمط `cutReportDet/cutReportUn/cutReportQty` الموجودة L269–349):
- `cutReceiptReportDet(from,to)` — `CUTTING_BILL_IN_CUT` حيث `DDATE BETWEEN :FD AND :TD ORDER BY OHDID` (نفس SQL الخاص بـ CUTTING_TO_DET.rdf).
- `cutReceiptReportQty(from,to)` — `CUTTER_TO_QTY` مجموعة بالقصاص/التاريخ/الموديل `SUM(SQTY)` (CUTTING_TO_QTY.rdf).
- `cutReceiptReportQtyOne(from,to,cutter_no)` — `CUTTER_from_qty_N`: شق رصيد مرحّل (`CUTTING_DATE < :FD AND NVL(POST,0)=0 HAVING SUM(DECODE(POST,0,0,SQTY))=0`, D=1) UNION ALL شق حركات المدى (D=2)، مع `CUTTER` لجلب `ACC_NO` (CUTTING_FROM_QTY_ONE.rdf).
- `cutReceiptReportDone(from,to,cutter_no)` — `CUTTING_BILL_CUT_DONE` حيث `DDATE BETWEEN` (+ `AND CUTTER_NO1 = :cutter_no` اختياري)، `ORDER BY OHDID` (CUTTING_FROM_DONE_AMT.rdf).
- `cutReceiptReportUn(to,cutter_no)` — `CUTTING_BILL_IN_CUT` حيث `DDATE <= :Td AND POST = 0` (+ فلتر قصاص اختياري) (CUTTING_TO_UN.rdf).
كل الربط parameterized (لا interpolation)، والتواريخ بنمط `dateParam` (DD/MM/YYYY) الموجود في `CutDeliveryController:327`.

### 2. `app/Http/Controllers/Production/CutReceiptController.php` — 5 دوال تقارير تحاكي دوال التقارير في `CutDeliveryController:170–237` (envelope + `cleanRows` + ActivityLogger).

### 3. `routes/api.php` — داخل مجموعة cut-receipt الموجودة (L385) أضف:
`GET production/cut-receipt/reports/det | qty | qty-one | done | un` تحت `permission:prod_from_cut.view` (مطابق للنمط الموجود).

## ثانياً: عميل Flutter

### 4. نماذج `production_models.dart`:
- إعادة استخدام `ProductionCutReportRow` (det/done/un) و `ProductionCutQtyRow` (qty).
- إضافة `ProductionCutQtyOneRow` (حمل مرحّل `isCarry` + حركات: styleName, dateTxt, qty, post, un, accNo) — تحليل دفاعي بمفاتيح ثنائية الحالة + `ArabicEncodingUtils.fix()` على كل الحقول العربية.

### 5. `production_line_repository.dart` — 5 دوال جلب تحاكي `fetchCutReportDet/Un/Qty` (L254–305) بمسارات `/production/cut-receipt/reports/...`.

### 6. قوالب PDF جديد `lib/features/production_line/presentation/utils/cut_receipt_reports_pdf_builder.dart` — يحاكي `cutting_reports_pdf_builder.dart` (نفس `buildReportPdfHeader/Footer`، `pdfArabic()`، `reversedCells()`، `ReportPdfFonts/Colors`، RTL):
- `buildCuttingReceiptDetPdf` — تصميم من «CUTTING_TO_DET ...pdf» (مجموعات حسب القصاص).
- `buildCuttingReceiptQtyPdf` — تصميم من «CUTTING_TO_QTY خلاص تسليم للقصاصين حسب الموديل.pdf».
- `buildCuttingReceiptQtyOnePdf` — تصميم من «CUTTING_FROM_QTY_ONE خلاص استلام لقصاص.pdf» (رصيد مرحّل + صناديق توقيع القصاص).
- `buildCuttingFromDonePdf` — أعمدة CUTTING_FROM_DONE_AMT (Q, CUTTER_NO1, DDATE, DAT, STYLE_NAME, QTY, MANUAL_BILL_NO, OHID, CUST_NAME, POST, ordstat_name, CALC_CUTTER) + مجموع `SUM_AMT_CUT`.
- `buildCuttingReceiptUnPdf` — تصميم من «CUTTING_TO_UN ...pdf».

### 7. الواجهة `lib/features/production_line/presentation/screens/cutting_receipt_screen.dart` — نسخة معدّلة من `cutting_delivery_screen.dart` (نفس البنية: LayoutBuilder tight/expanded، 4 لوحات، `_rowsViewport/_fitHeader/_fitRow`، شريط تدقيق سفلي):
- `_args` → `section: 'from_cut'`؛ الصلاحيات `Perm.prodFromCutView/Receive/Undo`.
- شريط الإجراءات والفلترة: مطابق (بحث + الحالة + التصنيف + الترتيب + تحديث).
- جدول القصاصين: بطاقات القصاصين، أزرار العنوان «خلاصه استلام كلي» + «كشف استلام كلي»؛ لكل بطاقة «خلاصه استلام» + «كشف المنجز» + «كشف الغير منجَز».
- جدول الفواتير: مطابق (طباعة الرسمي + تسجيل الطباعة عبر `recordPrinted`).
- جدول أقمشة الفاتورة: مطابق مع زر «استلام» (`Perm.prodFromCutReceive`) → `repository.receive` بدل deliver.
- جدول الأقمشة المستلمة من القصاص: بنفس أعمدة لوحة التوزيع لكن يعرض أقمشة القصاص المحدد التي ما زالت بحالة «استلام للقص» (ORDSDID = 2، لم تنتقل للمرحلة التالية) مع زر «إلغاء استلام» (`Perm.prodFromCutUndo`) → `repository.undoReceipt` + سبب الإلغاء. (لوحة `fetchDistributedFabrics(cutterNo)` موجودة تعيد الحالة مع أعلام الإلغاء؛ سيتحقق التنفيذ من أن الحالة تعيد غير المنقول منها — إن لزم يضاف بارامتر state إلى الـ endpoint `distributed`.)
- الشريط السفلي: حقول التدقيق (أنشئ في/بواسطة، عُدل في/بواسطة) من `auditLabel` في النماذج.

### 8. الربط: `production_section_screen.dart:52` — أضف `if (section.id == 'from_cut') return const CuttingReceiptScreen();` قبل السطر الحالي الخاص بـ to_cut.

## ثالثاً: البوابات
- `flutter analyze` → "No issues found!" و `flutter test` (تمديد `test/features/production_line/` بنموذج/مستودع الجديد إن وُجد نمط للاختبارات).
- الخلفية: `vendor/bin/pint --dirty --format agent` + Pest على اختبارات الإنتاج الموجودة.

## Verification
- `php artisan route:list --path=production` للتأكد من 5 مسارات التقارير الجديدة.
- اختبار يدوي عبر Flutter: تحديد قصاص → أقمشة الفاتورة → «استلام» → التحقق أن اللوحة الرابعة تفقد الصف وأن الشريط السفلي يظهر التدقيق.
- طباعة كل قالب PDF ومقارنته بملفات PDF الأصلية في مجلد REPORTS.
