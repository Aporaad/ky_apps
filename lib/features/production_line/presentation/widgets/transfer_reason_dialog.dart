import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/production_models.dart';

/// يفتح نافذة السبب، وتبقى مفتوحة عند رفض الخادم برسالة واضحة
/// Opens the reason dialog and keeps it open when the server returns an error.
Future<bool?> showTransferReasonDialog({
  required BuildContext context,
  required ProductionDistributedFabric fabric,
  required ProductionWorker oldCutter,
  required ProductionWorker newCutter,
  required Future<String?> Function(String reason) onConfirm,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _TransferReasonDialog(
      fabric: fabric,
      oldCutter: oldCutter,
      newCutter: newCutter,
      onConfirm: onConfirm,
    ),
  );
}

class _TransferReasonDialog extends StatefulWidget {
  final ProductionDistributedFabric fabric;
  final ProductionWorker oldCutter;
  final ProductionWorker newCutter;
  final Future<String?> Function(String reason) onConfirm;

  const _TransferReasonDialog({
    required this.fabric,
    required this.oldCutter,
    required this.newCutter,
    required this.onConfirm,
  });

  @override
  State<_TransferReasonDialog> createState() => _TransferReasonDialogState();
}

class _TransferReasonDialogState extends State<_TransferReasonDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _reasonController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    String? error;
    try {
      error = await widget.onConfirm(_reasonController.text.trim());
    } catch (exception) {
      error = exception.toString();
    }

    if (!mounted) return;
    setState(() => _busy = false);

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final subtitle = [
      if ((widget.fabric.styleName ?? '').trim().isNotEmpty)
        widget.fabric.styleName!.trim(),
      if ((widget.fabric.custName ?? '').trim().isNotEmpty)
        widget.fabric.custName!.trim(),
    ].join(' / ');

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: media.height * 0.8),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تأكيد تحويل القماش',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'تحويل الطلب الفرعي ${widget.fabric.ohdid}'
                    '${subtitle.isEmpty ? '' : ' — $subtitle'}\n'
                    'من ${widget.oldCutter.name} إلى ${widget.newCutter.name}',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.55,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('transfer-reason'),
                  controller: _reasonController,
                  enabled: !_busy,
                  maxLength: 100,
                  maxLines: 3,
                  minLines: 2,
                  textDirection: TextDirection.rtl,
                  textInputAction: TextInputAction.newline,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'سبب التحويل مطلوب'
                      : null,
                  decoration: InputDecoration(
                    labelText: 'سبب التحويل',
                    hintText: 'اكتب سبب التحويل (إلزامي)',
                    alignLabelWithHint: true,
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _error!,
                    key: const ValueKey('transfer-error'),
                    style: TextStyle(fontSize: 11, color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('confirm-transfer'),
                        onPressed: _busy ? null : _submit,
                        icon: _busy
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 17),
                        label: const Text(
                          'تأكيد التحويل',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
