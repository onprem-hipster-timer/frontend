import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog_view.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../shared/samples_shared.dart';

/// 예고 상황. (이름, 안내 문구, 다시 동의해야 하는지, 이미 시행했는지)
const _situations = <(String, String?, bool, bool)>[
  ('시행 전', '개인정보 보관 기간이 바뀝니다', false, false),
  ('시행 전, 다시 동의해야 함', '개인정보 보관 기간이 바뀝니다', true, false),
  ('이미 시행함', null, false, true),
  (
    '안내 문구가 긴 경우',
    '개인정보 보관 기간이 바뀝니다. 탈퇴하면 3일 뒤 계정과 모든 데이터를 지우는 것은 그대로이고, '
        '지운 데이터가 백업에 남는 기간을 70일에서 30일로 줄입니다. '
        '모임이 끝나고 30일이 지나면 게스트 이름과 고른 시간을 지웁니다. '
        '사용성 분석 기록은 지금처럼 최대 9개월 동안 보관합니다.',
    false,
    false,
  ),
];

@widgetbook.UseCase(
  name: '약관 예고 창',
  type: ConsentNoticeDialogView,
  path: '[마이페이지]',
)
Widget consentNoticeDialogView(BuildContext context) {
  final knobs = context.knobs;
  final (_, message, requiresReconsent, inEffect) = knobs.object.dropdown(
    label: '상황',
    options: _situations,
    labelBuilder: (situation) => situation.$1,
    description: '다시 동의해야 하는 예고는 시행일이 지나면 동의 화면으로 바뀌므로 이 창은 시행 전에만 그 줄을 적는다',
  );
  final hasLink = knobs.boolean(label: '약관 주소 있음', initialValue: true);
  // 앱에서는 회원이 앱에 들어왔을 때 확인하지 않은 예고를 한 번 띄우고, 마이페이지 설정의 약관 예고 줄을 눌러도 연다.
  // 확인을 누르면 본 것으로 남기고 닫는다. 링크를 누르면 바뀌는 약관을 새 탭으로 연다
  return DialogPreview(
    child: ConsentNoticeDialogView(
      notice: ConsentNoticeRead(
        version: '2027-01-01',
        effectiveAt: DateTime(2027, 1, 1).toUtc(),
        url: hasLink ? 'https://mo.momeet.date/terms' : null,
        requiresReconsent: requiresReconsent,
        message: message,
        inEffect: inEffect,
      ),
      onConfirm: () => Navigator.of(context).pop(),
      onOpenTerms: () {},
    ),
  );
}
