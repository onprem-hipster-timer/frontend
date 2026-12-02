import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// [from]에서 [to]로 가는 움직임의 [t] (0~1) 자리. [sweep]이면 고르게, 아니면 감속하며 간다. [from]이 없으면 [to]
Duration dialMotionAt(
  Duration? from,
  Duration to, {
  required bool sweep,
  required double t,
}) {
  if (from == null) return to;
  return from + (to - from) * (sweep ? t : Curves.easeOut.transform(t));
}

/// 다이얼 한 변이 이보다 작으면 숫자를 원판 안에 둔다. 숫자를 밖에 두면 원판 지름이 한 변의 약 80%로 줄어 255px 아래가 된다
const dialLabelsInsideBelowSide = 320.0;

/// 한 변이 정해진 다이얼의 원판·눈금·숫자 자리
typedef TimerDialLayout = ({
  /// 원판 반지름
  double radius,

  /// 긴 눈금의 안쪽 끝 반지름
  double majorTickInner,

  /// 12시부터 시계 방향으로 놓은 숫자 12개의 상자. 다이얼 왼쪽 위가 원점이고, 숫자를 그리지 않으면 비었다
  List<Rect> labelRects,

  /// 숫자를 원판 안에 두는지
  bool inside,
});

/// 타이머 다이얼의 원판. [motion]이 움직이는 동안 위젯을 다시 만들지 않고 원판만 다시 그린다
///
/// 한 변이 [dialLabelsInsideBelowSide] 이상이면 숫자를 원판 밖 다이얼 가장자리에 둔다.
/// 그보다 작으면 원판이 다이얼을 거의 다 채우고 숫자를 긴 눈금 안쪽에 두며, 채운 부채꼴 위의 숫자는
/// [contrastColors] 중 채운 색과 대비가 가장 큰 색으로 그린다. 한 변이 120보다 작으면 숫자를 그리지 않는다.
///
/// 테스트: test/features/timer/presentation/widgets/timer_dial_motion_test.dart, timer_dial_painter_test.dart
class TimerDialPainter extends CustomPainter {
  TimerDialPainter({
    required this.motion,
    required this.from,
    required this.to,
    required this.sweep,
    required this.face,
    required this.fillColor,
    required this.faceColor,
    required this.tickColor,
    required this.knobColor,
    required this.labels,
    required this.labelStyle,
    required this.contrastColors,
  }) : super(repaint: motion);

  /// 숫자를 그리는 가장 작은 다이얼 한 변
  static const _minLabelSide = 120.0;

  final Animation<double> motion;

  /// 움직임이 시작한 남은 시간. 움직이지 않으면 null
  final Duration? from;

  /// 움직임이 끝나는 남은 시간
  final Duration to;

  /// 고르게 움직이는지. 아니면 감속하며 맞춘다
  final bool sweep;
  final Duration face;
  final Color fillColor;
  final Color faceColor;
  final Color tickColor;
  final Color knobColor;
  final bool labels;
  final TextStyle labelStyle;

  /// 채운 부채꼴 위 숫자 색의 후보
  final List<Color> contrastColors;

  /// 지금 채워 그리는 한 바퀴의 비율 (0~1)
  double get fraction =>
      (dialMotionAt(from, to, sweep: sweep, t: motion.value).inMicroseconds /
              face.inMicroseconds)
          .clamp(0.0, 1.0);

  /// 채운 부채꼴 위 숫자의 색. [contrastColors] 중 원판 위에 칠한 [fillColor]와 대비가 가장 큰 것
  Color get labelOnFillColor {
    final under = Color.alphaBlend(fillColor, faceColor);
    return contrastColors.reduce(
      (a, b) => dialContrast(a, under) >= dialContrast(b, under) ? a : b,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fraction = this.fraction;
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    final center = size.center(Offset.zero);
    final (:layout, :labels) = _layout(side);
    final radius = layout.radius;

    canvas.drawCircle(center, radius, Paint()..color = faceColor);

    final sector = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * fraction,
        false,
      )
      ..close();
    if (fraction > 0) {
      canvas.drawPath(sector, Paint()..color = fillColor);
    }

    // 60칸 눈금, 한 바퀴의 1/12마다 긴 눈금
    for (var i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      final angle = 2 * math.pi * i / 60 - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (major ? layout.majorTickInner : radius * 0.93),
        center + direction * radius,
        Paint()
          ..color = tickColor
          ..strokeWidth = math.max(1, side * (major ? 0.012 : 0.005)),
      );
    }

