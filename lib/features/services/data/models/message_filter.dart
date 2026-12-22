/// فلتر سجل الرسائل — كائن واحد قابل للمقارنة يُترجم إلى معاملات استعلام
/// The message-log filter — one comparable object that turns into query parameters.
///
/// كل الحقول غير قابلة للصفر: القيمة الفارغة (`''` أو `0` أو `'all'`) تعني «بلا فلتر»، وهو ما
/// يجعل `copyWith` بلا أغلفة ولا أعلام مسح. المفتاح المتساوي يمنع إعادة بناء المزوّد بلا داعٍ.
/// Every field is non-nullable: the empty value (`''`, `0`, `'all'`) means "no filter", which keeps
/// `copyWith` free of sentinels and makes an unchanged filter a no-op for the provider.
class MessageFilter {
  /// all | pending | paused | sending | failed | unknown | sent | invalid | duplicate
  final String status;

  /// all | queue | archive
  final String source;

  /// all | phone | group
  final String destination;

  final String search;

  /// نطاق تاريخ الإنشاء
  /// The creation-date range.
  final String from;
  final String to;

  /// نطاق تاريخ التعديل/الإرسال (عمود UPDATED_AT في الطابور والأرشيف)
  /// The update/send date range (UPDATED_AT in both tables).
  final String updatedFrom;
  final String updatedTo;

  final int providerId;
  final int serviceId;
  final int minAttempts;

  /// all | yes | no
  final String hasFile;
  final String errorCode;

  /// created_at | id | mobile | attempts | status
  final String sort;

  /// asc | desc
  final String dir;

  const MessageFilter({
    this.status = 'all',
    this.source = 'all',
    this.destination = 'all',
    this.search = '',
    this.from = '',
    this.to = '',
    this.updatedFrom = '',
    this.updatedTo = '',
    this.providerId = 0,
    this.serviceId = 0,
    this.minAttempts = 0,
    this.hasFile = 'all',
    this.errorCode = '',
    this.sort = 'updated_at',
    this.dir = 'desc',
  });

  /// عدد الفلاتر النشطة (بلا الحالة والفرز) — شارة زر «تصفية»
  /// How many filters are active, excluding status and sort — the badge on the filter button.
  int get activeCount {
    var count = 0;
    if (search.trim().isNotEmpty) count++;
    if (from.isNotEmpty) count++;
    if (to.isNotEmpty) count++;
    if (updatedFrom.isNotEmpty) count++;
    if (updatedTo.isNotEmpty) count++;
    if (providerId > 0) count++;
    if (serviceId > 0) count++;
    if (minAttempts > 0) count++;
    if (hasFile != 'all') count++;
    if (errorCode.trim().isNotEmpty) count++;
    if (source != 'all') count++;
    if (destination != 'all') count++;
    if (sort != 'updated_at' || dir != 'desc') count++;

    return count;
  }

  MessageFilter copyWith({
    String? status,
    String? source,
    String? destination,
    String? search,
    String? from,
    String? to,
    String? updatedFrom,
    String? updatedTo,
    int? providerId,
    int? serviceId,
    int? minAttempts,
    String? hasFile,
    String? errorCode,
    String? sort,
    String? dir,
  }) {
    return MessageFilter(
      status: status ?? this.status,
      source: source ?? this.source,
      destination: destination ?? this.destination,
      search: search ?? this.search,
      from: from ?? this.from,
      to: to ?? this.to,
      updatedFrom: updatedFrom ?? this.updatedFrom,
      updatedTo: updatedTo ?? this.updatedTo,
      providerId: providerId ?? this.providerId,
      serviceId: serviceId ?? this.serviceId,
      minAttempts: minAttempts ?? this.minAttempts,
      hasFile: hasFile ?? this.hasFile,
      errorCode: errorCode ?? this.errorCode,
      sort: sort ?? this.sort,
      dir: dir ?? this.dir,
    );
  }

  /// مسح الفلاتر المتقدمة مع الإبقاء على الحالة والبحث والفرز
  /// Clear the advanced filters, keeping status, search, and sort.
  MessageFilter clearedAdvanced() => MessageFilter(
        status: status,
        search: search,
        sort: sort,
        dir: dir,
      );

  /// معاملات الاستعلام كما يقرأها الخادم
  /// The query parameters the server reads.
  Map<String, dynamic> toQuery({required int page, required int limit}) {
    return {
      'status': status,
      'source': source,
      if (destination != 'all') 'destination': destination,
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (from.isNotEmpty) 'created_from': from,
      if (to.isNotEmpty) 'created_to': to,
      if (updatedFrom.isNotEmpty) 'updated_from': updatedFrom,
      if (updatedTo.isNotEmpty) 'updated_to': updatedTo,
      if (providerId > 0) 'provider_id': providerId,
      if (serviceId > 0) 'service_id': serviceId,
      if (minAttempts > 0) 'min_attempts': minAttempts,
      if (hasFile != 'all') 'has_file': hasFile == 'yes' ? 1 : 0,
      if (errorCode.trim().isNotEmpty) 'error_code': errorCode.trim(),
      'sort': sort,
      'dir': dir,
      'page': page,
      'limit': limit,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is MessageFilter &&
      other.status == status &&
      other.source == source &&
      other.destination == destination &&
      other.search == search &&
      other.from == from &&
      other.to == to &&
      other.updatedFrom == updatedFrom &&
      other.updatedTo == updatedTo &&
      other.providerId == providerId &&
      other.serviceId == serviceId &&
      other.minAttempts == minAttempts &&
      other.hasFile == hasFile &&
      other.errorCode == errorCode &&
      other.sort == sort &&
      other.dir == dir;

  @override
  int get hashCode => Object.hash(
        status,
        source,
        destination,
        search,
        from,
        to,
        updatedFrom,
        updatedTo,
        providerId,
        serviceId,
        minAttempts,
        hasFile,
        errorCode,
        sort,
        dir,
      );
}
