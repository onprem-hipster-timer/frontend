import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue;
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/todo/presentation/widgets/todo_form/todo_group_field_view.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/domain/terms.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 새 일정 폼의 '할 일도 만들기' 스위치. 켜면 할 일을 넣을 목록 칸이 나온다
///
/// [blocked]면(반복 일정) 꺼 두고 누를 수 없으며 그 까닭을 스위치 아래에 보인다.
/// [groupId]가 null이면 기본 목록이다.
class ScheduleTodoFields extends StatelessWidget {
  const ScheduleTodoFields({
    super.key,
    required this.on,
    required this.onChanged,
    required this.blocked,
    required this.groups,
    required this.groupId,
    required this.onGroupChanged,
  });

  final bool on;
  final ValueChanged<bool> onChanged;
  final bool blocked;
  final AsyncValue<List<TodoGroupRead>> groups;
  final String? groupId;
  final ValueChanged<String> onGroupChanged;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppFormSheet.fieldSpacing,
        children: [
          SwitchListTile(
            title: Text('${Terms.todo}도 만들기'),
            subtitle: blocked
                ? Text(
                    '반복 일정에는 ${Terms.todo.withJosa('을', '를')} 함께 만들 수 없어요',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                : null,
            value: on && !blocked,
            onChanged: blocked ? null : onChanged,
            contentPadding: EdgeInsets.zero,
          ),
          if (on && !blocked)
            TodoGroupFieldView(
              groups: groups,
              selectedId: groupId,
              onChanged: onGroupChanged,
            ),
        ],
      ),
    );
  }
}
