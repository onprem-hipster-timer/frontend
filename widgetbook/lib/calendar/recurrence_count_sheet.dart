import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_count_sheet.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../shared/samples_shared.dart';

@widgetbook.UseCase(
  name: '반복 횟수 시트',
  type: RecurrenceCountSheet,
  path: '[달력]/반복',
)
Widget recurrenceCountSheet(BuildContext context) {
  final initial = context.knobs.int.slider(
    label: '처음 횟수',
    description: '종료를 처음 횟수로 고르면 10회에서 시작하고, 이미 횟수가 있으면 그 수에서 시작한다',
    initialValue: 10,
    min: 1,
    max: 999,
  );
  // 앱에서는 일정 입력 시트의 종료 칸에서 횟수 지정을 고르면 올라온다
  return SheetPreview(
    child: RecurrenceCountSheet(key: ValueKey(initial), initial: initial),
  );
}
