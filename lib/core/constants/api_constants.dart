/// ثوابت الروابط والإعدادات الخاصة بواجهة الـ API
/// API endpoints and configuration constants
class ApiConstants {
  // رابطا الوصول إلى الـ API: الخارجي هو الافتراضي، والداخلي يُستخدم عند اختيار «بدون انترنت».
  // The external URL is the default; the local URL is selected by the “without internet” option.
  static const String defaultInternetApiUrl = 'http://dmapi1.alkaboudy.com/api';
  static const String defaultLocalApiUrl = 'http://dmapi2.alkaboudy.com/api';
  static const String defaultBaseUrl = defaultInternetApiUrl;
  static const String baseUrl = defaultBaseUrl;

  // مسار فحص الاتصال بالخادم
  static const String testConnectionEndpoint = '/hello';

  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';

  // حالة الصلاحيات الحالية — تُقرأ عند الدخول وعند رجوع التطبيق من الخلفية
  // Current IBAC state — read at sign-in and when the app returns to the foreground.
  static const String permissions = '/auth/permissions';

  // تهيئة التطبيق (الهوية/المظهر) — عامة للقراءة، ومحمية للكتابة
  // App config (identity/theming) — public read, protected writes.
  // كلمة سر إعدادات API أصبحت محلية بالكامل — لا تحقق ولا تغيير عبر الخادم، لأن شاشة
  // إعدادات API يجب أن تُفتح حتى عندما يكون رابط الخادم خاطئ أو غير متصل.
  // The API-settings password is fully local now — never verified/changed via the server,
  // because the API-settings screen must open even when the server URL is wrong or offline.
  static const String appConfig = '/app-config';

  // إعدادات الفواتير والطباعة — قراءة وتعديل خلف صلاحيتَي app_config.print_settings_*
  // Invoice & print settings — read and update behind the app_config.print_settings_* grants.
  static const String appConfigPrintSettings = '/app-config/print-settings';

  // مسارات المقاييس الحيوية
  static const String biometricLogin = '/auth/biometric/login';
  static const String biometricRegister = '/auth/biometric/register';
  static const String biometricRevoke = '/auth/biometric/revoke';

  // الكشوفات الشخصية — خاص بالموظف الحالي
  // Personal statements — scoped to the logged-in employee.
  static const String myFinancialStatement = '/my-statement/financial';
  static const String myWorkStatement = '/my-statement/work';

  // استفسارات الدعم — الإرسال عام (يعمل قبل الدخول)، والقراءة والرد خلف صلاحية support.*
  // Support inquiries — submission is public (works before login); listing and replying
  // sit behind the support.* grants.
  static const String supportInquiries = '/support/inquiries';

  // قسم التفصيل — كل المسارات خلف صلاحية tailoring.* والقراءة فقط من الـ VIEW.
  // Tailoring — every route sits behind tailoring.* grants and reads the view only.
  // هوية الفاتورة مركّبة (رقم، سنة) لأن رقم الفاتورة وحده غير فريد.
  // The bill identity is the composite (number, year) because the number alone is not unique.
  static const String tailoringBills = '/tailoring/bills';
  static const String tailoringReference = '/tailoring/reference';

  // خيارات فلترة القائمة (facets): الأنواع والسنوات والفروع المميزة من الخادم.
  // The list filter options (facets): distinct kinds, years and branches from the server.
  static const String tailoringBillFilters = '/tailoring/bills/filters';

  static String tailoringBill(int billNo, int year) =>
      '$tailoringBills/$billNo/$year';

  static String tailoringMovements(int billNo, int year) =>
      '$tailoringBills/$billNo/$year/movements';

  static String tailoringActivity(int billNo, int year) =>
      '$tailoringBills/$billNo/$year/activity';

  // مسارات إنشاء فاتورة التفصيل — كلها خلف tailoring.create وحدها (لا customers.view
  // ولا stores.*)، فالخادم هو من يقرأ العملاء والأقمشة والمقاسات السابقة ويقرر.
  // The cutting-bill creation routes — all behind tailoring.create alone; the server reads
  // customers, fabrics and previous models itself and decides.
  static const String tailoringCreateReference = '/tailoring/create/reference';
  static const String tailoringCreateNextNumbers =
      '/tailoring/create/next-numbers';
  static const String tailoringCreateCustomers = '/tailoring/create/customers';
  static const String tailoringCreateWorkers = '/tailoring/create/workers';
  static const String tailoringCreateFabrics = '/tailoring/create/fabrics';
  static const String tailoringCreateQuote = '/tailoring/create/quote';
  static const String tailoringCreateBills = '/tailoring/create/bills';
  static String tailoringCreateBillStatus(String clientRequestId) =>
      '$tailoringCreateBills/status/$clientRequestId';

