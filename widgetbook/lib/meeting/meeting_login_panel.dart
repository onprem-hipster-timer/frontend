import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_panel.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../sample_provider_scope.dart';
import 'samples_login.dart';

@widgetbook.UseCase(
  name: '로그인 상자',
  type: MeetingLoginPanel,
  path: '[모임]/들어오기·계정',
)
Widget meetingLoginPanel(BuildContext context) {
  final knobs = context.knobs;
  final guests = knobs.boolean(
    label: '게스트 받기',
    initialValue: true,
    description: "게스트를 받는 모임이면 '로그인' 옆에 'Guest'와 그 안내를 둔다",
  );
  final shakes = knobs.int.slider(
    label: '칠하려 한 횟수',
    description: '넓은 화면에서 로그인 전에 시간표를 칠하려 하면 이 상자가 떤다. 값을 바꿀 때마다 한 번 떤다',
    max: 5,
  );
  // 앱에서는 '로그인'과 'Guest' 모두 로그인 화면(웹 페이지)으로 간다. 'Guest'는 그 모임의 게스트로 들어가는 화면이다
  return SampleProviderScope(
    overrides: meetingLoginOverrides,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      // 넓은 화면의 오른쪽 칸 맨 위, 380 폭이다
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: MeetingLoginPanel(
            shakes: shakes,
            onLogin: () {},
            onGuest: guests ? () {} : null,
          ),
        ),
      ),
    ),
  );
}
