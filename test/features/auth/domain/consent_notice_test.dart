import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/features/auth/domain/consent_notice.dart';

import '../../../helpers/fake_rest_clients.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko'));

  group('띄울 예고', () {
    final notice = makeConsentNotice();
    final member = FakeUsersClient(
      consentRequired: false,
    ).profile.copyWith(consentNotice: notice);

    test('동의를 마친 회원이 아직 확인하지 않은 예고면 그 예고다', () {
      expect(unseenConsentNotice(member), notice);
    });

    test('이미 확인한 예고면 띄우지 않는다', () {
      final seen = member.copyWith(
        consentNotice: notice.copyWith(seenAt: DateTime.utc(2099)),
      );
      expect(unseenConsentNotice(seen), isNull);
    });

    test('예고가 없으면 띄우지 않는다', () {
      expect(unseenConsentNotice(member.copyWith(consentNotice: null)), isNull);
    });

    test('약관 동의가 필요하면 띄우지 않는다', () {
      expect(
        unseenConsentNotice(member.copyWith(consentRequired: true)),
        isNull,
      );
    });

    test('탈퇴를 기다리는 중이면 띄우지 않는다', () {
      expect(
        unseenConsentNotice(
          member.copyWith(deletionRequestedAt: DateTime.utc(2026)),
        ),
        isNull,
      );
    });

    test('로그인한 회원 프로필이 없으면 띄우지 않는다', () {
      expect(unseenConsentNotice(null), isNull);
    });
  });

  group('문구', () {
    test('아직 시행 전이면 바뀐다고 알리고 바뀌는 약관을 보인다', () {
      final notice = makeConsentNotice(message: '개인정보 보관 기간이 바뀝니다');
      expect(notice.title, '6월 1일부터 약관이 바뀝니다');
      expect(notice.body, '개인정보 보관 기간이 바뀝니다');
      expect(notice.linkLabel, '바뀌는 약관 보기');
      expect(notice.rowLabel, '6월 1일부터 바뀌는 약관');
    });

    test('시행 전에 다시 동의해야 하면 본문 끝에 그 사실을 한 줄 덧붙인다', () {
      final notice = makeConsentNotice(
        message: '개인정보 보관 기간이 바뀝니다',
        requiresReconsent: true,
      );
      expect(
        notice.body,
        '개인정보 보관 기간이 바뀝니다\n\n그날부터 계속 쓰려면 바뀐 약관에 다시 동의해야 합니다.',
      );
    });

    test('다시 동의해야 하는데 안내 문구가 없으면 그 한 줄만 적는다', () {
      final notice = makeConsentNotice(requiresReconsent: true);
      expect(notice.body, '그날부터 계속 쓰려면 바뀐 약관에 다시 동의해야 합니다.');
    });

    test('이미 시행했으면 바뀌었다고 알리고 바뀐 약관을 보인다', () {
      final notice = makeConsentNotice(inEffect: true);
      expect(notice.title, '6월 1일부터 약관이 바뀌었습니다');
      expect(notice.linkLabel, '바뀐 약관 보기');
      expect(notice.rowLabel, '6월 1일부터 바뀐 약관');
    });

    test('시행했으면 다시 동의하라는 줄을 덧붙이지 않는다', () {
      final notice = makeConsentNotice(requiresReconsent: true, inEffect: true);
      expect(notice.body, isNull);
    });

    test('안내 문구가 없고 다시 동의할 필요도 없으면 본문이 없다', () {
      expect(makeConsentNotice().body, isNull);
    });
  });

  group('시행일', () {
    // 기기 시간대의 0시 30분과 23시 30분은 UTC 0시가 아닌 시간대라면 UTC로는 다른 날이다
    test('기기 시간대로 6월 1일 0시 30분이면 UTC로 전날이어도 6월 1일이다', () {
      final notice = makeConsentNotice(
        effectiveAt: DateTime(2099, 6, 1, 0, 30).toUtc(),
      );
      expect(notice.title, '6월 1일부터 약관이 바뀝니다');
    });

    test('기기 시간대로 5월 31일 23시 30분이면 UTC로 다음 날이어도 5월 31일이다', () {
      final notice = makeConsentNotice(
        effectiveAt: DateTime(2099, 5, 31, 23, 30).toUtc(),
      );
      expect(notice.title, '5월 31일부터 약관이 바뀝니다');
    });
  });
}
