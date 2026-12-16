// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'todo_status.dart';

part 'todo_create.freezed.dart';
part 'todo_create.g.dart';

/// Todo 생성 DTO
@Freezed()
abstract class TodoCreate with _$TodoCreate {
  const factory TodoCreate({
    required String title,
    String? description,
    @JsonKey(name: 'todo_group_id') String? todoGroupId,
    @JsonKey(name: 'tag_ids') List<String>? tagIds,
    DateTime? deadline,
    @JsonKey(name: 'schedule_id') String? scheduleId,
    @JsonKey(name: 'parent_id') String? parentId,
    TodoStatus? status,
  }) = _TodoCreate;

  factory TodoCreate.fromJson(Map<String, Object?> json) =>
      _$TodoCreateFromJson(json);
}
