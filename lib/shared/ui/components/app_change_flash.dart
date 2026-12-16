import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/theme/app_radius.dart';

/// [token]이 바뀌면 [child] 뒤에 강조색을 잠깐 깔았다가 걷는다. 앱이 저절로 고친 칸을 알릴 때 쓴다.
///
/// 처음 그릴 때는 깔지 않는다. 애니메이션을 줄였으면 깔지 않는다.
class AppChangeFlash extends StatefulWidget {
  const AppChangeFlash({super.key, required this.token, required this.child});

  final Object? token;
  final Widget child;

  @override
  State<AppChangeFlash> createState() => _AppChangeFlashState();
}

class _AppChangeFlashState extends State<AppChangeFlash>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: 1,
  );

  @override
  void didUpdateWidget(AppChangeFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primaryContainer;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: Curves.easeIn.transform(1 - _controller.value) * 0.8,
          ),
          borderRadius: AppRadius.lgAll,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}
