// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/push_config_read.dart';
import '../models/push_subscription_delete.dart';
import '../models/push_subscription_upsert.dart';
import '../models/push_test_read.dart';

part 'push_client.g.dart';

@RestApi()
abstract class PushClient {
  factory PushClient(Dio dio, {String? baseUrl}) = _PushClient;

  /// Get Push Config.
  ///
  /// 푸시를 쓸 수 있는지와 구독할 때 쓰는 VAPID 공개 키. VAPID 설정이 없으면 `enabled`가 `false`입니다.
  @GET('/v1/push/config')
  Future<PushConfigRead> getPushConfigV1PushConfigGet({
    @DioOptions() RequestOptions? options,
  });

  /// Put Push Subscription.
  ///
  /// 구독 등록. 같은 `endpoint`가 이미 있으면 내용을 바꾸고 소유자를 현재 사용자로 둡니다.
  ///
  /// `endpoint`는 허용한 푸시 서버(`PUSH_ENDPOINT_ALLOWED_HOSTS`)의 https 주소여야 합니다(아니면 422).
  /// 사용자의 구독이 `PUSH_SUBSCRIPTION_LIMIT`를 넘으면 가장 오래 등록되지 않은 구독부터 지웁니다.
  @PUT('/v1/push/subscriptions')
  Future<void> putPushSubscriptionV1PushSubscriptionsPut({
    @Body() required PushSubscriptionUpsert body,
    @Header('user-agent') String? userAgent,
    @DioOptions() RequestOptions? options,
  });

  /// Delete Push Subscription.
  ///
  /// 구독 삭제. 그 `endpoint`의 내 구독이 없으면 404입니다.
  @DELETE('/v1/push/subscriptions')
  Future<void> deletePushSubscriptionV1PushSubscriptionsDelete({
    @Body() required PushSubscriptionDelete body,
    @DioOptions() RequestOptions? options,
  });

  /// Send Test Push.
  ///
  /// 내 모든 구독으로 시험 알림을 보냅니다.
  ///
  /// `results`는 구독마다 하나입니다. `outcome`은 `ok`(푸시 서버가 접수함), `gone`(구독이 없어져 지움),.
  /// `retry`(일시 오류), `rejected`(푸시 서버가 거절했거나 보낼 수 없는 구독)입니다.
  @POST('/v1/push/test')
  Future<PushTestRead> sendTestPushV1PushTestPost({
    @DioOptions() RequestOptions? options,
  });
}
