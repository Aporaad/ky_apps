import 'package:flutter/material.dart';

import '../../data/models/finance_list_query.dart';

typedef FinanceSortResult = ({FinanceSortField field, bool descending});

class FinanceSortSheet extends StatefulWidget {
  final FinanceListQuery query;
  final bool allowName;
  const FinanceSortSheet({
    super.key,
    required this.query,
    this.allowName = false,
  });
  @override
  State<FinanceSortSheet> createState() => _FinanceSortSheetState();
}

class _FinanceSortSheetState extends State<FinanceSortSheet> {
  late FinanceSortField _field = widget.query.sort;
  late bool _descending = widget.query.descending;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('ترتيب النتائج', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final field in FinanceSortField.values)
                if (widget.allowName || field != FinanceSortField.name)
                  ChoiceChip(
                    label: Text(field.label),
                    selected: field == _field,
                    onSelected: (_) => setState(() => _field = field),
                  ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('ترتيب تنازلي'),
            value: _descending,
            onChanged: (value) => setState(() => _descending = value),
          ),
          FilledButton(
            onPressed:
                () => Navigator.pop<FinanceSortResult>(context, (
                  field: _field,
                  descending: _descending,
                )),
            child: const Text('تطبيق الترتيب'),
          ),
        ],
      ),
    ),
  );
}
