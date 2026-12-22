import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/message_model.dart';
import '../../data/repositories/service_result.dart';

/// نافذة تعديل رسالة — كل حقولها، وتُغلق بنجاح الحفظ
/// The message edit dialog — every field, closing on a successful save.
///
/// لرسالة مؤرشفة يكون الزر «حفظ وإعادة الإرسال» لأن الأرشيف نهائي: الحفظ يُنشئ صف طابور جديداً
/// بالتعديلات (الخادم يقرّر ذلك من مصدر الصف، والواجهة تسمّي الزر بصدق).
/// For an archived message the button reads "save and resend" because the archive is final: the save
/// creates a new queue row with the edits.
class MessageEditDialog extends StatefulWidget {
  const MessageEditDialog({
    required this.message,
    required this.isWhatsapp,
    required this.onSubmit,
    super.key,
  });

  final MessageModel message;
  final bool isWhatsapp;
  final Future<ServiceResult> Function(Map<String, dynamic> payload) onSubmit;

  @override
  State<MessageEditDialog> createState() => _MessageEditDialogState();
}

class _MessageEditDialogState extends State<MessageEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _text;
  late final TextEditingController _mobile;
  late final TextEditingController _customer;
  late final TextEditingController _providerId;
  late final TextEditingController _serviceId;
  late final TextEditingController _fileName;
  late final TextEditingController _filePath;
  late final TextEditingController _fileType;
  late final TextEditingController _caption;

  bool _saving = false;
  Map<String, dynamic> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    final m = widget.message;
    _text = TextEditingController(text: m.messageText);
    _mobile = TextEditingController(text: m.mobileNo ?? '');
    _customer = TextEditingController(text: m.customerName ?? '');
    _providerId = TextEditingController(text: m.providerId?.toString() ?? '');
    _serviceId = TextEditingController(text: m.serviceId?.toString() ?? '');
    _fileName = TextEditingController(text: m.fileName ?? '');
    _filePath = TextEditingController(text: m.filePath ?? '');
    _fileType = TextEditingController(text: m.fileType ?? '');
    _caption = TextEditingController(text: m.caption ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _text,
      _mobile,
      _customer,
      _providerId,
      _serviceId,
      _fileName,
      _filePath,
      _fileType,
      _caption,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _errorOf(String key) {
    final value = _serverErrors[key];
    if (value is List && value.isNotEmpty) return value.first.toString();
    if (value is String) return value;
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _serverErrors = const {};
    });

    final isGroup = widget.message.isGroup;
    final payload = <String, dynamic>{
      'msg_text': _text.text.trim(),
      // رسالة المجموعة: نحافظ على GROUP_ID ولا نرسل MOBILE_NO صفرياً كأنه رقم
      // Group message: keep GROUP_ID and never send a zero MOBILE_NO as if it were a phone.
      if (isGroup && widget.message.groupId != null) 'group_id': widget.message.groupId,
      if (!isGroup && _mobile.text.trim().isNotEmpty) 'mobile_no': _mobile.text.trim(),
      'customer_name': _customer.text.trim(),
      if (_providerId.text.trim().isNotEmpty) 'provider_id': int.tryParse(_providerId.text.trim()),
      if (_serviceId.text.trim().isNotEmpty) 'service_id': int.tryParse(_serviceId.text.trim()),
      if (widget.isWhatsapp) ...{
        'file_path': _filePath.text.trim(),
        'file_name': _fileName.text.trim(),
        'file_type': _fileType.text.trim(),
        'caption': _caption.text.trim(),
      },
    };

    final result = await widget.onSubmit(payload);
    if (!mounted) return;

    setState(() => _saving = false);

    if (result.success) {
      Navigator.pop(context, true);
      return;
    }

    final body = result.data;
    if (body is Map && body['errors'] is Map) {
      setState(() => _serverErrors = Map<String, dynamic>.from(body['errors'] as Map));
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final isArchive = widget.message.isFromArchive;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('نص الرسالة *'),
          TextFormField(
            controller: _text,
            minLines: 3,
            maxLines: 8,
            maxLength: 4000,
            decoration: InputDecoration(
              isDense: true,
              errorText: _errorOf('msg_text'),
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'نص الرسالة مطلوب' : null,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label(widget.message.isGroup ? 'المجموعة' : 'رقم الجوال'),
                    if (widget.message.isGroup)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          '${widget.message.groupName ?? 'مجموعة'} (#${widget.message.groupId ?? '—'})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      )
                    else
                      TextFormField(
                        controller: _mobile,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(isDense: true, errorText: _errorOf('mobile_no')),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label(widget.message.isGroup ? 'اسم المجموعة' : 'اسم العميل'),
                    TextFormField(
                      controller: _customer,
                      decoration: InputDecoration(
                        isDense: true,
                        errorText: _errorOf('customer_name'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('معرّف المزوّد'),
                    TextFormField(
                      controller: _providerId,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        isDense: true,
                        errorText: _errorOf('provider_id'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('معرّف الخدمة'),
                    TextFormField(
                      controller: _serviceId,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(isDense: true, errorText: _errorOf('service_id')),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.isWhatsapp) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            const Text('المرفق (اختياري)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _fileField(_fileName, 'اسم الملف', 'file_name')),
                const SizedBox(width: 10),
                Expanded(child: _fileField(_fileType, 'النوع (IMAGE/PDF…)', 'file_type')),
              ],
            ),
            const SizedBox(height: 8),
            _fileField(_filePath, 'مسارات الملف', 'file_path'),
            const SizedBox(height: 8),
            _fileField(_caption, 'التعليق (Caption)', 'caption'),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(isArchive ? Icons.replay_rounded : Icons.save_rounded, size: 18),
                  label: Text(
                    _saving
                        ? 'جارٍ الحفظ…'
                        : (isArchive ? 'حفظ وإعادة الإرسال' : 'حفظ التعديلات'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fileField(TextEditingController controller, String label, String key) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(isDense: true, errorText: _errorOf(key)),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text(text, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      );
}
