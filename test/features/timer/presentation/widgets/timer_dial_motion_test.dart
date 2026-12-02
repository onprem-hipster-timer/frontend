import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial_painter.dart';

import '../../../../helpers/pump_app.dart';

/// 실행 중인 다이얼 원판이 1초 틱 사이를 고르게 잇는지
void main() {
  /// 60분 다이얼에서 [remaining]이 차지하는 비율
  double fractionOf(Duration remaining) =>
      remaining.inMicroseconds / dialFaceDuration.inMicroseconds;

  /// 1초가 60분 다이얼에서 차지하는 비율
  final oneSecond = fractionOf(const Duration(seconds: 1));

  const tolerance = 1e-9;

  late _DialHost host;

  /// 30분 남은 60분 다이얼을 그린다. [running]이면 남은 시간이 흐르는 중이다
  Future<void> pumpDial(
    WidgetTester tester, {
    Duration remaining = const Duration(minutes: 30),
    bool running = true,
    bool disableAnimations = false,
  }) async {
    host = _DialHost(remaining, running);
    await tester.pumpWidget(
      pumpApp(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: disableAnimations),
            child: Center(
              child: SizedBox.square(
                dimension: 200,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    host.setState = setState;
                    return TimerDial(
                      remaining: host.remaining,
                      running: host.running,
                      face: dialFaceDuration,
                      color: Colors.red,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double fraction(WidgetTester tester) =>
      (tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.byType(TimerDial),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as TimerDialPainter)
          .fraction;

  /// 틱처럼 남은 시간을 [remaining]으로 바꾸고, 바꾼 프레임과 움직임이 시작하는 다음 프레임까지 그린다
  Future<void> tick(
    WidgetTester tester,
    Duration remaining, {
    bool? running,
  }) async {
    host.update(remaining, running ?? host.running);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('실행 중 1초가 줄면 원판이 그 1초 동안 고르게 줄고, 1초 뒤 새 값에 닿는다', (tester) async {
    await pumpDial(tester);
    const next = Duration(minutes: 29, seconds: 59);

    await tick(tester, next);
    final samples = [fraction(tester)];
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      samples.add(fraction(tester));
    }

    expect(samples.first, closeTo(fractionOf(30.minutes), tolerance));
    for (var i = 1; i < samples.length; i++) {
      // 100ms마다 1초 몫의 1/10씩 줄어든다
      expect(
        samples[i - 1] - samples[i],
        closeTo(oneSecond / 10, tolerance),
        reason: '$i번째 100ms',
      );
    }
    expect(samples.last, fractionOf(next));
    // 움직임은 끝 시각 다음 프레임에 멈춘다
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    '1초 틱을 60번 이어도 원판은 실제 남은 시간보다 앞서지 않고 1초 넘게 뒤처지지 않으며 마지막 틱 1초 뒤 그 값에 닿는다',
    (tester) async {
      await pumpDial(tester);
      var remaining = const Duration(minutes: 30);

      for (var second = 0; second < 60; second++) {
        remaining -= const Duration(seconds: 1);
        await tick(tester, remaining);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 250));
          final drawn = fraction(tester);
          expect(
            drawn,
            greaterThanOrEqualTo(fractionOf(remaining) - tolerance),
          );
          expect(
            drawn,
            lessThanOrEqualTo(fractionOf(remaining) + oneSecond + tolerance),
          );
        }
      }

      await tester.pump(const Duration(seconds: 1));
      expect(fraction(tester), fractionOf(remaining));
      expect(remaining, const Duration(minutes: 29));
    },
  );

  testWidgets('줄어드는 도중에 일시정지하면 그 순간의 실제 남은 시간에 바로 멈추고 더 그리지 않는다', (
    tester,
  ) async {
    await pumpDial(tester);
    const paused = Duration(minutes: 29, seconds: 59);
    await tick(tester, paused);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fraction(tester), greaterThan(fractionOf(paused)));

    host.update(paused, false);
    await tester.pump();

    expect(fraction(tester), fractionOf(paused));
    // 멈추기 전에 예약된 프레임 하나가 지나면 더 그리지 않는다
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('일시정지 뒤 다시 시작하면 멈춘 자리에서 이어서 고르게 준다', (tester) async {
    await pumpDial(tester);
    const paused = Duration(minutes: 29, seconds: 59);
    await tick(tester, paused);
    await tester.pump(const Duration(milliseconds: 400));
    host.update(paused, false);
    await tester.pump();

    await tick(tester, paused, running: true);
    expect(fraction(tester), fractionOf(paused));
    expect(tester.hasRunningAnimations, isFalse);

    const next = Duration(minutes: 29, seconds: 58);
    await tick(tester, next);
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      fraction(tester),
      closeTo(fractionOf(paused) - oneSecond / 2, tolerance),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(fraction(tester), fractionOf(next));
  });

  for (final (label, jumped) in [
    ('10분 줄면(새 시간·서버 보정)', const Duration(minutes: 20)),
    ('5분 늘면(연장)', const Duration(minutes: 35)),
    ('3초 줄면', const Duration(minutes: 29, seconds: 57)),
  ]) {
    testWidgets('실행 중 남은 시간이 한 번에 $label 오래 쓸지 않고 150ms 안에 새 값에 닿는다', (
      tester,
    ) async {
      await pumpDial(tester);

      await tick(tester, jumped);
      await tester.pump(const Duration(milliseconds: 150));

      expect(fraction(tester), fractionOf(jumped));
      // 움직임은 끝 시각 다음 프레임에 멈춘다
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('줄어드는 도중에 큰 보정이 오면 그린 자리에서 150ms 안에 새 값으로 간다', (tester) async {
    await pumpDial(tester);
    await tick(tester, const Duration(minutes: 29, seconds: 59));
    await tester.pump(const Duration(milliseconds: 500));

    await tick(tester, const Duration(minutes: 10));
    await tester.pump(const Duration(milliseconds: 150));

    expect(fraction(tester), fractionOf(const Duration(minutes: 10)));
    // 움직임은 끝 시각 다음 프레임에 멈춘다
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('실행 중 시간이 끝나면 0에 바로 멈춘다', (tester) async {
    await pumpDial(tester, remaining: const Duration(seconds: 1));
    await tick(tester, Duration.zero);
    await tester.pump(const Duration(milliseconds: 300));

    host.update(Duration.zero, false);
    await tester.pump();

    expect(fraction(tester), 0);
    // 멈추기 전에 예약된 프레임 하나가 지나면 더 그리지 않는다
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final (label, running) in [('멈춘', false), ('흐르는', true)]) {
    testWidgets('$label 다이얼에 같은 남은 시간이 다시 오면 움직이지 않고 프레임을 예약하지 않는다', (
      tester,
    ) async {
      await pumpDial(tester, running: running);
      await tester.pumpAndSettle();

      for (var i = 0; i < 3; i++) {
        host.update(host.remaining, running);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.hasRunningAnimations, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);
      }
      expect(fraction(tester), fractionOf(30.minutes));
    });
  }

  testWidgets('멈춘 다이얼은 남은 시간이 바뀌면 바로 그 값을 그린다', (tester) async {
    await pumpDial(tester, running: false);

    host.update(const Duration(minutes: 29, seconds: 59), false);
    await tester.pump();

    expect(
      fraction(tester),
      fractionOf(const Duration(minutes: 29, seconds: 59)),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('애니메이션 줄이기 설정이면 틱마다 새 값을 바로 그린다', (tester) async {
    await pumpDial(tester, disableAnimations: true);
    const next = Duration(minutes: 29, seconds: 59);

    host.update(next, true);
    await tester.pump();

    expect(fraction(tester), fractionOf(next));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('틱이 이르거나 늦게 와도 원판은 되돌아가지 않고 실제 남은 시간보다 앞서지 않는다', (tester) async {
    await pumpDial(tester);
    var remaining = 30.minutes;
    var last = fraction(tester);
    // 틱 사이 간격(ms). 남은 시간은 틱마다 1초씩 준다
    for (final gap in [400, 1600, 1000, 200, 1300, 1000]) {
      remaining -= const Duration(seconds: 1);
      await tick(tester, remaining);
      for (var elapsed = 0; elapsed < gap; elapsed += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        final drawn = fraction(tester);
        expect(drawn, lessThanOrEqualTo(last + tolerance));
        expect(drawn, greaterThanOrEqualTo(fractionOf(remaining) - tolerance));
        last = drawn;
      }
    }
    await tester.pump(const Duration(seconds: 2));
    expect(fraction(tester), fractionOf(remaining));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('줄어드는 도중에 다이얼이 사라져도 예외가 없다', (tester) async {
    await pumpDial(tester);
    await tick(tester, const Duration(minutes: 29, seconds: 59));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('줄어드는 동안 프레임마다 다시 만드는 위젯은 없고 원판만 다시 그린다', (tester) async {
    await pumpDial(tester);
    await tick(tester, const Duration(minutes: 29, seconds: 59));

    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final before = fraction(tester);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(fraction(tester), lessThan(before));
    expect(rebuilt, isEmpty);
  });
}

/// 테스트가 바꾸는 다이얼 값
class _DialHost {
  _DialHost(this.remaining, this.running);

  Duration remaining;
  bool running;
  StateSetter? setState;

  void update(Duration remaining, bool running) => setState!(() {
    this.remaining = remaining;
    this.running = running;
  });
}

extension on int {
  Duration get minutes => Duration(minutes: this);
}
