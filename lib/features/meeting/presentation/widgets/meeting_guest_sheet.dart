import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/turnstile/turnstile.dart';
import 'package:momeet/core/turnstile/turnstile_field.dart';
import 'package:momeet/features/meeting/presentation/providers/meeting_guest_steps.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_guest_errors.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_guest_sheet_view.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_guest_upgrade_prompt.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 게스트의 '편집' 시트를 연다: 닉네임과 게스트 계정 지우기. 정규 유저로 바꾸기를 고르면 시트를 닫고
/// [upgradeMeetingGuest]로 간다. 지우면 알리고 이 기기의 게스트 세션을 끝낸다(모임 화면은 방문자 화면이 된다)
Future<void> showMeetingGuestSheet(
  BuildContext context,
  WidgetRef ref,
  GuestUser guest,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showAppSheet<MeetingGuestSheetChoice>(
    context,
    builder: (context) => MeetingGuestSheet(guest: guest),
  );
  switch (choice) {
    case null:
      return;
    case MeetingGuestSheetChoice.upgrade:
      if (context.mounted) await upgradeMeetingGuest(context, ref, guest);
    case MeetingGuestSheetChoice.deleted:
      messenger.showAppSnackBar(meetingGuestDeleted);
      // 게스트를 지우면 그 세션도 끝난다. 이 기기의 토큰을 지운다(끝내지 못하면 다음 요청이 알아챈다)
      try {
        await container.read(authProvider.notifier).signOut();
      } on Exception {
        return;
      }
  }
}

/// 게스트의 '편집' 시트를 닫으며 고른 것
enum MeetingGuestSheetChoice { upgrade, deleted }

/// 게스트의 '편집' 시트. 정규 유저로 바꾸기를 누르면 [MeetingGuestSheetChoice.upgrade]로 닫는다. 지우기를 누르면
/// 한 번 더 묻고, 확인 상자의 새 토큰으로 바로 `DELETE /v1/guests/me`를 보낸다. 지우면
/// [MeetingGuestSheetChoice.deleted]로 닫고, 지우지 못하면 시트에 까닭을 보인다
class MeetingGuestSheet extends ConsumerStatefulWidget {
  const MeetingGuestSheet({super.key, required this.guest});

  final GuestUser guest;

  @override
  ConsumerState<MeetingGuestSheet> createState() => _MeetingGuestSheetState();
}

class _MeetingGuestSheetState extends ConsumerState<MeetingGuestSheet> {
  late final TurnstileController _turnstile = ref.read(
    turnstileFactoryProvider,
  )!();

  /// 확인 창이 떠 있다
  var _confirming = false;
  var _busy = false;
  String? _message;

  @override
  void dispose() {
    _turnstile.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || _confirming) return;
    _confirming = true;
    final confirmed = await showAppConfirmDialog(
      context,
      title: meetingGuestDeleteTitle,
      content: meetingGuestDeleteQuestion,
      confirmText: meetingGuestDeleteConfirm,
      destructive: true,
    );
    _confirming = false;
    if (!confirmed || !mounted) return;
    final navigator = Navigator.of(context);
    final guests = ref.read(guestsApiProvider);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await deleteGuestSelf(guests, await _turnstile.nextToken());
      navigator.pop(MeetingGuestSheetChoice.deleted);
    } catch (error) {
      if (mounted) setState(() => _message = guestRefusalText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MeetingGuestSheetView(
      name: widget.guest.name,
      message: _message,
      busy: _busy,
      turnstile: TurnstileField(controller: _turnstile),
      onUpgrade: () =>
          Navigator.of(context).pop(MeetingGuestSheetChoice.upgrade),
      onDelete: _delete,
    );
  }
}
