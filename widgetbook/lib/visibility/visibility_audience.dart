import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/domain/visibility_choice.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_audience.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'samples_visibility.dart';

final _stamp = DateTime.utc(2026, 3, 2);

@widgetbook.UseCase(name: '볼 수 있는 사람', type: VisibilityAudience, path: '[공유]')
Widget visibilityAudience(BuildContext context) {
  final knobs = context.knobs;
  final level = knobs.object.dropdown(
    label: '고른 공유 범위',
    options: resourceVisibilityLevels,
    labelBuilder: visibilityLevelLabel,
  );
  final hasFriends = knobs.boolean(
    label: '친구 있음',
    initialValue: true,
    description: '친구가 없으면 친구 모두를 골라도 나만 볼 수 있다고 알린다',
  );
  final filled = knobs.boolean(
    label: '고른 친구·허용 목록 있음',
    initialValue: true,
    description: '고른 친구가 없으면 고르라고, 허용 목록이 비었으면 나만 볼 수 있다고 알린다',
  );
  final friends = hasFriends ? sampleFriends : const <FriendRead>[];
  final choice = VisibilityChoice.from(
    VisibilityRead(
      id: 'visibility-1',
      resourceType: ResourceType.schedule,
      resourceId: 'schedule-1',
      ownerId: 'me',
      level: level,
      createdAt: _stamp,
      updatedAt: _stamp,
      allowedUserIds: [
        if (filled)
          for (final friend in friends.take(2)) friend.userId,
      ],
      allowedEmails: [if (filled) 'momo@example.com'],
      allowedDomains: [if (filled) 'example.org'],
    ),
  );
  // 앱에서는 공유 설정 시트의 저장 버튼 위에 놓인다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: VisibilityAudience(choice: choice, friends: friends),
  );
}
