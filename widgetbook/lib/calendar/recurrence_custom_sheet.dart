import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_custom_sheet.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../shared/samples_shared.dart';

@widgetbook.UseCase(
  name: '반복 직접 설정 시트',
  type: RecurrenceCustomSheet,
  path: '[달력]/반복',
)
Widget recurrenceCustomSheet(BuildContext context) {
  final freq = context.knobs.object.dropdown(
    label: '처음 단위',
    description: '매주면 요일 칩이 나온다. 고른 요일이 없으면 시작 요일(월)이 골라져 있다',
    options: RecurrenceFreq.values,
    initialOption: RecurrenceFreq.weekly,
    labelBuilder: (freq) => switch (freq) {
      RecurrenceFreq.daily => '일',
      RecurrenceFreq.weekly => '주',
      RecurrenceFreq.monthly => '개월',
      RecurrenceFreq.yearly => '년',
    },
  );
  final interval = context.knobs.int.slider(
    label: '처음 간격',
    initialValue: 2,
    min: 1,
    max: 12,
  );
  // 2026년 3월 2일 월요일 10시에 시작하는 일정. 앱에서는 반복 칸의 직접 설정을 고르면 올라온다
  return SheetPreview(
    child: RecurrenceCustomSheet(
      key: ValueKey((freq, interval)),
      initial: RepeatRule(
        freq,
        interval: interval,
        weekdays: freq == RecurrenceFreq.weekly
            ? {DateTime.monday, DateTime.wednesday}
            : const {},
      ),
      anchor: DateTime(2026, 3, 2, 10),
    ),
  );
}
