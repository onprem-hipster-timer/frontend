// 인증 서버가 로그인·로그아웃 뒤 돌려보낸 콜백(`/oauth/callback?code=…&state=…`, 로그아웃은 `?state=…`) 처리.
//
// 웹 페이지가 콜백 주소를 앱의 해시 주소(`/#/oauth/callback?…`)로 바꿔 앱을 띄우고(site/static/landing/kratos-paths.js),
// main이 앱을 그리기 전에 이 함수로 로그인을 마친다. 그래서 라우터는 콜백 주소를 보지 않고 로그인한 상태로 시작한다.
// 웹 페이지 없이 앱만 띄운 경우(`flutter run`)에는 콜백이 바뀌지 않은 경로 그대로 온다.

import 'package:momeet/app_route.dart';
import 'package:momeet/auth_redirect.dart';
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/auth/oauth/access_token_claims.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 브라우저 주소 [page]가 로그인 콜백(경로나 해시 뒤의 앱 경로)이면 [session]이 주는 세션으로 로그인을 마치고, 이어서
/// 열 앱 경로를 돌려준다. 콜백이 아니면 세션을 만들지 않고 null이다.
///
/// - 로그인했으면 남긴 돌아갈 위치다. 라우터가 로그인 뒤 `redirect`를 검사하는 것과 같이 검사한다.
///   게스트로 로그인했고 돌아갈 위치가 모임 화면이면 그 모임을 게스트의 모임으로 적어 둔다.
/// - 실패했으면 로그인 화면이 그 까닭을 보이고 다시 로그인하게 한다(`failed`).
/// - 로그아웃에서 돌아왔으면 로그아웃한 채로 남긴 위치(로그아웃을 마치지 못했으면 첫 화면)다. 로딩 화면이
///   기억한 주소로 돌아갈 때와 같이 검사한다([resumeLocation]).
Future<String?> completeSignInCallback(
  Uri page,
  OAuthSession Function() session,
  SharedPreferences prefs,
) async {
  final callback = page.path == oauthCallbackPath
      ? page
      : Uri.tryParse(page.fragment);
  if (callback == null || callback.path != oauthCallbackPath) return null;
  final signIn = session();
  switch (await signIn.completeSignIn(callback)) {
    case OAuthSignedIn(:final returnTo):
      final claims = AccessTokenClaims.tryParse(signIn.accessToken ?? '');
      final meetingId = _meetingOf(returnTo);
      if (claims != null &&
          claims.schemaId == guestSchemaId &&
          meetingId != null) {
        await rememberGuestMeeting(prefs, claims.sub, meetingId);
      }
      return destinationAfterSignIn(returnTo);
    case OAuthSignedOut(:final returnTo):
      return resumeLocation(returnTo) ?? AppRoute.landing.path;
    case OAuthSignInFailed(:final reason, :final returnTo):
      return Uri(
        path: AppRoute.login.path,
        queryParameters: {'redirect': returnTo, 'failed': reason.name},
      ).toString();
  }
}

/// 앱 경로 [location]이 모임 화면이면 그 모임 id
String? _meetingOf(String location) {
  final path = Uri.tryParse(location)?.path;
  if (path == null || !AppRoute.meeting.matches(path)) return null;
  return Uri(path: path).pathSegments.last;
}
