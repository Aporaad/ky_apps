"""Append the report/print work record to the project logs (UTF-8, history preserved)."""

from __future__ import annotations

import pathlib

STAMP = "2026-11-18 10:20"
MODEL = "zai_auto"

TODO = f"""

## [{STAMP}] - المشتريات: مخرجات الطباعة والتصدير وتحسين واجهات العرض
- [x] قوالب PDF رسمية: فاتورة مشتريات · مردود مشتريات · كشف حساب مورد · تقرير المشتريات، على الترويسة والتذييل والتواقيع المشتركة.
- [x] تصدير Excel (XLSX) لتقرير المشتريات: الملخص والشهري والموردون والأنواع والعملات والأصناف والمستندات في أوراق مستقلة.
- [x] أزرار الطباعة والتصدير في شاشة الاستعراض وشاشة التقارير وشاشة كشف المورد، وكلها خلف `purchases.print` / `purchases.returns_print` / `purchases.reports_print` / `purchases.reports_export` / `purchases.suppliers_print`.
- [x] حذف أزرار إنشاء فاتورة/مردود/مورد من لوحة المشتريات؛ صارت في شاشاتها فقط.
- [x] بطاقة فاتورة وبطاقة مردود جديدتان: شريط لوني للنوع، رقم بارز، الصافي والمعادل، وإجراءات محمية.
- [x] بطاقة مورد جديدة مع أيقونة كشف الحساب بجانب التعديل والحذف.
- [x] استعراض الفاتورة/المردود: تكبير باللمس والأزرار عبر `ReportZoomView`، ترويسة وتذييل رسميان، حقول ثلاثة في السطر، وجدول يعرض كل الأعمدة على عرض الشاشة بلا تمرير جانبي.
- [x] اختبارات: 5 اختبارات للمخرجات (PDF/XLSX) وفحص تخطيط على 360px.
- [ ] إخفاقات الاختبارات الكلية (9) سببها وحدات `lib/features/finance/` غير المتتبعة (استخدام `valueOrNull` المحذوف في Riverpod 3) — خارج نطاق هذا القسم ولم تُلمس.
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

DEV = f"""

## [{STAMP}] - المشتريات: PDF/XLSX وتحسين العرض
- **ملفات جديدة (العميل):**
  - `presentation/utils/`: `purchase_invoice_pdf_builder.dart` · `purchase_return_pdf_builder.dart` · `supplier_statement_pdf_builder.dart` · `purchase_report_pdf_builder.dart` · `purchase_excel_builder.dart`.
  - `presentation/widgets/`: `purchase_document_sheet.dart` (ورقة + شبكة حقول + جدول ثابت + شريط مجاميع) · `purchase_invoice_card.dart` · `purchase_return_card.dart` · `supplier_card.dart`.
  - `test/features/purchases/purchase_pdf_test.dart` (5 اختبارات: PDF فاتورة/مردود/كشف/تقرير + XLSX + تخطيط 360px).
- **تعديلات:**
  - `purchases_dashboard_screen.dart`: حذف أزرار الإنشاء (بقيت البطاقات القرائية).
  - `purchase_invoice_view_screen.dart` و`purchase_return_view_screen.dart`: أُعيد بناؤهما على `PurchaseDocumentSheet` داخل `ReportZoomView` مع طباعة/تصدير.
  - `purchase_reports_screen.dart`: قائمة طباعة/مشاركة PDF وتصدير XLSX.
  - `supplier_view_screen.dart`: كشف المورد صار `ConsumerStatefulWidget` مع طباعة/تصدير.
  - قائمتا الفواتير والمردودات والموردون: استُبدلت البطاقات الخاصة ببطاقات مشتركة، ونُظّفت الاستيرادات غير المستخدمة.
- **قرارات:**
  1. جدول المستند يعرض كل الأعمدة بنِسَب `Expanded` وبلا تمرير جانبي؛ الأرقام تتقلّص بـ`FittedBox` بدل القص.
  2. حقول المستند ثلاثة في السطر دائماً (لا تبديل حسب العرض) لتقليل ارتفاع الورقة على الجوال.
  3. معادل الريال عمود/خانة مستقلة دائماً في المستند والتقرير.
  4. خانة التوقيع الوسطى في مستندات المشتريات: أمين المخزن.
- **البوابات:** `flutter analyze` نظيف لملفات المشتريات (39 ملاحظة كلها في `lib/features/finance/` غير المتتبعة) · اختبارات المشتريات والـIBAC والرئيسية: 60 ناجحاً · اختبارات المخرجات الخمسة ناجحة.
- **النموذج:** {MODEL} • **الوقت:** {STAMP}.
"""

for name, block in {
    "todo.md": TODO,
    "devloping_history.md": DEV,
}.items():
    path = pathlib.Path(name)
    with path.open("a", encoding="utf-8", newline="\n") as handle:
        handle.write(block)
    print(f"appended {name}")
