import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 공유한 사람 [ownerId]를 [friends]에서 찾아 알리는 글자
///
/// 이름을 알면 '영희님이 공유', 이름 없는 친구면 '친구가 공유', 친구 목록에 없거나
/// 목록을 아직 모르면(null) '공유받음'이다. [prefix]를 주면 그 뒤에 붙인다.
///
/// 테스트: test/features/visibility/presentation/widgets/shared_by_text_test.dart
class SharedByTextView extends StatelessWidget {
  const SharedByTextView({
    super.key,
    required this.friends,
    required this.ownerId,
    this.prefix = '',
    this.style,
    this.maxLines = 2,
  });

  final List<FriendRead>? friends;
  final String? ownerId;
  final String prefix;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$prefix${sharedByLabel(friends, ownerId)}',
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// [SharedByTextView]가 보이는 글자
String sharedByLabel(List<FriendRead>? friends, String? ownerId) {
  final owner = friends?.where((f) => f.userId == ownerId).firstOrNull;
  if (owner == null) return '공유받음';
  final name = owner.displayName;
  return name == null || name.isEmpty ? '친구가 공유' : '$name님이 공유';
}
