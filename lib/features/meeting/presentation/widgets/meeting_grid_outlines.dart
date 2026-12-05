import 'package:flutter/rendering.dart';
import 'package:momeet/features/meeting/domain/meeting_grid.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_geometry.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 한눈에 보기의 내 칸 테두리 굵기
const meetingOutlineWidth = 2.0;

/// [mine] 칸을 [color] 테두리([meetingOutlineWidth])로 두른다: 시간별은 날짜 열마다 이어진 칸 묶음, 날짜별·요일별은 칸마다.
/// 테두리는 칸 안쪽에 긋는다
void paintMeetingOutlines(
  Canvas canvas,
  MeetingGridGeometry geometry, {
  required Color color,
  required bool Function(MeetingCell cell) mine,
}) {
  const width = meetingOutlineWidth;
  final grid = geometry.grid;
  final continuous = geometry.shape.continuous;
  final radius = Radius.circular(continuous ? AppRadius.sm : AppRadius.md);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color;
  void draw(Rect rect) => canvas.drawRRect(
    RRect.fromRectAndRadius(rect, radius).deflate(width / 2),
    stroke,
  );
  if (!continuous) {
    for (final cell in grid.cells.where(mine)) {
      draw(geometry.rectOf(cell.column, cell.row));
    }
    return;
  }
  for (var column = 0; column < grid.columns; column++) {
    int? first;
    for (var row = 0; row <= grid.rows; row++) {
      final cell = row < grid.rows ? grid.at(column, row) : null;
      if (cell != null && mine(cell)) {
        first ??= row;
      } else if (first != null) {
        draw(
          geometry
              .rectOf(column, first)
              .expandToInclude(geometry.rectOf(column, row - 1)),
        );
        first = null;
      }
    }
  }
}
