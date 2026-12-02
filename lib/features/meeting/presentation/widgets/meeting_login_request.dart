import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_request_view.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 좁은 화면의 방문자가 칠하려 하거나 '내 시간 입력하기'를 누르면 올리는 요청 시트를 연다. 애니메이션을
/// 줄였으면 움직이지 않고 뜬다.
///
/// '로그인'을 고르면 시트를 닫고 [onLogin]을, [onGuest]가 있으면 'Guest'를 고를 때 시트를 닫고 그것을 부른다.
Future<void> showMeetingLoginRequest(
  BuildContext context, {
  required VoidCallback onLogin,
  VoidCallback? onGuest,
}) async {
  final choice = await showAppSheet<_Choice>(
    context,
    animationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => MeetingLoginRequestView(
      onLogin: () => Navigator.of(context).pop(_Choice.login),
      onGuest: onGuest == null
          ? null
          : () => Navigator.of(context).pop(_Choice.guest),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case _Choice.login:
      onLogin();
    case _Choice.guest:
      onGuest?.call();
    case null:
      return;
  }
}

enum _Choice { login, guest }
