import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/features/meeting/domain/meeting_headcount.dart';
import 'package:momeet/shared/providers/api_providers.dart';

/// 로그인하지 않은 방문자가 보는 모임: 결과(`GET /result`)의 칸마다 사람 수와 참여자 수. 공개 모임만 받는다
final meetingHeadcountProvider = FutureProvider.autoDispose
    .family<MeetingHeadcount, String>(
      (ref, meetingId) async => MeetingHeadcount(
        await ref
            .watch(meetingsApiProvider)
            .getMeetingResultV1MeetingsMeetingIdResultGet(meetingId: meetingId),
      ),
    );
