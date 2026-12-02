import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial_painter.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 다이얼 한 변에 따라 숫자를 원판 안·밖에 두는 자리와 채운 부채꼴 위 숫자의 대비
void main() {
  /// 한 변이 [side]인 25분 남은 60분 다이얼을 [theme]으로 그리고 그 원판을 돌려준다
  Future<TimerDialPainter> pumpPainter(
    WidgetTester tester,
    double side, {
    ThemeData? theme,
    Color? color,
  }) async {
    final resolved = theme ?? AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: resolved,
        home: Center(
          child: SizedBox.square(
            dimension: side,
            child: TimerDial(
              remaining: const Duration(minutes: 25),
              face: dialFaceDuration,
              color: color ?? resolved.colorScheme.primary,
            ),
          ),
        ),
      ),
    );
    return tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(TimerDial),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as TimerDialPainter;
  }

  /// 다이얼 가운데에서 [rect]의 가장 가까운·먼 점까지의 거리
  ({double near, double far}) distances(Rect rect, double side) {
    final c = Offset(side / 2, side / 2);
    final nx = (c.dx).clamp(rect.left, rect.right) - c.dx;
    final ny = (c.dy).clamp(rect.top, rect.bottom) - c.dy;
    final fx = math.max((rect.left - c.dx).abs(), (rect.right - c.dx).abs());
    final fy = math.max((rect.top - c.dy).abs(), (rect.bottom - c.dy).abs());
    return (
      near: math.sqrt(nx * nx + ny * ny),
      far: math.sqrt(fx * fx + fy * fy),
    );
  }

  testWidgets(
    '경계보다 1 작은 다이얼은 원판이 거의 다 채우고 숫자를 긴 눈금 안쪽에 두며, 경계 크기부터 숫자를 원판 밖 가장자리에 둔다',
    (tester) async {
      const below = dialLabelsInsideBelowSide - 1;
      final inside = (await pumpPainter(tester, below)).layoutFor(below);
      const at = dialLabelsInsideBelowSide;
      final outside = (await pumpPainter(tester, at)).layoutFor(at);

      expect(inside.inside, isTrue);
      expect(inside.labelRects, hasLength(12));
      expect(inside.radius, closeTo(below / 2 * 0.96, 1e-9));
      for (final rect in inside.labelRects) {
        expect(distances(rect, below).far, lessThan(inside.majorTickInner));
      }

      expect(outside.inside, isFalse);
      expect(outside.labelRects, hasLength(12));
      for (final rect in outside.labelRects) {
        expect(distances(rect, at).near, greaterThan(outside.radius));
        expect(rect.left, greaterThanOrEqualTo(-0.001));
        expect(rect.right, lessThanOrEqualTo(at + 0.001));
        expect(rect.top, greaterThanOrEqualTo(-0.001));
        expect(rect.bottom, lessThanOrEqualTo(at + 0.001));
      }
    },
  );

  // 가로 휴대폰(161.2), 글자 2배로 눌린 세로 휴대폰(242·305), 경계 바로 아래(319)
  for (final side in [
    120.0,
    161.2,
    242.0,
    305.0,
    dialLabelsInsideBelowSide - 1,
  ]) {
    testWidgets('한 변 $side 다이얼의 안쪽 숫자는 서로, 긴 눈금, 가운데 점과 겹치지 않는다', (
      tester,
    ) async {
      final layout = (await pumpPainter(tester, side)).layoutFor(side);
      final rects = layout.labelRects;

      expect(layout.inside, isTrue);
      for (var i = 0; i < rects.length; i++) {
        final d = distances(rects[i], side);
        expect(d.far, lessThan(layout.majorTickInner), reason: '$i');
        expect(d.near, greaterThan(layout.radius * 0.08), reason: '$i');
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse, reason: '$i·$j');
        }
      }
    });
  }

  for (final side in [328.0, 358.0, 398.0]) {
    testWidgets('한 변 $side 다이얼은 숫자를 서로 겹치지 않게 원판 밖에 둔다', (tester) async {
      final layout = (await pumpPainter(tester, side)).layoutFor(side);
      final rects = layout.labelRects;

      expect(layout.inside, isFalse);
      for (var i = 0; i < rects.length; i++) {
        expect(distances(rects[i], side).near, greaterThan(layout.radius));
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse, reason: '$i·$j');
        }
      }
    });
  }

  testWidgets('120 아래 다이얼은 숫자를 그리지 않고 원판이 거의 다 채운다', (tester) async {
    final layout = (await pumpPainter(tester, 119)).layoutFor(119);

    expect(layout.labelRects, isEmpty);
    expect(layout.inside, isFalse);
    expect(layout.radius, closeTo(119 / 2 * 0.96, 1e-9));
  });

  for (final (name, theme) in [
    ('밝은', AppTheme.light()),
    ('어두운', AppTheme.dark()),
  ]) {
    final scheme = theme.colorScheme;
    for (final (fillName, fill) in [
      ('주색', scheme.primary),
      ('흐린 주색(일시정지)', scheme.primary.withValues(alpha: 0.5)),
      ('3차색(휴식)', scheme.tertiary),
      ('오류색(시간 종료)', scheme.error),
    ]) {
      testWidgets('$name 테마 $fillName 부채꼴 위와 빈 원판 위의 숫자는 바탕과 대비 4.5 이상이다', (
        tester,
      ) async {
        final painter = await pumpPainter(
          tester,
          242,
          theme: theme,
          color: fill,
        );
        final onFill = Color.alphaBlend(fill, painter.faceColor);

        expect(
          dialContrast(painter.labelOnFillColor, onFill),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          dialContrast(painter.labelStyle.color!, painter.faceColor),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  }
}
