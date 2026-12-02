// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// 앱 전역 설정
///
/// 모든 설정 값은 assets/.env 파일에서 로드됩니다.
/// 각 getter는 타입 안전성과 기본값 fallback을 제공합니다.
class AppConfig {
  static String? _readEnv(String key) {
    try {
      return dotenv.env[key];
    } catch (_) {
      return null;
    }
  }

  // ==========================================
  // App Information
  // ==========================================

  /// 앱 이름
  static String get appName => _readEnv('APP_NAME') ?? 'MoMeet';

  /// 앱 버전
  static String get appVersion => _readEnv('APP_VERSION') ?? '1.0.0';

  // ==========================================
  // API Configuration
  // ==========================================

  /// API 기본 URL
  static String get apiBaseUrl {
    final url = _readEnv('API_BASE_URL');
    if (url == null || url.isEmpty) {
      throw Exception('API_BASE_URL이 .env 파일에 설정되지 않았습니다.');
    }
    return url;
  }

  /// 인증 서버 주소(끝의 `/` 없이). 인가·토큰·폐기 엔드포인트가 이 아래에 있다
  static String get authUrl =>
      _required('AUTH_URL').replaceFirst(RegExp(r'/+$'), '');

  /// 인증 서버에 등록한 이 앱의 client_id
  static String get oauthClientId => _required('OAUTH_CLIENT_ID');

  /// 인가 요청의 audience. backend가 액세스 토큰의 aud로 검증하는 값이다
  static String get oauthAudience => _required('OAUTH_AUDIENCE');

  static String _required(String key) {
    final value = _readEnv(key)?.trim();
    if (value == null || value.isEmpty) {
      throw Exception('$key 값이 .env 파일에 설정되지 않았습니다.');
    }
    return value;
  }

  /// 타이머 실시간 소켓 경로. backend의 `REALTIME_BACKEND`와 같은 값을 넣는다.
  ///
  /// `inprocess`(기본): `/v1/ws/timers`, `cloudflare`: `/realtime/ws`
  static String get realtimeWsPath => switch (_readEnv('REALTIME_BACKEND')) {
    'cloudflare' => '/realtime/ws',
    _ => '/v1/ws/timers',
  };

  /// Cloudflare Turnstile 사이트 키. 게스트가 약관에 다시 동의하거나 게스트 계정을 지울 때의 확인 위젯에 쓴다. 비어 있으면
  /// null이고 그 둘을 두지 않는다
  static String? get turnstileSiteKey {
    final key = _readEnv('TURNSTILE_SITE_KEY')?.trim();
    return key == null || key.isEmpty ? null : key;
  }

  /// HTTP 연결 타임아웃
  static Duration get connectTimeout {
    final seconds =
        int.tryParse(_readEnv('CONNECT_TIMEOUT_SECONDS') ?? '10') ?? 10;
    return Duration(seconds: seconds);
  }

  /// HTTP 응답 수신 타임아웃
  static Duration get receiveTimeout {
    final seconds =
        int.tryParse(_readEnv('RECEIVE_TIMEOUT_SECONDS') ?? '10') ?? 10;
    return Duration(seconds: seconds);
  }

  // ==========================================
  // Feature Flags
  // ==========================================

  /// 디버그 로깅 활성화 여부
  static bool get enableDebugLogging {
    final value = _readEnv('ENABLE_DEBUG_LOGGING')?.toLowerCase();
    return value == 'true' || value == '1';
  }

  // ==========================================
  // Development Utilities
  // ==========================================

  /// 개발 환경인지 확인
  static bool get isDevelopment {
    final value = _readEnv('IS_DEVELOPMENT')?.toLowerCase();
    return value == 'true' || value == '1';
  }

  /// 프로덕션 환경인지 확인
  static bool get isProduction => !isDevelopment;
}
