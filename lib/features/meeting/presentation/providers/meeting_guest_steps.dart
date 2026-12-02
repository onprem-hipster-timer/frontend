import 'package:dio/dio.dart' show RequestOptions;
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/network/turnstile_request.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/text/nfc.dart';
import 'package:momeet/core/turnstile/turnstile.dart';
import 'package:momeet/features/meeting/domain/guest_name.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_guest_errors.dart';
import 'package:momeet/shared/api/rest/export.dart';

export 'package:momeet/features/meeting/domain/guest_name.dart';

/// 모임 [meetingId]의 게스트 단계: 들어가기(이름 찾기 → 처음이면 생성 → 로그인 → 만들었으면 약관 동의), 이름
/// 바꾸기, 약관 동의.
///
/// backend는 Turnstile 토큰을 한 번만 받으므로 단계마다 [turnstile]의 새 토큰을 `X-Turnstile-Token`에 담고,
/// 응답이 어떻든 위젯이 다시 확인하게 한다([TurnstileRequests.send]). 자기 삭제는 되돌리기를 기다린 뒤 보내므로
/// 토큰만 받아 두고 [deleteGuestSelf]로 보낸다.
///
/// 테스트: test/features/meeting/presentation/widgets/meeting_guest_form_test.dart
class MeetingGuestSteps {
  MeetingGuestSteps({
    required this.meetingId,
    required this.turnstile,
    required GuestsClient guests,
    required AuthNotifier auth,
    this.analytics = _notChosen,
  }) : _guests = guests,
       _auth = auth;

  final String meetingId;
  final TurnstileController turnstile;

  /// 이 브라우저의 사용성 분석 동의(고르지 않았으면 null). 게스트 동의 본문에 함께 담는다(서버는 읽어 돌려주지
  /// 않고, 게스트는 이 브라우저 값만 쓴다)
  final bool? Function() analytics;

  static bool? _notChosen() => null;
  final GuestsClient _guests;
  final AuthNotifier _auth;

  /// 이 모임에 [name] 게스트가 있는지 찾는다. 없으면 응답의 handle이 null이다
  Future<GuestLookupRead> lookup(String name) => turnstile.send(
    (token) => _guests.lookupGuestV1GuestsLookupPost(
      body: GuestLookup(
        resourceType: ResourceType.meeting,
        resourceId: meetingId,
        name: name,
      ),
      options: turnstileRequest(token),
    ),
  );

  /// 새 게스트를 만든다. 약관 동의는 로그인할 때 남긴다([signIn]의 `agreed`).
  ///
  /// 비밀번호가 공백뿐이거나 눈에 보이는 글자로 [guestPasswordMinChars]글자보다 짧으면 토큰도 쓰지 않고
  /// [newGuestPasswordProblem]의 까닭으로 끝난다
  Future<GuestRead> create({required String name, required String password}) {
    if (newGuestPasswordProblem(password) case final problem?) {
      return Future.error(problem);
    }
    return _create(name, password);
  }

  Future<GuestRead> _create(String name, String password) => turnstile.send(
    (token) => _guests.createGuestV1GuestsPost(
      body: GuestCreate(
        resourceType: ResourceType.meeting,
        resourceId: meetingId,
        name: name,
        password: nfc(password),
      ),
      options: turnstileRequest(token),
    ),
  );

  /// [handle]과 [password]로 회원과 같은 Kratos 로그인 플로우에 들어간다.
  ///
  /// [agreed]면 게스트 상태가 되기 전에 그 게스트의 약관 동의를 남긴다(폼에서 동의하고 만든 게스트). 남기지
  /// 못해도 들어가고, 그 뒤 게스트 경로가 428로 거절하면 모임 화면이 다시 동의를 받는다
  Future<void> signIn({
    required String handle,
    required String password,
    bool agreed = false,
  }) => turnstile.send(
    (token) => _auth.signInAsGuest(
      meetingId: meetingId,
      handle: handle,
      password: nfc(password),
      turnstileToken: token,
      beforeEntering: agreed ? _agreeOnEntering : null,
    ),
  );

  Future<void> _agreeOnEntering(String accessToken) async {
    try {
      await _recordConsent(
        RequestOptions(headers: {'Authorization': 'Bearer $accessToken'}),
      );
    } catch (_) {}
  }

  /// [guest]의 이름을 [name]으로 바꾼다
  Future<void> rename(GuestUser guest, String name) => turnstile.send(
    (token) => _auth.renameGuest(
      handle: guest.handle,
      name: guestName(name),
      turnstileToken: token,
    ),
  );

  /// 바뀐 약관에 다시 동의한다(토큰을 쓰지 않는다)
  Future<void> agree() => _recordConsent();

  /// 지금 동의할 약관 버전을 받아 세 항목에 동의한 것으로 남긴다
  Future<void> _recordConsent([RequestOptions? options]) async {
    final read = await _guests.getMyConsentV1GuestsMeConsentGet(
      options: options,
    );
    await _guests.putMyConsentV1GuestsMeConsentPut(
      body: ConsentCreate(
        version: read.consentVersion,
        ageOver14: true,
        terms: true,
        privacy: true,
        analytics: analytics(),
      ),
      options: options,
    );
  }
}

/// 게스트 자기 삭제(`DELETE /v1/guests/me`)를 [token]으로 보낸다
Future<void> deleteGuestSelf(GuestsClient guests, String token) =>
    guests.deleteMeV1GuestsMeDelete(options: turnstileRequest(token));
