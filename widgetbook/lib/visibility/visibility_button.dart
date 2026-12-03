import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '공유 설정 버튼', type: VisibilityButton, path: '[공유]')
Widget visibilityButton(BuildContext context) {
  final level = context.knobs.object.dropdown(
    label: '공유 범위',
    description: '아이콘이 지금 공유 범위를 보인다. 누르면 공유 설정 시트가 열린다',
    options: resourceVisibilityLevels,
    labelBuilder: visibilityLevelLabel,
  );
  // 앱에서는 할 일 줄의 수정·삭제 앞에 놓인다
  return Center(
    child: VisibilityButton(
      level: level,
      visualDensity: VisualDensity.compact,
      onPressed: () {},
    ),
  );
}
