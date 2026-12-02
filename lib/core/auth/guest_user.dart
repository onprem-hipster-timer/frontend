/// 게스트 계정의 identity schema id (backend `KRATOS_GUEST_SCHEMA_ID`의 기본값). 액세스 토큰의 `schema_id`로 게스트를 가린다
const guestSchemaId = 'guest';

/// 게스트 세션의 사람. 모임 하나에 속한 계정이라 이메일이 없다.
///
/// 값으로 비교한다. 토큰만 새로 받으면 같은 값이 와서 `currentGuestProvider`를 보는 provider가 다시 계산되지 않는다.
class GuestUser {
  const GuestUser({required this.id, required this.name, this.meetingId});

  /// 계정의 identity id (액세스 토큰의 sub)
  final String id;

  /// 모임에서 보이는 게스트 이름
  final String name;

  /// 게스트로 들어온 모임. 토큰에는 없어 로그인을 마칠 때 이 기기에 적어 둔 값이고, 모르면 null이다
  final String? meetingId;

  @override
  bool operator ==(Object other) =>
      other is GuestUser &&
      other.id == id &&
      other.name == name &&
      other.meetingId == meetingId;

  @override
  int get hashCode => Object.hash(id, name, meetingId);
}
