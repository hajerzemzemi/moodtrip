import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../models/mood.dart';

class BudgetSelector extends StatelessWidget {
  const BudgetSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final Budget value;
  final ValueChanged<Budget> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final budget in Budget.values)
        ChoicePill(
          label: budget.label,
          selected: budget == value,
          onTap: () => onChanged(budget),
        ),
    ],
  );
}
