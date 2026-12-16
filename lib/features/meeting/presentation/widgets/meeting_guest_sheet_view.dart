import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/domain/terms.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 지우기를 누르면 묻는 확인 창의 문구
const meetingGuestDeleteTitle = '게스트 계정 삭제';
const meetingGuestDeleteQuestion =
    '이 ${Terms.meeting}에 남긴 내 시간과 닉네임이 지워집니다. 지운 뒤에는 되돌릴 수 없습니다.';
const meetingGuestDeleteConfirm = '지우기';

/// 지운 뒤 알림
const meetingGuestDeleted = '게스트 계정을 지웠습니다';

/// 게스트의 '편집' 시트: 닉네임([name], 바꾸려면 정규 유저로 바꾼다), 게스트 계정 지우기(무엇이 사라지는지, 사람
/// 확인 상자([turnstile]), 거절 안내([message])). [busy]면 아무것도 누를 수 없다
class MeetingGuestSheetView extends StatelessWidget {
  const MeetingGuestSheetView({
    super.key,
    required this.name,
    required this.message,
    required this.busy,
    required this.turnstile,
    required this.onUpgrade,
    required this.onDelete,
  });

  /// 게스트 닉네임
  final String name;

  /// 지우지 못한 까닭. 없으면 null
  final String? message;

  /// 지우는 중
  final bool busy;

  /// 사람 확인 상자. 지우기에만 쓴다
  final Widget turnstile;

  /// '안전한 정규 유저로 바꾸기'
  final VoidCallback onUpgrade;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = this.message;
    final heading = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.bold,
    );
    return AppFormSheet(
      title: '게스트 정보 편집',
      actions: AppFormActionBar(
        submitLabel: '지우기',
        onSubmit: onDelete,
        busy: busy,
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text('닉네임', style: heading),
            Text(name, style: theme.textTheme.bodyLarge),
            Text(
              '닉네임은 정규 유저가 되면 바꿀 수 있습니다.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: busy ? null : onUpgrade,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.verified_user_outlined, size: 18),
              label: const Text('안전한 정규 유저로 바꾸기'),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppFormSheet.fieldSpacing,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text('게스트 계정 지우기', style: heading),
                Text(
                  '내 시간과 닉네임이 이 ${Terms.meeting}에서 지워집니다. 지운 뒤에는 되돌릴 수 없습니다.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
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
        ),
      ],
    );
  }
}
