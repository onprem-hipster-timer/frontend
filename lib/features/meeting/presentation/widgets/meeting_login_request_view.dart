import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_choice.dart';

/// 요청 시트의 내용: '내 시간 입력하기', 까닭, 로그인·Guest
class MeetingLoginRequestView extends StatelessWidget {
  const MeetingLoginRequestView({
    super.key,
    required this.onLogin,
    required this.onGuest,
  });

  final VoidCallback onLogin;

  /// 게스트로 들어간다. 없으면 'Guest'가 없다
  final VoidCallback? onGuest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '내 시간 입력하기',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            MeetingLoginChoice(onLogin: onLogin, onGuest: onGuest),
          ],
        ),
      ),
    );
  }
}
