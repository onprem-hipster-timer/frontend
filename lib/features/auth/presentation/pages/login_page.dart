// 로그인
//
// 앱에는 로그인 폼이 없다. 이 화면은 인증 서버의 로그인 화면(웹 페이지)으로 브라우저를 보낸다.
// 회원 가입·비밀번호 찾기·게스트 참여도 그 로그인 화면에서 한다.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 열리면 바로 로그인을 시작한다. 로그인을 마치면 [redirect]로 돌아온다(없으면 첫 화면).
///
/// [guestMeetingId]를 주면 로그인 화면이 그 모임의 게스트로 들어가는 길을 보인다.
/// [failed]는 앞선 로그인이 실패한 까닭이다. 그때는 바로 시작하지 않고 까닭과 다시 시도를 보인다.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.redirect, this.guestMeetingId, this.failed});

  final String? redirect;
  final String? guestMeetingId;
  final OAuthSignInFailure? failed;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  late _Problem? _problem = switch (widget.failed) {
    null => null,
    OAuthSignInFailure.declined => _Problem.declined,
    OAuthSignInFailure.restart => _Problem.restart,
    OAuthSignInFailure.temporary => _Problem.temporary,
  };

  @override
  void initState() {
    super.initState();
    if (!ref.read(isWebProvider)) {
      _problem = _Problem.unsupported;
    } else if (_problem == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _start() async {
    if (_problem != null) setState(() => _problem = null);
    final guestMeetingId = widget.guestMeetingId;
    try {
      await ref
          .read(oauthSessionProvider)
          .beginSignIn(
            returnTo: widget.redirect ?? '/',
            extraParameters: {'guest_meeting': ?guestMeetingId},
          );
    } on OAuthSignInStartFailed {
      if (mounted) setState(() => _problem = _Problem.notStarted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return Scaffold(
      body: problem == null
          ? const AppLoading()
          : AppErrorState(
              title: problem.title,
              error: problem.detail,
              onRetry: problem == _Problem.unsupported ? null : _start,
            ),
    );
  }
}

/// 로그인 화면으로 가지 못했거나 로그인하지 못한 까닭
enum _Problem {
  notStarted('로그인을 시작하지 못했습니다', '잠시 후 다시 시도해주세요'),
  declined('로그인하지 못했습니다', '로그인이 거절되었습니다'),
  restart('로그인하지 못했습니다', '처음부터 다시 시도해주세요'),
  temporary('로그인하지 못했습니다', '잠시 후 다시 시도해주세요'),
  unsupported('이 기기에서는 아직 로그인할 수 없습니다', '웹 브라우저에서 로그인해주세요');

  const _Problem(this.title, this.detail);

  final String title;
  final String detail;
}
