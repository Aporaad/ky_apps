import '../../../../core/utils/arabic_encoding_utils.dart';
import '../../../../core/utils/json_value_utils.dart';

/// سجل نشاط واحد من `GET /users/{id}/activity` أو السجل العام
/// One activity row from the per-user or general audit trail.
///
/// الصف يُقرأ كما يبنيه `UserAdminController::shapeActivity()`: معرّفات رقمية، وحقل `entity_id`
/// نصّي لأن الجدول يخزّنه كذلك (قد يكون رقم عميل أو رقم حركة أو اسم جدول)، و`description_ar`
/// عربي مُصلَّح في الخادم ثم هنا احتياطاً.
/// The row is read exactly as shapeActivity() builds it: numeric ids, entity_id as text (the column
/// really is text — a customer number, a journal id, or a table name), and Arabic description
/// repaired server-side then again here defensively.
class UserActivityModel {
  final int activityId;

  /// الفاعل — من نفّذ العملية
  /// The actor that performed the action.
  final int? userId;

  /// المستهدف — على من نُفّذت (مخزوّ في مسار إدارة المستخدمين)
  /// The target user, set on the admin-management paths.
  final int? targetUserId;

  /// الكود الكامل للعملية (`users.create`) أو اسم فعل المصادقة (`login_failed`)
  /// The full action code (`users.create`) or an auth verb (`login_failed`).
  final String actionCode;

  /// القسم المستخرج من الكود — للفلترة البصرية دون إعادة تقطيع في كل بطاقة
  /// Module part of the code, pre-read so cards don't re-split it on every repaint.
  final String? moduleCode;
  final String? entityType;
  final String? entityId;
  final String descriptionAr;

  /// `success` أو `failed` — والفاشل هو ما يهم المراجع الأمني
  /// `success` or `failed`; the failed rows are what a security reviewer wants.
  final String status;
  final String? ipAddress;
  final String? userAgent;
  final String? platform;
  final DateTime? createdOn;

  /// اسم الفاعل (صاحب العملية) — يُفيد في السجل العام حيث السطر لا ينتمي لمستخدم واحد معلوم
  /// Actor name — useful on the general trail where a row belongs to no single known user.
  final String? userNameEn;
  final String? userNameAr;

  /// اسم المستهدف — يظهر في عمليات الإدارة (حذف/تعديل مستخدم آخر)
  /// Target name — set on the admin paths where one account acts on another.
  final String? targetUserNameEn;
  final String? targetUserNameAr;

  const UserActivityModel({
    required this.activityId,
    this.userId,
    this.targetUserId,
    this.actionCode = '',
    this.moduleCode,
    this.entityType,
    this.entityId,
    this.descriptionAr = '',
    this.status = 'success',
    this.ipAddress,
    this.userAgent,
    this.platform,
    this.createdOn,
    this.userNameEn,
    this.userNameAr,
    this.targetUserNameEn,
    this.targetUserNameAr,
  });

  bool get isSuccess => status == 'success';

  /// تسمية الحالة بالعربية في الشارة
  /// Arabic status label for the badge.
  String get statusLabel => isSuccess ? 'ناجحة' : 'فاشلة';

  /// القسم للعرض: العمود المُرسل أو بادئة الكود — فلا بطاقة بلا ترويسة
  /// Module for display: the sent column or the code prefix, so no card lacks a header.
  String get moduleLabel {
    final module = (moduleCode ?? '').trim();
    if (module.isNotEmpty) return module;
    final dot = actionCode.indexOf('.');

    return dot > 0 ? actionCode.substring(0, dot) : actionCode;
  }

  /// تسمية الفاعل للعرض في السجل العام: العربية أولاً ثم اللاتينية ثم المعرّف
  /// Actor label for the general trail: Arabic, then latin, then the bare id as last resort.
  String? get actorLabel {
    final arabic = (userNameAr ?? '').trim();
    if (arabic.isNotEmpty) return arabic;
    final latin = (userNameEn ?? '').trim();
    if (latin.isNotEmpty) return latin;

    return userId == null ? null : '#$userId';
  }

