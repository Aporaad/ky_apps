/// أكواد الصلاحيات المعتمدة — نسخة طبق الأصل من كتالوج الخادم
/// Canonical permission codes — an exact mirror of the server catalog.
///
/// المصدر الحقيقي هو `kyApp_API/app/Support/PermissionCatalog.php` (147 كوداً في 25 قسماً)،
/// وهذه النسخة تُستخدم في الواجهة لتفادي استعلام الشبكة لكل قرار حجب. أي كود يُضاف في الخادم
/// يجب أن يُضاف هنا في نفس الطلب، وإلا ظهر عنصر في الواجهة لا يمرّ على الخادم أو العكس.
/// The server catalog is the source of truth; this mirror exists so gating decisions never need
/// a network round-trip. Add a code here in the same change that adds it server-side.
///
/// نمط الكود `القسم.الفعل`، وبما أن الحجب اتبعاً للهوية فالرفض افتراضي: لا كود ⇒ لا وصول.
/// Code pattern is `module.action`, and access is denied by default: no code means no access.
class Perm {
  Perm._();

  // ── الرئيسية / dashboard ─────────────────────────────────
  static const String dashboardWildcard = 'dashboard.*';
  static const String dashboardView = 'dashboard.view';

  // ── المبيعات / sales ─────────────────────────────────────
  static const String salesWildcard = 'sales.*';
  static const String salesView = 'sales.view';
  static const String salesCreate = 'sales.create';
  static const String salesUpdate = 'sales.update';
  static const String salesDelete = 'sales.delete';
  static const String salesPrint = 'sales.print';
  static const String salesExport = 'sales.export';
  // مردودات المبيعات عمليات مستقلة داخل القسم — رؤية الفواتير ليست رؤية المردودات.
  // Sales returns are their own operation inside the module.
  static const String salesReturnsView = 'sales.returns_view';
  static const String salesReturnsCreate = 'sales.returns_create';
  static const String salesReturnsUpdate = 'sales.returns_update';
  static const String salesReturnsDelete = 'sales.returns_delete';
  static const String salesReturnsPrint = 'sales.returns_print';
  static const String salesReturnsExport = 'sales.returns_export';
  // تقارير المبيعات لوحة إحصائية مستقلة: عرضها وطباعتها وتصديرها ثلاثة منح.
  // Sales reports are their own dashboard — view/print/export are three grants.
  static const String salesReportsView = 'sales.reports_view';
  static const String salesReportsPrint = 'sales.reports_print';
  static const String salesReportsExport = 'sales.reports_export';

  // ── المشتريات / purchases ────────────────────────────────
  // مرآة المبيعات بثلاث عمليات مستقلة: الفواتير والمردودات والموردون، وفوقها التقارير.
  // The sales mirror with three independent operations plus reports.
  static const String purchasesWildcard = 'purchases.*';
  static const String purchasesView = 'purchases.view';
  static const String purchasesCreate = 'purchases.create';
  static const String purchasesUpdate = 'purchases.update';
  static const String purchasesDelete = 'purchases.delete';
  static const String purchasesPrint = 'purchases.print';
  static const String purchasesExport = 'purchases.export';
  static const String purchasesReturnsView = 'purchases.returns_view';
  static const String purchasesReturnsCreate = 'purchases.returns_create';
  static const String purchasesReturnsUpdate = 'purchases.returns_update';
  static const String purchasesReturnsDelete = 'purchases.returns_delete';
  static const String purchasesReturnsPrint = 'purchases.returns_print';
  static const String purchasesReturnsExport = 'purchases.returns_export';
  static const String purchasesReportsView = 'purchases.reports_view';
  static const String purchasesReportsPrint = 'purchases.reports_print';
  static const String purchasesReportsExport = 'purchases.reports_export';
  static const String purchasesSuppliersView = 'purchases.suppliers_view';
  static const String purchasesSuppliersCreate = 'purchases.suppliers_create';
  static const String purchasesSuppliersUpdate = 'purchases.suppliers_update';
  static const String purchasesSuppliersDelete = 'purchases.suppliers_delete';
  static const String purchasesSuppliersPrint = 'purchases.suppliers_print';
  static const String purchasesSuppliersExport = 'purchases.suppliers_export';
  static const String purchasesSuppliersStatement = 'purchases.suppliers_statement';

  // ── كروت التفصيل / tailoring ─────────────────────────────
  static const String tailoringWildcard = 'tailoring.*';
  static const String tailoringView = 'tailoring.view';
  static const String tailoringCreate = 'tailoring.create';
  static const String tailoringUpdate = 'tailoring.update';
  static const String tailoringDelete = 'tailoring.delete';
  static const String tailoringPrint = 'tailoring.print';
  static const String tailoringDeliver = 'tailoring.deliver';
  // خانات المال في الكرت صلاحية مستقلة: رؤية الفاتورة لا تعني رؤية ما دُفع فيها. الخادم يعيد
  // المبالغ `null` عند غيابها، فالحجب على الخادم لا في الواجهة وحدها.
  // Money fields are their own grant: the server nulls the amounts when it is missing.
  static const String tailoringPaymentsView = 'tailoring.payments_view';
  static const String tailoringExport = 'tailoring.export';
  static const String tailoringProgress = 'tailoring.progress';
  // حسابات الصناديق النقدية في قوائم اختيار الحسابات المالية لا تظهر إلا لهذه الصلاحية
  // — إلا صندوق المستخدم المرتبط بالفاتورة نفسه فهو يظهر تلقائياً بلا صلاحية.
  // Cash boxes in the financial-account pickers show only with this grant — except the
  // user's own box linked to the bill, which shows automatically.
  static const String tailoringCashBoxesView = 'tailoring.cash_boxes_view';
  // اختيار «عميل معروف» في فاتورة التفصيل — منح مستقل عن إنشاء الفاتورة.
  // Selecting «known customer» on a tailoring invoice — separate from bill creation.
  static const String tailoringKnownCustomer = 'tailoring.known_customer';
  // طباعة فاتورة الكاشير (80/58 مم) يدوياً في شاشات التفصيل.
  // Manually print cashier receipts (80/58 mm) from tailoring screens.
  static const String tailoringCashierPrint = 'tailoring.cashier_print';
  // حقول العربون في إنشاء/تعديل فاتورة التفصيل (العربون، المتبقي، حساب دائن، حساب
  // العربون) لا تظهر إلا لهذه الصلاحية — والحجب الحقيقي على الخادم: بلاها تُرفض
  // أي قيمة عربون جديدة (قرار المستخدم 2026-12-21).
  // The deposit fields of the tailoring invoice create/edit form (deposit, remaining,
  // credit account, deposit account) show only with this grant — the real block is
  // server-side: any new deposit value is rejected without it (user decision 2026-12-21).
  static const String tailoringDepositManage = 'tailoring.deposit_manage';

