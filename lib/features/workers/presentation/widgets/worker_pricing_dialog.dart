// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/worker_model.dart';
import '../../data/models/worker_pricing_model.dart';
import '../providers/worker_pricing_lookups_provider.dart';
import '../providers/worker_pricing_provider.dart';

/// نافذة إضافة/تعديل تسعيرة؛ الحفظ يضيف التغيير إلى قائمة مؤقتة فقط.
/// Add/edit pricing dialog; save stages a local mutation only.
class WorkerPricingDialog extends ConsumerStatefulWidget {
  const WorkerPricingDialog({
    required this.workerType,
    required this.workerId,
    required this.pricingKey,
    this.existing,
    super.key,
  });

  final WorkerType workerType;
  final int? workerId;
  final (WorkerType, int?) pricingKey;
  final WorkerPricingModel? existing;

  @override
  ConsumerState<WorkerPricingDialog> createState() =>
      _WorkerPricingDialogState();
}

class _WorkerPricingDialogState extends ConsumerState<WorkerPricingDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _seqCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _cost1Ctrl;
  late final TextEditingController _cost2Ctrl;
  late final TextEditingController _cost3Ctrl;
  late final TextEditingController _notesCtrl;
  int? _requestType;
  int? _styleNo;
  String _styleName = '';
  bool _seqInitialized = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final notifier = ref.read(
      workerPricingProvider(widget.pricingKey).notifier,
    );
    _seqCtrl = TextEditingController(
      text: '${existing?.seq ?? notifier.suggestedSeq}',
    );
    _priceCtrl = TextEditingController(
      text: existing?.piecePrice.toString() ?? '',
    );
    _cost1Ctrl = TextEditingController(
      text: existing?.addCost1?.toString() ?? '0',
    );
    _cost2Ctrl = TextEditingController(
      text: existing?.addCost2?.toString() ?? '0',
    );
    _cost3Ctrl = TextEditingController(
      text: existing?.addCost3?.toString() ?? '0',
    );
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    _requestType = existing?.requestType;
    _styleNo = existing?.styleNo;
    _styleName = existing?.styleName ?? '';
  }

  @override
  void dispose() {
    _seqCtrl.dispose();
    _priceCtrl.dispose();
    _cost1Ctrl.dispose();
    _cost2Ctrl.dispose();
    _cost3Ctrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double? _number(String value) =>
      value.trim().isEmpty ? null : double.tryParse(value.trim());

  void _save() {
    if (!_formKey.currentState!.validate() ||
        _requestType == null ||
        _styleNo == null)
      return;
    final pricing = WorkerPricingModel(
      seq: int.tryParse(_seqCtrl.text) ?? 0,
      workerNo: widget.workerId ?? 0,
      requestType: _requestType!,
      styleNo: _styleNo!,
      styleName: _styleName,
      piecePrice: _number(_priceCtrl.text) ?? 0,
      addCost1:
          widget.workerType == WorkerType.tailor
              ? (_number(_cost1Ctrl.text) ?? 0)
              : null,
      addCost2:
          widget.workerType == WorkerType.tailor
              ? (_number(_cost2Ctrl.text) ?? 0)
              : null,
      addCost3:
          widget.workerType == WorkerType.tailor
              ? (_number(_cost3Ctrl.text) ?? 0)
              : null,
      notes: _notesCtrl.text.trim(),
    );
    final notifier = ref.read(
      workerPricingProvider(widget.pricingKey).notifier,
    );
    if (widget.existing == null) {
      notifier.stageCreate(pricing);
    } else {
      notifier.stageUpdate(pricing);
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final lookups = ref.watch(workerPricingLookupsProvider(widget.workerType));
    final size = MediaQuery.sizeOf(context);
    final width = size.width < 640 ? size.width * 0.92 : 600.0;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      title: Text(widget.existing == null ? 'إضافة تسعيرة' : 'تعديل التسعيرة'),
      content: SizedBox(
        width: width,
        child: lookups.when(
          loading:
              () => const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
          error:
              (error, stack) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('تعذر تحميل القوائم: $error'),
                  TextButton(
                    onPressed:
                        () => ref.invalidate(
                          workerPricingLookupsProvider(widget.workerType),
                        ),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
          data: (data) => _buildForm(data),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton.icon(
          onPressed: lookups.hasValue ? _save : null,
          icon: const Icon(Icons.save_outlined),
          label: const Text('حفظ'),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> _availableModels(
    List<Map<String, dynamic>> models,
    List<WorkerPricingModel> existingRows,
    int? requestType,
  ) {
    if (requestType == null) return models;
    final usedStyleNos =
        existingRows
            .where((row) => row.requestType == requestType)
            .map((row) => row.styleNo)
            .toSet();
    final existing = widget.existing;
    if (existing != null && existing.requestType == requestType) {
      usedStyleNos.remove(existing.styleNo);
    }
    return models.where((row) {
      final no = _asInt(row['TYPE_NO'] ?? row['type_no']);
      return no != null && !usedStyleNos.contains(no);
    }).toList();
  }

  Widget _buildForm(Map<String, dynamic> data) {
    final requestTypes = _maps(data['request_types']);
    final models = _maps(data['model_types']);
    final pricingRows =
        ref.watch(workerPricingProvider(widget.pricingKey)).rows;
    if (!_seqInitialized && widget.existing == null) {
      final nextSeq = _asInt(data['next_seq']);
      if (nextSeq != null) {
        final stagedCreates =
            ref
                .read(workerPricingProvider(widget.pricingKey))
                .pending
                .where((entry) => entry.type == PricingMutationType.create)
                .length;
        _seqCtrl.text = '${nextSeq + stagedCreates}';
      }
      _seqInitialized = true;
    }
    if (_requestType == null && requestTypes.isNotEmpty)
      _requestType = _asInt(
        requestTypes.first['GROUP_NO'] ?? requestTypes.first['group_no'],
      );
    final availableModels = _availableModels(models, pricingRows, _requestType);
    final styleStillValid =
        _styleNo != null &&
        availableModels.any(
          (row) => _asInt(row['TYPE_NO'] ?? row['type_no']) == _styleNo,
        );
    if (!styleStillValid) {
      if (availableModels.isNotEmpty) {
        _styleNo = _asInt(
          availableModels.first['TYPE_NO'] ?? availableModels.first['type_no'],
        );
        _styleName = _text(
          availableModels.first['TYPE_NAME'] ??
              availableModels.first['type_name'],
        );
      } else {
        _styleNo = null;
        _styleName = '';
      }
    }
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _seqCtrl,
              readOnly: true,
              enabled: false,
              decoration: const InputDecoration(labelText: 'التسلسل'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: _requestType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'نوع الطلب *'),
              items:
                  requestTypes.map((row) {
                    final no = _asInt(row['GROUP_NO'] ?? row['group_no']);
                    final name = _text(row['GROUP_NAME'] ?? row['group_name']);
                    return DropdownMenuItem(
                      value: no,
                      child: Text('$no – $name', softWrap: true),
                    );
                  }).toList(),
              onChanged: (value) {
                final nextModels = _availableModels(models, pricingRows, value);
                setState(() {
                  _requestType = value;
                  final stillAvailable =
                      _styleNo != null &&
                      nextModels.any(
                        (row) =>
                            _asInt(row['TYPE_NO'] ?? row['type_no']) ==
                            _styleNo,
                      );
                  if (!stillAvailable) {
                    if (nextModels.isNotEmpty) {
                      _styleNo = _asInt(
                        nextModels.first['TYPE_NO'] ??
                            nextModels.first['type_no'],
                      );
                      _styleName = _text(
                        nextModels.first['TYPE_NAME'] ??
                            nextModels.first['type_name'],
                      );
                    } else {
                      _styleNo = null;
                      _styleName = '';
                    }
                  }
                });
              },
              validator: (value) => value == null ? 'نوع الطلب مطلوب' : null,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: _styleNo,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'الموديل *'),
              hint:
                  availableModels.isEmpty
                      ? const Text(
                        'جميع الموديلات مسجلة مسبقاً لنوع الطلب هذا',
                        overflow: TextOverflow.ellipsis,
                      )
                      : null,
              items:
                  availableModels.map((row) {
                    final no = _asInt(row['TYPE_NO'] ?? row['type_no']);
                    final name = _text(row['TYPE_NAME'] ?? row['type_name']);
                    return DropdownMenuItem(
                      value: no,
                      child: Text('$no – $name', softWrap: true),
                    );
                  }).toList(),
              onChanged:
                  availableModels.isEmpty
                      ? null
                      : (value) {
                        final row =
                            availableModels
                                .where(
                                  (item) =>
                                      _asInt(
                                        item['TYPE_NO'] ?? item['type_no'],
                                      ) ==
                                      value,
                                )
                                .firstOrNull;
                        setState(() {
                          _styleNo = value;
                          _styleName =
                              row == null
                                  ? ''
                                  : _text(row['TYPE_NAME'] ?? row['type_name']);
                        });
                      },
              validator: (value) => value == null ? 'الموديل مطلوب' : null,
            ),
            const SizedBox(height: 10),
            _amountField(_priceCtrl, 'سعر القطعة *', required: true),
            if (widget.workerType == WorkerType.tailor) ...[
              const SizedBox(height: 10),
              _amountField(_cost1Ctrl, 'أجور 1'),
              const SizedBox(height: 10),
              _amountField(_cost2Ctrl, 'أجور 2'),
              const SizedBox(height: 10),
              _amountField(_cost3Ctrl, 'أجور 3'),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              minLines: 2,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'ملاحظة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountField(
    TextEditingController controller,
    String label, {
    bool required = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        if (value == null || value.trim().isEmpty)
          return required ? 'هذا الحقل مطلوب' : null;
        final number = double.tryParse(value.trim());
        if (number == null || number < 0)
          return 'أدخل رقماً يساوي صفراً أو أكبر';
        return null;
      },
    );
  }

  List<Map<String, dynamic>> _maps(dynamic value) =>
      (value as List? ?? const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

  int? _asInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value');

  String _text(dynamic value) => value?.toString() ?? '';
}
