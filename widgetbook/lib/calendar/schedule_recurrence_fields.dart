import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_recurrence_fields.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

enum _Sample {
  none,
  weekly,
  everyTwoWeeks,
  until,
  count,
  unknownRule,
  loading,
  failed,
}

@widgetbook.UseCase(
  name: '반복·종료 칸',
  type: ScheduleRecurrenceFields,
  path: '[달력]/반복',
)
Widget scheduleRecurrenceFields(BuildContext context) {
  final knobs = context.knobs;
  final sample = knobs.object.dropdown(
    label: '반복',
    options: _Sample.values,
    initialOption: _Sample.weekly,
    labelBuilder: (sample) => switch (sample) {
      _Sample.none => '반복 안 함',
      _Sample.weekly => '매주 그 요일',
      _Sample.everyTwoWeeks => '직접 설정(2주마다 월·수)',
      _Sample.until => '날짜까지',
      _Sample.count => '횟수만큼',
      _Sample.unknownRule => '폼으로 고를 수 없는 규칙(매월 둘째 화요일)',
      _Sample.loading => '원본 일정을 불러오는 중',
      _Sample.failed => '원본 일정을 불러오지 못함',
    },
  );
  final occurrence = knobs.boolean(
    label: '반복 일정의 한 날짜',
    description: '반복 일정의 한 날짜를 고칠 때는 반복이 모든 날짜에 적용된다고 칸 아래에 늘 보인다',
  );
  final ScheduleRecurrence? value = switch (sample) {
    _Sample.none => const NoRecurrence(),
    _Sample.weekly => const RepeatRule(RecurrenceFreq.weekly),
    _Sample.everyTwoWeeks => const RepeatRule(
      RecurrenceFreq.weekly,
      interval: 2,
      weekdays: {DateTime.monday, DateTime.wednesday},
    ),
    _Sample.until => RepeatRule(
      RecurrenceFreq.weekly,
      end: RecurrenceUntil(DateTime(2026, 6, 30)),
    ),
    _Sample.count => const RepeatRule(
      RecurrenceFreq.daily,
      end: RecurrenceCount(10),
    ),
    _Sample.unknownRule => const RawRecurrence('FREQ=MONTHLY;BYDAY=2TU', null),
    _Sample.loading || _Sample.failed => null,
  };
  // 2026년 3월 2일 월요일 10시에 시작하는 일정. 앱에서는 일정 입력 시트의 시간 칸 아래에 놓인다
  return ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ScheduleRecurrenceFields(
          value: value,
          anchor: DateTime(2026, 3, 2, 10),
          onChanged: (_) {},
          helperText: occurrence ? '모든 반복 일정에 적용' : null,
          errorText: sample == _Sample.failed ? '반복을 불러오지 못했습니다' : null,
        ),
      ),
    ),
  );
}
