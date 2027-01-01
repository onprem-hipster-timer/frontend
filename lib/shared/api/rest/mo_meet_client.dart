// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';

import 'schedules/schedules_client.dart';
import 'timers/timers_client.dart';
import 'tags/tags_client.dart';
import 'todos/todos_client.dart';
import 'meetings/meetings_client.dart';
import 'friends/friends_client.dart';
import 'users/users_client.dart';
import 'visibility/visibility_client.dart';
import 'push/push_client.dart';
import 'holidays/holidays_client.dart';
import 'guests/guests_client.dart';
import 'graph_ql/graph_ql_client.dart';
import 'health/health_client.dart';

/// onperm-hipster-timer-backend `vdev`
class MoMeetClient {
  MoMeetClient(Dio dio, {String? baseUrl}) : _dio = dio, _baseUrl = baseUrl;

  final Dio _dio;
  final String? _baseUrl;

  static String get version => 'dev';

  SchedulesClient? _schedules;
  TimersClient? _timers;
  TagsClient? _tags;
  TodosClient? _todos;
  MeetingsClient? _meetings;
  FriendsClient? _friends;
  UsersClient? _users;
  VisibilityClient? _visibility;
  PushClient? _push;
  HolidaysClient? _holidays;
  GuestsClient? _guests;
  GraphQlClient? _graphQl;
  HealthClient? _health;

  SchedulesClient get schedules =>
      _schedules ??= SchedulesClient(_dio, baseUrl: _baseUrl);

  TimersClient get timers => _timers ??= TimersClient(_dio, baseUrl: _baseUrl);

  TagsClient get tags => _tags ??= TagsClient(_dio, baseUrl: _baseUrl);

  TodosClient get todos => _todos ??= TodosClient(_dio, baseUrl: _baseUrl);

  MeetingsClient get meetings =>
      _meetings ??= MeetingsClient(_dio, baseUrl: _baseUrl);

  FriendsClient get friends =>
      _friends ??= FriendsClient(_dio, baseUrl: _baseUrl);

  UsersClient get users => _users ??= UsersClient(_dio, baseUrl: _baseUrl);

  VisibilityClient get visibility =>
      _visibility ??= VisibilityClient(_dio, baseUrl: _baseUrl);

  PushClient get push => _push ??= PushClient(_dio, baseUrl: _baseUrl);

  HolidaysClient get holidays =>
      _holidays ??= HolidaysClient(_dio, baseUrl: _baseUrl);

  GuestsClient get guests => _guests ??= GuestsClient(_dio, baseUrl: _baseUrl);

  GraphQlClient get graphQl =>
      _graphQl ??= GraphQlClient(_dio, baseUrl: _baseUrl);

  HealthClient get health => _health ??= HealthClient(_dio, baseUrl: _baseUrl);
}
