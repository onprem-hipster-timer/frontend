import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_title.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '일정 제목', type: ScheduleTitle, path: '[달력]')
Widget scheduleTitle(BuildContext context) {
  final long = context.knobs.boolean(
    label: '긴 제목',
    description: '줄이지 않고 여러 줄로 다 보인다',
  );
  // 앱에서는 일정 상세의 맨 위에 놓인다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: ScheduleTitle(
      title: long ? '분기 계획 회의와 지난 분기 회고, 이번 분기 목표 초안 같이 보기' : '분기 계획 회의',
    ),
  );
}
