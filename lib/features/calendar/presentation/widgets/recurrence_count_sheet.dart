import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_stepper.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 반복 횟수를 고르는 시트. 확인하면 고른 횟수로 닫힌다
class RecurrenceCountSheet extends StatefulWidget {
  const RecurrenceCountSheet({super.key, required this.initial});

  final int initial;

  @override
  State<RecurrenceCountSheet> createState() => _RecurrenceCountSheetState();
}

class _RecurrenceCountSheetState extends State<RecurrenceCountSheet> {
  late var _count = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AppFormSheet(
      title: '반복 횟수',
      actions: AppFormActionBar(
        submitLabel: '확인',
        onSubmit: () => Navigator.of(context).pop(_count),
      ),
      children: [
        RecurrenceStepper(
          label: '횟수',
          value: _count,
          max: 999,
          unit: '회',
          onChanged: (count) => setState(() => _count = count),
        ),
      ],
    );
  }
}
