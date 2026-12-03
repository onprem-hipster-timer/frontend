import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/shared_by_text_view.dart';
import 'package:momeet/shared/providers/friend_providers.dart';

/// 공유한 사람 [ownerId]를 알리는 글자. 친구 목록에서 이름을 찾는다. 모양은 [SharedByTextView]
///
/// 테스트: test/features/visibility/presentation/widgets/shared_by_text_test.dart
class SharedByText extends ConsumerWidget {
  const SharedByText({
    super.key,
    required this.ownerId,
    this.prefix = '',
    this.style,
    this.maxLines = 2,
  });

  final String? ownerId;
  final String prefix;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SharedByTextView(
      friends: ref.watch(friendsProvider).value,
      ownerId: ownerId,
      prefix: prefix,
      style: style,
      maxLines: maxLines,
    );
  }
}