    final origin = center - Offset(side / 2, side / 2);
    void paintLabels(List<TextPainter> painters) {
      for (var i = 0; i < painters.length; i++) {
        painters[i].paint(canvas, origin + layout.labelRects[i].topLeft);
        painters[i].dispose();
      }
    }

    paintLabels(labels);
    if (layout.inside && fraction > 0) {
      // 채운 부채꼴 위의 숫자는 채운 색과 대비가 큰 색으로 덧그린다
      canvas
        ..save()
        ..clipPath(sector);
      paintLabels(_labelPainters(labelStyle.copyWith(color: labelOnFillColor)));
      canvas.restore();
    }

    canvas.drawCircle(center, radius * 0.08, Paint()..color = knobColor);
  }

  /// 한 변이 [side]인 다이얼의 원판·눈금·숫자 자리
  TimerDialLayout layoutFor(double side) {
    final (:layout, :labels) = _layout(side);
    for (final painter in labels) {
      painter.dispose();
    }
    return layout;
  }

  /// [side]의 자리와 배치한 숫자들. 숫자는 부른 쪽이 dispose한다
  ({TimerDialLayout layout, List<TextPainter> labels}) _layout(double side) {
    final labels = this.labels && side >= _minLabelSide
        ? _labelPainters(labelStyle)
        : <TextPainter>[];
    // 숫자 하나가 반지름 방향으로 차지하는 폭의 절반. 가장 큰 숫자의 긴 변으로 잰다
    final labelHalf = labels.fold(
      0.0,
      (half, painter) =>
          math.max(half, math.max(painter.width, painter.height) / 2),
    );
    final gap = side * 0.02;
    final inside = labels.isNotEmpty && side < dialLabelsInsideBelowSide;
    final double radius;
    final double labelRadius;
    if (labels.isEmpty || inside) {
      // 원판이 다이얼을 거의 다 채우고, 숫자는 긴 눈금 안쪽에 둔다
      radius = side / 2 * 0.96;
      labelRadius = radius * 0.86 - gap - labelHalf;
    } else {
      // 숫자는 다이얼 가장자리에 닿게 두고, 원판은 숫자 바로 안쪽까지 키운다
      labelRadius = side / 2 - labelHalf;
      radius = labelRadius - labelHalf - gap;
    }
    return (
      layout: (
        radius: radius,
        majorTickInner: radius * 0.86,
        labelRects: [
          for (var i = 0; i < labels.length; i++)
            Rect.fromCenter(
              center:
                  Offset(side / 2, side / 2) +
                  Offset(
                        math.cos(2 * math.pi * i / 12 - math.pi / 2),
                        math.sin(2 * math.pi * i / 12 - math.pi / 2),
                      ) *
                      labelRadius,
              width: labels[i].width,
              height: labels[i].height,
            ),
        ],
        inside: inside,
      ),
      labels: labels,
    );
  }

  /// 0부터 한 바퀴의 1/12씩 센 숫자 12개
  List<TextPainter> _labelPainters(TextStyle style) {
    final step = face.inMinutes ~/ 12;
    return [
      for (var i = 0; i < 12; i++)
        TextPainter(
          text: TextSpan(text: '${i * step}', style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
  }

  @override
  bool shouldRepaint(TimerDialPainter oldDelegate) =>
      oldDelegate.motion != motion ||
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.sweep != sweep ||
      oldDelegate.face != face ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.faceColor != faceColor ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.knobColor != knobColor ||
      oldDelegate.labelStyle != labelStyle ||
      !listEquals(oldDelegate.contrastColors, contrastColors) ||
      oldDelegate.labels != labels;
}

/// 두 색의 WCAG 대비율 (1~21)
double dialContrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
