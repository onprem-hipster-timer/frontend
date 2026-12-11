import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_guest_sheet_view.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../shared/samples_shared.dart';
import 'samples_turnstile.dart';

/// 지우기 위에 뜨는 거절 안내
const _messages = <String, String?>{
  '없음': null,
  '확인 실패': '사람인지 확인하지 못했습니다. 다시 시도해 주세요',
  '연결 끊김': '네트워크 연결을 확인해 주세요',
};

@widgetbook.UseCase(
  name: '게스트 계정 지우기 시트',
  type: MeetingGuestSheetView,
  path: '[모임]/참여자',
)
Widget meetingGuestSheetView(BuildContext context) {
  final knobs = context.knobs;
  final turnstile = turnstileKnob(
    context,
    description: '사람 확인 상자(Cloudflare Turnstile) 상태',
  );
  final message = knobs.object.dropdown(
    label: '안내',
    options: _messages.keys.toList(),
    description: '지우지 못하면 까닭을 알린다',
  );
  final busy = knobs.boolean(
    label: '보내는 중',
    description: '누른 뒤 끝날 때까지 지우기를 누를 수 없다',
  );
  // 앱에서는 게스트가 '일정 참여자'의 편집을 누르면 아래에서 올라온다. 지우기를 누르면 확인 창으로 한 번 더 묻는다
  return SheetPreview(
    child: Builder(
      builder: (context) => MeetingGuestSheetView(
        message: _messages[message],
        busy: busy,
        turnstile: SampleTurnstileField(status: turnstile),
        onDelete: () => Navigator.of(context).pop(),
      ),
    ),
  );
}

@widgetbook.UseCase(
  name: '게스트 계정 지우기 확인 창',
  type: AppConfirmDialog,
  path: '[모임]/참여자',
)
Widget meetingGuestDeleteDialog(BuildContext context) {
  // 시트의 지우기를 누르면 뜬다. 지우기를 누르면 바로 지우고 시트를 닫으며, 취소하면 시트로 돌아간다
  return const DialogPreview(
    child: AppConfirmDialog(
      title: meetingGuestDeleteTitle,
      content: meetingGuestDeleteQuestion,
      confirmText: meetingGuestDeleteConfirm,
      destructive: true,
    ),
  );
}
