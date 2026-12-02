import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/features/auth/domain/consent_notice.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 이번 로그인에서 예고 창을 띄운 약관 버전. 로그아웃하면 계정 스코프와 함께 비워진다
final _shownVersionsProvider = Provider<Set<String>>((ref) => {});

/// 탭 화면 틀을 감싸, 회원이 아직 확인하지 않은 약관 예고를 창으로 띄운다.
///
/// 탭 화면에는 로그인과 약관 동의를 마친 회원만 들어오므로 로그인·동의·탈퇴 대기 화면과 게스트에게는 뜨지 않는다.
/// 같은 버전은 이번 로그인에서 한 번만 띄운다. 확인하지 않고 닫았으면 다음 실행에 다시 띄운다.
class ConsentNoticeHost extends ConsumerStatefulWidget {
  const ConsentNoticeHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ConsentNoticeHost> createState() => _ConsentNoticeHostState();
}

class _ConsentNoticeHostState extends ConsumerState<ConsentNoticeHost> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      myProfileProvider,
      (_, next) => _show(next.value),
      fireImmediately: true,
    );
  }

  void _show(MyProfileRead? profile) {
    final notice = unseenConsentNotice(profile);
    if (notice == null) return;
    if (!ref.read(_shownVersionsProvider).add(notice.version)) return;
    // 그리는 중에는 창을 띄울 수 없어 이번 프레임 뒤에 띄운다
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showConsentNoticeDialog(context, notice);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
