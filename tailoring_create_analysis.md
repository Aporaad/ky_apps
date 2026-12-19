# تحليل كود إنشاء فواتير التفصيل — tailoring create

> تاريخ التحليل: 2026-12-19 · نطاق: وحدة إنشاء فاتورة التفصيل في `lib/features/tailoring/` + طبقة التخزين.
> كل أرقام الأسطر تقريبية (الملف الرئيسي `create_invoice_form.dart` نحو 4,715 سطراً). لم يُنفَّذ أي تغيير في الكود.
> ملاحظة: المسار المطلوب `.zwork/derived/` محجوز للنظام ولا يُقبل الكتابة فيه، فوضع التقرير في جذر المستودع.

---

## 1. بنية واجهة الإنشاء

**النموذج شاشة واحدة طويلة قابلة للتمرير — لا Tabs ولا PageView.**
البناء في `_buildScreen()` (`lib/features/tailoring/presentation/screens/create_invoice_form.dart` — تقريباً سطر 2895–2965): داخل `PopScope` يوضع `Scaffold` جسمه `SingleChildScrollView` يحوي خمسة أقسام متتالية من `TailoringSectionCard`:

1. `_buildHeaderCard()` — «بيانات الطلب» (سطر ~3120)
2. `_buildCustomerCard()` — «العميل» (سطر ~3350)
3. `_buildModelsSection()` — «الموديلات» + جدول الموديلات (سطر ~3570)
4. `_buildFabricsSection()` — «أقمشة الموديل N» + جدول الأقمشة (سطر ~3750)
5. `_buildFinanceCard()` — «المال» (سطر ~4130)

مع `bottomNavigationBar` = شريط الملخص `_buildSummaryBar()` (سطر ~4440) الذي يحمل زر «حفظ الفاتورة» (وزر «اعتماد» في وضع مراجعة الإنتاج).

**كل النوافذ التفاعلية حوارات وسطية** عبر `showTailoringCenteredDialog` (اختيار العميل، عميل جديد، محرر الموديل، المقاسات السابقة، اختيار القماش بخطوتين، تعديل القماش، اختيار حساب العربون، نافذة النجاح) — ليست تبويبات.

**الـStatefulWidget الوحيد** هو `_CreateInvoiceScreenState` (`CreateInvoiceScreen`؛ ملف `create_invoice_screen.dart` هو المكتبة و`create_invoice_form.dart` عبارة `part` منها — انظر قائمة `part` في نهاية create_invoice_screen.dart). بقية أجسام الحوارات (`_CustomerSearchListBody`, `_ModelEditorBody`, `_FabricDetailBody`, `_FabricEditBody`, `_NewCustomerBody`...) تعيش في ملفات part الشقيقة (`tailoring_customer_dialogs.dart`, `tailoring_model_dialogs.dart`, `tailoring_fabric_dialogs.dart`).

### الحالة ومتحكمات النص في `_CreateInvoiceScreenState` (سطر ~85–230)

