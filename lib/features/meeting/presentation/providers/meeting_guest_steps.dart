import 'package:momeet/core/network/turnstile_request.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 로그인한 게스트의 약관 동의.
///
/// 게스트 계정은 로그인 화면(웹 페이지)이 만들고, 약관 동의는 로그인한 뒤 모임 화면이 받는다(게스트 경로가 428로
/// 거절하면).
///
/// 테스트: test/features/meeting/presentation/pages/meeting_guest_page_test.dart
class MeetingGuestSteps {
  MeetingGuestSteps({required GuestsClient guests, this.analytics = _notChosen})
    : _guests = guests;

  /// 이 브라우저의 사용성 분석 동의(고르지 않았으면 null). 게스트 동의 본문에 함께 담는다(서버는 읽어 돌려주지
  /// 않고, 게스트는 이 브라우저 값만 쓴다)
  final bool? Function() analytics;

  static bool? _notChosen() => null;
  final GuestsClient _guests;

  /// 지금 동의할 약관 버전을 받아 세 항목에 동의한 것으로 남긴다
  Future<void> agree() async {
    final read = await _guests.getMyConsentV1GuestsMeConsentGet();
    await _guests.putMyConsentV1GuestsMeConsentPut(
      body: ConsentCreate(
        version: read.consentVersion,
        ageOver14: true,
        terms: true,
        privacy: true,
        analytics: analytics(),
      ),
    );
  }
}

/// 게스트 자기 삭제(`DELETE /v1/guests/me`)를 [token]으로 보낸다
Future<void> deleteGuestSelf(GuestsClient guests, String token) =>
    guests.deleteMeV1GuestsMeDelete(options: turnstileRequest(token));