  factory UserActivityModel.fromJson(Map<String, dynamic> json) {
    return UserActivityModel(
      activityId: JsonValues.asInt(json['activity_id'] ?? json['ACTIVITY_ID']),
      userId: JsonValues.asIntOrNull(json['user_id'] ?? json['USER_ID']),
      targetUserId: JsonValues.asIntOrNull(
        json['target_user_id'] ?? json['TARGET_USER_ID'],
      ),
      actionCode: JsonValues.textOrEmpty(
        json['action_code'] ?? json['ACTION_CODE'],
      ),
      moduleCode: JsonValues.asText(json['module_code'] ?? json['MODULE_CODE']),
      entityType: JsonValues.asText(json['entity_type'] ?? json['ENTITY_TYPE']),
      entityId: JsonValues.asText(json['entity_id'] ?? json['ENTITY_ID']),
      descriptionAr: JsonValues.arabicOrEmpty(
        json['description_ar'] ?? json['DESCRIPTION_AR'],
      ),
      status:
          JsonValues.asText(json['status'] ?? json['STATUS']) ?? 'success',
      ipAddress: JsonValues.asText(json['ip_address'] ?? json['IP_ADDRESS']),
      userAgent: JsonValues.asText(json['user_agent'] ?? json['USER_AGENT']),
      platform: JsonValues.asText(json['platform'] ?? json['PLATFORM']),
      createdOn: JsonValues.asDate(json['created_on'] ?? json['CREATED_ON']),
      userNameEn: JsonValues.asText(json['user_name_en'] ?? json['USER_NAME_EN']),
      userNameAr: ArabicEncodingUtils.fix(
        JsonValues.asText(json['user_name_ar'] ?? json['USER_NAME_AR']),
      ),
      targetUserNameEn: JsonValues.asText(
        json['target_user_name_en'] ?? json['TARGET_USER_NAME_EN'],
      ),
      targetUserNameAr: ArabicEncodingUtils.fix(
        JsonValues.asText(
          json['target_user_name_ar'] ?? json['TARGET_USER_NAME_AR'],
        ),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'activity_id': activityId,
    'user_id': userId,
    'target_user_id': targetUserId,
    'action_code': actionCode,
    'module_code': moduleCode,
    'entity_type': entityType,
    'entity_id': entityId,
    'description_ar': descriptionAr,
    'status': status,
    'ip_address': ipAddress,
    'platform': platform,
    'user_agent': userAgent,
    'created_on': createdOn?.toIso8601String(),
  };
}

/// متغيّرات الفلترة المتقدمة على سجل النشاط — كائن واحد يجمعها كلها
/// The advanced activity filters, bundled into one value object.
///
/// كل حقل نصّي فارغ أو null يعني «بلا فلتر»: الخادم يتجاهل المفاتيح الفارغة، فالحقل المحايد
/// لا يُرسل أصلاً ولا يُحسب ضمن عدّاد الفلاتر النشطة.
/// An empty/null field means "no filter": the server ignores blank keys, so a neutral field is
/// neither sent nor counted among the active filters.
class ActivityFilters {
  /// معرّف المستخدم المطلوب تتبعه، أو 'me' للذات، أو null للسجل العام
  /// Actor/target user id, the literal 'me' for self, or null for the whole log.
  final String? user;

  /// من yyyy-MM-dd والى yyyy-MM-dd — كما تقبلهما عاميتا TO_DATE في الخادم
  /// Inclusive date bounds formatted exactly as the server's TO_DATE masks expect.
  final String? fromDate;
  final String? toDate;
  final String? action;
  final String? module;
  final String? entityType;
  final String? status;
  final String? platform;
  final String? ip;
  final String? search;

  const ActivityFilters({
    this.user,
    this.fromDate,
    this.toDate,
    this.action,
    this.module,
    this.entityType,
    this.status,
    this.platform,
    this.ip,
    this.search,
  });

  static String? _clean(String? value) {
    final text = (value ?? '').trim();

    return text.isEmpty ? null : text;
  }

  bool get hasUser => _clean(user) != null;

  /// كم فلترًا فعّالًا (عدا البحث) — يظهّر الرقم على أيقونة الفلترة
  /// How many filters are on (search excluded) — the badge on the filter icon.
  int get activeCount {
    var count = 0;
    if (hasUser) count++;
    if (_clean(fromDate) != null) count++;
    if (_clean(toDate) != null) count++;
    if (_clean(action) != null) count++;
    if (_clean(module) != null) count++;
    if (_clean(entityType) != null) count++;
    if (_clean(status) != null) count++;
    if (_clean(platform) != null) count++;
    if (_clean(ip) != null) count++;

    return count;
  }

  ActivityFilters copyWith({
    String? user,
    String? fromDate,
    String? toDate,
    String? action,
    String? module,
    String? entityType,
    String? status,
    String? platform,
    String? ip,
    String? search,
    bool clearUser = false,
    bool clearDates = false,
    bool clearAction = false,
    bool clearModule = false,
    bool clearEntityType = false,
    bool clearStatus = false,
    bool clearPlatform = false,
    bool clearIp = false,
  }) {
    return ActivityFilters(
      user: clearUser ? null : (user ?? this.user),
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      action: clearAction ? null : (action ?? this.action),
      module: clearModule ? null : (module ?? this.module),
      entityType: clearEntityType ? null : (entityType ?? this.entityType),
      status: clearStatus ? null : (status ?? this.status),
      platform: clearPlatform ? null : (platform ?? this.platform),
      ip: clearIp ? null : (ip ?? this.ip),
      search: search ?? this.search,
    );
  }

  /// معامِلات الاستعلام للخادم — المفاتيح الفارغة لا تُرسل حتى لا تُلغي فلترًا آخر
  /// Query params for the server; blank keys are dropped so one never overrides another.
  Map<String, dynamic> toQuery() {
    return <String, dynamic>{
      if (_clean(user) != null) 'user': _clean(user),
      if (_clean(fromDate) != null) 'from_date': _clean(fromDate),
      if (_clean(toDate) != null) 'to_date': _clean(toDate),
      if (_clean(action) != null) 'action': _clean(action),
      if (_clean(module) != null) 'module': _clean(module),
      if (_clean(entityType) != null) 'entity_type': _clean(entityType),
      if (_clean(status) != null) 'status': _clean(status),
      if (_clean(platform) != null) 'platform': _clean(platform),
      if (_clean(ip) != null) 'ip': _clean(ip),
      if (_clean(search) != null) 'search': _clean(search),
    };
  }
}

/// قيم الفلاتر المتاحة — تُملى من `/activity/filters` لا من قائمة ثابتة
/// Available filter values, read from `/activity/filters` rather than a hardcoded list.
class ActivityFilterOptions {
  final List<String> modules;
  final List<String> actions;
  final List<String> entityTypes;
  final List<String> platforms;
  final List<String> statuses;

  const ActivityFilterOptions({
    this.modules = const [],
    this.actions = const [],
    this.entityTypes = const [],
    this.platforms = const [],
    this.statuses = const ['success', 'failed'],
  });

  factory ActivityFilterOptions.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) {
      final raw = json[key];
      if (raw is! List) return const [];

      final values = raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);

      return values;
    }

    final statuses = list('statuses');

    return ActivityFilterOptions(
      modules: list('modules'),
      actions: list('actions'),
      entityTypes: list('entity_types'),
      platforms: list('platforms'),
      statuses: statuses.isEmpty ? const ['success', 'failed'] : statuses,
    );
  }
}
