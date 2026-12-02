import 'package:momeet/features/visibility/data/rest_resource_visibility.dart';
import 'package:momeet/features/visibility/domain/resource_visibility.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 아직 만들지 않은 [ResourceType] 리소스의 공유 설정. 고른 값을 서버에 보내지 않고 들고 있다가
/// 리소스를 만든 뒤 [send]로 보낸다
///
/// 테스트: test/features/visibility/data/pending_resource_visibility_test.dart
class PendingResourceVisibility implements ResourceVisibility {
  PendingResourceVisibility(this._type);

  final ResourceType _type;

  /// 고른 설정. 나만 보기면 null
  VisibilityUpdate? _update;

  /// 고른 범위. 고르지 않았으면 나만 보기
  VisibilityLevel get level => _update?.level ?? VisibilityLevel.private;

  /// 고른 범위와 목록만 담는다. 나머지 칸은 아직 서버에 없어 빈 값이다
  @override
  Future<VisibilityRead?> load() async => switch (_update) {
    null => null,
    final update => VisibilityRead(
      id: '',
      resourceType: _type,
      resourceId: '',
      ownerId: '',
      level: update.level,
      createdAt: _unsaved,
      updatedAt: _unsaved,
      allowedUserIds: update.allowedUserIds ?? const [],
      allowedEmails: update.allowedEmails ?? const [],
      allowedDomains: update.allowedDomains ?? const [],
    ),
  };

  @override
  Future<void> save(VisibilityUpdate update) async => _update = update;

  @override
  Future<void> clear() async => _update = null;

  /// 만든 리소스 [id]에 고른 설정을 `PUT`으로 보낸다. 나만 보기면 보내지 않고 false를 돌려준다
  Future<bool> send(VisibilityClient client, String id) async {
    final update = _update;
    if (update == null) return false;
    await RestResourceVisibility(client, _type, id).save(update);
    return true;
  }
}

final _unsaved = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
