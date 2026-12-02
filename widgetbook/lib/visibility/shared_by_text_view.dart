import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/shared_by_text_view.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'samples_visibility.dart';

@widgetbook.UseCase(name: '공유한 사람', type: SharedByTextView, path: '[공유]')
Widget sharedByTextView(BuildContext context) {
  final knobs = context.knobs;
  final owner = knobs.object.dropdown(
    label: '공유한 사람',
    description: '친구 목록에서 이름을 찾는다. 친구가 아니면 누가 공유했는지 밝히지 않는다',
    options: sampleOwners.keys.toList(),
  );
  final friendsKnown = knobs.boolean(
    label: '친구 목록을 받음',
    initialValue: true,
    description: '친구 목록을 받기 전이나 받지 못했으면 \'공유받음\'으로 보인다',
  );
  // 앱에서는 그날 일정 목록의 시간 뒤와 공유받은 일정·할 일 안내의 제목 자리에 놓인다
  return Center(
    child: SharedByTextView(
      friends: friendsKnown ? sampleFriends : null,
      ownerId: sampleOwners[owner],
      prefix: '10:00 - 11:00 · ',
    ),
  );
}
