import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/domain/meeting_grid.dart';
import 'package:momeet/features/meeting/domain/meeting_shading.dart';
import 'package:momeet/features/meeting/domain/my_availability.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_painter.dart';

/// [viewing]이 바뀌면 입력과 한눈에 보기 사이를 짧게 섞는다(애니메이션을 줄였으면 바로). [builder]는 한눈에 보기
/// 모양의 몫(0이면 입력, 1이면 한눈에 보기)을 받아 그릴 때마다 읽는다. 다시 그리는 범위는 [builder]의 그림으로 묶는다
class MeetingViewFade extends StatefulWidget {
  const MeetingViewFade({
    super.key,
    required this.viewing,
    required this.builder,
  });

  final bool viewing;
  final Widget Function(Animation<double> share) builder;

  @override
  State<MeetingViewFade> createState() => _MeetingViewFadeState();
}

class _MeetingViewFadeState extends State<MeetingViewFade>
    with SingleTickerProviderStateMixin {
  late final _share = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: widget.viewing ? 1 : 0,
  );

  @override
  void didUpdateWidget(MeetingViewFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewing == widget.viewing) return;
    final target = widget.viewing ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _share.value = target;
    } else {
      _share.animateTo(target, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _share.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: widget.builder(_share));
}

/// 바뀐 내 칸을 이전 답에서 지금 답으로 짧게 섞는다
class MeetingAnswerFade {
  MeetingAnswerFade(TickerProvider vsync)
    : controller = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 180),
        value: 1,
      );

  final AnimationController controller;

  /// 섞기 시작한 이전 답(칸 자리마다)
  List<MeetingAnswer>? _from;

  /// 끄는 동안 이미 보인 결과. 다음 바뀜에서 이 칸은 섞지 않는다
  Map<MeetingCell, MeetingAnswer>? shown;

  /// [before]에서 [after]로 바뀌었다. 내 답이 바뀐 칸이 있으면 섞는다
  void changed(
    MeetingShading before,
    MeetingShading after, {
    required bool animate,
  }) {
    final shown = this.shown;
    this.shown = null;
    if (!animate || before.grid != after.grid) return;
    final from = [
      for (final cell in before.grid.cells)
        shown?[cell] ?? before.answerAt(cell),
    ];
    if (!after.grid.cells.any(
      (cell) => from[cell.index] != after.answerAt(cell),
    )) {
      return;
    }
    _from = from;
    controller.forward(from: 0);
  }

  MeetingGridTransition? value() {
    final from = _from;
    return from == null || controller.isCompleted
        ? null
        : (from: from, progress: Curves.easeOut.transform(controller.value));
  }

  void dispose() => controller.dispose();
}
