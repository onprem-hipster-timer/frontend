import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/domain/meeting_grid.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_geometry.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_outlines.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 격자 바로 아래의 옅은 색 설명: 다른 참여자 농도(1명 ~ 모두). 내 칸의 색은 붓 고르기([MeetingBrushPicker])가 보인다.
///
/// 한눈에 보기([viewing])면 나를 넣은 참여자 농도와, 붓 고르기 대신 내 칸 테두리를 설명한다
class MeetingGridLegend extends StatelessWidget {
  const MeetingGridLegend({
    super.key,
    required this.othersTotal,
    required this.hasSelf,
    this.viewing = false,
  });

  final int othersTotal;
  final bool hasSelf;
  final bool viewing;

  @override
  Widget build(BuildContext context) {
    final total = othersTotal + (viewing ? 1 : 0);
    if (total == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = MeetingGridColors.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final levels = {
      for (var count = 1; count <= total; count++)
        availabilityShade(count, total),
    };
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('${hasSelf && !viewing ? '다른 참여자' : '참여자'} 1명', style: style),
            const SizedBox(width: 6),
            for (final level in levels)
              _Swatch(
                Color.alphaBlend(colors.shade(level)!, colors.base),
                border: colors.border,
              ),
            if (total > 1) ...[
              const SizedBox(width: 4),
              Text('$total명', style: style),
            ],
          ],
        ),
        if (viewing) ...[
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Swatch(
                colors.base,
                border: colors.mine,
                width: meetingOutlineWidth,
              ),
              const SizedBox(width: 4),
              Text('내 시간', style: style),
            ],
          ),
        ],
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color, {required this.border, this.width = 1});

  final Color color;
  final Color border;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.only(right: 2),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: border, width: width),
        borderRadius: AppRadius.xsAll,
      ),
    );
  }
}