  static String tailoringCreateCustomerPhones(int custNo) =>
      '$tailoringCreateCustomers/$custNo/phones';

  static String tailoringCreatePreviousModels(int custNo) =>
      '$tailoringCreateCustomers/$custNo/previous-models';

  static String tailoringCreatePreviousModel(
    int custNo,
    int billNo,
    int year,
    int seqNo,
  ) => '$tailoringCreateCustomers/$custNo/previous-models/$billNo/$year/$seqNo';

  static String tailoringCreateBeneficiaries(int custNo) =>
      '$tailoringCreateCustomers/$custNo/beneficiaries';

  static String tailoringCreateFabricVariants(int sanfNo) =>
      '$tailoringCreateFabrics/$sanfNo/variants';

  // تعديل فاتورة التفصيل — المال متاح في جميع المراحل.
  // Tailoring invoice edit — financial fields stay editable in every stage.
  static const String tailoringEditBills = '/tailoring/edit/bills';
  static const String tailoringEditFilters = '$tailoringEditBills/filters';
  static const String tailoringEditCurrencyReference =
      '/tailoring/edit/currency-reference';

  static String tailoringEditBill(int billNo, int year) =>
      '$tailoringEditBills/$billNo/$year';

  // قسم المبيعات — قراءة في المرحلة أ، وكتابة (إنشاء/تعديل/حذف) في المرحلة ب.
  // Sales — reads in phase A, writes (create/update/delete) in phase B.
  // هوية الفاتورة والمردود مركّبة (رقم، سنة) لأن الرقم وحده غير فريد.
  // The invoice/return identity is composite (number, year) because the number is not unique.
  static const String salesInvoices = '/sales/invoices';
  static const String salesInvoiceFilters = '/sales/invoices/filters';
  static const String salesReturns = '/sales/returns';
  static const String salesReturnFilters = '/sales/returns/filters';
  static const String salesReports = '/sales/reports';
  static const String salesReportActivity = '/sales/reports/activity';

  // مراجع النموذجين + بحث الأصناف والعملاء (تُمنح بصلاحيات المبيعات لا المخازن).
  // Form references plus item/customer lookups (granted by sales, not stores).
  static const String salesReference = '/sales/reference';
  static const String salesItems = '/sales/items';
  static const String salesCustomers = '/sales/customers';

  static String salesInvoice(int billNo, int year) =>
      '$salesInvoices/$billNo/$year';

  static String salesInvoiceActivity(int billNo, int year) =>
      '$salesInvoices/$billNo/$year/activity';

  static String salesReturn(int returnNo, int year) =>
      '$salesReturns/$returnNo/$year';

  static String salesReturnActivity(int returnNo, int year) =>
      '$salesReturns/$returnNo/$year/activity';

  // قسم المشتريات — الهوية مركّبة (رقم، سنة)، والمورد بمفتاح مفرد.
  // Purchases — composite (number, year) identity; the supplier key is single.
  static const String purchasesInvoices = '/purchases/invoices';
  static const String purchasesInvoiceFilters = '/purchases/invoices/filters';
  static const String purchasesReturns = '/purchases/returns';
  static const String purchasesReturnFilters = '/purchases/returns/filters';
  static const String purchasesReports = '/purchases/reports';
  static const String purchasesReportActivity = '/purchases/reports/activity';
  static const String purchasesReference = '/purchases/reference';
  static const String purchasesItems = '/purchases/items';
  static const String purchasesCashAccounts = '/purchases/cash-accounts';
  static const String purchasesSuppliers = '/purchases/suppliers';
  static const String purchasesSupplierFilters = '/purchases/suppliers/filters';
  static const String purchasesSupplierOptions = '/purchases/suppliers/options';
  static const String purchasesSupplierNextNumber =
      '/purchases/suppliers/next-number';

  static String purchasesInvoice(int billNo, int year) =>
      '$purchasesInvoices/$billNo/$year';

