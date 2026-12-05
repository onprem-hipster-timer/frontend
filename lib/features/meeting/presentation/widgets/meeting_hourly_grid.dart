import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/domain/meeting_brush.dart';
import 'package:momeet/features/meeting/domain/meeting_grid.dart';
import 'package:momeet/features/meeting/domain/meeting_shading.dart';
import 'package:momeet/features/meeting/domain/my_availability.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_formatters.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_run_highlight.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_cells.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_geometry.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_hourly_band.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_hourly_day_heads.dart';

/// 시간별 격자: 위에 날짜, 왼쪽에 정각 시각, 가운데 칸. 하루 범위 밖의 시간은 칸 위아래에 한 시간 높이의 '받지
/// 않는 시간' 띠([MeetingHourlyBand])로 보이고, 축에 띠의 위 끝 시각(0:00, 범위의 끝)을 적어 실제 시각을 알린다.
/// 띠는 칸이 아니라 칠할 수 없고, 칸에서 띠로 끈 붓질은 범위 끝 칸에서 멈춘다.
///
/// 날짜 머리를 누르면 답하지 않은 날은 그날 전체를 되는 칸으로 칠하고, 답한 날은 그날을 지운다([brushDay]).
/// 칠할 수도 알릴 수도 없으면([onPaint]·[onLocked]가 없으면) 날짜 머리는 누를 수 없다.
/// 날짜 열이 너무 좁아지면 시각은 왼쪽에 둔 채 날짜와 칸을 옆으로 굴린다.
class MeetingHourlyGrid extends StatelessWidget {
  const MeetingHourlyGrid({
    super.key,
    required this.shading,
    required this.brush,
    required this.onPaint,
    required this.onLocked,
    this.onResetDay,
    this.highlight,
    this.viewing = false,
  });

  final MeetingShading shading;
  final MeetingAnswer brush;
  final MeetingPaint? onPaint;
  final VoidCallback? onLocked;

  /// 한눈에 보기인지([MeetingGridCells.viewing])
  final bool viewing;

  /// 답한 날을 지운다. 없으면 바로 지운다
  final ValueChanged<List<MeetingCell>>? onResetDay;

  /// 강조할 추천 시간 카드
  final MeetingRunHighlight? highlight;

  static const _columnGap = 6.0;

  /// 날짜 열이 이보다 좁아지면 옆으로 굴린다
  static const _minColumnWidth = 40.0;

  /// [column] 날짜 전체를 칠한다
  void _paintDay(int column) {
    final onPaint = this.onPaint;
    if (onPaint == null) return onLocked?.call();
    final grid = shading.grid;
    final day = [
      for (final cell in grid.cells)
        if (cell.column == column) cell,
    ];
    if (day.isEmpty) return;
    final answered = day.any(
      (cell) => shading.answerAt(cell) != MeetingAnswer.unanswered,
    );
    final onResetDay = this.onResetDay;
    if (answered && onResetDay != null) return onResetDay(day);
    onPaint(brushDay(day, shading.answerAt));
  }

  /// 시각을 적는 줄: 첫 줄과 정각
  static List<int> _labelRows(MeetingGrid grid) => [
    for (final (row, minute) in grid.rowMinutes.indexed)
      if (row == 0 || minute % 60 == 0) row,
  ];

  /// 칸 모양. 큰 글자에서도 시각 글자([labelHeight])가 다음 시각과 겹치지 않게 줄을 늘리고 칸을 넓힌다
  static MeetingCellShape _shape(
    MeetingGrid grid,
    List<int> labelRows,
    double labelHeight,
  ) {
    final rowsPerLabel = [
      for (var i = 0; i < labelRows.length; i++)
        (i + 1 < labelRows.length ? labelRows[i + 1] : grid.rows) -
            labelRows[i],
    ].reduce(math.min);
    return MeetingCellShape.hourly(
      slotMinutes: grid.rowMinutes.length > 1
          ? grid.rowMinutes[1] - grid.rowMinutes[0]
          : 60,
      columnGap: _columnGap,
      minRowHeight: (labelHeight + 4) / rowsPerLabel,
    );
  }

  /// 띠와 칸 사이 틈
  static const _bandGap = 4.0;

  /// 하루 범위 밖의 띠 글: 위(0시~시작)와 아래(끝~24시). 범위가 그 끝에 닿으면 null
  static ({String? upper, String? lower, int start, int end}) _bands(
    MeetingGrid grid,
  ) {
    final start = grid.rowMinutes.first;
    final end = grid.cells.map((cell) => cell.endMinute).fold(start, math.max);
    String text(int from, int to) =>
        '${minuteLabel(from)}–${minuteLabel(to)} · 받지 않는 시간';
    return (
      upper: start > 0 ? text(0, start) : null,
      lower: end < minutesPerDay ? text(end, minutesPerDay) : null,
      start: start,
      end: end,
    );
  }