| الحقل / المتحكم | النوع | دور الحقل |
|---|---|---|
| `_cancel` | `CancelToken` | إلغاء كل طلبات الشاشة عند `dispose` |
| `_clientRequestId` | `String` (UUID v4) | مفتاح عدم التكرار للحفظ، ثابت عبر المحاولات |
| `_ambiguousSave`, `_checkingStatus` | bool | حالة «حفظ غامض» بعد انقطاع الشبكة |
| `_customer` | `TailoringCustomerOption?` | العميل المختار |
| `_newCustomerName` | `String?` | اسم عميل جديد لم يُختر من القائمة |
| `_phoneCtl` | `TextEditingController` | هاتف الفاتورة (قابل للتعديل بعد الالتقاق التلقائي) |
| `_addressCtl` | `TextEditingController` | عنوان الفاتورة (حمولة الإنشاء فقط، لا يُرسل من التعديل) |
| `_workerType`, `_worker` | `String?` / `TailoringWorkerOption?` | ربط بجاري العاملين |
| `_refNo` | TextEditingController | رقم المرجع (لوحة أرقام، maxLength 20) |
| `_details` | TextEditingController | البيان («عليكم فاتورة تفصيل آجلة رقم …»، maxLength 180) |
| `_givingNote` | TextEditingController | ملاحظة الاستعجال (maxLength 72) |
| `_givingAt` | `DateTime?` | موعد الاستلام المدمج (تاريخ+وقت) — يُكتب نصاً في مقدمة ملاحظة المستعجل، لا عمود خاص به |
| `_measurementsBy` | TextEditingController | «اخذ المقاسات» → `SALES_BILL.VOUCHER_NO`، الافتراضي «محمد السريحي» |
| `_permanent`, `_urgent` | bool | «زبون مميز» / «مستعجل» |
| `_models` | `List<TailoringModelDraft>` | موديلات الفاتورة (كل موديل يحمل مقاساته ومواصفاته وقطعه) |
| `_selectedModel` | int | الموديل المعروض في جدول الأقمشة |
| `_saveFocus`, `_fieldFocus`, `_piecePriceFocus` | FocusNode/Maps | سلسلة تنقل Enter/Tab بين الحقول حتى زر الحفظ |
| `_paid` | TextEditingController | العربون (افتراضي '0') |
| `_voucherNo` | TextEditingController | رقم الحوالة البنكية (يظهر فقط عند اختيار حساب بنك/محفظة) |
| `_transferThrough`, `_manualNo`, `_date` | TextEditingControllers | وسيلة التحويل / الرقم اليدوي / التاريخ — للتعديل فقط (`_isEdit`)؛ `_manualNo` و`_date` يُرسلان في حمولة التعديل فقط |
| `_lineDiscount`, `_discount`, `_discountRate` | TextEditingControllers | خصومات (سطرية/رأسية/نسبة) — تُرسل في الإنشاء فقط |
| `_totalCtl` | TextEditingController | الإجمالي القابل للتعديل في وضع التعديل |
| `_curPrice`, `_curPrice1` | TextEditingControllers (افتراضي '1') | أسعار العملات (إنشاء فقط) |
| `_curNo`, `_curNo1`, `_select1` | int ثابتة = 1 | معرفات العملات |
| `_billKind` | int (1..4) | فئة الفاتورة: عادية/موقفة/ملغية/معلقة — من قائمة AppBar |
| `_custKnown` | bool | «عميل معروف» |
| `_creditAccount` | `int?` (افتراضي 41210001) | الحساب الدائن |
| `_depositAccount` | `int?` | حساب العربون (افتراضي صندوق المستخدم أو 12110001) |
| `_saving`, `_dirty`, `_allowPop`, `_financialOnly`, `_suppressDirty`, `_error` | bool/String | حالة الحفظ والتعديل والخروج |
| `_editSnapshot`, `_reference`, `_numbers` | نماذج | لقطة التعديل / مرجع الإنشاء / معاينة الأرقام |
| `_piecePriceControllers` | `Map<int, TextEditingController>` | سعر بيع كل قطعة بمفتاح `localId` |

### حقول محرر الموديل (نافذة وسطية، تعمل على نسخة عمل مستقلة)