  // ── خط الإنتاج / production line ─────────────────────────
  // ثماني محطات داخل التفصيل، لكل محطة عرضها وعمليتها. الأكواد ASCII حصراً.
  // Eight stations inside tailoring, each with its own view and action. ASCII codes only.
  static const String prodApprovalWildcard = 'prod_approval.*';
  static const String prodApprovalView = 'prod_approval.view';
  static const String prodApprovalApprove = 'prod_approval.approve';
  static const String prodApprovalUnapprove = 'prod_approval.unapprove';
  static const String prodApprovalPrint = 'prod_approval.print';
  static const String prodApprovalExport = 'prod_approval.export';

  static const String prodToCutWildcard = 'prod_to_cut.*';
  static const String prodToCutView = 'prod_to_cut.view';
  static const String prodToCutDeliver = 'prod_to_cut.deliver';
  static const String prodToCutUndo = 'prod_to_cut.undo';
  static const String prodToCutPrint = 'prod_to_cut.print';
  static const String prodToCutExport = 'prod_to_cut.export';

  static const String prodFromCutWildcard = 'prod_from_cut.*';
  static const String prodFromCutView = 'prod_from_cut.view';
  static const String prodFromCutReceive = 'prod_from_cut.receive';
  static const String prodFromCutUndo = 'prod_from_cut.undo';
  static const String prodFromCutPrint = 'prod_from_cut.print';
  static const String prodFromCutExport = 'prod_from_cut.export';

  static const String prodCutTransferWildcard = 'prod_cut_transfer.*';
  static const String prodCutTransferView = 'prod_cut_transfer.view';
  static const String prodCutTransferTransfer = 'prod_cut_transfer.transfer';
  static const String prodCutTransferPrint = 'prod_cut_transfer.print';

  static const String prodToTailorWildcard = 'prod_to_tailor.*';
  static const String prodToTailorView = 'prod_to_tailor.view';
  static const String prodToTailorDeliver = 'prod_to_tailor.deliver';
  static const String prodToTailorUndo = 'prod_to_tailor.undo';
  static const String prodToTailorPrint = 'prod_to_tailor.print';
  static const String prodToTailorExport = 'prod_to_tailor.export';

  static const String prodFromTailorWildcard = 'prod_from_tailor.*';
  static const String prodFromTailorView = 'prod_from_tailor.view';
  static const String prodFromTailorReceive = 'prod_from_tailor.receive';
  static const String prodFromTailorUndo = 'prod_from_tailor.undo';
  static const String prodFromTailorPrint = 'prod_from_tailor.print';
  static const String prodFromTailorExport = 'prod_from_tailor.export';

  static const String prodTailorTransferWildcard = 'prod_tailor_transfer.*';
  static const String prodTailorTransferView = 'prod_tailor_transfer.view';
  static const String prodTailorTransferTransfer = 'prod_tailor_transfer.transfer';
  static const String prodTailorTransferPrint = 'prod_tailor_transfer.print';

  static const String prodReadyWildcard = 'prod_ready.*';
  static const String prodReadyView = 'prod_ready.view';
  static const String prodReadyFinish = 'prod_ready.finish';
  static const String prodReadyUndo = 'prod_ready.undo';
  static const String prodReadyPrint = 'prod_ready.print';
  static const String prodReadyExport = 'prod_ready.export';

  /// أكواد عرض محطات خط الإنتاج — يكفي واحد لظهور البطاقة/النافذة
  /// The production-station view codes — any one of them opens the card and the picker.
  static const List<String> productionViewCodes = [
    prodApprovalView,
    prodToCutView,
    prodFromCutView,
    prodCutTransferView,
    prodToTailorView,
    prodFromTailorView,
    prodTailorTransferView,
    prodReadyView,
  ];

  // ── العملاء / customers ──────────────────────────────────
  static const String customersWildcard = 'customers.*';
  static const String customersView = 'customers.view';
  static const String customersCreate = 'customers.create';
  static const String customersUpdate = 'customers.update';
  static const String customersDelete = 'customers.delete';
  static const String customersStatement = 'customers.statement';
  static const String customersPrint = 'customers.print';
  static const String customersExport = 'customers.export';
  static const String customersEditLimit = 'customers.edit_limit';
  // مقاسات العملاء عملية مستقلة داخل القسم: رؤية سجل العميل ليست رؤية أرشيف مقاساته،
  // وطباعة الأرشيف وتصديره منحان صريحان. الخادم يحجب المسارات الثلاثة بهذه الأكواد.
  // Customer measurements are their own operation: the record is not the archive, and
  // printing/exporting the archive are two explicit grants.
  static const String customersMeasurementsView = 'customers.measurements_view';
  static const String customersMeasurementsPrint = 'customers.measurements_print';
  static const String customersMeasurementsExport = 'customers.measurements_export';

