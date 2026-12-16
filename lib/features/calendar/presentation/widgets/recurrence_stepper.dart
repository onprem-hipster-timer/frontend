import 'package:material_ui/material_ui.dart';

/// [label] 옆에 숫자 [value]와 빼기·더하기 버튼을 둔다. [min]~[max] 밖으로는 못 간다
class RecurrenceStepper extends StatelessWidget {
  const RecurrenceStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 99,
    this.unit = '',
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  /// 숫자 뒤에 붙이는 말(예: 회)
  final String unit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: textTheme.titleSmall)),
        IconButton.outlined(
          tooltip: '$label 줄이기',
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 56),
          child: Text(
            '$value$unit',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        ),
        IconButton.outlined(
          tooltip: '$label 늘리기',
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
