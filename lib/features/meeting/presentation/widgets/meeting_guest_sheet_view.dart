import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/domain/terms.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 게스트 계정 지우기 시트: 지우면 무엇이 사라지는지, 사람 확인 상자([turnstile]), 거절 안내([message]).
/// [busy]면 지우기를 누를 수 없다
class MeetingGuestSheetView extends StatelessWidget {
  const MeetingGuestSheetView({
    super.key,
    required this.message,
    required this.busy,
    required this.turnstile,
    required this.onDelete,
  });

  /// 지우지 못한 까닭. 없으면 null
  final String? message;

  /// 보내는 중
  final bool busy;

  /// 사람 확인 상자
  final Widget turnstile;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = this.message;
    return AppFormSheet(
      title: '게스트 계정 지우기',
      actions: AppFormActionBar(
        submitLabel: '지우기',
        onSubmit: onDelete,
        busy: busy,
      ),
      children: [
        Text(
          '내 시간과 닉네임이 이 ${Terms.meeting}에서 지워집니다. 되돌리기 알림이 닫히면 되돌릴 수 없습니다.',
          style: theme.textTheme.bodyMedium,
        ),
        turnstile,
        if (message != null)
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
  }
}
