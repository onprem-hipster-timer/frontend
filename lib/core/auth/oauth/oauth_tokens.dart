/// 인증 서버가 발급한 토큰 한 벌. 리프레시 토큰은 갱신할 때마다 새 값으로 바뀐다
class OAuthTokens {
  const OAuthTokens({required this.accessToken, required this.refreshToken});

  /// backend에 `Authorization: Bearer`로 보내는 JWT
  final String accessToken;

  /// 한 번만 쓸 수 있는 갱신용 토큰
  final String refreshToken;

  /// 토큰 응답·저장 값의 `access_token`, `refresh_token`을 읽는다. 둘 중 하나라도 없으면 null
  static OAuthTokens? fromJson(Object? json) {
    if (json is! Map) return null;
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    if (access is! String || access.isEmpty) return null;
    if (refresh is! String || refresh.isEmpty) return null;
    return OAuthTokens(accessToken: access, refreshToken: refresh);
  }

  Map<String, String> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };
}