  static String purchasesInvoiceActivity(int billNo, int year) =>
      '$purchasesInvoices/$billNo/$year/activity';

  static String purchasesInvoiceReturnable(int billNo, int year) =>
      '$purchasesInvoices/$billNo/$year/returnable';

  static String purchasesReturn(int returnNo, int year) =>
      '$purchasesReturns/$returnNo/$year';

  static String purchasesReturnActivity(int returnNo, int year) =>
      '$purchasesReturns/$returnNo/$year/activity';

  static String purchasesSupplier(int provNo) => '$purchasesSuppliers/$provNo';

  static String purchasesSupplierStatement(int provNo) =>
      '$purchasesSuppliers/$provNo/statement';

  static String purchasesSupplierActivity(int provNo) =>
      '$purchasesSuppliers/$provNo/activity';

  // مقاسات العملاء — داخل قسم العملاء، تُقرأ من واجهة فواتير التفصيل نفسها.
  // Customer measurements — inside the customers section, read from the same cutting-bill view.
  // المفتاح رباعي (عميل، فاتورة، سنة، موديل): رقم الفاتورة وحده غير فريد، والموديل يُعرَّف
  // بـ SEQ_NO داخل الفاتورة، وعميل يطابق رقماً لا يملك الموديل يُرفض.
  // The key is four-part (customer, bill, year, model): a bill number is not unique on its own,
  // a model is SEQ_NO inside the bill, and a customer who does not own the model is refused.
  static const String measurementCustomers = '/customers/measurements';

  static String measurementModels(int custNo) =>
      '$measurementCustomers/$custNo/models';

  static String measurementModel(int custNo, int billNo, int year, int seqNo) =>
      '$measurementCustomers/$custNo/models/$billNo/$year/$seqNo';

  static String measurementActivity(
    int custNo,
    int billNo,
    int year,
    int seqNo,
  ) => '${measurementModel(custNo, billNo, year, seqNo)}/activity';

  // ── المخازن / stores ─────────────────────────────────────
  // كل نوع مستند له مساره الحرفي (receive/issue/transfer) لأن ترقيم المسارات في الخادم
  // يعتمد على المسارات الحرفية أولاً ثم مسارات {kind} المحصورة.
  // Every document kind has its literal path (receive/issue/transfer): the server registers
  // literal paths before the constrained {kind} routes.
  static const String stores = '/stores';
  static const String storeKeepers = '/stores/keepers';
  static const String storeReference = '/stores/reference';
  // بحث الحساب لمُنتقي رأس المستند — 30 صفاً بالاسم العربي، بلا أرصدة
  // Account lookup for the document header picker — 30 names, no balances.
  static const String storeAccounts = '/stores/accounts';
  static const String storeItems = '/stores/items';

  /// تبويب الأصناف الفرعية على مستوى كل الأصناف / the sub-items tab across every item.
  static const String storeSubItems = '/stores/items/sub';
  static const String storeBalances = '/stores/balances';
  static const String storeReportMovement = '/stores/reports/movement';
  static const String storeReportSummary = '/stores/reports/summary';
  static const String storeReportExportLog = '/stores/reports/export-log';
  static const String storeStockSheet = '/stores/stock-sheet';
  static const String storeStockSheetLog = '/stores/stock-sheet/log';

  /// مسار نوع مستند: `receive` · `issue` · `transfer`
  /// The path of one document kind.
  static String storeOrders(String kind) => '/stores/$kind';

  /// أمر واحد برقمه / one order by its bill number.
  static String storeOrder(String kind, int billNo) => '/stores/$kind/$billNo';

  /// مرجعية واحدة: `groups` · `types` · `categories` · `units`
  /// One catalog kind.
  static String storeCatalog(String kind) => '/stores/catalogs/$kind';

  /// صنف واحد / one item.
  static String storeItem(int sanfNo) => '/stores/items/$sanfNo';

  /// أصناف الصنف الفرعية / the sub items of one item.
  static String storeItemSubs(int sanfNo) => '/stores/items/$sanfNo/sub';

  /// وحدات الصنف وأسعاره / the units and prices of one item.
  static String storeItemUnits(int sanfNo) => '/stores/items/$sanfNo/units';

  /// كارت الصنف / the item movement card.
  static String storeItemMovements(int sanfNo) =>
      '/stores/items/$sanfNo/movements';

  // المهلات / timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration testTimeout = Duration(seconds: 7);
}