من `TailoringModelDraft` (`lib/features/tailoring/data/models/tailoring_create_models.dart`، سطر ~1180–1330):
- `family` (نوع الموديل)، `tailorGrade` (فئة الخياط 1-A/2-B/3-AA/4-BB فقط — `tailoringGrades`)، `beneficiary` (المستفيد)، `notes`، `gabzorHand`، `deferred` («تأجيل الطلبات»).
- مقاسات `l1..l10` بحدود `tailoringMeasureBounds` (l1 الطول 15–70، l5 العرض 10–40، l2 الكتف 8–23، l3 طول اليد 7–30، l4 الرقبه 8–23، l6 تنزيله اليد 4–15، l7 وسط اليد 3–10، l8 الخطوه 10–40، l9 الجبزور 8–20، l10 الكبك 4–13) مع تعبئة افتراضية آلية (`TailoringMeasurementsDraft.applyDefaults` — مرآة DEFAULT_MEASURMENT بلا شبكة).
- مواصفات `TailoringSpecsDraft`: `buttonType`, `buttonNo`, `buttonsNum`, `comCabakType`, `neckType`, `pocketOrWithout`, `gabzorType`, `mobilePocket`, `penPocket`, `hegaziType`, `tipperType` — الإلزامية: نوع الأزرار/الكم/الرقبة/الجيب الجانبي/الجبزور/جيب الصدر («رقم الزر» اختياري).
- قطع القماش `TailoringPieceDraft`: `sanfNo`, `sanfDno`, `clothName`, `clothType`, `colorNo`, `colorText`, `gabzorHand`, `tatryzIn`, `tatryzNo`, `buttonNo`, `habnaDuabl`, `hinsh`, `yards`, `hinsh1`, `sharkh`, `price`, `fromStore`, `available`, `defaultPrice`, `ohdidPreview`, `serverSeqNo1`, `localId`.

**السلوك الحرفي الموثق في التعليقات**: لا موديل عند الفتح؛ لا موديل بلا عميل؛ الموديل يُعتمد فقط بـ«حفظ الموديل» على نسخة عمل؛ حفظ قماش جديد ينتقل بالتركيز إلى سعر بيعه؛ بعد اختيار العميل تفتح نافذة «موديل جديد» تلقائياً؛ المؤشر يبدأ في «رقم المرجع».

---

## 2. آلية تعدد الفواتير — `multi_invoice_host_screen.dart`

- **التخزين**: قائمة `List<InvoiceSession> _sessions` + خانات ثابتة `List<InvoiceSession?> _windowSlots` (سطر ~60–75). كل جلسة كائن خفيف (`id` داخلي `w$_counter`, `label`, `dirty`, `openedAt`) — لا يحمل بيانات الفاتورة نفسها.
- **كل نافذة = نسخة كاملة مستقلة من `CreateInvoiceScreen` داخل `IndexedStack`** (بناء `_buildWindow`، سطر ~200): الحالة والحقول والموديلات و`CancelToken` معزولة بالبنية — **التبديل بين النوافذ لا يهدم أي نافذة فلا تُفقد حالة** (`IndexedStack` يبقي الأطفال مبنية).
- **الخانات الثابتة**: عند إغلاق نافذة وسطية لا تُحذف الخانة بل تصير `null` (`SizedBox.shrink`) كي لا تنزاح الأطفال تحت أغلفة `IndexedStack` وتُهدم حالتها؛ الخانات الفارغة يُعاد استخدامها (`_addSession`).
- **السقف**: `kMaxInvoiceWindows = 5` مع SnackBar عند التجاوز.
- **التسمية**: «فاتورة N» ثم اسم العميل بعد اختياره عبر `onCustomerNamed`.
- **علم التعديل**: كل نافذة ترفع `dirty` عبر `onDirtyChanged` فتظهر نقطة تحذير في الشريط الجانبي (`MultiInvoiceRail`).
- **إغلاق نافذة** (`_closeSession`): إذا كانت `dirty` يُعرض حوار تأكيد («فيها تعديلات غير محفوظة — سيتم فقدها»)؛ بعد الإغلاق الفعلي **تُهدم حالة النافذة نهائياً بلا أي حفظ محلي** — البيانات غير المحفوظة تضيع. إن أُغلقت آخر نافذة يخرج المضيف (`_exitHost` بإزالة مساره من المكدس وليس pop أعمى، كي تبقى شاشة عرض الفاتورة المدفوعة فوقه).
- **قفل حفظ عالمي**: `_requestSave/_releaseSave` يسمح بحفظ واحد فقط عبر كل النوافذ في وقت واحد («بانتظار اكتمال حفظ …») لتفادي سباق مفاتيح قاعدة البيانات.
- **حارس رجوع المضيف**: `PopScope(canPop: !_anyDirty)` مع حوار «إغلاق جميع النوافذ؟».

