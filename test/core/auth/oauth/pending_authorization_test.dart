import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';

/// 읽기·쓰기·지우기가 모두 실패하는 저장소 (브라우저가 저장소를 막은 경우)
class _BlockedTabStorage implements TabStorage {
  @override
  String? read(String key) => throw StateError('blocked');

  @override
  void write(String key, String value) => throw StateError('blocked');

  @override
  void delete(String key) => throw StateError('blocked');
}

/// 읽을 수는 있지만 지울 수 없는 저장소
class _UndeletableTabStorage extends InMemoryTabStorage {
  @override
  void delete(String key) => throw StateError('blocked');
}

const _pending = PendingAuthorization(
  state: 'state-1',
  codeVerifier: 'verifier-1',
  returnTo: '/meetings/abc',
);

void main() {
  late InMemoryTabStorage storage;
  late PendingAuthorizationStore store;

  setUp(() {
    storage = InMemoryTabStorage();
    store = PendingAuthorizationStore(storage);
  });

  test('남긴 로그인 요청을 꺼내면 state·verifier·돌아갈 위치가 그대로다', () {
    store.save(_pending);

    final taken = store.take();

    expect(taken?.state, 'state-1');
    expect(taken?.codeVerifier, 'verifier-1');
    expect(taken?.returnTo, '/meetings/abc');
  });

  test('한 번 꺼낸 로그인 요청은 다시 꺼내면 없다', () {
    store.save(_pending);
    store.take();

    expect(store.take(), isNull);
    expect(storage.values, isEmpty);
  });

  test('로그인을 다시 시작하면 마지막 요청만 남는다', () {
    store.save(_pending);
    store.save(
      const PendingAuthorization(
        state: 'state-2',
        codeVerifier: 'verifier-2',
        returnTo: '/',
      ),
    );

    expect(store.take()?.state, 'state-2');
    expect(store.take(), isNull);
  });

  test('남긴 로그아웃 요청을 꺼내면 verifier 없이 state·돌아갈 위치가 그대로다', () {
    store.save(
      const PendingAuthorization.signOut(
        state: 'state-out',
        returnTo: '/meetings/abc',
      ),
    );

    final taken = store.take();

    expect(taken?.state, 'state-out');
    expect(taken?.codeVerifier, isNull);
    expect(taken?.returnTo, '/meetings/abc');
    expect(store.take(), isNull);
  });

  test('로그인을 시작한 뒤 로그아웃하면 로그아웃 요청만 남는다', () {
    store.save(_pending);
    store.save(
      const PendingAuthorization.signOut(state: 'state-out', returnTo: '/'),
    );

    final taken = store.take();

    expect(taken?.state, 'state-out');
    expect(taken?.codeVerifier, isNull);
  });

  test('남긴 요청이 없으면 null이다', () {
    expect(store.take(), isNull);
  });

  test('읽을 수 없는 값은 null로 꺼내고 지운다', () {
    storage.values[pendingAuthorizationKey] = 'not-json';
    expect(store.take(), isNull);
    expect(storage.values, isEmpty);

    storage.values[pendingAuthorizationKey] = '{"state":"s"}';
    expect(store.take(), isNull);
    expect(storage.values, isEmpty);
  });

  test('지울 수 없는 요청은 꺼내지 않는다', () {
    final undeletable = PendingAuthorizationStore(_UndeletableTabStorage())
      ..save(_pending);

    expect(undeletable.take(), isNull);
  });

  test('형식이 다른 값은 null로 꺼낸다', () {
    storage.values[pendingAuthorizationKey] =
        '{"state":1,"code_verifier":[],"return_to":{}}';
    expect(store.take(), isNull);

    storage.values[pendingAuthorizationKey] = '[]';
    expect(store.take(), isNull);
  });

  test('저장소를 쓸 수 없으면 남길 때는 예외가 나고 꺼낼 때는 null이다', () {
    final blocked = PendingAuthorizationStore(_BlockedTabStorage());

    expect(() => blocked.save(_pending), throwsStateError);
    expect(blocked.take(), isNull);
  });
}
