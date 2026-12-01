// 인증 서버가 발급한 액세스 토큰(JWT)의 클레임

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart' show JWT;

/// 액세스 토큰에서 앱이 쓰는 클레임.
///
/// 서명은 검증하지 않는다. 앱은 계정 표시와 갱신 시점만 정하고, 서명 검증은 backend가 한다.
class AccessTokenClaims {
  const AccessTokenClaims({
    required this.sub,
    required this.schemaId,
    required this.emailVerified,
    required this.expiresAt,
    this.email,
    this.name,
  });

  /// 계정의 identity id
  final String sub;

  /// 계정의 identity schema id. 게스트는 게스트 스키마의 id다
  final String schemaId;

  /// 계정에 이메일이 없으면(게스트) null
  final String? email;

  final bool emailVerified;

  /// 계정에 이름이 없으면 null
  final String? name;

  final DateTime expiresAt;

  /// [jwt]를 읽는다. JWT가 아니거나 sub·schema_id·exp가 없거나 비어 있으면 null(쓸 수 없는 토큰)이다.
  static AccessTokenClaims? tryParse(String jwt) {
    final payload = JWT.tryDecode(jwt)?.payload;
    if (payload is! Map) return null;
    final sub = payload['sub'];
    final schemaId = payload['schema_id'];
    final exp = payload['exp'];
    if (sub is! String || sub.isEmpty) return null;
    if (schemaId is! String || schemaId.isEmpty || exp is! num) return null;
    final email = payload['email'];
    final name = payload['name'];
    return AccessTokenClaims(
      sub: sub,
      schemaId: schemaId,
      email: email is String ? email : null,
      emailVerified: payload['email_verified'] == true,
      name: name is String ? name : null,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        exp.toInt() * 1000,
        isUtc: true,
      ),
    );
  }
}
