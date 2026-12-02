import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncData, AsyncError, AsyncLoading, AsyncValue;
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/friend_checklist.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'samples_visibility.dart';

final _states = <String, AsyncValue<List<FriendRead>>>{
  '친구 있음': AsyncData(sampleFriends),
  '친구 없음': const AsyncData([]),
  '불러오는 중': const AsyncLoading(),
  '불러오지 못함': AsyncError(Exception('네트워크 오류'), StackTrace.empty),
};

@widgetbook.UseCase(name: '공유할 친구 고르기', type: FriendChecklist, path: '[공유]')
Widget friendChecklist(BuildContext context) {
  final knobs = context.knobs;
  final state = knobs.object.dropdown(
    label: '친구 목록',
    options: _states.keys.toList(),
  );
  final enabled = knobs.boolean(
    label: '누를 수 있음',
    initialValue: true,
    description: '저장하는 동안에는 고를 수 없다',
  );
  // 앱에서는 공유 설정 시트에서 '선택한 친구'를 고르면 그 아래에 펼쳐진다
  return SingleChildScrollView(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: FriendChecklist(
      friends: _states[state]!,
      selected: {sampleFriends.first.userId},
      enabled: enabled,
      onChanged: (_, _) {},
      onRetry: () {},
    ),
  );
}
