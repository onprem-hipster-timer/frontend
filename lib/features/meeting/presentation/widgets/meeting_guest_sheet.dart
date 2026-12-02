import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/turnstile/turnstile.dart';
import 'package:momeet/core/turnstile/turnstile_field.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_guest_errors.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_guest_leave.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_guest_sheet_view.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 게스트의 '편집' 시트를 연다: 게스트 계정 지우기. 지우기를 고르면 [leaveMeetingAsGuest]로 간다
Future<void> showMeetingGuestSheet(BuildContext context, WidgetRef ref) async {
  final token = await showAppSheet<String>(
    context,
    builder: (context) => const MeetingGuestSheet(),
  );
  if (token != null && context.mounted) {
    await leaveMeetingAsGuest(context, ref, token);
  }
}

/// 게스트 계정 지우기. 확인 상자의 새 토큰을 받아 시트를 닫으며 돌려준다(보내기는 되돌리기를 기다린 뒤다)
class MeetingGuestSheet extends ConsumerStatefulWidget {
  const MeetingGuestSheet({super.key});

  @override
  ConsumerState<MeetingGuestSheet> createState() => _MeetingGuestSheetState();
}

class _MeetingGuestSheetState extends ConsumerState<MeetingGuestSheet> {
  late final TurnstileController _turnstile = ref.read(
    turnstileFactoryProvider,
  )!();

  var _busy = false;
  String? _message;

  @override
  void dispose() {
    _turnstile.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      navigator.pop(await _turnstile.nextToken());
    } catch (error) {
      if (mounted) setState(() => _message = guestRefusalText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MeetingGuestSheetView(
      message: _message,
      busy: _busy,
      turnstile: TurnstileField(controller: _turnstile),
      onDelete: _delete,
    );
  }
}
