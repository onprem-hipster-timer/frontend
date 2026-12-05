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

/// 사람(회원 id, 게스트 id)마다 고른 입력·한눈에 보기. 같은 사람이면 다시 불러와도 그대로 두고, 처음이거나 다른
/// 사람으로 바뀌면 불러온 내 답이 없을 때만 입력이다
class MeetingEditingChoice {
  Object? _who;
  var _editing = true;

  /// [who]가 볼 상태. [answered]는 불러온 내 답이 있는지
  bool of(Object who, {required bool answered}) {
    if (who != _who) {
      _who = who;
      _editing = !answered;
    }
    return _editing;
  }

  set editing(bool editing) => _editing = editing;
}