  // ── الموظفين / employees ─────────────────────────────────
  static const String employeesWildcard = 'employees.*';
  static const String employeesView = 'employees.view';
  static const String employeesCreate = 'employees.create';
  static const String employeesUpdate = 'employees.update';
  static const String employeesDelete = 'employees.delete';
  static const String employeesToggle = 'employees.toggle';
  // كشف مالي وكشف عمل صارت صلاحيتين مستقلّتين لكل سجل عامل، بدل `statement` العام.
  // Financial and work statements are now two independent grants per worker registry.
  static const String employeesStatementFinancial = 'employees.statement_financial';
  static const String employeesStatementWork = 'employees.statement_work';

  // ── القصاصين / cutters ───────────────────────────────────
  static const String cuttersWildcard = 'cutters.*';
  static const String cuttersView = 'cutters.view';
  static const String cuttersCreate = 'cutters.create';
  static const String cuttersUpdate = 'cutters.update';
  static const String cuttersDelete = 'cutters.delete';
  static const String cuttersToggle = 'cutters.toggle';
  static const String cuttersStatementFinancial = 'cutters.statement_financial';
  static const String cuttersStatementWork = 'cutters.statement_work';
  // تقرير عمل مجموعة القصاصين صلاحية مستقلة: رؤية أرشيف الكل لا تعني رؤية سجل فرد.
  // Group work report is its own grant: seeing the pooled archive is not seeing one worker.
  static const String cuttersGroupWorkReport = 'cutters.group_work_report';
  static const String cuttersPricingView = 'cutters.pricing_view';
  static const String cuttersPricingCreate = 'cutters.pricing_create';
  static const String cuttersPricingUpdate = 'cutters.pricing_update';
  static const String cuttersPricingDelete = 'cutters.pricing_delete';

  // ── الخياطين / tailors ───────────────────────────────────
  static const String tailorsWildcard = 'tailors.*';
  static const String tailorsView = 'tailors.view';
  static const String tailorsCreate = 'tailors.create';
  static const String tailorsUpdate = 'tailors.update';
  static const String tailorsDelete = 'tailors.delete';
  static const String tailorsToggle = 'tailors.toggle';
  static const String tailorsStatementFinancial = 'tailors.statement_financial';
  static const String tailorsStatementWork = 'tailors.statement_work';
  static const String tailorsGroupWorkReport = 'tailors.group_work_report';
  static const String tailorsPricingView = 'tailors.pricing_view';
  static const String tailorsPricingCreate = 'tailors.pricing_create';
  static const String tailorsPricingUpdate = 'tailors.pricing_update';
  static const String tailorsPricingDelete = 'tailors.pricing_delete';

  // ── الحسابات / accounts ──────────────────────────────────
  static const String accountsWildcard = 'accounts.*';
  static const String accountsView = 'accounts.view';
  static const String accountsCreate = 'accounts.create';
  static const String accountsUpdate = 'accounts.update';
  static const String accountsDelete = 'accounts.delete';
  static const String accountsStructureManage = 'accounts.structure_manage';
  // كل كشف مالي له كود مستقل بدل `accounts.statement` العام: المالي، ومجموعة الحسابات
  // الجزئية (ميزان المراجعة)، والتحليلي المفصّل.
  // Each financial statement carries its own code instead of one broad grant.
  static const String accountsStatementFinancial = 'accounts.statement_financial';
  static const String accountsStatementGroup = 'accounts.statement_group';
  static const String accountsStatementDetail = 'accounts.statement_detail';
  static const String accountsPrint = 'accounts.print';
  static const String accountsExport = 'accounts.export';

  // ── العملات / currencies ─────────────────────────────────
  static const String currenciesWildcard = 'currencies.*';
  static const String currenciesView = 'currencies.view';
  static const String currenciesCreate = 'currencies.create';
  static const String currenciesUpdate = 'currencies.update';
  static const String currenciesDelete = 'currencies.delete';
  static const String currenciesPricesView = 'currencies.prices_view';
  static const String currenciesPricesManage = 'currencies.prices_manage';

  // ── القيود المرحلة / journal ────────────────────────────
  /// القيد المرحل والمؤقت وحدتان منفصلتان عمداً: الترحيل منح صريح في `journal_temp.post`.
  /// Posted and temporary entries are separate modules; posting is the explicit `journal_temp.post`.
  static const String journalWildcard = 'journal.*';
  static const String journalView = 'journal.view';
  static const String journalCreate = 'journal.create';
  static const String journalUpdate = 'journal.update';
  static const String journalDelete = 'journal.delete';
  static const String journalClosingCreate = 'journal.closing_create';
  static const String journalPrint = 'journal.print';
  static const String journalExport = 'journal.export';

  // ── القيود المؤقتة / journal_temp ─────────────────────
  static const String journalTempWildcard = 'journal_temp.*';
  static const String journalTempView = 'journal_temp.view';
  static const String journalTempCreate = 'journal_temp.create';
  static const String journalTempUpdate = 'journal_temp.update';
  static const String journalTempDelete = 'journal_temp.delete';
  static const String journalTempPost = 'journal_temp.post';
  static const String journalTempPrint = 'journal_temp.print';
  static const String journalTempExport = 'journal_temp.export';

  // ── سندات القبض / receipts ─────────────────────────
  static const String receiptsWildcard = 'receipts.*';
  static const String receiptsView = 'receipts.view';
  static const String receiptsCreate = 'receipts.create';
  static const String receiptsUpdate = 'receipts.update';
  static const String receiptsDelete = 'receipts.delete';
  static const String receiptsPrint = 'receipts.print';
  static const String receiptsExport = 'receipts.export';

  // ── سندات الصرف / payments ─────────────────────────
  static const String paymentsWildcard = 'payments.*';
  static const String paymentsView = 'payments.view';
  static const String paymentsCreate = 'payments.create';
  static const String paymentsUpdate = 'payments.update';
  static const String paymentsDelete = 'payments.delete';
  static const String paymentsPrint = 'payments.print';
  static const String paymentsExport = 'payments.export';

