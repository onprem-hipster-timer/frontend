import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial_painter.dart';

/// 다이얼 한 바퀴의 기본 시간
const dialFaceDuration = Duration(minutes: 60);

/// [duration]을 담는 다이얼 한 바퀴 시간.
///
/// 60분 이하는 60분, 더 길면 60분 단위로 올린다 (90분 → 120분).
Duration dialFaceFor(Duration duration) {
  if (duration <= dialFaceDuration) return dialFaceDuration;
  final hours = (duration.inSeconds + 3599) ~/ 3600;
  return Duration(minutes: hours * 60);
}

/// 다이얼로 고르는 시간의 단위. 끌기를 놓을 때, 스크린 리더와 키보드로 바꿀 때 이 단위로 옮긴다
const dialStep = Duration(seconds: 30);

/// 다이얼을 끄는 동안 원판과 시계가 따라가는 단위
const dialDragStep = Duration(seconds: 10);

/// 실행 중인 다이얼의 남은 시간이 이 이하로 줄면 원판을 실제 시간의 속도로 줄이고, 더 크게 바뀌면 짧게 맞춘다. 1초 틱이 한 번 밀려도 고르게 이어진다
const _sweepLimit = Duration(seconds: 2);

/// 한 변이 [size]인 다이얼 위의 [local] 위치가 가리키는 시간.
///
/// 12시에서 시계 방향으로 잰 각도를 [step] 단위로 반올림하고 [step]~[face]로 자른다.
/// 중심에서 [size]의 5% 안쪽은 각도가 불안정해 null.
Duration? dialDurationAt(
  Offset local,
  double size,
  Duration face, {
  Duration step = dialStep,
}) {
  final center = size / 2;
  final dx = local.dx - center;
  final dy = local.dy - center;
  if (math.sqrt(dx * dx + dy * dy) < size * 0.05) return null;

  var angle = math.atan2(dx, -dy);
  if (angle < 0) angle += 2 * math.pi;
  final steps = face.inSeconds ~/ step.inSeconds;
  return step * (angle / (2 * math.pi) * steps).round().clamp(1, steps);
}

/// [duration]을 가장 가까운 [dialStep] 단위로 반올림하고 [dialStep]~[face]로 자른 값
Duration snapDialDuration(Duration duration, Duration face) {
  final steps = face.inSeconds ~/ dialStep.inSeconds;
  return dialStep *
      (duration.inMilliseconds / dialStep.inMilliseconds).round().clamp(
        1,
        steps,
      );
}

/// 남은 시간을 12시부터 시계 방향으로 채운 원판으로 보여 주는 다이얼.
///
/// [onChanged]가 있으면 다이얼을 누르거나 끌어 시간을 고른다. 끄는 동안 원판은 [dialDragStep] 단위로 손가락을 따라가고,
/// [onPreview]에는 놓으면 고를 값(가장 가까운 [dialStep] 단위)을 알린다. 놓거나 끌기가 취소되면 가장 가까운 [dialStep] 단위로 맞춰 [onChanged]를 부르고
/// [onPreview]에 null을 넘기며, 원판은 맞춘 값으로 짧게 움직인다. 끄는 동안 [dialStep] 경계를 넘을 때마다 선택 햅틱을 낸다.
/// 스크린 리더에는 [label] 이름의 슬라이더로 보이고, 초점을 받으면 방향키(위·오른쪽은 늘리기, 아래·왼쪽은 줄이기)와
/// +·-로 [dialStep]씩 [dialStep]~한 바퀴 시간 안에서 바꾼다.
///
/// [running]이면 [remaining]이 2초 이하로 줄 때마다 원판을 그린 자리에서 새 값까지 실제 시간의 속도로 고르게 줄인다.
/// 그보다 크게 바뀌거나 늘면 짧게 맞추고, [running]이 꺼지면 그 순간의 [remaining]을 바로 그린다.
/// 움직이는 동안 다시 그리는 것은 원판뿐이고, 애니메이션 줄이기 설정이면 값이 바뀔 때 바로 그린다.
class TimerDial extends StatefulWidget {
  const TimerDial({
    super.key,
    required this.remaining,
    required this.color,
    this.face,
    this.onChanged,
    this.onPreview,
    this.label,
    this.labels = true,
    this.running = false,
  });

  final Duration remaining;
  final Color color;

  /// 남은 시간이 흐르는 중인지
  final bool running;

  /// 한 바퀴 시간. 없으면 [dialFaceFor] ([remaining])
  final Duration? face;
  final ValueChanged<Duration>? onChanged;

  /// 끄는 동안 손가락이 가리키는 값. 끌기가 끝나면 null
  final ValueChanged<Duration?>? onPreview;

  /// 고르는 시간의 이름 (스크린 리더용)
  final String? label;

  /// 눈금 숫자를 그릴지. 끄면 원판을 그만큼 크게 그린다
  final bool labels;

  @override
  State<TimerDial> createState() => _TimerDialState();
}

