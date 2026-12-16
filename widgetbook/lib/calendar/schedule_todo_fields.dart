import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_todo_fields.dart';
import 'package:momeet_widgetbook/todo/samples_todo.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '할 일도 만들기', type: ScheduleTodoFields, path: '[달력]')
Widget scheduleTodoFields(BuildContext context) {
  final knobs = context.knobs;
  final on = knobs.boolean(
    label: '켬',
    description: '켜면 할 일을 넣을 목록 칸이 나온다. 고르지 않으면 기본 목록에 넣는다',
    initialValue: true,
  );
  final blocked = knobs.boolean(
    label: '반복 일정',
    description: '반복을 고르면 스위치가 꺼지고 누를 수 없으며, 그 까닭이 아래에 보인다',
  );
  // 새 일정 입력 시트의 입력 칸 여백. 앱에서는 태그 칸 아래, 공유 설정 위에 놓인다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: ScheduleTodoFields(
      on: on,
      onChanged: (_) {},
      blocked: blocked,
      groups: AsyncData(sampleTodoGroups),
      groupId: null,
      onGroupChanged: (_) {},
    ),
  );
}
