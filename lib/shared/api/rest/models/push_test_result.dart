// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'push_test_result_outcome.dart';

part 'push_test_result.freezed.dart';
part 'push_test_result.g.dart';

/// 구독 하나의 시험 전송 결과
@Freezed()
abstract class PushTestResult with _$PushTestResult {
  const factory PushTestResult({
    required PushTestResultOutcome outcome,
    required int? status,
  }) = _PushTestResult;

  factory PushTestResult.fromJson(Map<String, Object?> json) =>
      _$PushTestResultFromJson(json);
}
