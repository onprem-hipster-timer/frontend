import 'package:material_ui/material_ui.dart';

/// [maxLines]줄에 다 들어가지 않는 글자를 한 줄로 이어 전광판처럼 왼쪽으로 계속 흘린다
///
/// 다 들어가거나 시스템의 동작 줄이기가 켜져 있으면 [maxLines]줄까지 보이고 나머지는 말줄임으로 줄인다.
/// 흐르는 동안에도 스크린 리더는 글자를 한 번만 읽는다. [TickerMode]가 꺼진 곳(화면 밖에 그려 둔 기간 등)에서는
/// 멈춰 있다.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 1,
  });

  final String text;
  final TextStyle style;
  final int maxLines;

  /// 흐르는 속도(논리 픽셀/초)
  static const speed = 40.0;

  /// 끝과 다시 시작하는 글자 사이 간격
  static const gap = 32.0;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 한 바퀴 거리 [distance]로 돌린다. 이미 같은 거리로 돌고 있으면 그대로 둔다
  void _run(double distance) {
    final duration = Duration(
      milliseconds: (distance / MarqueeText.speed * 1000).round(),
    );
    if (_controller.isAnimating && _controller.duration == duration) return;
    _controller
      ..duration = duration
      ..repeat();
  }

  @override
  Widget build(BuildContext context) {
    final still = Text(
      widget.text,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      return still;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          // 그리는 글자처럼 둘레의 글자 스타일(앱 글꼴)을 이어받아 잰다
          text: TextSpan(
            text: widget.text,
            style: DefaultTextStyle.of(context).style.merge(widget.style),
          ),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
          maxLines: widget.maxLines,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.layout();
        final textWidth = painter.width;
        final lineHeight = painter.height;
        painter.dispose();
        if (fits) {
          _controller.stop();
          return still;
        }
        final distance = textWidth + MarqueeText.gap;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _run(distance);
        });
        final line = Text(
          widget.text,
          maxLines: 1,
          softWrap: false,
          style: widget.style,
        );
        // 흐르는 글자만 다시 그리도록 둘레와 그림 층을 나눈다
        return RepaintBoundary(
          child: SizedBox(
            width: constraints.maxWidth,
            height: lineHeight,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) => Transform.translate(
                  offset: Offset(-_controller.value * distance, 0),
                  child: child,
                ),
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  child: RepaintBoundary(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        line,
                        const SizedBox(width: MarqueeText.gap),
                        // 이어 붙인 두 번째 글자는 끊김 없이 돌기 위한 것이라 읽지 않는다
                        ExcludeSemantics(child: line),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
