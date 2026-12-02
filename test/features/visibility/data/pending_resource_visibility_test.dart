import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/visibility/data/pending_resource_visibility.dart';
import 'package:momeet/shared/api/rest/export.dart';

import '../../../helpers/fake_rest_clients.dart';

void main() {
  late FakeResourceVisibilityClient client;
  late PendingResourceVisibility pending;

  setUp(() {
    client = FakeResourceVisibilityClient();
    pending = PendingResourceVisibility(ResourceType.todo);
  });

  test('고르기 전에는 나만 보기이고 읽으면 null이다', () async {
    expect(pending.level, VisibilityLevel.private);
    expect(await pending.load(), isNull);
  });

  test('저장한 범위와 목록을 서버에 보내지 않고 다시 읽는다', () async {
    await pending.save(
      const VisibilityUpdate(
        level: VisibilityLevel.allowedEmails,
        allowedEmails: ['a@b.com'],
        allowedDomains: ['c.com'],
      ),
    );

    final read = await pending.load();
    expect(pending.level, VisibilityLevel.allowedEmails);
    expect(read?.level, VisibilityLevel.allowedEmails);
    expect(read?.allowedEmails, ['a@b.com']);
    expect(read?.allowedDomains, ['c.com']);
    expect(read?.allowedUserIds, isEmpty);
    expect(client.calls, isEmpty);
  });

  test('지우면 나만 보기로 돌아간다', () async {
    await pending.save(const VisibilityUpdate(level: VisibilityLevel.friends));
    await pending.clear();

    expect(pending.level, VisibilityLevel.private);
    expect(await pending.load(), isNull);
  });

  test('보내기는 고른 설정을 그 종류와 id로 PUT하고 true를 돌려준다', () async {
    const update = VisibilityUpdate(
      level: VisibilityLevel.selected,
      allowedUserIds: ['friend-1'],
    );
    await pending.save(update);

    expect(await pending.send(client, 'todo-new-1'), isTrue);
    expect(client.calls, ['put:todo/todo-new-1']);
    expect(client.saved, [update]);
  });

  test('나만 보기면 보내지 않고 false를 돌려준다', () async {
    expect(await pending.send(client, 'todo-new-1'), isFalse);
    expect(client.calls, isEmpty);
  });

  test('보내기에 실패하면 오류를 던진다', () async {
    client.writeError = Exception('서버 오류');
    await pending.save(const VisibilityUpdate(level: VisibilityLevel.friends));

    await expectLater(pending.send(client, 'todo-new-1'), throwsException);
  });
}
