import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_status.dart';
import 'package:momeet/features/push/presentation/widgets/push_settings_tile_view.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _statuses = {
  '꺼짐': PushStatus.off,
  '켜짐': PushStatus.on,
  '브라우저에서 막음': PushStatus.denied,
  '홈 화면에 추가 필요': PushStatus.needsInstall,
};

@widgetbook.UseCase(name: '설정의 알림 줄', type: PushSettingsTileView, path: '[알림]')
Widget pushSettingsTileView(BuildContext context) {
  final knobs = context.knobs;
  final status = knobs.object.dropdown(
    label: '상태',
    options: _statuses.keys.toList(),
  );
  final busy = knobs.boolean(
    label: '처리 중',
    description: '버튼을 누른 뒤 끝날 때까지 버튼을 막는다',
  );
  // 앱에서는 마이페이지의 설정 카드 안, 타임존 설정 아래에 놓인다
  return Scaffold(
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      children: [
        Card(
          child: PushSettingsTileView(
            status: _statuses[status]!,
            busy: busy,
            onEnable: () {},
            onSendTest: () {},
          ),
        ),
      ],
    ),
  );
}