---

## 3. تدفق الحفظ النهائي

1. **التجميع**: كل البيانات حالة محلية في `_CreateInvoiceScreenState` (لا Riverpod draft — تعليق `tailoring_create_providers.dart` صراحةً: «حالة النموذج تعيش محلياً في الشاشة، المسودة تُهدم مع الشاشة»). `_buildPayload()` (سطر ~1590) يبني الخريطة من `_customer/_newCustomerName/_phoneCtl/_addressCtl/_workerType/_worker`, `_refNo/_details/_givingNotePayload()/_measurementsBy/_permanent/_urgent/_billKind`, قائمة `_models` (كل موديل بمقاساته ومواصفاته و`pieces[].toJson()`), وقسم `finance` من `_paidValue/_custKnown/_creditAccount/_depositAccount/_voucherNo` + حقول الإنشاء فقط (خصومات/عملات).
2. **التحقق**: `_validationError()` (سطر ~1660) — عميل، موديل واحد على الأقل، هاتف بصيغة `^(77|78|73|71|70)\d{7}$`، مقاسات وحدود، مواصفات إلزامية، قطعة مسعّرة لكل موديل، سعر قطعة > 0، عربون ≥ 0 وحسابه مطلوب عند وجوده، خصم ≤ الإجمالي. الفاتورة الموقوفة تتخطى الحقول التشغيلية؛ بلا عربون ولا عميل معروف ولا عامل تُحفظ **معلقة** (BILLS_KINDS=4).
3. **التأكيد**: الإنشاء يعرض `_confirmCreateSave()` (ملخص إجمالي/قطع/عربون/متبقي)؛ التعديل يعرض `_confirmEditSummary()` (إضافات/حذف/تعديل بالموديلات والأقمشة والمالية).
4. **القفل**: `widget.onSaveRequested!()` يطلب قفل الحفظ الحصري من المضيف.
5. **الاستدعاء**: `_save()` (سطر ~1780) → `ref.read(tailoringCreateRepositoryProvider)` → `repo.saveBill(_buildPayload(), clientRequestId: _clientRequestId, cancelToken: _cancel)` → `POST ApiConstants.tailoringCreateBills` مع ترويسة `X-Client-Request-Id` ومهلة استقبال 60 ثانية (`saveReceiveTimeout` في `lib/features/tailoring/data/repositories/tailoring_create_repository.dart`، سطر ~290). التعديل: `updateBillFull` (PUT) أو `patchBillFinancial` (PATCH) على `tailoringEditBill(billNo, year)`.
6. **الحماية من التكرار**: عند انقطاع شبكة غامض (`_toSaveException` يصنّف connectionTimeout/receiveTimeout/connectionError كـ `isAmbiguousNetworkError`) يتحول الزر إلى «التحقق من الحفظ» ويُمنع إعادة الحفظ حتى يجيب `checkBillSaveStatus(_clientRequestId)` (`_verifySaveStatus`).
7. **بعد النجاح**: طباعة حرارية تلقائية محتملة (`_maybeAutoPrintThermal`) ثم نافذة نجاح بأزرار «عرض القيد»/«عرض الفاتورة»/طباعة. في المضيف المتعدد: يُدفع مسار العرض فوق المضيف ثم `onSessionFinished()` يغلق **جلسة النافذة فقط** وتُهدم حالتها (الفاتورة محفوظة على الخادم). خارج المضيف: `navigator.pop()` وإذا لم يُطلب العرض تُغلق الصفحة. التعديل يعمل `ref.invalidate` على `cuttingBillDetailProvider`/`cuttingBillsListProvider`/`tailoringEditBillsListProvider`. لا تنظيف لمسودة محلية لأنها تُهدم مع الـState.

