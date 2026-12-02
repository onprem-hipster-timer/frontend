import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/auth/domain/consent_notice.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 예고한 다음 약관을 알리는 창. 언제부터 바뀌는지를 제목으로, 안내 문구를 본문으로 두고, 약관 주소가 있으면
/// 바뀌는 약관을 여는 글자 링크를 둔다.
///
/// 본문이 길거나 화면이 낮으면 제목과 본문을 굴리고 확인 단추는 그대로 둔다.
class ConsentNoticeDialogView extends StatelessWidget {
  const ConsentNoticeDialogView({
    super.key,
    required this.notice,
    required this.onConfirm,
    required this.onOpenTerms,
  });

  final ConsentNoticeRead notice;
  final VoidCallback onConfirm;
  final VoidCallback onOpenTerms;

  @override
  Widget build(BuildContext context) {
    final body = notice.body;
    final hasLink = notice.url != null;
    return AlertDialog(
      scrollable: true,
      title: Text(notice.title),
      content: body == null && !hasLink
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (body != null) Text(body),
                if (body != null && hasLink) const SizedBox(height: 16),
                if (hasLink)
                  AppTextLink(label: notice.linkLabel, onPressed: onOpenTerms),
              ],
            ),
      actions: [FilledButton(onPressed: onConfirm, child: const Text('확인'))],
    );
  }
}
