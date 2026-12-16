import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:momeet/shared/domain/terms.dart';

/// 할 일 마감일에서 만들어진 일정이 마감일과의 연결을 잃는 까닭
enum SourceTodoPolicyReason {
  /// 일정을 삭제한다
  delete,

  /// 일정을 반복 일정으로 바꾼다
  recurring,
}

/// 할 일의 마감일에서 만들어진 일정을 삭제하거나 반복 일정으로 바꿀 때 원본 할 일의 마감일을 어떻게 할지 묻는다.
///
/// 서버는 연결 일정에 정책이 없으면 삭제·반복 전환을 거부한다(422). 닫으면 null.
Future<SourceTodoPolicy?> showSourceTodoPolicyDialog(
  BuildContext context, {
  required String scheduleTitle,
  SourceTodoPolicyReason reason = SourceTodoPolicyReason.delete,
}) {
  final recurring = reason == SourceTodoPolicyReason.recurring;
  return showAppChoiceDialog<SourceTodoPolicy>(
    context,
    title: '원본 ${Terms.todo} 처리',
    content: recurring
        ? '반복 일정은 ${Terms.todo} 마감일과 연결할 수 없어요. ${Terms.todo}의 마감일을 어떻게 할까요?'
        : '"$scheduleTitle"은(는) ${Terms.todo}의 마감일에서 만들어진 일정입니다.\n${Terms.todo}의 마감일을 어떻게 할까요?',
    choices: [
      AppDialogChoice(
        value: SourceTodoPolicy.keepDeadline,
        label: '마감일 유지',
        description: recurring
            ? '${Terms.todo}의 마감일은 그대로 두고 연결만 풉니다'
            : '${Terms.todo.withJosa('은', '는')} 그대로 두고 일정만 삭제합니다',
      ),
      const AppDialogChoice(
        value: SourceTodoPolicy.clearDeadline,
        label: '마감일도 지우기',
        description: '${Terms.todo}에서 마감일을 함께 없앱니다',
      ),
    ],
  );
}
