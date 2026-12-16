import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_stepper.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '숫자 고르기', type: RecurrenceStepper, path: '[달력]/반복')
Widget recurrenceStepper(BuildContext context) {
  final knobs = context.knobs;
  final value = knobs.int.slider(
    label: '값',
    description: '1이면 빼기, 최댓값이면 더하기를 누를 수 없다',
    initialValue: 2,
    min: 1,
    max: 99,
  );
  final count = knobs.boolean(
    label: '횟수',
    description: '켜면 반복 횟수 시트처럼 숫자 뒤에 회를 붙인다',
  );
  // 앱에서는 직접 설정·반복 횟수 시트 안, 좌우 여백 24 안쪽에 놓인다
  return ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: RecurrenceStepper(
          label: count ? '횟수' : '간격',
          value: value,
          unit: count ? '회' : '',
          onChanged: (_) {},
        ),
      ),
    ),
  );
}
