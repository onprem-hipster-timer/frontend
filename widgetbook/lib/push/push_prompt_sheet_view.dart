import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/push/presentation/widgets/push_prompt_sheet_view.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../shared/samples_shared.dart';

@widgetbook.UseCase(
  name: '종료 알림 안내 시트',
  type: PushPromptSheetView,
  path: '[알림]',
)
Widget pushPromptSheetView(BuildContext context) {
  final knobs = context.knobs;
  final needsInstall = knobs.boolean(
    label: '홈 화면에 추가 필요',
    description: 'iPhone·iPad의 브라우저에서는 홈 화면에 추가해야 알림을 받을 수 있어 그 방법을 알린다',
  );
  final busy = knobs.boolean(
    label: '알림 켜는 중',
    description: "'알림 받기'를 누른 뒤 끝날 때까지 버튼에 진행 표시를 둔다",
  );
  // 앱에서는 이 브라우저에서 타이머를 처음 시작한 뒤 한 번 올라온다
  return SheetPreview(
    child: PushPromptSheetView(
      needsInstall: needsInstall,
      busy: busy,
      onEnable: () => Navigator.of(context).pop(),
    ),
  );
}