  /// 띠 높이: 한 시간 덩어리 높이로 줄여 둔다(글이 들어갈 높이는 지킨다)
  static double _bandHeight(MeetingGrid grid, double rowHeight, double font) {
    final slot = grid.rowMinutes.length > 1
        ? grid.rowMinutes[1] - grid.rowMinutes[0]
        : 60;
    return math.max(rowHeight * 60 / slot, font * 1.4 + 12);
  }

  @override
  Widget build(BuildContext context) {
    final grid = shading.grid;
    final scaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context).textTheme;
    final labelStyle = theme.labelSmall!;
    final fontSize = scaler.scale(labelStyle.fontSize!);
    final labelRows = _labelRows(grid);
    final shape = _shape(
      grid,
      labelRows,
      fontSize * (labelStyle.height ?? 1.2),
    );
    final rowHeight = shape.height(0, scaler);
    final labelWidth = math.max(44.0, fontSize * 3 + 8);
    final headHeight =
        scaler.scale(labelStyle.fontSize!) * 1.4 +
        scaler.scale(theme.titleSmall!.fontSize!) * 1.4 +
        4;
    final bands = _bands(grid);
    final bandHeight = _bandHeight(grid, rowHeight, fontSize);
    final top = bands.upper == null ? 0.0 : bandHeight + _bandGap;
    final cellsHeight = grid.rows * rowHeight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HourLabels(
          top: headHeight + 8,
          width: labelWidth,
          height:
              top +
              cellsHeight +
              (bands.lower == null ? 0 : _bandGap + bandHeight),
          marks: [
            if (bands.upper != null) (0, minuteLabel(0)),
            for (final row in labelRows)
              (top + row * rowHeight, minuteLabel(grid.rowMinutes[row])),
            if (bands.lower != null)
              (top + cellsHeight + _bandGap, minuteLabel(bands.end)),
          ],
        ),
        Expanded(
          child: _Columns(
            shading: shading,
            shape: shape,
            brush: brush,
            onPaint: onPaint,
            onLocked: onLocked,
            highlight: highlight,
            viewing: viewing,
            headHeight: headHeight,
            bands: (upper: bands.upper, lower: bands.lower),
            bandHeight: bandHeight,
            onTapDay: onPaint == null && onLocked == null ? null : _paintDay,
          ),
        ),
      ],
    );
  }
}

/// 날짜 머리와 칸, 위아래 띠. 날짜 열이 너무 좁아지면 옆으로 굴린다
class _Columns extends StatelessWidget {
  const _Columns({
    required this.shading,
    required this.shape,
    required this.brush,
    required this.onPaint,
    required this.onLocked,
    required this.highlight,
    required this.viewing,
    required this.headHeight,
    required this.bands,
    required this.bandHeight,
    required this.onTapDay,
  });

  final MeetingShading shading;
  final MeetingCellShape shape;
  final MeetingAnswer brush;
  final MeetingPaint? onPaint;
  final VoidCallback? onLocked;
  final MeetingRunHighlight? highlight;
  final bool viewing;
  final double headHeight;

  /// 위아래 띠의 글. 없으면 그 띠는 없다
  final ({String? upper, String? lower}) bands;
  final double bandHeight;

  /// 날짜 머리를 누르면 부른다. 없으면 누를 수 없다
  final ValueChanged<int>? onTapDay;

  @override
  Widget build(BuildContext context) {
    final grid = shading.grid;
    const gap = MeetingHourlyGrid._bandGap;
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed =
            grid.columns * MeetingHourlyGrid._minColumnWidth +
            (grid.columns - 1) * MeetingHourlyGrid._columnGap;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: headHeight,
              child: MeetingHourlyDayHeads(
                shading: shading,
                gap: MeetingHourlyGrid._columnGap,
                onTap: onTapDay,
              ),
            ),
            const SizedBox(height: 8),
            if (bands.upper case final text?) ...[
              MeetingHourlyBand(text: text, height: bandHeight),
              const SizedBox(height: gap),
            ],
            MeetingGridCells(
              shading: shading,
              shape: shape,
              brush: brush,
              onPaint: onPaint,
              highlight: highlight,
              onLocked: onLocked,
              viewing: viewing,
            ),
            if (bands.lower case final text?) ...[
              const SizedBox(height: gap),
              MeetingHourlyBand(text: text, height: bandHeight),
            ],
          ],
        );
        if (needed <= constraints.maxWidth) return body;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: needed, child: body),
        );
      },
    );
  }
}

/// 시간별 왼쪽의 시각: 띠의 위 끝(0:00), 첫 줄(정각이 아니어도), 정각, 아래 띠의 위 끝(범위의 끝)
class _HourLabels extends StatelessWidget {
  const _HourLabels({
    required this.top,
    required this.width,
    required this.height,
    required this.marks,
  });

  /// 날짜 머리만큼 띄우는 위 여백
  final double top;
  final double width;
  final double height;

  /// 위에서부터의 자리와 시각
  final List<(double, String)> marks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: SizedBox(
        width: width,
        height: height,
        child: ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (top, label) in marks)
                Positioned(
                  top: top - 1,
                  left: 0,
                  right: 6,
                  // 한 줄로 두고, 칸보다 넓은 글꼴이면 칸에 맞춰 줄인다
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