---

## 4. حقول الحالة القابلة للإدخال اليدوي — مجمّعة حسب القسم (الشاشة بلا تبويبات)

### أ) «بيانات الطلب» (`_buildHeaderCard`)
| الحقل في الكود | النوع | اسمه في الـpayload |
|---|---|---|
| `_refNo` | نص رقمي (maxLength 20) | `header.ref_no` |
| `_permanent` | تبديل | `header.permanent_cust` |
| `_urgent` | تبديل | `header.urgent` |
| `_givingAt` + `_givingNote` | منتقي تاريخ/وقت + نص | نص واحد في `header.giving_note` بصيغة `dd/MM/yyyy HH:mm - ملاحظة` |
| `_details` | نص (180) | `header.details` |
| `_measurementsBy` | نص (20) | `header.measurements_by` |
| `_billKind` | قائمة AppBar | `header.bill_kind` |
| (تعديل فقط) `_manualNo`, `_date` | نص/نص | `header.manual_bill_no`, `header.date` |

### ب) «العميل» (`_buildCustomerCard`)
| الحقل | النوع | payload |
|---|---|---|
| `_customer` / `_newCustomerName` | نافذة اختيار / نافذة عميل جديد (اسم + هاتف فقط) | `customer.mode: existing|new`, `cust_no` أو `name` |
| `_phoneCtl` | نص 9 أرقام | `customer.phone` |
| `_addressCtl` | نص | `customer.address` (إنشاء فقط) |
| `_workerType` + `_worker` | مربع «ربط بجاري العاملين» + نافذة عامل | `customer.worker_type`, `worker_no` |

### ج) «الموديلات» (نافذة محرر الموديل)
`family` (نوع من المرجع + فئة تُركّب بالاسم `tailoringComposeFamily`), `tailorGrade`, `beneficiary`, `notes`, `gabzorHand`, `deferred`, مقاسات `l1..l10` (نص رقمي بحدود), مواصفات `TailoringSpecsDraft` (أنواع/أرقام أزرار، كم، رقبة، جيب، جبزور، جيب صدر، جيب قلم، هيجازي، فئة TIPPER_TYPE). → `models[].shape_style_no/beneficiary/notes/gabzor_hand/deferred/measurements/specs`.

### د) «أقمشة الموديل» (نافذتا اختيار بخطوتين + جدول)
اختيار قماش رئيسي ثم فرعي (لون)، ثم جدول بعمود **سعر بيع قابل للتعديل يدوياً** لكل قطعة (`_piecePriceControllers` ← `pieces[].price`)؛ أعلام قطعة من نافذة تعديل القماش (`gabzor_hand`, `tatryz_in`, `button_no`, `habna_duabl`, `from_store`)؛ الاستهلاك (`hinsh/yards/sharkh`) من اقتباس الخادم للعرض فقط. زر «تكرار القماش» ينسخ القطعة فوراً بمعرّفات جديدة.

### هـ) «المال» (`_buildFinanceCard`)
| الحقل | النوع | payload |
|---|---|---|
| `_paid` | رقم | `finance.paid` |
| `_custKnown` | مربع | `finance.cust_known` |
| `_creditAccount` | Dropdown من مرجع الإنشاء | `finance.credit_account` (تعديل: `acc_no1`) |
| `_depositAccount` | حقل قراءة يفتح منتقي صناديق/بنوك | `finance.cash_account` (تعديل: `acc_no2`) |
| `_voucherNo` | نص (15) يظهر عند اختيار حساب بنك | `finance.transfer_no` |
| (إنشاء فقط) `_transferThrough`, `_discount`, `_discountRate`, `_lineDiscount`, `_curPrice`, `_curPrice1` | نصوص | `finance.transfer_through/discount/discount_rate/line_discount/cur_price/cur_price1` |
| (تعديل فقط) `_totalCtl` | رقم قابل للتعديل يُزامن مع الحساب | `finance.total` عبر اللقطة |

