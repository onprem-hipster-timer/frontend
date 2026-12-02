import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_request_view.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../sample_provider_scope.dart';
import 'samples_login.dart';
import '../shared/samples_shared.dart';

@widgetbook.UseCase(
  name: '내 시간 입력하기 시트',
  type: MeetingLoginRequestView,
  path: '[모임]/들어오기·계정',
)
Widget meetingLoginRequestView(BuildContext context) {
  final guests = context.knobs.boolean(
    label: '게스트 받기',
    initialValue: true,
    description: "게스트를 받는 모임이면 '로그인' 옆에 'Guest'와 그 안내를 둔다",
  );
  // 앱에서는 좁은 화면의 방문자가 시간표를 칠하려 하거나 아래의 '내 시간 입력하기'를 누르면 아래에서
  // 올라온다. '로그인'이나 'Guest'를 누르면 닫고 로그인 화면(웹 페이지)으로 간다
  return SampleProviderScope(
    overrides: meetingLoginOverrides,
    child: SheetPreview(
      child: Builder(
        builder: (context) => MeetingLoginRequestView(
          onLogin: () => Navigator.of(context).pop(),
          onGuest: guests ? () => Navigator.of(context).pop() : null,
        ),
      ),
    ),
  );
}
