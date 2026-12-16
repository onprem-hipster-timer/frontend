import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Object token, {bool reduce = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: AppChangeFlash(token: token, child: const Text('매주 월요일')),
          ),
        ),
      );

  double alpha(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('매주 월요일'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    return (box.decoration as BoxDecoration).color!.a;
  }

  testWidgets('처음 그릴 때는 밝히지 않는다', (tester) async {
    await pump(tester, 1);

    expect(alpha(tester), 0);
  });

  testWidgets('값이 바뀌면 잠깐 밝혔다가 걷는다', (tester) async {
    await pump(tester, 1);
    await pump(tester, 2);
    await tester.pump(const Duration(milliseconds: 100));

    expect(alpha(tester), greaterThan(0));
    await tester.pumpAndSettle();
    expect(alpha(tester), 0);
  });

  testWidgets('애니메이션을 줄였으면 값이 바뀌어도 밝히지 않는다', (tester) async {
    await pump(tester, 1, reduce: true);
    await pump(tester, 2, reduce: true);
    await tester.pump(const Duration(milliseconds: 100));

    expect(alpha(tester), 0);
  });
}
