import 'package:flutter/foundation.dart';
import 'package:momeet/features/meeting/domain/meeting_board.dart';
import 'package:momeet/features/meeting/presentation/providers/meeting_autosave.dart';

/// 모임 화면의 값과 내 가능 시간의 저장 상태, 격자를 칠하는 중인지
@immutable
class MeetingBoardState {
  const MeetingBoardState(
    this.board, {
    this.status = MeetingSaveStatus.idle,
    this.editing = true,
  });

  final MeetingBoard board;
  final MeetingSaveStatus status;

  /// 내 시간을 칠하는 중(입력)인지. 아니면 한눈에 보기다
  final bool editing;

  MeetingBoardState copyWith({
    MeetingBoard? board,
    MeetingSaveStatus? status,
    bool? editing,
  }) => MeetingBoardState(
    board ?? this.board,
    status: status ?? this.status,
    editing: editing ?? this.editing,
  );
}
