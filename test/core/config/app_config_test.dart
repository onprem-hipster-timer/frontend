import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/config/app_config.dart';

void main() {
  group('AppConfig.realtimeWsPath', () {
    tearDown(dotenv.clean);

    test('REALTIME_BACKEND가 없으면 inprocess 소켓 경로다', () {
      dotenv.testLoad(fileInput: 'API_BASE_URL=https://api.test');
      expect(AppConfig.realtimeWsPath, '/v1/ws/timers');
    });

    test('inprocess면 /v1/ws/timers다', () {
      dotenv.testLoad(fileInput: 'REALTIME_BACKEND=inprocess');
      expect(AppConfig.realtimeWsPath, '/v1/ws/timers');
    });

    test('cloudflare면 /realtime/ws다', () {
      dotenv.testLoad(fileInput: 'REALTIME_BACKEND=cloudflare');
      expect(AppConfig.realtimeWsPath, '/realtime/ws');
    });
  });

  group('AppConfig.turnstileSiteKey', () {
    tearDown(dotenv.clean);

    test('TURNSTILE_SITE_KEY를 앞뒤 공백 없이 읽는다', () {
      dotenv.testLoad(
        fileInput: 'TURNSTILE_SITE_KEY= 1x00000000000000000000AA ',
      );
      expect(AppConfig.turnstileSiteKey, '1x00000000000000000000AA');
    });

    test('없거나 비어 있으면 null이다', () {
      dotenv.testLoad(fileInput: 'API_BASE_URL=https://api.test');
      expect(AppConfig.turnstileSiteKey, isNull);
      dotenv.testLoad(fileInput: 'TURNSTILE_SITE_KEY=');
      expect(AppConfig.turnstileSiteKey, isNull);
    });
  });

  group('인증 서버 설정', () {
    tearDown(dotenv.clean);

    test('AUTH_URL 끝의 /는 떼고 읽는다', () {
      dotenv.testLoad(fileInput: 'AUTH_URL=https://auth.example.com/');
      expect(AppConfig.authUrl, 'https://auth.example.com');
    });

    test('client_id와 audience를 앞뒤 공백 없이 읽는다', () {
      dotenv.testLoad(
        fileInput: 'OAUTH_CLIENT_ID= app-web \nOAUTH_AUDIENCE= momeet-api ',
      );
      expect(AppConfig.oauthClientId, 'app-web');
      expect(AppConfig.oauthAudience, 'momeet-api');
    });

    test('하나라도 없거나 비어 있으면 읽을 때 예외가 난다', () {
      dotenv.testLoad(fileInput: 'AUTH_URL=\nOAUTH_CLIENT_ID=');
      expect(() => AppConfig.authUrl, throwsException);
      expect(() => AppConfig.oauthClientId, throwsException);
      expect(() => AppConfig.oauthAudience, throwsException);
    });
  });
}
