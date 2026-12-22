import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/arabic_encoding_utils.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../data/models/service_notification_model.dart';
import '../../../providers/notification_admin_provider.dart';

class NotificationComposeScreen extends ConsumerStatefulWidget {
  const NotificationComposeScreen({this.editing, super.key});

  final ServiceNotificationModel? editing;

  @override
  ConsumerState<NotificationComposeScreen> createState() =>
      _NotificationComposeScreenState();
}

class _NotificationComposeScreenState
    extends ConsumerState<NotificationComposeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _refTypeCtrl = TextEditingController();
  final _refIdCtrl = TextEditingController();

  String _sendMode = 'queue'; // 'direct' | 'queue'
  String _eventType = 'GENERIC';
  int? _selectedUserId;
  String _selectedUserName = '';
  String? _selectedAccNo;
  bool _submitting = false;
  List<Map<String, dynamic>> _users = const [];
  bool _loadingUsers = true;

  static const _eventTypes = <String, String>{
    'GENERIC': 'عام (GENERIC)',
    'INVOICE_CREATED': 'إنشاء فاتورة',
    'INVOICE_UPDATED': 'تحديث فاتورة',
    'ENTRY_CREATED': 'إنشاء قيد',
    'VOUCHER_CREATED': 'إنشاء سند',
  };

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _titleCtrl.text = e.title;
      _bodyCtrl.text = e.body;
      _selectedAccNo = e.targetAccNo;
      _refTypeCtrl.text = e.refType ?? '';
      _refIdCtrl.text = e.refId?.toString() ?? '';
      _eventType = _eventTypes.containsKey(e.eventType)
          ? e.eventType
          : 'GENERIC';
      _selectedUserId = e.targetUserId;
      _selectedUserName = e.targetUserName;
    }
    _loadUsers();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _refTypeCtrl.dispose();
    _refIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      final dio = ref.read(dioClientProvider).dio;
      final res = await dio.get(
        '/users',
        queryParameters: {'per_page': 200},
      );
      final body = res.data as Map<String, dynamic>;
      final list = (body['data'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _users = list.whereType<Map<String, dynamic>>().toList();
        _loadingUsers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingUsers = false);
    }
  }

  Future<void> _pickUser() async {
    if (_loadingUsers) return;
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => _UserPickerDialog(users: _users),
    );
    if (picked == null || !mounted) return;
    final id =
        int.tryParse(
          (picked['user_id'] ?? picked['USER_ID'] ?? '').toString(),
        ) ??
        0;
    final nameAr = ArabicEncodingUtils.fix(
      (picked['user_name_ar'] ??
              picked['USER_NAME_AR'] ??
              picked['user_name_en'] ??
              picked['USER_NAME_EN'] ??
              '')
          .toString(),
    );
    final accNo = (picked['acc_no'] ?? picked['ACC_NO'])?.toString();
    setState(() {
      _selectedUserId = id;
      _selectedUserName = nameAr.isNotEmpty ? '$nameAr (#$id)' : '#$id';
      _selectedAccNo = (accNo != null && accNo.trim().isNotEmpty)
          ? accNo.trim()
          : null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار المستخدم المستهدف')),
      );
      return;
    }
    setState(() => _submitting = true);
    final repo = ref.read(notificationAdminRepositoryProvider);
    final res = widget.editing != null
        ? await repo.updateNotification(
            widget.editing!.notifId,
            targetUserId: _selectedUserId!,
            targetAccNo: _selectedAccNo,
            title: _titleCtrl.text.trim(),
            body: _bodyCtrl.text.trim(),
            eventType: _eventType,
          )
        : await repo.createNotification(
            sendMode: _sendMode,
            targetUserId: _selectedUserId!,
            targetAccNo: _selectedAccNo,
            title: _titleCtrl.text.trim(),
            body: _bodyCtrl.text.trim(),
            eventType: _eventType,
            refType: _refTypeCtrl.text.trim(),
            refId: int.tryParse(_refIdCtrl.text.trim()),
          );

    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.notifications_active_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isEdit ? 'تعديل إشعار' : 'إرسال إشعار جديد',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (!isEdit) ...[
                    const Text(
                      'طريقة الإرسال',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'queue',
                          icon: Icon(Icons.schedule_send_outlined),
                          label: Text('إدراج في الطابور'),
                        ),
                        ButtonSegment(
                          value: 'direct',
                          icon: Icon(Icons.send_outlined),
                          label: Text('إرسال مباشر'),
                        ),
                      ],
                      selected: {_sendMode},
                      onSelectionChanged: (s) =>
                          setState(() => _sendMode = s.first),
                    ),
                    const SizedBox(height: 14),
                  ],
                  InkWell(
                    onTap: _loadingUsers ? null : _pickUser,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'المستخدم المستهدف *',
                        border: const OutlineInputBorder(),
                        suffixIcon: _loadingUsers
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : const Icon(Icons.search),
                      ),
                      child: Text(
                        _selectedUserName.isNotEmpty
                            ? _selectedUserName
                            : (_loadingUsers
                                  ? 'جاري تحميل المستخدمين...'
                                  : 'اضغط لاختيار المستخدم'),
                        style: TextStyle(
                          color: _selectedUserName.isNotEmpty
                              ? null
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _eventType,
                    decoration: const InputDecoration(
                      labelText: 'نوع الحدث',
                      border: OutlineInputBorder(),
                    ),
                    items: _eventTypes.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _eventType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الإشعار *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bodyCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'نص الإشعار *',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                  ),
                  if (!isEdit) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _refTypeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'نوع المرجع (اختياري)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _refIdCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'رقم المرجع (اختياري)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send),
                        label: Text(isEdit ? 'حفظ التعديلات' : 'تنفيذ الإرسال'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserPickerDialog extends StatefulWidget {
  const _UserPickerDialog({required this.users});

  final List<Map<String, dynamic>> users;

  @override
  State<_UserPickerDialog> createState() => _UserPickerDialogState();
}

class _UserPickerDialogState extends State<_UserPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.users.where((u) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      final id = (u['user_id'] ?? u['USER_ID'] ?? '').toString();
      final nameAr = ArabicEncodingUtils.fix(
        (u['user_name_ar'] ?? u['USER_NAME_AR'] ?? '').toString(),
      ).toLowerCase();
      final nameEn = (u['user_name_en'] ?? u['USER_NAME_EN'] ?? '')
          .toString()
          .toLowerCase();
      return id.contains(q) || nameAr.contains(q) || nameEn.contains(q);
    }).toList();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'اختيار المستخدم المستهدف',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'ابحث بالاسم أو الرقم...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('لا توجد نتائج'))
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final u = filtered[i];
                          final id =
                              (u['user_id'] ?? u['USER_ID'] ?? '').toString();
                          final nameAr = ArabicEncodingUtils.fix(
                            (u['user_name_ar'] ??
                                    u['USER_NAME_AR'] ??
                                    u['user_name_en'] ??
                                    u['USER_NAME_EN'] ??
                                    '')
                                .toString(),
                          );
                          final accNo =
                              (u['acc_no'] ?? u['ACC_NO'])?.toString();
                          return ListTile(
                            title: Text('$nameAr (#$id)', softWrap: true),
                            subtitle: (accNo != null && accNo.isNotEmpty)
                                ? Text('رقم الحساب: $accNo')
                                : null,
                            onTap: () => Navigator.pop(context, u),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
