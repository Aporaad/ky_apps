import 'package:flutter/material.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/multi_invoice_host_screen.dart';

import '../../../core/constants/permission_codes.dart';
import '../../../core/utils/permission_check.dart';
import '../../accounts/presentation/screens/account_group_statement_screen.dart';
import '../../accounts/presentation/screens/account_statement_detail_screen.dart';
import '../../accounts/presentation/screens/account_statement_screen.dart';
import '../../accounts/presentation/screens/account_tree_screen.dart';
import '../../accounts/presentation/screens/create_account_screen.dart';
import '../../accounts/presentation/screens/currency_screen.dart';
import '../../admin/presentation/screens/active_sessions_screen.dart';
import '../../admin/presentation/screens/add_user_screen.dart';
import '../../admin/presentation/screens/admin_users_screen.dart';
import '../../admin/presentation/screens/permissions_catalog_screen.dart';
import '../../admin/presentation/screens/security_settings_screen.dart'
    as admin;
import '../../app_config/presentation/screens/app_config_screen.dart';
import '../../customers/presentation/screens/add_customer_screen.dart';
import '../../customers/presentation/screens/all_customers_screen.dart';
import '../../finance/presentation/screens/worker_withdrawal_host_screen.dart';
import '../../sales/presentation/screens/sales_invoice_form_screen.dart';
import '../../sales/presentation/screens/sales_invoices_list_screen.dart';
import '../../sales/presentation/screens/sales_reports_screen.dart';
import '../../sales/presentation/screens/sales_return_form_screen.dart';
import '../../sales/presentation/screens/sales_returns_list_screen.dart';
import '../../purchases/presentation/screens/purchase_invoice_form_screen.dart';
import '../../purchases/presentation/screens/purchase_invoices_list_screen.dart';
import '../../purchases/presentation/screens/purchase_reports_screen.dart';
import '../../purchases/presentation/screens/purchase_return_form_screen.dart';
import '../../purchases/presentation/screens/purchase_returns_list_screen.dart';
import '../../purchases/presentation/screens/supplier_form_screen.dart';
import '../../purchases/presentation/screens/suppliers_list_screen.dart';
import '../../finance/presentation/screens/finance_links.dart';
import '../../finance/data/models/finance_document_key.dart';
import '../../finance/data/models/finance_form_models.dart';
import '../../workers/presentation/screens/cutters_list_screen.dart';
import '../../workers/presentation/screens/employees_list_screen.dart';
import '../../workers/presentation/screens/tailors_list_screen.dart';
import '../../workers/presentation/screens/worker_group_work_report_screen.dart';
import '../../services/presentation/screens/config/service_config_screen.dart';
import '../../services/presentation/screens/jobs/jobs_list_screen.dart';
import '../../services/presentation/screens/messaging/sms_log_screen.dart';
import '../../services/presentation/screens/messaging/whatsapp_log_screen.dart';
import '../../services/presentation/screens/providers/providers_list_screen.dart';
import '../../my_statement/presentation/screens/my_financial_statement_screen.dart';
import '../../my_statement/presentation/screens/my_work_statement_screen.dart';
import '../../stores/data/models/order_model.dart';
import '../../stores/presentation/screens/catalogs_screen.dart';
import '../../stores/presentation/screens/items_list_screen.dart';
import '../../stores/presentation/screens/orders_list_screen.dart';
import '../../stores/presentation/screens/stock_balances_screen.dart';
import '../../stores/presentation/screens/stock_sheet_screen.dart';
import '../../stores/presentation/screens/store_reports_screen.dart';
import '../../stores/presentation/screens/stores_list_screen.dart';
import '../../production_line/presentation/screens/production_line_launcher_screen.dart';
import '../presentation/screens/home_customize_screen.dart';
import 'home_shortcut.dart';
import 'home_shortcut_flows.dart';

