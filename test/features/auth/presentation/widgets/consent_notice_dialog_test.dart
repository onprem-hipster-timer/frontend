import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/kratos_mocks.dart';
import '../../../../helpers/pump_app.dart';

const _reconsent = '그날부터 계속 쓰려면 바뀐 약관에 다시 동의해야 합니다.';

void main() {
  late KratosTestHarness harness;
  late FakeUsersClient users;
  late List<Uri> opened;

  setUpAll(() async {
    registerKratosFallbacks();
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await KratosTestHarness.create();
    users = FakeUsersClient(consentRequired: false);
    opened = [];
  });

  /// [notice]를 예고한 프로필로 창을 열고 컨테이너를 돌려준다.
  Future<ProviderContainer> open(
    WidgetTester tester,
    ConsentNoticeRead notice,
  ) async {
    users.profile = users.profile.copyWith(consentNotice: notice);
    await tester.pumpWidget(
      pumpApp(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showConsentNoticeDialog(context, notice),
              child: const Text('열기'),
            ),
          ),
        ),
        overrides: [
          ...harness.overrides,
          usersApiProvider.overrideWithValue(users),
          openLinkProvider.overrideWithValue((url) async => opened.add(url)),
        ],
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.text('열기')),
    );
    // 앱에서는 프로필을 이미 받아 듣고 있다
    container.listen(myProfileProvider, (_, _) {});
    await container.read(myProfileProvider.future);
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    return container;
  }

  group('문구', () {
    testWidgets('시행 전이면 바뀌는 날과 안내 문구, 바뀌는 약관 링크를 보인다', (tester) async {
      await open(tester, makeConsentNotice(message: '개인정보 보관 기간이 바뀝니다'));

      expect(find.text('6월 1일부터 약관이 바뀝니다'), findsOneWidget);
      expect(find.text('개인정보 보관 기간이 바뀝니다'), findsOneWidget);
      expect(find.text('바뀌는 약관 보기'), findsOneWidget);
      expect(find.text('확인'), findsOneWidget);
      expect(find.textContaining(_reconsent), findsNothing);
    });

    testWidgets('시행 전에 다시 동의해야 하면 안내 문구 아래에 그 사실을 적는다', (tester) async {
      await open(
        tester,
        makeConsentNotice(message: '개인정보 보관 기간이 바뀝니다', requiresReconsent: true),
      );

      expect(find.text('개인정보 보관 기간이 바뀝니다\n\n$_reconsent'), findsOneWidget);
    });

    testWidgets('이미 시행했으면 바뀌었다고 알리고 바뀐 약관 링크를 보인다', (tester) async {
      await open(tester, makeConsentNotice(inEffect: true));

      expect(find.text('6월 1일부터 약관이 바뀌었습니다'), findsOneWidget);
      expect(find.text('바뀐 약관 보기'), findsOneWidget);
    });

    testWidgets('안내 문구도 약관 주소도 없으면 제목과 확인만 있다', (tester) async {
      await open(tester, makeConsentNotice(url: null));

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.content, isNull);
      expect(find.text('바뀌는 약관 보기'), findsNothing);
      expect(find.text('확인'), findsOneWidget);
    });

    testWidgets('바뀌는 약관 보기를 누르면 예고한 약관 주소를 연다', (tester) async {
      await open(tester, makeConsentNotice());

      await tester.tap(find.text('바뀌는 약관 보기'));
      await tester.pumpAndSettle();

      expect(opened, [Uri.parse('https://mo.momeet.date/terms-next')]);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('닫을 때', () {
    testWidgets('확인을 누르면 그 버전을 본 것으로 남기고 창을 닫는다', (tester) async {
      final container = await open(tester, makeConsentNotice());

      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();

      expect(users.noticeSeen, ['2099-06-01']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        container.read(myProfileProvider).value?.consentNotice?.seenAt,
        isNotNull,
      );
    });

    testWidgets('확인을 눌렀는데 남기지 못하면 알리지 않고 창을 닫으며 본 시각은 비어 있다', (tester) async {
      users.noticeError = httpError('/v1/users/me/consent-notice', 409);
      final container = await open(tester, makeConsentNotice());

      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();

      expect(users.noticeSeen, ['2099-06-01']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        container.read(myProfileProvider).value?.consentNotice?.seenAt,
        isNull,
      );
    });

    testWidgets('창 밖을 눌러 닫으면 본 것으로 남기지 않는다', (tester) async {
      await open(tester, makeConsentNotice());

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(users.noticeSeen, isEmpty);
    });
  });

  testWidgets('작은 휴대폰에서 안내 문구가 길어도 넘치지 않고, 굴려서 링크까지 가는 동안 확인은 그대로 보인다', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await open(tester, makeConsentNotice(message: '개인정보 보관 기간이 바뀝니다. ' * 63));

    expect(tester.takeException(), isNull);
    expect(find.text('6월 1일부터 약관이 바뀝니다').hitTestable(), findsOneWidget);
    expect(find.text('확인').hitTestable(), findsOneWidget);
    expect(find.text('바뀌는 약관 보기').hitTestable(), findsNothing);

    await tester.scrollUntilVisible(
      find.text('바뀌는 약관 보기'),
      200,
      scrollable: find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('바뀌는 약관 보기').hitTestable(), findsOneWidget);
    expect(find.text('확인').hitTestable(), findsOneWidget);
  });
}