class _TimerDialState extends State<TimerDial>
    with SingleTickerProviderStateMixin {
  static const _stepShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
    SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
    CharacterActivator('+'): _StepIntent(1),
    SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
    SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
    CharacterActivator('-'): _StepIntent(-1),
  };

  /// 짧게 맞추는 시간 (놓은 뒤, 크게 바뀐 뒤)
  static const _settleDuration = Duration(milliseconds: 150);

  /// 끄는 동안 손가락이 가리키는 값. 끌지 않으면 null
  Duration? _dragged;

  /// 지금 움직임이 시작한 원판의 남은 시간. 움직이지 않으면 null
  Duration? _from;

  /// 지금 움직임이 실제 시간 속도로 고르게 줄이는 것인지. 아니면 짧게 감속하며 맞춘다
  bool _sweep = false;

  late final _motion = AnimationController(vsync: this);

  @override
  void didUpdateWidget(TimerDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.running) {
      if (oldWidget.running) _stop();
      return;
    }
    if (widget.remaining == oldWidget.remaining) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _stop();
      return;
    }
    final from = _drawn(oldWidget.remaining);
    final gap = from - widget.remaining;
    _from = from;
    _sweep = gap > Duration.zero && gap <= _sweepLimit;
    _motion
      ..duration = _sweep ? gap : _settleDuration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  /// 움직임을 멈추고 지금 값을 그린다
  void _stop() {
    _motion.stop();
    _from = null;
  }

  /// [target]으로 가는 중에 지금 그린 남은 시간
  Duration _drawn(Duration target) =>
      dialMotionAt(_from, target, sweep: _sweep, t: _motion.value);

  Duration get _face => widget.face ?? dialFaceFor(widget.remaining);

  void _drag(Offset local, double side) {
    final picked = dialDurationAt(local, side, _face, step: dialDragStep);
    if (picked == null || picked == _dragged) return;
    final previous = _dragged;
    if (previous != null &&
        previous.inSeconds ~/ dialStep.inSeconds !=
            picked.inSeconds ~/ dialStep.inSeconds) {
      HapticFeedback.selectionClick();
    }
    setState(() => _dragged = picked);
    widget.onPreview?.call(snapDialDuration(picked, _face));
  }

  void _release() {
    final dragged = _dragged;
    if (dragged == null) return;
    final face = _face;
    final snapped = snapDialDuration(dragged, face);
    setState(() {
      _from = dragged;
      _sweep = false;
      _dragged = null;
    });
    _motion
      ..duration = _settleDuration
      ..forward(from: 0);
    widget.onPreview?.call(null);
    if (snapped != widget.remaining) widget.onChanged?.call(snapped);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dialFace = _face;

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        Widget dial = SizedBox.square(
          dimension: side,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: TimerDialPainter(
                motion: _motion,
                from: _from,
                to: _dragged ?? widget.remaining,
                sweep: _sweep,
                face: dialFace,
                fillColor: widget.color,
                faceColor: colorScheme.surfaceContainerHighest,
                tickColor: colorScheme.onSurfaceVariant,
                knobColor: colorScheme.onSurfaceVariant,
                labels: widget.labels,
                labelStyle:
                    Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: side * 0.055,
                    ) ??
                    TextStyle(fontSize: side * 0.055),
                contrastColors: [colorScheme.surface, colorScheme.onSurface],
              ),
            ),
          ),
        );

        final onChanged = widget.onChanged;
        if (onChanged != null) {
          final remaining = widget.remaining;
          Duration? stepped(int steps) => _stepped(steps, dialFace);
          final up = stepped(1);
          final down = stepped(-1);
          dial = Semantics(
            container: true,
            slider: true,
            label: widget.label,
            value: _durationText(remaining),
            increasedValue: up == null ? null : _durationText(up),
            decreasedValue: down == null ? null : _durationText(down),
            onIncrease: up == null ? null : () => onChanged(up),
            onDecrease: down == null ? null : () => onChanged(down),
            child: FocusableActionDetector(
              shortcuts: _stepShortcuts,
              actions: {
                _StepIntent: CallbackAction<_StepIntent>(
                  onInvoke: (intent) {
                    final next = stepped(intent.steps);
                    if (next != null) onChanged(next);
                    return null;
                  },
                ),
              },
              // 끌기는 스크린 리더에 늘리기·줄이기로 대신 내보인다
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onPanDown: (details) => _drag(details.localPosition, side),
                onPanUpdate: (details) => _drag(details.localPosition, side),
                onPanEnd: (_) => _release(),
                onPanCancel: _release,
                child: dial,
              ),
            ),
          );
        }

        return Center(child: dial);
      },
    );
  }

  /// steps번 [dialStep]만큼 옮긴 값. [dialStep]~한 바퀴 시간 밖이라 그 쪽으로 옮겨지지 않으면 null
  Duration? _stepped(int steps, Duration face) {
    final remaining = widget.remaining;
    final next = Duration(
      seconds: (remaining.inSeconds + steps * dialStep.inSeconds).clamp(
        dialStep.inSeconds,
        face.inSeconds,
      ),
    );
    final moved = steps > 0 ? next > remaining : next < remaining;
    return moved ? next : null;
  }

  static String _durationText(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    if (seconds == 0) return '$minutes분';
    return minutes == 0 ? '$seconds초' : '$minutes분 $seconds초';
  }
}

/// 다이얼 시간을 [steps]번 [dialStep]만큼 옮긴다
class _StepIntent extends Intent {
  const _StepIntent(this.steps);

  final int steps;
}