/// كتالوج اختصارات الواجهة الرئيسية — ثلاثون بطاقة، مصدرها الوحيد هذا الملف
/// The home-screen shortcut catalog — thirty cards, declared here and nowhere else.
///
/// القواعد التي يحرسها الاختبار (`test/home_catalog_test.dart`) لا تُكتب هنا مرتين:
/// - كل `id` فريد وبصيغة `module.action`، وكل كود صلاحية موجود في مرآة الكتالوج.
/// - كل `SectionTarget` يحمل `viewCodes` الخاصة بقسمه في السجل حرفيًا — فلا يُفتح قسم بكود
///   أخفّ من كوده الحقيقي، والعكس.
/// - الأقسام التي ما تزال حالات فارغة تُوسم `underDevelopment` ولا تُخفى.
/// Rules the catalog test pins, so they are not restated here:
/// - Every id is unique and `module.action`-shaped, and every permission code exists in the mirror.
/// - Every `SectionTarget` carries its registry `viewCodes` verbatim — never a weaker code.
/// - Sections that are still empty states stay visible with an `underDevelopment` badge.
///
/// الثابت `const` لأن كل الأهداف مراجع بنّاءات ودوال عليا (لا كلاشرات).
/// The list is `const` because every target is a constructor or top-level function reference.
const List<HomeShortcut> homeShortcutCatalog = [
  // ── الكشوفات الشخصية / my_statement ──────────────────────
  // بطاقتان تفتحان شاشة مباشرة بصلاحيات مستقلة، بلا قسم خاص بهما في الدرج.
  // Two cards opening screens directly with independent permissions, no dedicated drawer section.
  HomeShortcut(
    id: 'my_statement.financial',
    title: 'كشف حسابي المالي',
    icon: Icons.person_outline_rounded,
    sectionId: 'home',
    target: ScreenTarget(MyFinancialStatementScreen.new),
    codes: [Perm.myStatementFinancial],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'my_statement.work',
    title: 'كشف عملي',
    icon: Icons.work_outline_rounded,
    sectionId: 'home',
    target: ScreenTarget(MyWorkStatementScreen.new),
    codes: [Perm.myStatementWork],
    defaultOn: false,
  ),
  HomeShortcut(
    id: 'accounts.statement',
    title: 'كشف حساب مالي',
    icon: Icons.request_quote_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(AccountStatementScreen.new),
    codes: [Perm.accountsStatementFinancial],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'accounts.group',
    title: 'كشف مجموعة حسابات جزئية',
    icon: Icons.balance_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(AccountGroupStatementScreen.new),
    codes: [Perm.accountsStatementGroup],
    defaultOn: true,
  ),

  // ── التفصيل / tailoring ──────────────────────────────────
  // القسم خرج من «قيد التطوير»: وجهته الآن لوحة تحكم فيها العمليات الأربع فعلياً.
  // The section left "under development": it now lands on a dashboard holding the four operations.
  HomeShortcut(
    id: 'tailoring.section',
    title: 'التفصيل',
    icon: Icons.content_cut_rounded,
    sectionId: 'tailoring',
    target: SectionTarget('tailoring'),
    codes: [Perm.tailoringView],
  ),
  HomeShortcut(
    id: 'tailoring.bills',
    title: 'فواتير التفصيل',
    icon: Icons.receipt_long_rounded,
    sectionId: 'tailoring',
    target: ScreenTarget(buildCuttingBillsListScreen),
    codes: [Perm.tailoringView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'tailoring.add',
    title: 'إضافة فاتورة تفصيل',
    icon: Icons.add_circle_outline_rounded,
    sectionId: 'tailoring',
    target: ScreenTarget(MultiInvoiceHostScreen.new),
    codes: [Perm.tailoringCreate],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'tailoring.progress',
    title: 'متابعة سير فاتورة',
    icon: Icons.timeline_rounded,
    sectionId: 'tailoring',
    target: FlowTarget(openCuttingBillProgress),
    codes: [Perm.tailoringProgress],
  ),

  // ── المبيعات / sales ─────────────────────────────────────
  // القسم خرج من «قيد التطوير»: وجهته الآن لوحة تحكم بثلاث عمليات فعلية.
  // The section left "under development": it now lands on a dashboard with three real operations.
  HomeShortcut(
    id: 'sales.section',
    title: 'المبيعات',
    icon: Icons.point_of_sale_rounded,
    sectionId: 'sales',
    target: SectionTarget('sales'),
    // تُطابق `viewCodes` سجل البوابة حرفيًا: الفواتير، المردودات، التقارير.
    // Mirrors the portal registry viewCodes verbatim: invoices, returns, reports.
    codes: [Perm.salesView, Perm.salesReturnsView, Perm.salesReportsView],
  ),
  HomeShortcut(
    id: 'sales.bills',
    title: 'فواتير المبيعات',
    icon: Icons.receipt_long_rounded,
    sectionId: 'sales',
    target: ScreenTarget(SalesInvoicesListScreen.new),
    codes: [Perm.salesView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'sales.returns',
    title: 'مردودات المبيعات',
    icon: Icons.assignment_return_rounded,
    sectionId: 'sales',
    target: ScreenTarget(SalesReturnsListScreen.new),
    codes: [Perm.salesReturnsView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'sales.reports',
    title: 'تقارير المبيعات',
    icon: Icons.insights_rounded,
    sectionId: 'sales',
    target: ScreenTarget(SalesReportsScreen.new),
    codes: [Perm.salesReportsView],
  ),
  // اختصارا الإدخال (المرحلة ب): يظهران خلف صلاحية الكتابة ولا يُفعّلان افتراضيًا في الشبكة
  // لتوافق نمط التفصيل — يُضيفهما المستخدم من شاشة التخصيص.
  // The entry shortcuts (Phase B): shown behind their write grants and off by default in the
  // grid, matching the tailoring pattern — the user pins them from the customize screen.
  HomeShortcut(
    id: 'sales.add',
    title: 'فاتورة مبيعات جديدة',
    icon: Icons.add_circle_outline_rounded,
    sectionId: 'sales',
    target: ScreenTarget(SalesInvoiceFormScreen.new),
    codes: [Perm.salesCreate],
  ),
  HomeShortcut(
    id: 'sales.add_return',
    title: 'مردود مبيعات جديد',
    icon: Icons.keyboard_return_rounded,
    sectionId: 'sales',
    target: ScreenTarget(SalesReturnFormScreen.new),
    codes: [Perm.salesReturnsCreate],
  ),

  // ── المشتريات / purchases ─────────────────────────
  // مرآة المبيعات: قسم + فواتير ومردودات وموردون وتقارير + اختصارات إدخال.
  // The sales mirror: a section plus invoices, returns, suppliers, reports and entry shortcuts.
  HomeShortcut(
    id: 'purchases.section',
    title: 'المشتريات',
    icon: Icons.shopping_cart_rounded,
    sectionId: 'purchases',
    target: SectionTarget('purchases'),
    // تُطابق `viewCodes` سجل البوابة حرفيًا
    // Mirrors the portal registry viewCodes verbatim.
    codes: [
      Perm.purchasesView,
      Perm.purchasesReturnsView,
      Perm.purchasesReportsView,
      Perm.purchasesSuppliersView,
    ],
  ),
  HomeShortcut(
    id: 'purchases.bills',
    title: 'فواتير المشتريات',
    icon: Icons.receipt_long_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(PurchaseInvoicesListScreen.new),
    codes: [Perm.purchasesView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'purchases.returns',
    title: 'مردودات المشتريات',
    icon: Icons.assignment_return_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(PurchaseReturnsListScreen.new),
    codes: [Perm.purchasesReturnsView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'purchases.suppliers',
    title: 'الموردون',
    icon: Icons.local_shipping_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(SuppliersListScreen.new),
    codes: [Perm.purchasesSuppliersView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'purchases.reports',
    title: 'تقارير المشتريات',
    icon: Icons.insights_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(PurchaseReportsScreen.new),
    codes: [Perm.purchasesReportsView],
  ),
  HomeShortcut(
    id: 'purchases.add',
    title: 'فاتورة مشتريات جديدة',
    icon: Icons.add_shopping_cart_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(PurchaseInvoiceFormScreen.new),
    codes: [Perm.purchasesCreate],
  ),
  HomeShortcut(
    id: 'purchases.add_return',
    title: 'مردود مشتريات جديد',
    icon: Icons.keyboard_return_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(PurchaseReturnFormScreen.new),
    codes: [Perm.purchasesReturnsCreate],
  ),
  HomeShortcut(
    id: 'purchases.add_supplier',
    title: 'مورد جديد',
    icon: Icons.person_add_alt_1_rounded,
    sectionId: 'purchases',
    target: ScreenTarget(SupplierFormScreen.new),
    codes: [Perm.purchasesSuppliersCreate],
  ),

  // ── القيود والسندات / finance ───────────────────────
  // عشر بطاقات: القسم، ثلاث واجهات قراءة، ثم الإدخال والبحث والأجور. الافتراضي منها
  // بطاقتان فقط (القسم والبحث) كي لا يتضخم التشكيل الأول للشاشة الرئيسية.
  // Ten cards: the section, three read destinations, then entry, search and wages. Only two are
  // on by default (the section and search) so the first home layout does not bloat.
  HomeShortcut(
    id: 'finance.section',
    title: 'القيود والسندات',
    icon: Icons.account_balance_wallet_rounded,
    sectionId: 'finance',
    target: SectionTarget('finance'),
    codes: [
      Perm.journalView,
      Perm.journalTempView,
      Perm.receiptsView,
      Perm.paymentsView,
      Perm.finSearchView,
      Perm.wagesView,
    ],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'finance.entries',
    title: 'القيود العامة',
    icon: Icons.menu_book_rounded,
    sectionId: 'finance',
    target: ScreenTarget(buildPostedEntriesScreen),
    codes: [Perm.journalView],
  ),
  HomeShortcut(
    id: 'finance.temp_entries',
    title: 'القيود المؤقتة',
    icon: Icons.edit_note_rounded,
    sectionId: 'finance',
    target: ScreenTarget(buildTempEntriesScreen),
    codes: [Perm.journalTempView],
  ),
  HomeShortcut(
    id: 'finance.receipts',
    title: 'سندات القبض',
    icon: Icons.call_received_rounded,
    sectionId: 'finance',
    target: ScreenTarget(buildReceiptsScreen),
    codes: [Perm.receiptsView],
  ),
  HomeShortcut(
    id: 'finance.payments',
    title: 'سندات الصرف',
    icon: Icons.call_made_rounded,
    sectionId: 'finance',
    target: ScreenTarget(buildPaymentsScreen),
    codes: [Perm.paymentsView],
  ),
  HomeShortcut(
    id: 'finance.worker_withdrawals',
    title: 'مسحوبات العاملين',
    icon: Icons.payments_rounded,
    sectionId: 'finance',
    target: ScreenTarget(buildWorkerWithdrawalsScreen),
    codes: [Perm.paymentsView],
  ),
  HomeShortcut(
    id: 'finance.worker_withdrawals_create',
    title: 'إنشاء مسحوبات العاملين',
    icon: Icons.add_card_rounded,
    sectionId: 'finance',
    target: ScreenTarget(_buildWorkerWithdrawalCreateScreen),
    codes: [Perm.paymentsCreate],
  ),
  HomeShortcut(
    id: 'finance.search',
    title: 'البحث عن عملية مالية',
    icon: Icons.search_rounded,
    sectionId: 'finance',
    target: FlowTarget(openFinanceSearch),
    codes: [Perm.finSearchView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'finance.wages',
    title: 'احتساب الأجور',
    icon: Icons.payments_rounded,
    sectionId: 'finance',
    target: FlowTarget(openWagesDialog),
    codes: [Perm.wagesView],
  ),
  HomeShortcut(
    id: 'finance.new_entry',
    title: 'قيد مؤقت جديد',
    icon: Icons.post_add_rounded,
    sectionId: 'finance',
    target: FlowTarget(_openNewTempEntry),
    codes: [Perm.journalTempCreate],
  ),
  HomeShortcut(
    id: 'finance.new_receipt',
    title: 'سند قبض جديد',
    icon: Icons.south_west_rounded,
    sectionId: 'finance',
    target: FlowTarget(_openNewReceipt),
    codes: [Perm.receiptsCreate],
  ),
  HomeShortcut(
    id: 'finance.new_payment',
    title: 'سند صرف جديد',
    icon: Icons.north_east_rounded,
    sectionId: 'finance',
    target: FlowTarget(_openNewPayment),
    codes: [Perm.paymentsCreate],
  ),

  // ── العملاء / customers ──────────────────────────────────
  HomeShortcut(
    id: 'customers.section',
    title: 'العملاء',
    icon: Icons.people_rounded,
    sectionId: 'customers',
    target: SectionTarget('customers'),
    codes: [Perm.customersView],
    defaultOn: false,
  ),
  HomeShortcut(
    id: 'customers.list',
    title: 'كل العملاء',
    icon: Icons.format_list_bulleted_rounded,
    sectionId: 'customers',
    target: ScreenTarget(AllCustomersScreen.new),
    codes: [Perm.customersView],
    defaultOn: false,
  ),
  HomeShortcut(
    id: 'customers.add',
    title: 'إضافة عميل',
    icon: Icons.person_add_alt_1_rounded,
    sectionId: 'customers',
    target: ScreenTarget(AddCustomerScreen.new),
    codes: [Perm.customersCreate],
    defaultOn: false,
  ),
  HomeShortcut(
    id: 'customers.statement',
    title: 'كشف حساب عميل',
    icon: Icons.receipt_long_rounded,
    sectionId: 'customers',
    target: FlowTarget(openCustomerStatement),
    codes: [Perm.customersStatement],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'customers.edit',
    title: 'تعديل عميل',
    icon: Icons.edit_note_rounded,
    sectionId: 'customers',
    target: FlowTarget(openCustomerEdit),
    codes: [Perm.customersUpdate],
  ),
  // مقاسات العملاء بكود مستقل لا بـ `customers.view`: أرشيف المقاسات بيانات شخصية عن أجساد
  // الناس، ومن يرى سجل العميل لا يرى بالضرورة ما فُصّل له.
  // Customer measurements carry their own code rather than `customers.view`: the measurement
  // archive is personal data about bodies, and seeing a customer record is not seeing what was
  // tailored for him.
  HomeShortcut(
    id: 'customers.measurements',
    title: 'مقاسات العملاء',
    icon: Icons.straighten_rounded,
    sectionId: 'customers',
    target: FlowTarget(openCustomerMeasurements),
    codes: [Perm.customersMeasurementsView],
    defaultOn: true,
  ),

  // ── جاري العاملين / workers ──────────────────────────────
  // «جاري العاملين» يغطي ثلاث سجلات، فظهوره يكفي فيه أي واحد ممنوح — نفس قاعدة السجل
  // «جاري العاملين» spans three registries, so any one of their view codes is enough.
  HomeShortcut(
    id: 'workers.section',
    title: 'جاري العاملين',
    icon: Icons.groups_2_rounded,
    sectionId: 'workers',
    target: SectionTarget('workers'),
    codes: [Perm.employeesView, Perm.cuttersView, Perm.tailorsView],
    defaultOn: false,
  ),
  HomeShortcut(
    id: 'workers.group_work',
    title: 'كشف عمل مجموعة',
    icon: Icons.summarize_rounded,
    sectionId: 'workers',
    target: ScreenTarget(WorkerGroupWorkReportScreen.new),
    codes: [Perm.cuttersGroupWorkReport, Perm.tailorsGroupWorkReport],
    // defaultOn: true,
  ),
  HomeShortcut(
    id: 'workers.employees',
    title: 'الموظفين',
    icon: Icons.badge_rounded,
    sectionId: 'workers',
    target: ScreenTarget(EmployeesListScreen.new),
    codes: [Perm.employeesView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'workers.cutters',
    title: 'القصاصين',
    icon: Icons.content_cut_rounded,
    sectionId: 'workers',
    target: ScreenTarget(CuttersListScreen.new),
    codes: [Perm.cuttersView],
    // defaultOn: true,
  ),
  HomeShortcut(
    id: 'workers.tailors',
    title: 'الخياطين',
    icon: Icons.design_services_rounded,
    sectionId: 'workers',
    target: ScreenTarget(TailorsListScreen.new),
    codes: [Perm.tailorsView],
    // defaultOn: true,
  ),

  HomeShortcut(
    id: 'workers.add_employee',
    title: 'إضافة موظف',
    icon: Icons.person_add_alt_rounded,
    sectionId: 'workers',
    target: ScreenTarget(buildAddEmployeeScreen),
    codes: [Perm.employeesCreate],
  ),
  HomeShortcut(
    id: 'workers.add_cutter',
    title: 'إضافة قصاص',
    icon: Icons.content_cut_rounded,
    sectionId: 'workers',
    target: ScreenTarget(buildAddCutterScreen),
    codes: [Perm.cuttersCreate],
  ),
  HomeShortcut(
    id: 'workers.add_tailor',
    title: 'إضافة خياط',
    icon: Icons.design_services_rounded,
    sectionId: 'workers',
    target: ScreenTarget(buildAddTailorScreen),
    codes: [Perm.tailorsCreate],
  ),

  // ── الحسابات / accounts ──────────────────────────────────
  HomeShortcut(
    id: 'accounts.section',
    title: 'الحسابات',
    icon: Icons.account_balance_rounded,
    sectionId: 'accounts',
    target: SectionTarget('accounts'),
    codes: [Perm.accountsView],
  ),
  HomeShortcut(
    id: 'accounts.tree',
    title: 'دليل الحسابات',
    icon: Icons.account_tree_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(AccountTreeScreen.new),
    codes: [Perm.accountsView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'accounts.analysis',
    title: 'كشف حساب تحليلي مفصل',
    icon: Icons.analytics_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(AccountStatementDetailScreen.new),
    codes: [Perm.accountsStatementDetail],
  ),
  HomeShortcut(
    id: 'accounts.create',
    title: 'إضافة حساب',
    icon: Icons.create_new_folder_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(CreateAccountScreen.new),
    codes: [Perm.accountsCreate],
  ),
  HomeShortcut(
    id: 'accounts.edit',
    title: 'تعديل بيانات حساب',
    icon: Icons.edit_document,
    sectionId: 'accounts',
    target: FlowTarget(openAccountEdit),
    codes: [Perm.accountsUpdate],
  ),
  HomeShortcut(
    id: 'accounts.currencies',
    title: 'العملات وأسعار الصرف',
    icon: Icons.currency_exchange_rounded,
    sectionId: 'accounts',
    target: ScreenTarget(CurrencyScreen.new),
    codes: [Perm.currenciesView],
    defaultOn: true,
  ),

  // ── المخازن / stores ─────────────────────────────────────
  // ثمانية اختصارات + بطاقة القسم: كل واحدة محجوبة بكودها الحقيقي، فمن يملك منح قسم
  // المخازن كاملاً يجدها كلها، ومن يملك رؤية الأرصدة وحده لا يرى أزرار الإنشاء.
  // Eight operations plus the section card; each carries its real grant, so a user with
  // balance-only access never sees a create button.
  HomeShortcut(
    id: 'stores.section',
    title: 'المخازن',
    icon: Icons.inventory_2_rounded,
    sectionId: 'stores',
    target: SectionTarget('stores'),
    codes: [Perm.storesView],
  ),
  HomeShortcut(
    id: 'stores.receiving',
    title: 'أوامر التوريد',
    icon: Icons.call_received_rounded,
    sectionId: 'stores',
    target: ScreenTarget(_buildStoreReceive),
    codes: [Perm.storesReceivingView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'stores.issuing',
    title: 'أوامر الصرف',
    icon: Icons.call_made_rounded,
    sectionId: 'stores',
    target: ScreenTarget(_buildStoreIssue),
    codes: [Perm.storesIssuingView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'stores.transfer',
    title: 'أوامر التحويل',
    icon: Icons.swap_horiz_rounded,
    sectionId: 'stores',
    target: ScreenTarget(_buildStoreTransfer),
    codes: [Perm.storesTransferView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'stores.items',
    title: 'الأصناف',
    icon: Icons.category_outlined,
    sectionId: 'stores',
    target: ScreenTarget(ItemsListScreen.new),
    codes: [Perm.storesItemsView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'stores.catalogs',
    title: 'الوحدات والمجموعات',
    icon: Icons.account_tree_outlined,
    sectionId: 'stores',
    target: ScreenTarget(CatalogsScreen.new),
    codes: [Perm.storesCatalogsView, Perm.storesCatalogsManage],
  ),
  HomeShortcut(
    id: 'stores.balances',
    title: 'أرصدة المخازن',
    icon: Icons.inventory_rounded,
    sectionId: 'stores',
    target: ScreenTarget(StockBalancesScreen.new),
    codes: [Perm.storesReportsView],
  ),
  HomeShortcut(
    id: 'stores.reports',
    title: 'تقارير المخازن',
    icon: Icons.bar_chart_rounded,
    sectionId: 'stores',
    target: ScreenTarget(StoreReportsScreen.new),
    codes: [Perm.storesReportsView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'stores.stocktake',
    title: 'كشف الجرد',
    icon: Icons.fact_check_outlined,
    sectionId: 'stores',
    target: ScreenTarget(StockSheetScreen.new),
    codes: [Perm.storesStocktakeView],
  ),
  HomeShortcut(
    id: 'stores.warehouses',
    title: 'المخازن والأمناء',
    icon: Icons.warehouse_outlined,
    sectionId: 'stores',
    target: ScreenTarget(StoresListScreen.new),
    codes: [Perm.storesView],
  ),

  // ── الإدارة / management ─────────────────────────────────
  HomeShortcut(
    id: 'management.section',
    title: 'الإدارة',
    icon: Icons.admin_panel_settings_rounded,
    sectionId: 'management',
    target: SectionTarget('management'),
    // نفس أكواد قسم «الإدارة» في سجل البوابة: بطاقة الاستفسارات تعيش هناك، وحاملُ
    // `support.view` وحدها يجب أن يصل إليها من الرئيسية أيضاً.
    // The same codes as the portal's management section: the support card lives there, and a
    // holder of support.view alone must reach it from the home grid too.
    codes: [Perm.managementView, Perm.supportView],
  ),
  HomeShortcut(
    id: 'management.users',
    title: 'إدارة المستخدمين',
    icon: Icons.manage_accounts_rounded,
    sectionId: 'management',
    target: ScreenTarget(AdminUsersScreen.new),
    codes: [Perm.usersView],
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'management.add_user',
    title: 'إضافة مستخدم',
    icon: Icons.person_add_alt_rounded,
    sectionId: 'management',
    target: ScreenTarget(AddUserScreen.new),
    codes: [Perm.usersCreate],
  ),
  HomeShortcut(
    id: 'management.edit_user',
    title: 'تعديل مستخدم',
    icon: Icons.edit_rounded,
    sectionId: 'management',
    target: FlowTarget(openUserEdit),
    codes: [Perm.usersUpdate],
  ),
  HomeShortcut(
    id: 'management.grants',
    title: 'منح الصلاحيات',
    icon: Icons.verified_user_rounded,
    sectionId: 'management',
    target: FlowTarget(openUserGrants),
    codes: [Perm.usersPermissionsManage],
  ),
  HomeShortcut(
    id: 'management.sessions',
    title: 'الجلسات النشطة',
    icon: Icons.devices_other_rounded,
    sectionId: 'management',
    target: ScreenTarget(ActiveSessionsScreen.new),
    codes: [Perm.sessionsView],
  ),
  // نسخة الإدارة باسم مستعار: يوجد `SecuritySettingsScreen` ثانٍ في `features/settings`
  // The admin copy, imported with a prefix: a second `SecuritySettingsScreen` lives in settings.
  HomeShortcut(
    id: 'management.security',
    title: 'إعدادات الأمان',
    icon: Icons.shield_rounded,
    sectionId: 'management',
    target: ScreenTarget(admin.SecuritySettingsScreen.new),
    codes: [Perm.settingsView],
  ),
  HomeShortcut(
    id: 'management.catalog',
    title: 'كتالوج الصلاحيات',
    icon: Icons.key_rounded,
    sectionId: 'management',
    target: ScreenTarget(PermissionsCatalogScreen.new),
    codes: [Perm.usersView],
  ),
  HomeShortcut(
    id: 'management.activity',
    title: 'سجل النشاط',
    icon: Icons.fact_check_rounded,
    sectionId: 'management',
    target: FlowTarget(openUserActivity),
    codes: [Perm.usersActivityView],
  ),

  // ── الخدمات والمزودين / services ─────────────────────────
  // بطاقات القسم كلها `defaultOn:false`: تظهر في التخصيص ولا تُحصى ضمن الافتراضية المحروسة
  // Every services card is `defaultOn:false`: it surfaces in customization, not in the guarded default.
  HomeShortcut(
    id: 'services.section',
    title: 'الخدمات والمزودين',
    icon: Icons.category_rounded,
    sectionId: 'services',
    target: SectionTarget('services'),
    // تُطابق `viewCodes` السجل حرفيًا — خمسة أكواد، لا أُنقص ولا أزيد
    // Mirrors the registry viewCodes verbatim — five codes, neither fewer nor more.
    codes: [
      Perm.servicesView,
      Perm.providersView,
      Perm.smsView,
      Perm.whatsappView,
      Perm.jobsView,
    ],
  ),
  HomeShortcut(
    id: 'providers.list',
    title: 'المزودون',
    icon: Icons.local_shipping_rounded,
    sectionId: 'services',
    target: ScreenTarget(ProvidersListScreen.new),
    codes: [Perm.providersView],
  ),
  HomeShortcut(
    id: 'sms.log',
    title: 'سجل الرسائل النصية',
    icon: Icons.sms_rounded,
    sectionId: 'services',
    target: ScreenTarget(SmsLogScreen.new),
    codes: [Perm.smsView],
  ),
  HomeShortcut(
    id: 'whatsapp.log',
    title: 'سجل رسائل واتساب',
    icon: Icons.whatshot_rounded,
    sectionId: 'services',
    target: ScreenTarget(WhatsappLogScreen.new),
    codes: [Perm.whatsappView],
  ),
  HomeShortcut(
    id: 'services.config',
    title: 'إعدادات الخدمات',
    icon: Icons.tune_rounded,
    sectionId: 'services',
    target: ScreenTarget(ServiceConfigScreen.new),
    codes: [Perm.servicesView],
  ),
  HomeShortcut(
    id: 'jobs.manage',
    title: 'إدارة المهام الزمنية',
    icon: Icons.schedule_rounded,
    sectionId: 'services',
    target: ScreenTarget(JobsListScreen.new),
    codes: [Perm.jobsView],
  ),

  // ── الإعدادات / settings ─────────────────────────────────
  // الإعدادات المحلية بلا شرط في السجل، فتبقى كذلك هنا: بطاقة واحدة دائمة لكل مستخدم
  // Local settings are ungated in the registry and stay ungated here — one card for everyone.
  HomeShortcut(
    id: 'settings.section',
    title: 'الإعدادات',
    icon: Icons.settings_rounded,
    sectionId: 'settings',
    target: SectionTarget('settings'),
    defaultOn: true,
  ),
  HomeShortcut(
    id: 'settings.api',
    title: 'إعدادات الاتصال',
    icon: Icons.dns_rounded,
    sectionId: 'settings',
    target: RouteTarget('/api-settings'),
    codes: [Perm.appConfigApiManage],
  ),
  HomeShortcut(
    id: 'settings.biometric',
    title: 'الأمان والبصمة',
    icon: Icons.fingerprint_rounded,
    sectionId: 'settings',
    target: RouteTarget('/security-settings'),
  ),
  HomeShortcut(
    id: 'settings.appconfig',
    title: 'تهيئة التطبيق',
    icon: Icons.palette_rounded,
    sectionId: 'settings',
    target: ScreenTarget(AppConfigScreen.new),
    codes: [Perm.appConfigUpdate],
  ),

  // خط الإنتاج — بطاقة واحدة تفتح نافذة الأقسام الثمانية، وكل محطة تحمل صلاحيتها.
  // The production line — one card opening the eight-station picker, each with its own grant.
  HomeShortcut(
    id: 'production.line',
    title: 'خط الإنتاج',
    icon: Icons.alt_route_rounded,
    sectionId: 'tailoring',
    target: ScreenTarget(ProductionLineLauncherScreen.new),
    codes: Perm.productionViewCodes,
    // defaultOn: true,
  ),

  // ── الرئيسية / home ──────────────────────────────────────
  // مثبّتة: لا تُخفى ولا تُرتّب، فهي مخرج الطوارئ من تخصيص خاطئ
  // Pinned: never hidden nor reordered — the way out of a bad layout.
  HomeShortcut(
    id: 'home.customize',
    title: 'تخصيص الاختصارات',
    icon: Icons.dashboard_customize_rounded,
    sectionId: 'home',
    target: ScreenTarget(HomeCustomizeScreen.new),
    // `pinned` وحدها تكفي: البطاقة ظاهرة دائمًا، و`defaultOn` هنا كانت ستُحصى مرتين
    // `pinned` alone is enough: the card is always visible, and `defaultOn` would double-count it.
    pinned: true,
  ),
];

/// الاختصارات التي تُعرض لمستخدمٍ بمنح معيّنة، بترتيب الكتالوج
/// The shortcuts shown to a user holding these grants, in catalog order.
///
/// الفلترة هنا لا في الكتالوج: الكتالوج ثابت، والمنح تتغيّر أثناء الجلسة. ولا تُخزَّن النتيجة
/// أبدًا — تخزين «ما رآه المستخدم» يقدُم فيصير خطأً بعد أول سحب صلاحية.
/// Filtering happens here, not in the catalog: the catalog is static while grants move mid-session.
/// The result is never persisted — a stored "what the user saw" ages into a wrong answer.
List<HomeShortcut> allowedHomeShortcuts({
  required Set<String> granted,
  required bool isAdmin,
}) {
  return [
    for (final shortcut in homeShortcutCatalog)
      // البطاقة بلا أكواد ممنوحة للجميع، و`canAnyCode` يعيد false على قائمة فارغة
      // An ungated card is granted to everyone, and `canAnyCode` answers false on an empty list.
      if (shortcut.ungated ||
          canAnyCode(granted: granted, isAdmin: isAdmin, codes: shortcut.codes))
        shortcut,
  ];
}

// ── بنّاءات أوامر المخازن الثلاثة ─────────────────────────────
// الشاشة واحدة وتأخذ النوع معاملاً، و`ScreenTarget` يطلب مرجع دالة بلا معاملات
// والحفاظ على `const` للكتالوج. هذه المراجع الثلاثة هي الجسر الوحيد.
// The screen is one widget taking the kind as a parameter while ScreenTarget requires a
// zero-argument function reference (and the catalog must stay const). These three
// references are the only bridge.
Widget _buildStoreReceive() =>
    const OrdersListScreen(kind: StoreOrderKind.receive);

Widget _buildStoreIssue() => const OrdersListScreen(kind: StoreOrderKind.issue);

Widget _buildStoreTransfer() =>
    const OrdersListScreen(kind: StoreOrderKind.transfer);

// ── بوابات الإدخال الثلاثة لقسم القيود والسندات ───────────────────
// `FlowTarget` يطلب `Future<void> Function(BuildContext)` بينما دوال الفتح تعيد `bool?`
// (هل حُفظ المستند) — هذه الأغلفة تُسقط النتيجة وتُبقي الكتالوج `const`.
// The three entry gates of the finance section: `FlowTarget` wants a `Future<void>` callback while
// the openers answer whether the document was saved — these wrappers drop that answer and keep
// the catalog `const`.
Future<void> _openNewTempEntry(BuildContext context) async {
  await openEntryForm(context, EntryFormMode.temp);
}

Future<void> _openNewReceipt(BuildContext context) async {
  await openVoucherForm(context, VoucherDirection.receipt);
}

Future<void> _openNewPayment(BuildContext context) async {
  await openVoucherForm(context, VoucherDirection.payment);
}


Widget _buildWorkerWithdrawalCreateScreen() => const WorkerWithdrawalHostScreen();
