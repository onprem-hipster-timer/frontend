import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/shared_schedule_mark.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '공유받은 일정 표시', type: SharedScheduleMark, path: '[달력]')
Widget sharedScheduleMark(BuildContext context) {
  // 앱에서는 달력의 공유받은 일정 블록에서 제목 앞에, 블록 글자색과 글자 크기로 놓인다
  return Center(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SharedScheduleMark(color: Theme.of(context).colorScheme.onSurface),
        const Text('영희 생일 저녁', style: TextStyle(fontSize: 12)),
      ],
    ),
  );
}
