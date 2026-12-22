# خطة تنفيذ تطبيق Flutter — إدارة وإرسال مجموعات واتساب

> **التاريخ:** 2026-12-22
> **الحالة:** مؤجلة — تُنفَّذ لاحقاً بمهمة مستقلة بعد اكتمال قاعدة البيانات وخادم Laravel.
> **يعتمد على:** `docs/whatsapp_groups_plan.md` (المراحل المنفذة في Oracle و Laravel).

---

## الهدف
إتاحة إدارة مجموعات واتساب من التطبيق، وإرسال رسالة نصية/ملف إلى مجموعة أو أكثر، وعرض رسائل المجموعات في سجل الرسائل مع تمييزها عن رسائل الأرقام.

---

## F1 — نموذج المجموعة
- ملف جديد: `lib/features/services/data/models/whatsapp_group_model.dart`.
- الحقول: `seq`, `code`, `gName`, `gNumber`, `note`, `isActive`, `accNo`.
- قراءة `SEQ`/`seq` و`G_NAME`/`g_name` ... (ثنائية الحالة)، أرقام كنصوص، وتطبيق `ArabicEncodingUtils.fix()` على `gName` و`note`.
- `fromJson`, `toJson`, `copyWith`.

## F2 — المستودع والمزوّد
- مستودع جديد في `lib/features/services/data/repositories/whatsapp_group_repository.dart`:
  - `list({search, page, limit})` → `GET /whatsapp/groups`
  - `create/update/delete/toggle` على المسارات الجديدة.
- مزوّد Riverpod بنمط `Notifier` مع `CancelToken` وحارس `_searchVersion` وتأخير بحث 300ms.

## F3 — شاشة إدارة المجموعات
- شاشة جديدة تحت `lib/features/services/presentation/screens/messaging/` (أو شاشة مستقلة):
  - قائمة مع بحث وترتيب وتصفية نشط/غير نشط وحالات: تحميل/بيانات/فارغ/خطأ.
  - إضافة/تعديل عبر حوار: الاسم، معرّف المجموعة (`g_number` بدون `@g.us`)، الكود، الملاحظة، نشط.
  - حذف مع تأكيد، وتفعيل/تعطيل.
  - إخفاء/تعطيل الإجراءات حسب صلاحيات `whatsapp.view/create/update/delete/toggle` عبر `PermissionGate`.

## F4 — واجهة إنشاء الرسالة
- تعديل `message_compose_screen.dart`:
  - مبدّل «أرقام / مجموعات».
  - وضع المجموعات: قائمة اختيار متعدد للمجموعات النشطة فقط مع بحث، وإظهار المحدد.
  - الإرسال يرسل `group_ids` بدلاً من `mobile_nos` مع `msg_text` و`mode`.
  - عدم خلط الأرقام والمجموعات في طلب واحد، واحترام حد 20 للإرسال المباشر و50 للطابور.
- تعديل `message_repository.dart` إن لزم لدعم الحقل الجديد (الطلب الحالي يرسل الخريطة كما هي).

## F5 — بطاقات السجل والتفاصيل والفلاتر والتعديل
- `message_model.dart`: إضافة `isGroup`, `groupId`, `groupName`.
- `message_card.dart`: إظهار شعار/وسم «مجموعة» واسم المجموعة بدلاً من رقم الهاتف عند `isGroup = true`.
- `message_detail_dialog.dart`: إظهار اسم المجموعة ومعرّفها.
- `message_filter.dart` + `message_filter_sheet.dart`: فلتر الوجهة (الكل/أرقام/مجموعات).
- `message_edit_dialog.dart`: عند تعديل رسالة مجموعة الحفاظ على `group_id` وعدم إرسال `mobile_no` صفري كأنه رقم.
- تحديث اختبارات `responsive_layout_test.dart` أو اختبارات واجهة مناسبة لأي شاشة جديدة.

---

## معايير القبول
- إنشاء/تعديل/حذف/تفعيل مجموعة يعمل من التطبيق ويظهر فوراً في القائمة.
- إرسال رسالة لمجموعة أو أكثر يظهر في السجل بوسم «مجموعة» واسمها.
- رسائل الأرقام لم تتغير.
- `flutter analyze` نظيف والاختبارات الموجّهة ناجحة.

## ملفات متوقعة
- جديدة: `whatsapp_group_model.dart`, `whatsapp_group_repository.dart`, `whatsapp_groups_provider.dart`, `whatsapp_groups_screen.dart` (أو ما يوافق تسمية المشروع).
- معدّلة: `message_compose_screen.dart`, `message_model.dart`, `message_filter.dart`, `message_filter_sheet.dart`, `message_card.dart`, `message_detail_dialog.dart`, `message_edit_dialog.dart`, وربما `messages_provider.dart`.