  // مسحوبات العاملين / Worker withdrawals
  static const String workerWithdrawalsView = 'worker_withdrawals.view';
  static const String workerWithdrawalsCreate = 'worker_withdrawals.create';
  static const String workerWithdrawalsUpdate = 'worker_withdrawals.update';
  static const String workerWithdrawalsDelete = 'worker_withdrawals.delete';
  static const String workerWithdrawalsPrint = 'worker_withdrawals.print';
  static const String workerWithdrawalsExport = 'worker_withdrawals.export';

  // ── البحث عن عملية مالية / fin_search ──────────────
  static const String finSearchWildcard = 'fin_search.*';
  static const String finSearchView = 'fin_search.view';

  // ── احتساب الأجور / wages ───────────────────────────
  static const String wagesWildcard = 'wages.*';
  static const String wagesView = 'wages.view';
  static const String wagesCalculate = 'wages.calculate';

  // ── الفواتير / invoices ──────────────────────────────────
  static const String invoicesWildcard = 'invoices.*';
  static const String invoicesView = 'invoices.view';
  static const String invoicesPrint = 'invoices.print';
  static const String invoicesExport = 'invoices.export';

  // ── المخازن / stores ─────────────────────────────────────
  static const String storesWildcard = 'stores.*';
  static const String storesView = 'stores.view';
  static const String storesCreate = 'stores.create';
  static const String storesUpdate = 'stores.update';
  static const String storesDelete = 'stores.delete';
  // أمين المخزن سجل مستقل عن المخزن: رؤيته وإدارته منحان منفصلان
  // A store keeper is its own registry: viewing and managing are separate grants.
  static const String storesKeepersView = 'stores.keepers_view';
  static const String storesKeepersManage = 'stores.keepers_manage';
  // أوامر التوريد — كل فعل منح مستقل
  static const String storesReceivingView = 'stores.receiving_view';
  static const String storesReceivingCreate = 'stores.receiving_create';
  static const String storesReceivingUpdate = 'stores.receiving_update';
  static const String storesReceivingDelete = 'stores.receiving_delete';
  // أوامر الصرف
  static const String storesIssuingView = 'stores.issuing_view';
  static const String storesIssuingCreate = 'stores.issuing_create';
  static const String storesIssuingUpdate = 'stores.issuing_update';
  static const String storesIssuingDelete = 'stores.issuing_delete';
  // أوامر التحويل المخزني
  static const String storesTransferView = 'stores.transfer_view';
  static const String storesTransferCreate = 'stores.transfer_create';
  static const String storesTransferUpdate = 'stores.transfer_update';
  static const String storesTransferDelete = 'stores.transfer_delete';
  // الأصناف: رؤية الصنف لا تعني تعديله، وحذفه ليس تعطيله
  static const String storesItemsView = 'stores.items_view';
  static const String storesItemsCreate = 'stores.items_create';
  static const String storesItemsUpdate = 'stores.items_update';
  static const String storesItemsDelete = 'stores.items_delete';
  // المرجعيات: المجموعات والوحدات والفئات
  static const String storesCatalogsView = 'stores.catalogs_view';
  static const String storesCatalogsManage = 'stores.catalogs_manage';
  // التقارير والأرصدة
  static const String storesReportsView = 'stores.reports_view';
  static const String storesReportsPrint = 'stores.reports_print';
  static const String storesReportsExport = 'stores.reports_export';
  /// الجرد كشف عدّ حي بلا حفظ — عرضه وطباعته وتصديره ثلاثة منح
  /// The stocktake is a live counting sheet — view, print and export are three grants.
  static const String storesStocktakeView = 'stores.stocktake_view';
  static const String storesStocktakePrint = 'stores.stocktake_print';
  static const String storesStocktakeExport = 'stores.stocktake_export';

  // ── التقارير / reports ───────────────────────────────────
  static const String reportsWildcard = 'reports.*';
  static const String reportsView = 'reports.view';
  static const String reportsExport = 'reports.export';

  // ── الإدارة / management ─────────────────────────────────
  static const String managementWildcard = 'management.*';
  static const String managementView = 'management.view';

  // ── إدارة المستخدمين / users ─────────────────────────────
  static const String usersWildcard = 'users.*';
  static const String usersView = 'users.view';
  static const String usersCreate = 'users.create';
  static const String usersUpdate = 'users.update';
  static const String usersDelete = 'users.delete';
  static const String usersToggle = 'users.toggle';
  static const String usersPermissionsManage = 'users.permissions_manage';
  static const String usersActivityView = 'users.activity_view';
  static const String usersAdminFlagManage = 'users.admin_flag_manage';

  // ── الجلسات النشطة / sessions ────────────────────────────
  static const String sessionsWildcard = 'sessions.*';
  static const String sessionsView = 'sessions.view';
  static const String sessionsTerminate = 'sessions.terminate';

  // ── إعدادات الأمان / settings ────────────────────────────
  static const String settingsWildcard = 'settings.*';
  static const String settingsView = 'settings.view';
  static const String settingsUpdate = 'settings.update';
  static const String settingsSecurityManage = 'settings.security_manage';

  // ── إعدادات التطبيق / app_config ─────────────────────────
  /// هوية الشركة والمظهر وإعدادات اتصال API
  /// Company identity, theming, and API connection settings.
  static const String appConfigWildcard = 'app_config.*';
  static const String appConfigView = 'app_config.view';
  static const String appConfigUpdate = 'app_config.update';
  static const String appConfigApiManage = 'app_config.api_manage';
  // إعدادات الفواتير والطباعة (الطابعة الافتراضية محلية على الجهاز)
  // Invoice & print settings (the default printer is device-local).
  static const String appConfigPrintSettingsView =
      'app_config.print_settings_view';
  static const String appConfigPrintSettingsUpdate =
      'app_config.print_settings_update';