---

## 5. دورة الحياة والتخزين

- **initState** (سطر ~230): تسجيل `_markDirty` على كل المتحكمات الـ17، `_syncTotalDisplay` على الخصومات الثلاثة، ثم `Future.microtask(_bootstrap)` — المرجع والأرقام عبر المستودع (المضيف يستخدم `tailoringCreateReferenceProvider` المشترك `autoDispose`، والنافذة تجلب أرقامها وحدها).
- **dispose** (سطر ~250): `_cancel.cancel()`، التخلص من المتحكمات الـ17 وFocusNodes ومتحكمات أسعار القطع وموديلات المسودة.
- **حالة الالتقاط**: معاينة الأرقام تُجدد قبل الحفظ للعرض فقط؛ الخادم/زناد Oracle يحدد الرقم الفعلي.
- **لا يوجد أي حفظ محلي للمسودة في وحدة التفصيل**: لا shared_preferences ولا ملفات مسودة. أقرب شيء: `ThermalPrinterStore(ref.read(secureStorageProvider))` لقراءة الطابعة الافتراضية، والشاشة نفسها بلا تخزين.
- **flutter_secure_storage**: نعم، هو آلية التخزين الوحيدة (`lib/core/storage/secure_storage_service.dart`) — توكن، مستخدم، صلاحيات IBAC، جلسة، رابط API، تهيئة التطبيق، تخطيط الرئيسية، طابعات حرارية، آخر مستخدم (`ky_last_username`)، إلخ. (سطر 10–70).
- **pubspec.yaml**: يحتوي `flutter_secure_storage: ^10.3.1` فقط. **لا** `shared_preferences` ولا `hive` ولا `sqflite` — تحقق grep على `lib/` كله لم يرجع أي استخدام حقيقي (كل النتائج كلمة "archive" في سياقات أرشيف الرسائل).
- إضافي: `path_provider` موجود (لشعار التطبيق) — أي مسودة ملفية مستقبلية ستحتاجه.

---

## 6. نقاط فقدان البيانات

| السيناريو | السلوك الحالي | مكان الكود |
|---|---|---|
| Back / AppBar في شاشة مستقلة | `PopScope(canPop: !_dirty || _allowPop)` + `_confirmExit()` حوار «تغييرات غير محفوظة — خروج دون حفظ؟» — لا حفظ محلي، الخروج يفقد كل شيء | create_invoice_form.dart ~2915، ~2970 |
| Back في المضيف المتعدد | `PopScope(canPop: !_anyDirty)` + حوار «إغلاق جميع النوافذ؟» | multi_invoice_host_screen.dart ~230 |
| إغلاق نافذة واحدة من الشريط | حوار تأكيد إن كانت dirty؛ بعدها تُهدم الحالة نهائياً | `_closeSession` ~120 |
| انطفاء التطبيق / قتل العملية | **لا شيء يحمي** — لا `WidgetsBindingObserver` (didChangeAppLifecycleState) في الشاشة ولا المضيف، ولا حفظ تلقائي؛ كل حالة in-memory تضيع | — |
| خروج الجلسة (خمول/طرد) | `AuthNotifier` يبني حالة جديدة ويستمع `isAuthenticated` في `KyApp` فيُعاد التوجيه إلى /login — بيانات النموذج تضيع بلا حوار | بنية التطبيق العامة |
| خطأ شبكة أثناء الحفظ | محمي جزئياً: `_ambiguousSave` + `X-Client-Request-Id` + نقطة حالة الخادم تمنع التكرار وتفصل الغموض، لكنها لا تحفظ المسودة | `_save`/`_verifySaveStatus` |

**لا يوجد أي حفظ تلقائي دوري (autosave) ولا مسودة في أي مكان.**

---

