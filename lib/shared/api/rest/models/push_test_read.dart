// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'push_test_result.dart';

part 'push_test_read.freezed.dart';
part 'push_test_read.g.dart';

/// 시험 전송 결과 (구독마다 하나)
@Freezed()
abstract class PushTestRead with _$PushTestRead {
  const factory PushTestRead({required List<PushTestResult> results}) =
      _PushTestRead;

  factory PushTestRead.fromJson(Map<String, Object?> json) =>
      _$PushTestReadFromJson(json);
}
