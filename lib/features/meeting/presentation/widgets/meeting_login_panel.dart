import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_choice.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_panel.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_shake.dart';

/// '로그인' 상자(넓은 화면의 오른쪽 칸 맨 위). 로그인하지 않은 방문자가 이 모임에 참여하는 길이다:
/// 까닭과 '로그인', (게스트를 받으면) 'Guest'.
///
/// [shakes]가 바뀔 때마다 떨어 칠하려던 사람의 눈길을 이리로 끈다(애니메이션을 줄였으면 떨지 않는다).
class MeetingLoginPanel extends StatelessWidget {
  const MeetingLoginPanel({
    super.key,
    required this.shakes,
    required this.onLogin,
    this.onGuest,
  });

  final int shakes;
  final VoidCallback onLogin;

  /// 게스트로 들어간다. 없으면(게스트를 받지 않는 모임) 'Guest'가 없다
  final VoidCallback? onGuest;

  @override
  Widget build(BuildContext context) {
    return MeetingShake(
      count: shakes,
      child: MeetingPanel(
        title: '로그인',
        child: MeetingLoginChoice(onLogin: onLogin, onGuest: onGuest),
      ),
    );
  }
}
