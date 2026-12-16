import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/recurrence_labels.dart';

void main() {
  // 2026년 3월 2일은 월요일이다
  final monday = DateTime(2026, 3, 2, 10);
  final friday = DateTime(2026, 3, 13, 10);

  group('선택지', () {
    test('선택지 이름의 요일·날짜는 일정의 시작에서 가져온다', () {
      expect(presetLabel(RecurrencePreset.weekly, monday), '매주 월요일');
      expect(presetLabel(RecurrencePreset.weekly, friday), '매주 금요일');
      expect(presetLabel(RecurrencePreset.monthly, friday), '매월 13일');
      expect(presetLabel(RecurrencePreset.yearly, friday), '매년 3월 13일');
    });

    test('고른 선택지의 반복을 다시 보면 같은 선택지다', () {
      const end = RecurrenceCount(3);
      for (final preset in RecurrencePreset.values) {
        final value = presetValue(preset, end);
        if (value == null) continue;
        expect(presetOf(value, monday), preset, reason: '$preset');
      }
    });

    test('시작 요일만 고른 매주는 매주 그 요일 선택지이고, 시작을 옮기면 새 요일을 따른다', () {
      const value = RepeatRule(
        RecurrenceFreq.weekly,
        weekdays: {DateTime.monday},
      );

      expect(presetOf(value, monday), RecurrencePreset.weekly);
      expect(
        presetOf(const RepeatRule(RecurrenceFreq.weekly), friday),
        RecurrencePreset.weekly,
      );
      expect(
        recurrenceLabel(const RepeatRule(RecurrenceFreq.weekly), friday),
        '매주 금요일',
      );
    });

    test('간격이 있거나 요일을 여럿 고른 반복은 직접 설정으로 풀어 쓴다', () {
      const everyTwoWeeks = RepeatRule(
        RecurrenceFreq.weekly,
        interval: 2,
        weekdays: {DateTime.wednesday, DateTime.monday},
      );
      const everyThreeMonths = RepeatRule(RecurrenceFreq.monthly, interval: 3);

      expect(presetOf(everyTwoWeeks, monday), RecurrencePreset.custom);
      expect(recurrenceLabel(everyTwoWeeks, monday), '2주마다 월·수');
      expect(recurrenceLabel(everyThreeMonths, friday), '3개월마다 13일');
    });

    test('받은 그대로 둔 규칙은 직접 설정이고 규칙을 풀어 쓴다', () {
      const raw = RawRecurrence('FREQ=MONTHLY;BYDAY=2TU', null);

      expect(presetOf(raw, monday), RecurrencePreset.custom);
      expect(recurrenceLabel(raw, monday), '매월 둘째 화요일');
    });
  });

  test('일정 상세의 반복은 끝이 있으면 덧붙인다', () {
    expect(
      recurrenceSummary(
        const RepeatRule(RecurrenceFreq.daily, end: RecurrenceCount(10)),
        monday,
      ),
      '매일, 10회',
    );
    expect(
      recurrenceSummary(
        RepeatRule(
          RecurrenceFreq.daily,
          end: RecurrenceUntil(DateTime(2026, 4, 30)),
        ),
        monday,
      ),
      '매일, 2026년 4월 30일까지',
    );
    expect(
      recurrenceSummary(const RepeatRule(RecurrenceFreq.daily), monday),
      '매일',
    );
  });

  group('시작을 옮긴 뒤의 반복', () {
    test('시작 요일을 따르는 반복은 칸의 글이 새 요일로 바뀐다', () {
      final next = recurrenceForNewStart(
        const RepeatRule(RecurrenceFreq.weekly),
        monday,
        friday,
      );

      expect(next.value, const RepeatRule(RecurrenceFreq.weekly));
      expect(next.labelChanged, isTrue);
      expect(recurrenceLabel(next.value, friday), '매주 금요일');
    });

    test('같은 요일의 다른 주로 옮기면 칸의 글은 그대로다', () {
      final next = recurrenceForNewStart(
        const RepeatRule(RecurrenceFreq.weekly),
        monday,
        monday.add(const Duration(days: 7)),
      );

      expect(next.labelChanged, isFalse);
    });

    test('끝 날짜보다 뒤로 옮기면 끝 날짜를 새 시작 날짜로 민다', () {
      final next = recurrenceForNewStart(
        RepeatRule(
          RecurrenceFreq.daily,
          end: RecurrenceUntil(DateTime(2026, 3, 5)),
        ),
        monday,
        friday,
      );

      expect(next.endPushed, isTrue);
      expect(
        next.value,
        RepeatRule(
          RecurrenceFreq.daily,
          end: RecurrenceUntil(DateTime(2026, 3, 13)),
        ),
      );
    });

    test('끝 날짜와 같은 날로 옮기면 밀지 않는다', () {
      final until = RepeatRule(
        RecurrenceFreq.daily,
        end: RecurrenceUntil(DateTime(2026, 3, 13)),
      );

      expect(recurrenceForNewStart(until, monday, friday).endPushed, isFalse);
    });

    test('반복이 없으면 아무것도 바꾸지 않는다', () {
      final next = recurrenceForNewStart(const NoRecurrence(), monday, friday);

      expect(next, (
        value: const NoRecurrence(),
        labelChanged: false,
        endPushed: false,
      ));
    });
  });
}
