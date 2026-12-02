import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/shared_notice.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../sample_provider_scope.dart';
import 'samples_visibility.dart';

@widgetbook.UseCase(name: '공유받은 항목 안내', type: SharedNotice, path: '[공유]')
Widget sharedNotice(BuildContext context) {
  final owner = context.knobs.object.dropdown(
    label: '공유한 사람',
    description: '친구가 아니면 누가 공유했는지 밝히지 않고 \'공유받음\'으로 보인다',
    options: sampleOwners.keys.toList(),
  );
  // 앱에서는 공유받은 일정 상세와 공유받은 할 일 화면의 맨 위에 놓인다
  return SampleProviderScope(
    overrides: sampleFriendsOverrides,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: SharedNotice(
        ownerId: sampleOwners[owner],
        message: '공유받은 일정이라 보기만 할 수 있습니다',
      ),
    ),
  );
}
