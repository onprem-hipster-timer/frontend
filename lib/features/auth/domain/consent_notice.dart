import 'package:intl/intl.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 앱에 들어온 회원에게 띄울 약관 예고. 약관 동의가 필요하거나 탈퇴를 기다리는 중이거나, 예고가 없거나 이미
/// 확인했으면 null
ConsentNoticeRead? unseenConsentNotice(MyProfileRead? profile) {
  if (profile == null ||
      profile.consentRequired ||
      profile.deletionRequestedAt != null) {
    return null;
  }
  final notice = profile.consentNotice;
  return notice?.seenAt == null ? notice : null;
}

/// 약관 예고 창과 마이페이지 줄의 문구. 날짜는 시행 시각을 기기 시간대로 바꾼 날이다
extension ConsentNoticeText on ConsentNoticeRead {
  String get _effectiveDay =>
      DateFormat('M월 d일', 'ko').format(effectiveAt.toLocal());

  String get title => '$_effectiveDay부터 약관이 ${inEffect ? '바뀌었습니다' : '바뀝니다'}';

  /// 창의 본문. 적을 것이 없으면 null
  String? get body {
    final lines = [
      ?message,
      if (requiresReconsent && !inEffect) '그날부터 계속 쓰려면 바뀐 약관에 다시 동의해야 합니다.',
    ];
    return lines.isEmpty ? null : lines.join('\n\n');
  }

  String get linkLabel => inEffect ? '바뀐 약관 보기' : '바뀌는 약관 보기';

  /// 마이페이지 설정의 줄 이름
  String get rowLabel => '$_effectiveDay부터 ${inEffect ? '바뀐' : '바뀌는'} 약관';
}
