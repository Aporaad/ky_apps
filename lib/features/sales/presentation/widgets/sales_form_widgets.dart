import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/sales_form_models.dart';
import '../../data/models/sales_parse.dart';

/// أدوات مشتركة بين نموذجَي الفاتورة والمردود: منتقي بحث عام، وسطر مسودة.
/// Shared pieces of the invoice and return forms: a generic search picker and a draft line row.

/// منتقي بحث عام (أصناف/عملاء) داخل لوحة سفلية — البحث مؤجَّل 300ms كما في بقية الميزة.
/// A generic search picker (items/customers) inside a bottom sheet — search is debounced 300ms
/// like the rest of the feature.
class SalesLookupSheet<T> extends ConsumerStatefulWidget {
  const SalesLookupSheet({
    super.key,
    required this.title,
    required this.hint,
    required this.loader,
    required this.labelOf,
    this.subtitleOf,
  });

  final String title;
  final String hint;
  final Future<List<T>> Function(String query, CancelToken token) loader;
  final String Function(T value) labelOf;
  final String? Function(T value)? subtitleOf;

  @override
  ConsumerState<SalesLookupSheet<T>> createState() =>
      _SalesLookupSheetState<T>();
}

class _SalesLookupSheetState<T> extends ConsumerState<SalesLookupSheet<T>> {
  final TextEditingController _search = TextEditingController();
  CancelToken? _cancel;

  List<T> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch(''));
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _fetch(String query) async {
    _cancel?.cancel();
    final token = CancelToken();
    _cancel = token;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await widget.loader(query, token);
      if (!mounted || token.isCancelled) return;
      setState(() {
        _items = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is DioException && CancelToken.isCancel(e)) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;

    return SafeArea(
      child: SizedBox(
        height: height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: (value) => _fetch(value),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surfaceSubtle,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.error),
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Text(
          'لا نتائج',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, index) {
        final item = _items[index];
        final subtitle = widget.subtitleOf?.call(item);

        return ListTile(
          dense: true,
          title: Text(
            widget.labelOf(item),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: subtitle == null || subtitle.isEmpty
              ? null
              : Text(subtitle, style: const TextStyle(fontSize: 11)),
          onTap: () => Navigator.pop<T>(context, item),
        );
      },
    );
  }
}

/// عرض منتقي البحث وإرجاع اختياره / show the picker and return the chosen value.
Future<T?> showSalesLookup<T>({
  required BuildContext context,
  required String title,
  required String hint,
  required Future<List<T>> Function(String query, CancelToken token) loader,
  required String Function(T value) labelOf,
  String? Function(T value)? subtitleOf,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => SalesLookupSheet<T>(
      title: title,
      hint: hint,
      loader: loader,
      labelOf: labelOf,
      subtitleOf: subtitleOf,
    ),
  );
}

/// سطر مسودة داخل النموذج: الصنف، الكمية، السعر، نسبة الخصم، الصافي، والحذف.
/// One draft line inside the form: item, quantity, price, discount rate, net and removal.
class SalesLineRow extends StatefulWidget {
  const SalesLineRow({
    super.key,
    required this.line,
    required this.index,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final SalesDraftLine line;
  final int index;
  final bool enabled;
  final void Function(SalesDraftLine line) onChanged;
  final VoidCallback onRemove;

  @override
  State<SalesLineRow> createState() => _SalesLineRowState();
}

class _SalesLineRowState extends State<SalesLineRow> {
  late final TextEditingController _qty =
      TextEditingController(text: _trim(widget.line.qty));
  late final TextEditingController _price =
      TextEditingController(text: _trim(widget.line.price));
  late final TextEditingController _rate =
      TextEditingController(text: _trim(widget.line.discountRate));

  static String _trim(double value) => value == value.truncateToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                  '${widget.index + 1}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  line.name,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                salesNumber(line.net),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                onPressed: widget.enabled ? widget.onRemove : null,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                color: AppColors.error,
                visualDensity: VisualDensity.compact,
                tooltip: 'حذف السطر',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _field(
                  label: 'الكمية',
                  controller: _qty,
                  onChanged: (v) => widget.onChanged(
                    line.copyWith(qty: double.tryParse(v) ?? 0),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _field(
                  label: 'السعر',
                  controller: _price,
                  onChanged: (v) => widget.onChanged(
                    line.copyWith(price: double.tryParse(v) ?? 0),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _field(
                  label: 'خصم %',
                  controller: _rate,
                  onChanged: (v) => widget.onChanged(
                    line.copyWith(discountRate: double.tryParse(v) ?? 0),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      controller: controller,
      enabled: widget.enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

/// حقل نصي موحّد داخل النموذجين / a uniform text field inside the two forms.
Widget salesFormField({
  required String label,
  TextEditingController? controller,
  String? hint,
  String? initialValue,
  bool enabled = true,
  TextInputType? keyboardType,
  ValueChanged<String>? onChanged,
  int maxLines = 1,
}) {
  final decoration = InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(fontSize: 11, color: AppColors.textMuted),
    hintStyle: const TextStyle(fontSize: 11, color: AppColors.textMuted),
    isDense: true,
    filled: true,
    fillColor: AppColors.surfaceSubtle,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  if (controller == null) {
    return TextFormField(
      initialValue: initialValue,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      decoration: decoration,
    );
  }

  return TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: keyboardType,
    maxLines: maxLines,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    decoration: decoration,
  );
}

/// بطاقة اختيار تفتح منتقي بحث وتُظهر القيمة الحالية.
/// A selection card that opens a search picker and shows the current value.
class SalesPickField extends StatelessWidget {
  const SalesPickField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon = Icons.search_rounded,
    this.enabled = true,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                  ),
                  Text(
                    value == null || value!.isEmpty ? 'اختر…' : value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: value == null ? AppColors.textMuted : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}
