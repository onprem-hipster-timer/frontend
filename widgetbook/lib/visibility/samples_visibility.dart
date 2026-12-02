import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/friend_providers.dart';

final _friendsSince = DateTime.utc(2026, 1, 5);

/// 견본 친구. 마지막 친구는 이름이 없다
final sampleFriends = [
  for (final (i, name) in ['영희', '모모', '토끼', null].indexed)
    FriendRead(
      userId: 'friend-$i',
      friendshipId: 'friendship-$i',
      since: _friendsSince,
      displayName: name,
    ),
];

/// 공유한 사람으로 고를 수 있는 사람. 값은 그 사람의 사용자 ID다
const sampleOwners = {
  '이름 있는 친구': 'friend-0',
  '이름 없는 친구': 'friend-3',
  '친구가 아닌 사람': 'stranger',
};

/// 공유한 사람의 이름을 찾는 친구 목록을 [sampleFriends]로 덮어쓴다
final sampleFriendsOverrides = <Override>[
  friendsProvider.overrideWith((ref) async => sampleFriends),
];
