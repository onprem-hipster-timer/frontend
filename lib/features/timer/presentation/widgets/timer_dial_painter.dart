import 'dart:math' as math;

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

/// 타이머 다이얼의 원판. [motion]이 움직이는 동안 위젯을 다시 만들지 않고 원판만 다시 그린다
///
/// 테스트: test/features/timer/presentation/widgets/timer_dial_motion_test.dart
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

  /// 지금 채워 그리는 한 바퀴의 비율 (0~1)
  double get fraction =>
      (dialMotionAt(from, to, sweep: sweep, t: motion.value).inMicroseconds /
              face.inMicroseconds)
          .clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final fraction = this.fraction;
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    final center = size.center(Offset.zero);
    final showLabels = labels && side >= _minLabelSide;
    final step = face.inMinutes ~/ 12;
    final labelPainters = [
      if (showLabels)
        for (var i = 0; i < 12; i++)
          TextPainter(
            text: TextSpan(text: '${i * step}', style: labelStyle),
            textDirection: TextDirection.ltr,
          )..layout(),
    ];
    // 숫자는 한 변 끝에 닿게 두고, 원판은 숫자 바로 안쪽까지 키운다
    final labelHalf = labelPainters.fold(
      0.0,
      (half, painter) =>
          math.max(half, math.max(painter.width, painter.height) / 2),
    );
    final labelRadius = side / 2 - labelHalf;
    final radius = showLabels
        ? labelRadius - labelHalf - side * 0.02
        : side / 2 * 0.96;

    canvas.drawCircle(center, radius, Paint()..color = faceColor);

    if (fraction > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * fraction,
        true,
        Paint()..color = fillColor,
      );
    }

    // 60칸 눈금, 한 바퀴의 1/12마다 긴 눈금
    for (var i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      final angle = 2 * math.pi * i / 60 - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * radius * (major ? 0.86 : 0.93),
        center + direction * radius,
        Paint()
          ..color = tickColor
          ..strokeWidth = math.max(1, side * (major ? 0.012 : 0.005)),
      );
    }

    for (var i = 0; i < labelPainters.length; i++) {
      final painter = labelPainters[i];
      final angle = 2 * math.pi * i / 12 - math.pi / 2;
      final position =
          center +
          Offset(math.cos(angle), math.sin(angle)) * labelRadius -
          Offset(painter.width / 2, painter.height / 2);
      painter.paint(canvas, position);
      painter.dispose();
    }

    canvas.drawCircle(center, radius * 0.08, Paint()..color = knobColor);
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
      oldDelegate.labels != labels;
}
