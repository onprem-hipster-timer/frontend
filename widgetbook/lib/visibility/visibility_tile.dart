import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_tile.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '공유 설정 줄', type: VisibilityTile, path: '[공유]')
Widget visibilityTile(BuildContext context) {
  final level = context.knobs.object.dropdown(
    label: '공유 범위',
    description: '누르면 공유 설정 시트가 열린다',
    options: resourceVisibilityLevels,
    labelBuilder: visibilityLevelLabel,
  );
  // 앱에서는 일정 상세의 일정 정보 아래에 놓인다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: VisibilityTile(level: level, onTap: () {}),
  );
}
