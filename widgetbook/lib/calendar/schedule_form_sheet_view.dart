import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_form_sheet_view.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'package:momeet_widgetbook/todo/samples_todo.dart';

import '../shared/samples_shared.dart';
import 'samples_plan.dart';

@widgetbook.UseCase(name: '일정 입력 시트', type: ScheduleFormSheetView, path: '[달력]')
Widget scheduleFormSheetView(BuildContext context) {
  final knobs = context.knobs;
  final mode = knobs.object.dropdown(
    label: '열기',
    description: '새 일정은 반복을 고르면 할 일도 만들기가 꺼지고 막힌다. 수정은 지금 값으로 채워 열고 상태를 고른다',
    options: _Mode.values,
    labelBuilder: (mode) => switch (mode) {
      _Mode.create => '새 일정',
      _Mode.edit => '일정 수정',
      _Mode.series => '반복 일정 수정(원본)',
      _Mode.occurrence => '반복 일정의 한 날짜 수정',
    },
  );
  final edit = mode != _Mode.create;
  final allDay = knobs.boolean(
    label: '종일',
    description: '시작이 그날 0시, 끝이 다음 날 0시인 시간을 받으면 종일로 연다',
  );
  final long = knobs.boolean(label: '긴 제목', description: '일정 수정에서 채워 둔 제목');
  final level = knobs.object.dropdown(
    label: '공유 범위',
    description: '새 일정에만 공유 설정 줄이 있다. 누르면 공유 설정 시트가 열리고, 고른 범위는 일정을 만든 뒤 보낸다',
    options: resourceVisibilityLevels,
    labelBuilder: visibilityLevelLabel,
  );
  final busy = knobs.boolean(
    label: '저장 중',
    description: '저장·수정을 누른 뒤 끝날 때까지 버튼에 진행 표시를 둔다',
  );
  final day = DateTime(2026, 3, 2);
  final (start, end) = allDay
      ? (day, day.add(const Duration(days: 1)))
      : (DateTime(2026, 3, 2, 10), DateTime(2026, 3, 2, 11));
  final series = planSchedule(
    id: 'schedule-1',
    title: long ? '분기 계획 회의와 지난 분기 회고 자료 같이 보기' : '분기 계획 회의',
    start: start,
    end: end,
    description: '회의실 B에서 분기 계획을 함께 봅니다.',
    recurrenceRule: mode == _Mode.edit ? null : 'FREQ=WEEKLY;COUNT=12',
  );
  // 한 날짜는 원본의 다음 주 회차다. 반복·상태 칸 아래에 모든 반복 일정에 적용된다고 보인다
  final week = const Duration(days: 7);
  final schedule = switch (mode) {
    _Mode.create => null,
    _Mode.edit || _Mode.series => series,
    _Mode.occurrence => series.copyWith(
      id: 'occurrence-1',
      recurrenceRule: null,
      parentId: series.id,
      instanceStart: start.add(week),
      startTime: start.add(week),
      endTime: end.add(week),
    ),
  };
  // 앱에서는 달력의 + 버튼이나 날짜를 길게 누르면, 수정은 일정 상세의 수정을 누르면 아래에서 올라온다.
  // 노브를 바꾸면 입력한 값을 버리고 처음부터 채운다
  return SheetPreview(
    child: ScheduleFormSheetView(
      key: ValueKey((mode, allDay, long)),
      initialStartTime: start,
      initialEndTime: end,
      existingSchedule: schedule,
      series: mode == _Mode.occurrence ? AsyncData(series) : null,
      tagGroups: AsyncData(sampleTagGroups),
      onCreateTag: (_) {},
      todoGroups: edit ? null : AsyncData(sampleTodoGroups),
      busy: busy,
      onSubmit: (_) => Navigator.of(context).pop(),
      visibilityLevel: level,
      onEditVisibility: edit ? null : () {},
    ),
  );
}

enum _Mode { create, edit, series, occurrence }