  // ── الخدمات والمزودون / services ─────────────────────────
  static const String servicesWildcard = 'services.*';
  static const String servicesView = 'services.view';
  static const String servicesUpdate = 'services.update';
  static const String servicesSettingsManage = 'services.settings_manage';

  // ── إدارة المزودين / providers ───────────────────────────
  static const String providersWildcard = 'providers.*';
  static const String providersView = 'providers.view';
  static const String providersCreate = 'providers.create';
  static const String providersUpdate = 'providers.update';
  static const String providersDelete = 'providers.delete';
  static const String providersToggle = 'providers.toggle';
  static const String providersSubscriptionsManage = 'providers.subscriptions_manage';
  static const String providersRevealCredentials = 'providers.reveal_credentials';

  // ── خدمة الرسائل النصية / sms ────────────────────────────
  static const String smsWildcard = 'sms.*';
  static const String smsView = 'sms.view';
  static const String smsCreate = 'sms.create';
  static const String smsUpdate = 'sms.update';
  static const String smsDelete = 'sms.delete';
  static const String smsToggle = 'sms.toggle';

  // ── خدمة رسائل واتساب / whatsapp ─────────────────────────
  static const String whatsappWildcard = 'whatsapp.*';
  static const String whatsappView = 'whatsapp.view';
  static const String whatsappCreate = 'whatsapp.create';
  static const String whatsappUpdate = 'whatsapp.update';
  static const String whatsappDelete = 'whatsapp.delete';
  static const String whatsappToggle = 'whatsapp.toggle';

  // ── إدارة المهام الزمنية / jobs ──────────────────────────
  static const String jobsWildcard = 'jobs.*';
  static const String jobsView = 'jobs.view';
  static const String jobsCreate = 'jobs.create';
  static const String jobsUpdate = 'jobs.update';
  static const String jobsDelete = 'jobs.delete';
  static const String jobsToggle = 'jobs.toggle';

  // ── الدعم والاستفسارات / support ─────────────────────────
  /// الإرسال من العميل خدمة ذاتية بلا صلاحية (ويعمل قبل الدخول)، فلا يوجد `support.create`
  /// Submitting is a self-service from the client with no grant (and works before login), so
  /// there is no `support.create`.
  static const String supportWildcard = 'support.*';
  static const String supportView = 'support.view';
  static const String supportUpdate = 'support.update';

  // ── الإشعارات / notifications ────────────────────────────
  static const String notificationsWildcard = 'notifications.*';
  static const String notificationsView = 'notifications.view';
  static const String notificationsCreate = 'notifications.create';
  static const String notificationsUpdate = 'notifications.update';
  static const String notificationsDelete = 'notifications.delete';
  static const String notificationsToggle = 'notifications.toggle';
  static const String notificationsSettingsManage =
      'notifications.settings_manage';

  // ── الكشوفات الشخصية / my_statement ─────────────────────
  /// كشف مالي وكشف عمل خاصان بالموظف الحالي — لا يتطلبان اختيار حساب
  /// Personal statements scoped to the logged-in employee — no account picker needed.
  static const String myStatementWildcard = 'my_statement.*';
  static const String myStatementView = 'my_statement.view';
  static const String myStatementFinancial = 'my_statement.financial';
  static const String myStatementWork = 'my_statement.work';

  // ── النظام / system ──────────────────────────────────────
  /// منح شامل: من يملك `system.*` يملك كل شيء (نفس قاعدة `PermissionResolver::can`)
  /// The all-encompassing grant: `system.*` covers every code (same rule as the server resolver).
  static const String systemWildcard = 'system.*';
}