## 7. أنماط قائمة يمكن البناء عليها

- **CancelToken لكل نافذة/طلب**: `_cancel` في الشاشة و`ref.onDispose(token.cancel)` في `tailoringEditFilterOptionsProvider` — نمط جاهز لأي جلب لمسودة.
- **Provider كسول + FutureProvider.autoDispose**: `tailoringCreateRepositoryProvider`, `tailoringCreateReferenceProvider` — مرجع الإنشاء مشترك بين نوافذ المضيف (يُقلل الطلبات)؛ نقطة امتداد طبيعية لمزود مسودة `autoDispose` لكل `InvoiceSession.id`.
- **قفل حفظ حصري عبر المضيف** (`onSaveRequested/onSaveFinished`) — نقطة ربط لأي تفاعل حفظ/مسودة متعدد النوافذ.
- **سلسلة تنقل الحقول** (`_currentChain`/`_focusNextNode`/`_ordered` بـ`FocusTraversalOrder`) — أي حقول مسودة جديدة يجب إدراجها في السلسلة.
- **flag dirty بنقطة واحدة** (`_setDirty` + `onDirtyChanged` للمضيف + `_suppressDirty` لكتتابات التحميل) — أي حفظ محلي يجب أن يمر من هنا كي لا يشعل تنبيه الخروج أو يكسره.
- **PermissionGate** (`lib/core/widgets/permission_gate.dart`) مستخدم فعلاً في زر «اعتماد» — يبقى النمط للشاشات الجديدة.
- **registry pattern**: `portal_sections.dart` للبوابة، ومثال وحدوي داخل الوحدة: `tailoringGrades` و`tailoringMeasureBounds` ثوابت مركزية في النماذج.
- **Idempotency key** (`_clientRequestId` + `X-Client-Request-Id` + `checkBillSaveStatus`) — النمط المرجعي لأي كتابة مستقبلية.
- **Debouncing 300ms**: عرف عام في المشروع (AGENTS.md §4)؛ في شاشة الإنشاء تحديداً البحث يعمل عبر نوافذ الاختيار (`_CustomerSearchListBody`) — لم أقِس زمن debounce داخل ملفات part الحوارية في هذه القراءة (عنصر غير مكتمل، انظر القسم 8).

---

## 8. عناصر غير مكتملة (待证)

- تفاصيل نوافذ part الشقيقة (`tailoring_model_dialogs.dart` و`tailoring_fabric_dialogs.dart` و`tailoring_customer_dialogs.dart`) لم تُقرأ سطراً بسطر — الحقول المذكورة مستنتجة من استدعاءاتها وواجهاتها في النموذج الرئيسي وموديلات المسودة. القراءة المباشرة موصى بها قبل أي تعديل على المحررات.
- لم يُتحقق من وجود debounce نصي داخل `_CustomerSearchListBody`/`_FabricMainPickerBody` (الملفات part).
- `secure_storage_service.dart` قُرأت أول 120 سطراً فقط من 492؛ بقية المفاتيح مذكورة في قسم الثوابت (سطر 20–70) وموثقة في AGENTS.md.

## الخطوات التالية المقترحة (إن استُهدف إضافة حفظ مسودة محلي)

1. مسودة لكل جلسة بمفتاحها `InvoiceSession.id` عبر `flutter_secure_storage` (التخزين الوحيد المتاح) أو إضافة `shared_preferences` لمسودات نصية خفيفة — قرار تبعية جديد يحتاج موافقة (قاعدة AGENTS.md §13.5).
2. نقاط الربط: `_markDirty`/`_setDirty` للكتابة، `_bootstrap` للاستعادة، `_closeSession`/`_confirmExit` للحذف، و`purgeEverything` لمن يُمسح.
3. انتبه: `clearAll()` يُبقي مفاتيح الجهاز؛ قرار «هل المسودة حالة جلسة أم تفضيل جهاز» يحدد المفتاح.
