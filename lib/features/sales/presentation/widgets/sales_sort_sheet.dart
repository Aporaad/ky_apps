import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// خيار فرز واحد: مفتاح الخادم + تسمية عربية. / one sort option: the server key and a label.
typedef SalesSortOption = ({String key, String label});

/// نتيجة لوحة الفرز: المفتاح المختار واتجاهه. / the sort sheet result: key and direction.
typedef SalesSortResult = ({String key, bool desc});

/// لوحة فرز مشتركة للفواتير والمردودات — الحقل والاتجاه معاً.
/// A shared sort sheet for invoices and returns — field and direction together.
class SalesSortSheet extends StatefulWidget {
  final List<SalesSortOption> options;
  final String currentKey;
  final bool desc;

  const SalesSortSheet({
    super.key,
    required this.options,
    required this.currentKey,
    required this.desc,
  });

  @override
  State<SalesSortSheet> createState() => _SalesSortSheetState();
}

class _SalesSortSheetState extends State<SalesSortSheet> {
  late String _key = widget.currentKey;
  late bool _desc = widget.desc;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('تنازلي')),
                      ButtonSegment(value: false, label: Text('تصاعدي')),
                    ],
                    selected: {_desc},
                    onSelectionChanged: (s) => setState(() => _desc = s.first),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final option in widget.options)
                  RadioListTile<String>(
                    value: option.key,
                    groupValue: _key,
                    title: Text(option.label, style: const TextStyle(fontSize: 13.5)),
                    onChanged: (v) => setState(() => _key = v ?? _key),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(context, (key: _key, desc: _desc)),
                child: const Text('تطبيق الفرز'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