/// كل الأكواد بترتيب الكتالوج — تُستخدم لاختبار التطابق مع الخادم
/// Every code in catalog order — used by the client/server parity test.
const List<String> allPermissionCodes = [
  Perm.dashboardWildcard,
  Perm.dashboardView,
  Perm.salesWildcard,
  Perm.salesView,
  Perm.salesCreate,
  Perm.salesUpdate,
  Perm.salesDelete,
  Perm.salesPrint,
  Perm.salesExport,
  Perm.salesReturnsView,
  Perm.salesReturnsCreate,
  Perm.salesReturnsUpdate,
  Perm.salesReturnsDelete,
  Perm.salesReturnsPrint,
  Perm.salesReturnsExport,
  Perm.salesReportsView,
  Perm.salesReportsPrint,
  Perm.salesReportsExport,
  Perm.purchasesWildcard,
  Perm.purchasesView,
  Perm.purchasesCreate,
  Perm.purchasesUpdate,
  Perm.purchasesDelete,
  Perm.purchasesPrint,
  Perm.purchasesExport,
  Perm.purchasesReturnsView,
  Perm.purchasesReturnsCreate,
  Perm.purchasesReturnsUpdate,
  Perm.purchasesReturnsDelete,
  Perm.purchasesReturnsPrint,
  Perm.purchasesReturnsExport,
  Perm.purchasesReportsView,
  Perm.purchasesReportsPrint,
  Perm.purchasesReportsExport,
  Perm.purchasesSuppliersView,
  Perm.purchasesSuppliersCreate,
  Perm.purchasesSuppliersUpdate,
  Perm.purchasesSuppliersDelete,
  Perm.purchasesSuppliersPrint,
  Perm.purchasesSuppliersExport,
  Perm.purchasesSuppliersStatement,
  Perm.tailoringWildcard,
  Perm.tailoringView,
  Perm.tailoringCreate,
  Perm.tailoringUpdate,
  Perm.tailoringDelete,
  Perm.tailoringPrint,
  Perm.tailoringDeliver,
  Perm.tailoringPaymentsView,
  Perm.tailoringExport,
  Perm.tailoringProgress,
  Perm.tailoringCashBoxesView,
  Perm.tailoringKnownCustomer,
  Perm.tailoringCashierPrint,
  Perm.tailoringDepositManage,
  Perm.prodApprovalWildcard,
  Perm.prodApprovalView,
  Perm.prodApprovalApprove,
  Perm.prodApprovalUnapprove,
  Perm.prodApprovalPrint,
  Perm.prodApprovalExport,
  Perm.prodToCutWildcard,
  Perm.prodToCutView,
  Perm.prodToCutDeliver,
  Perm.prodToCutUndo,
  Perm.prodToCutPrint,
  Perm.prodToCutExport,
  Perm.prodFromCutWildcard,
  Perm.prodFromCutView,
  Perm.prodFromCutReceive,
  Perm.prodFromCutUndo,
  Perm.prodFromCutPrint,
  Perm.prodFromCutExport,
  Perm.prodCutTransferWildcard,
  Perm.prodCutTransferView,
  Perm.prodCutTransferTransfer,
  Perm.prodCutTransferPrint,
  Perm.prodToTailorWildcard,
  Perm.prodToTailorView,
  Perm.prodToTailorDeliver,
  Perm.prodToTailorUndo,
  Perm.prodToTailorPrint,
  Perm.prodToTailorExport,
  Perm.prodFromTailorWildcard,
  Perm.prodFromTailorView,
  Perm.prodFromTailorReceive,
  Perm.prodFromTailorUndo,
  Perm.prodFromTailorPrint,
  Perm.prodFromTailorExport,
  Perm.prodTailorTransferWildcard,
  Perm.prodTailorTransferView,
  Perm.prodTailorTransferTransfer,
  Perm.prodTailorTransferPrint,
  Perm.prodReadyWildcard,
  Perm.prodReadyView,
  Perm.prodReadyFinish,
  Perm.prodReadyUndo,
  Perm.prodReadyPrint,
  Perm.prodReadyExport,
  Perm.customersWildcard,
  Perm.customersView,
  Perm.customersCreate,
  Perm.customersUpdate,
  Perm.customersDelete,
  Perm.customersStatement,
  Perm.customersPrint,
  Perm.customersExport,
  Perm.customersEditLimit,
  Perm.customersMeasurementsView,
  Perm.customersMeasurementsPrint,
  Perm.customersMeasurementsExport,
  Perm.employeesWildcard,
  Perm.employeesView,
  Perm.employeesCreate,
  Perm.employeesUpdate,
  Perm.employeesDelete,
  Perm.employeesToggle,
  Perm.employeesStatementFinancial,
  Perm.employeesStatementWork,
  Perm.cuttersWildcard,
  Perm.cuttersView,
  Perm.cuttersCreate,
  Perm.cuttersUpdate,
  Perm.cuttersDelete,
  Perm.cuttersToggle,
  Perm.cuttersStatementFinancial,
  Perm.cuttersStatementWork,
  Perm.cuttersGroupWorkReport,
  Perm.cuttersPricingView,
  Perm.cuttersPricingCreate,
  Perm.cuttersPricingUpdate,
  Perm.cuttersPricingDelete,
  Perm.tailorsWildcard,
  Perm.tailorsView,
  Perm.tailorsCreate,
  Perm.tailorsUpdate,
  Perm.tailorsDelete,
  Perm.tailorsToggle,
  Perm.tailorsStatementFinancial,
  Perm.tailorsStatementWork,
  Perm.tailorsGroupWorkReport,
  Perm.tailorsPricingView,
  Perm.tailorsPricingCreate,
  Perm.tailorsPricingUpdate,
  Perm.tailorsPricingDelete,
  Perm.accountsWildcard,
  Perm.accountsView,
  Perm.accountsCreate,
  Perm.accountsUpdate,
  Perm.accountsDelete,
  Perm.accountsStructureManage,
  Perm.accountsStatementFinancial,
  Perm.accountsStatementGroup,
  Perm.accountsStatementDetail,
  Perm.accountsPrint,
  Perm.accountsExport,
  Perm.currenciesWildcard,
  Perm.currenciesView,
  Perm.currenciesCreate,
  Perm.currenciesUpdate,
  Perm.currenciesDelete,
  Perm.currenciesPricesView,
  Perm.currenciesPricesManage,
  Perm.journalWildcard,
  Perm.journalView,
  Perm.journalCreate,
  Perm.journalUpdate,
  Perm.journalDelete,
  Perm.journalClosingCreate,
  Perm.journalPrint,
  Perm.journalExport,
  Perm.journalTempWildcard,
  Perm.journalTempView,
  Perm.journalTempCreate,
  Perm.journalTempUpdate,
  Perm.journalTempDelete,
  Perm.journalTempPost,
  Perm.journalTempPrint,
  Perm.journalTempExport,
  Perm.receiptsWildcard,
  Perm.receiptsView,
  Perm.receiptsCreate,
  Perm.receiptsUpdate,
  Perm.receiptsDelete,
  Perm.receiptsPrint,
  Perm.receiptsExport,
  Perm.paymentsWildcard,
  Perm.paymentsView,
  Perm.paymentsCreate,
  Perm.paymentsUpdate,
  Perm.paymentsDelete,
  Perm.paymentsPrint,
  Perm.paymentsExport,
  Perm.finSearchWildcard,
  Perm.finSearchView,
  Perm.wagesWildcard,
  Perm.wagesView,
  Perm.wagesCalculate,
  Perm.invoicesWildcard,
  Perm.invoicesView,
  Perm.invoicesPrint,
  Perm.invoicesExport,
  Perm.storesWildcard,
  Perm.storesView,
  Perm.storesCreate,
  Perm.storesUpdate,
  Perm.storesDelete,
  Perm.storesKeepersView,
  Perm.storesKeepersManage,
  Perm.storesReceivingView,
  Perm.storesReceivingCreate,
  Perm.storesReceivingUpdate,
  Perm.storesReceivingDelete,
  Perm.storesIssuingView,
  Perm.storesIssuingCreate,
  Perm.storesIssuingUpdate,
  Perm.storesIssuingDelete,
  Perm.storesTransferView,
  Perm.storesTransferCreate,
  Perm.storesTransferUpdate,
  Perm.storesTransferDelete,
  Perm.storesItemsView,
  Perm.storesItemsCreate,
  Perm.storesItemsUpdate,
  Perm.storesItemsDelete,
  Perm.storesCatalogsView,
  Perm.storesCatalogsManage,
  Perm.storesReportsView,
  Perm.storesReportsPrint,
  Perm.storesReportsExport,
  Perm.storesStocktakeView,
  Perm.storesStocktakePrint,
  Perm.storesStocktakeExport,
  Perm.reportsWildcard,
  Perm.reportsView,
  Perm.reportsExport,
  Perm.managementWildcard,
  Perm.managementView,
  Perm.usersWildcard,
  Perm.usersView,
  Perm.usersCreate,
  Perm.usersUpdate,
  Perm.usersDelete,
  Perm.usersToggle,
  Perm.usersPermissionsManage,
  Perm.usersActivityView,
  Perm.usersAdminFlagManage,
  Perm.sessionsWildcard,
  Perm.sessionsView,
  Perm.sessionsTerminate,
  Perm.settingsWildcard,
  Perm.settingsView,
  Perm.settingsUpdate,
  Perm.settingsSecurityManage,
  Perm.appConfigWildcard,
  Perm.appConfigView,
  Perm.appConfigUpdate,
  Perm.appConfigApiManage,
  Perm.appConfigPrintSettingsView,
  Perm.appConfigPrintSettingsUpdate,
  Perm.servicesWildcard,
  Perm.servicesView,
  Perm.servicesUpdate,
  Perm.servicesSettingsManage,
  Perm.providersWildcard,
  Perm.providersView,
  Perm.providersCreate,
  Perm.providersUpdate,
  Perm.providersDelete,
  Perm.providersToggle,
  Perm.providersSubscriptionsManage,
  Perm.providersRevealCredentials,
  Perm.smsWildcard,
  Perm.smsView,
  Perm.smsCreate,
  Perm.smsUpdate,
  Perm.smsDelete,
  Perm.smsToggle,
  Perm.whatsappWildcard,
  Perm.whatsappView,
  Perm.whatsappCreate,
  Perm.whatsappUpdate,
  Perm.whatsappDelete,
  Perm.whatsappToggle,
  Perm.jobsWildcard,
  Perm.jobsView,
  Perm.jobsCreate,
  Perm.jobsUpdate,
  Perm.jobsDelete,
  Perm.jobsToggle,
  Perm.supportWildcard,
  Perm.supportView,
  Perm.supportUpdate,
  Perm.notificationsWildcard,
  Perm.notificationsView,
  Perm.notificationsCreate,
  Perm.notificationsUpdate,
  Perm.notificationsDelete,
  Perm.notificationsToggle,
  Perm.notificationsSettingsManage,
  Perm.myStatementWildcard,
  Perm.myStatementView,
  Perm.myStatementFinancial,
  Perm.myStatementWork,
  Perm.systemWildcard,
];

