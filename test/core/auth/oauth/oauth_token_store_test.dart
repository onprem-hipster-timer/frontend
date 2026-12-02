import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

oauth2.Credentials _credentials(String access, String refresh) =>
    oauth2.Credentials(
      access,
      refreshToken: refresh,
      tokenEndpoint: Uri.parse('https://auth.example.com/oauth2/token'),
    );

final _tokens = _credentials('at-1', 'rt-1');

void main() {
  const secureStorage = FlutterSecureStorage();

  /// 앱을 새로 시작한 것처럼 저장소를 다시 읽은 store
  Future<OAuthTokenStore> start([
    FlutterSecureStorage storage = secureStorage,
  ]) async {
    final store = OAuthTokenStore(storage);
    await store.load();
    return store;
  }

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('저장된 토큰이 없으면 토큰 없음으로 시작한다', () async {
    expect((await start()).tokens, isNull);
  });

  test('저장한 토큰 한 벌은 다시 시작해도 남는다', () async {
    await (await start()).save(_tokens);

    final restarted = await start();

    expect(restarted.tokens?.accessToken, 'at-1');
    expect(restarted.tokens?.refreshToken, 'rt-1');
  });

  test('갱신한 토큰으로 저장하면 이전 리프레시 토큰은 남지 않는다', () async {
    final store = await start();
    await store.save(_tokens);

    await store.save(_credentials('at-2', 'rt-2'));

    expect(store.tokens?.refreshToken, 'rt-2');
    expect((await start()).tokens?.refreshToken, 'rt-2');
  });

  test('지우면 바로 토큰 없음이고 다시 시작해도 없다', () async {
    final store = await start();
    await store.save(_tokens);

    await store.clear();

    expect(store.tokens, isNull);
    expect((await start()).tokens, isNull);
    expect(await secureStorage.readAll(), isEmpty);
  });

  test('저장된 값이 토큰 한 벌로 읽히지 않으면 토큰 없음으로 시작한다', () async {
    FlutterSecureStorage.setMockInitialValues({oauthTokensKey: 'not-json'});
    expect((await start()).tokens, isNull);

    FlutterSecureStorage.setMockInitialValues({
      oauthTokensKey: oauth2.Credentials(
        'at-1',
        tokenEndpoint: Uri.parse('https://auth.example.com/oauth2/token'),
      ).toJson(),
    });
    expect((await start()).tokens, isNull);

    FlutterSecureStorage.setMockInitialValues({
      oauthTokensKey: oauth2.Credentials('at-1', refreshToken: 'rt-1').toJson(),
    });
    expect((await start()).tokens, isNull);
  });

  group('저장소 오류', () {
    test('보안 저장소를 읽지 못하면 토큰 없음으로 시작한다', () async {
      final storage = _MockSecureStorage();
      when(
        () => storage.read(key: oauthTokensKey),
      ).thenThrow(PlatformException(code: 'read_failed'));

      expect((await start(storage)).tokens, isNull);
    });

    test('보안 저장소에서 지우지 못해도 이 실행에서는 토큰 없음이 된다', () async {
      final storage = _MockSecureStorage();
      when(
        () => storage.read(key: oauthTokensKey),
      ).thenAnswer((_) async => _tokens.toJson());
      when(
        () => storage.delete(key: oauthTokensKey),
      ).thenThrow(PlatformException(code: 'delete_failed'));
      final store = await start(storage);
      expect(store.tokens, isNotNull);

      await store.clear();

      expect(store.tokens, isNull);
    });

    test('보안 저장소에 쓰지 못하면 예외를 내지만 이 실행에서는 새 토큰을 쓴다', () async {
      final storage = _MockSecureStorage();
      when(
        () => storage.read(key: oauthTokensKey),
      ).thenAnswer((_) async => null);
      when(
        () => storage.write(
          key: oauthTokensKey,
          value: any(named: 'value'),
        ),
      ).thenThrow(PlatformException(code: 'write_failed'));
      final store = await start(storage);

      await expectLater(store.save(_tokens), throwsA(isA<PlatformException>()));

      expect(store.tokens?.refreshToken, 'rt-1');
    });
  });
}