/// ترتيب الأقسام كما تعرضه شاشة المنح — مطابق لـ `SORT_ORDER` في الخادم
/// Section display order, matching the server's `SORT_ORDER`.
const List<String> permModuleOrder = [
  'dashboard',
  'sales',
  'purchases',
  'tailoring',
  'prod_approval',
  'prod_to_cut',
  'prod_from_cut',
  'prod_cut_transfer',
  'prod_to_tailor',
  'prod_from_tailor',
  'prod_tailor_transfer',
  'prod_ready',
  'customers',
  'employees',
  'cutters',
  'tailors',
  'accounts',
  'currencies',
  'journal',
  'journal_temp',
  'receipts',
  'payments',
  'fin_search',
  'wages',
  'invoices',
  'stores',
  'reports',
  'management',
  'users',
  'sessions',
  'settings',
  'app_config',
  'services',
  'providers',
  'sms',
  'whatsapp',
  'jobs',
  'support',
  'notifications',
  'my_statement',
  'system',
];

/// عناوين الأقسام بالعربية — عمود الترويسة في شاشة «التحكم بصلاحيات المستخدم»
/// Arabic section titles used as group headers in the permission control screen.
const Map<String, String> permModuleLabels = {
  'dashboard': 'الرئيسية',
  'sales': 'المبيعات',
  'purchases': 'المشتريات',
  'tailoring': 'كروت التفصيل',
  'prod_approval': 'اعتماد طلبات التفصيل',
  'prod_to_cut': 'التسليم إلى القص',
  'prod_from_cut': 'الاستلام من القص',
  'prod_cut_transfer': 'التحويل بين القصاصين',
  'prod_to_tailor': 'التسليم إلى الخياطين',
  'prod_from_tailor': 'الاستلام من الخياط',
  'prod_tailor_transfer': 'التحويل بين الخياطين',
  'prod_ready': 'التجهيز النهائي',
  'customers': 'العملاء',
  'employees': 'الموظفين',
  'cutters': 'القصاصين',
  'tailors': 'الخياطين',
  'accounts': 'الحسابات',
  'currencies': 'العملات',
  'journal': 'القيود المرحلة',
  'journal_temp': 'القيود المؤقتة',
  'receipts': 'سندات القبض',
  'payments': 'سندات الصرف',
  'fin_search': 'البحث عن عملية مالية',
  'wages': 'احتساب الأجور',
  'invoices': 'الفواتير',
  'stores': 'المخازن',
  'reports': 'التقارير',
  'management': 'الإدارة',
  'users': 'إدارة المستخدمين',
  'sessions': 'الجلسات النشطة',
  'settings': 'إعدادات الأمان',
  'app_config': 'إعدادات التطبيق',
  'services': 'الخدمات والمزودين',
  'providers': 'إدارة المزودين',
  'sms': 'خدمة الرسائل النصية',
  'whatsapp': 'خدمة رسائل واتساب',
  'jobs': 'إدارة المهام الزمنية',
  'support': 'الدعم والاستفسارات',
  'notifications': 'الإشعارات',
  'my_statement': 'الكشوفات الشخصية',
  'system': 'النظام',
};

/// تسميات الأفعال — شارة صغيرة بجانب كل صلاحية في شاشة المنح
/// Action labels shown as a chip beside each code in the grant screen.
const Map<String, String> permActionLabels = {
  '*': 'كل الصلاحيات',
  'view': 'عرض',
  'approve': 'اعتماد',
  'unapprove': 'إلغاء اعتماد',
  'receive': 'استلام',
  'transfer': 'تحويل',
  'finish': 'إنهاء التجهيز',
  'undo': 'تراجع',
  'create': 'إضافة',
  'update': 'تعديل',
  'delete': 'حذف',
  'print': 'طباعة',
  'export': 'تصدير',
  'statement': 'كشف حساب',
  'statement_financial': 'كشف حساب مالي',
  'statement_group': 'كشف مجموعة حسابات',
  'statement_detail': 'كشف تحليلي مفصل',
  'statement_work': 'كشف عمل',
  'group_work_report': 'تقرير عمل مجموعة',
  'pricing_view': 'عرض التسعيرات',
  'pricing_create': 'إضافة تسعيرة',
  'pricing_update': 'تعديل تسعيرة',
  'pricing_delete': 'حذف تسعيرة',
  'toggle': 'تفعيل/تعطيل',
  'deliver': 'تسليم',
  'payments_view': 'عرض الدفع',
  'known_customer': 'تمييز عميل معروف',
  'cashier_print': 'طباعة فاتورة كاشير التفصيل يدوياً',
  'deposit_manage': 'اضافه عربون للفاتوره',
  'progress': 'متابعة السير',
  'edit_limit': 'تعديل السقف',
  'measurements_view': 'عرض المقاسات',
  'measurements_print': 'طباعة المقاسات',
  'measurements_export': 'تصدير المقاسات',
  'structure_manage': 'إدارة الهيكل',
  'prices_view': 'عرض الأسعار',
  'prices_manage': 'إدارة الأسعار',
  'permissions_manage': 'إدارة الصلاحيات',
  'activity_view': 'سجل النشاط',
  'admin_flag_manage': 'صفة المدير',
  'terminate': 'إنهاء الجلسة',
  'security_manage': 'إدارة حساسة',
  'api_manage': 'إدارة اتصال API',
  'print_settings_view': 'عرض إعدادات الطباعة',
  'print_settings_update': 'تعديل إعدادات الطباعة',
  'settings_manage': 'إدارة إعدادات الخدمات',
  'subscriptions_manage': 'إدارة الاشتراكات',
  'reveal_credentials': 'إظهار بيانات الدخول',
  'financial': 'كشف مالي شخصي',
  'work': 'كشف عمل شخصي',
  'keepers_view': 'عرض الأمناء',
  'keepers_manage': 'إدارة الأمناء',
  'receiving_view': 'أوامر التوريد',
  'receiving_create': 'إنشاء توريد',
  'receiving_update': 'تعديل توريد',
  'receiving_delete': 'حذف توريد',
  'issuing_view': 'أوامر الصرف',
  'issuing_create': 'إنشاء صرف',
  'issuing_update': 'تعديل صرف',
  'issuing_delete': 'حذف صرف',
  'transfer_view': 'أوامر التحويل',
  'transfer_create': 'إنشاء تحويل',
  'transfer_update': 'تعديل تحويل',
  'transfer_delete': 'حذف تحويل',
  'items_view': 'عرض الأصناف',
  'items_create': 'إضافة صنف',
  'items_update': 'تعديل صنف',
  'items_delete': 'حذف صنف',
  'catalogs_view': 'عرض المرجعيات',
  'catalogs_manage': 'إدارة المرجعيات',
  'reports_view': 'عرض التقارير',
  'reports_print': 'طباعة التقارير',
  'reports_export': 'تصدير التقارير',
  'stocktake_view': 'عرض الجرد',
  'stocktake_print': 'طباعة الجرد',
  'stocktake_export': 'تصدير الجرد',
  'returns_view': 'عرض المردودات',
  'returns_create': 'إضافة مردود',
  'returns_update': 'تعديل مردود',
  'returns_delete': 'حذف مردود',
  'returns_print': 'طباعة المردودات',
  'returns_export': 'تصدير المردودات',
  'closing_create': 'قيد إقفال',
  'post': 'ترحيل',
  'calculate': 'احتساب',
};

/// اسم القسم المستخرج من الكود (`customers.view` ⇒ `customers`)
/// The module part of a code (`customers.view` ⇒ `customers`).
String permModuleOf(String code) {
  final dot = code.indexOf('.');
  return dot < 0 ? code : code.substring(0, dot);
}

/// الفعل المستخرج من الكود، مع دعم الأفعال المركّبة (`prices_view`)
/// The action part of a code, including underscored compound actions.
String permActionOf(String code) {
  final dot = code.indexOf('.');
  return dot < 0 ? '*' : code.substring(dot + 1);
}

/// العنوان العربي الجاهز للترويسة، أو الكود الخام لأي قسم بلا تسمية
/// Arabic section title, or the raw code for any module that has no label.
String permModuleTitle(String code) {
  final module = permModuleOf(code);
  return permModuleLabels[module] ?? module;
}

/// كود المنح العام لقسم: `customers` ⇒ `customers.*`
/// The module-wide wildcard code: `customers` ⇒ `customers.*`.
///
/// يُبنى هنا لا يُخزَّن: القاعدة أن `*` هو الفعل الوحيد المسموح بتوسّطه، فلا يوجد كود آخر
/// بصيغة `module.*` في الكتالوج سوى هذا النمط.
/// Built rather than stored, because `*` is the only action that wildcard-grants a module.
String permWildcardOf(String module) => '$module.*';
