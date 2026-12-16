import 'dart:async';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';
import 'package:momeet/features/todo/presentation/widgets/todo_form/todo_group_field_view.dart';
import 'package:momeet/features/todo/presentation/widgets/todo_form_sheet.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/friend_providers.dart';
import 'package:momeet/shared/ui/ui.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/schedule_fixtures.dart';
import '../../../../helpers/sheet_host.dart';
import '../../../../helpers/large_text.dart';
import '../../../../helpers/timer_fixtures.dart';

void main() {
  late FakeTodosClient todos;
  late FakeTagsClient tags;
  late FakeResourceVisibilityClient visibility;
  late FakeSchedulesClient schedules;

  final focus = makeTag(id: 'tag-focus', name: '집중', groupId: 'group-work');
  final study = makeTag(id: 'tag-study', name: '공부', groupId: 'group-study');
  final study2 = makeTag(id: 'tag-read', name: '독서', groupId: 'group-study');

  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  setUp(() {
    visibility = FakeResourceVisibilityClient();
    schedules = FakeSchedulesClient([
      makeSchedule(
        id: 'schedule-review',
        title: '분기 리뷰',
        startTime: DateTime(2026, 12, 24, 14),
        endTime: DateTime(2026, 12, 24, 15),
      ),
    ]);
    todos = FakeTodosClient(const [], [
      makeTodoGroup(id: 'group-work', name: '업무'),
      makeTodoGroup(id: 'group-study', name: '학습'),
    ]);
    tags = FakeTagsClient([
      makeTagGroup(id: 'group-work', name: '업무', tags: [focus]),
      makeTagGroup(id: 'group-study', name: '학습', tags: [study, study2]),
    ]);
  });

  Future<void> open(
    WidgetTester tester, {
    TodoRead? todo,
    String? defaultParentId,
    String? defaultTodoGroupId,
  }) => pumpSheetHost(
    tester,
    overrides: [
      todosApiProvider.overrideWithValue(todos),
      tagsApiProvider.overrideWithValue(tags),
      visibilityApiProvider.overrideWithValue(visibility),
      schedulesApiProvider.overrideWithValue(schedules),
      friendsProvider.overrideWith(
        (ref) async => [
          makeFriend('friend-1', displayName: '영희'),
          makeFriend('friend-2', displayName: '철수'),
        ],
      ),
    ],
    open: (context) => showTodoFormSheet(
      context,
      todo: todo,
      defaultParentId: defaultParentId,
      defaultTodoGroupId: defaultTodoGroupId,
    ),
  );

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  /// 할 일 그룹 칸에 보이는 글자
  Finder groupShown(String text) => find.descendant(
    of: find.byType(TodoGroupFieldView),
    matching: find.text(text),
  );

  group('새 할 일', () {
    testWidgets('좁은 화면에 글자가 커도 설명 칸 이름을 자르지 않는다', (tester) async {
      await open(tester);
      await useLargeTextOnSmallPhone(tester);

      expectWholeText(tester, find.text('설명 (선택사항)'));
    });

    testWidgets('제목이 비면 오류를 보이고 보내지 않는다', (tester) async {
      await open(tester);

      expect(find.text('새 할 일 만들기'), findsOneWidget);
      await tapVisible(tester, find.text('생성'));

      expect(find.text('할 일 제목을 입력해주세요'), findsOneWidget);
      expect(todos.created, isEmpty);
    });

    testWidgets('제목이 200자를 넘으면 오류를 보인다', (tester) async {
      await open(tester);
      await tester.enterText(field('할 일 제목'), 'a' * 201);
      await tapVisible(tester, find.text('생성'));

      expect(find.text('제목은 200자 이하로 입력해주세요'), findsOneWidget);
      expect(todos.created, isEmpty);
    });

    testWidgets('고른 태그·상위와 함께 보낸 뒤 닫는다. 할 일 그룹을 받지 않았으면 그룹을 보내지 않는다', (
      tester,
    ) async {
      await open(tester, defaultParentId: 'parent-1');

      await tester.enterText(field('할 일 제목'), '  보고서 쓰기  ');
      await tester.enterText(field('설명 (선택사항)'), '  초안  ');
      await tapVisible(tester, find.widgetWithText(FilterChip, '공부'));
      expect(find.text('선택된 태그 (1)'), findsOneWidget);
      await tapVisible(tester, find.text('생성'));

      expect(todos.created, hasLength(1));
      final body = todos.created.single;
      expect(body.title, '보고서 쓰기');
      expect(body.description, '초안');
      expect(body.todoGroupId, isNull);
      expect(body.tagIds, ['tag-study']);
      expect(body.parentId, 'parent-1');
      expect(body.status, isNull);
      expect(find.text('새 할 일 만들기'), findsNothing);
      expect(find.text('할 일이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('할 일 그룹을 받으면 그 그룹을 칸에 보이고 그 그룹으로 만든다', (tester) async {
      await open(tester, defaultTodoGroupId: 'group-work');

      expect(groupShown('업무'), findsOneWidget);
      await tester.enterText(field('할 일 제목'), '회의');
      await tapVisible(tester, find.text('생성'));

      expect(todos.created.single.todoGroupId, 'group-work');
    });

    testWidgets('할 일 그룹을 받지 않으면 칸에 기본 그룹을 보인다', (tester) async {
      await open(tester);

      expect(groupShown('기본'), findsOneWidget);
      expect(groupShown('할 일 목록'), findsOneWidget);
    });

    testWidgets('할 일 그룹을 고르면 지금 그룹에 체크가 있고, 고른 그룹으로 만든다', (tester) async {
      await open(tester, defaultTodoGroupId: 'group-work');
      await tapVisible(tester, find.byType(TodoGroupFieldView));

      expect(find.text('해야 할 일 목록 고르기'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, '업무'),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      await tapVisible(tester, find.widgetWithText(ListTile, '학습'));
      expect(groupShown('학습'), findsOneWidget);

      await tester.enterText(field('할 일 제목'), '단어 외우기');
      await tapVisible(tester, find.text('생성'));
      expect(todos.created.single.todoGroupId, 'group-study');
    });

    testWidgets('할 일 그룹 고르기를 취소하면 그대로 둔다', (tester) async {
      await open(tester, defaultTodoGroupId: 'group-work');
      await tapVisible(tester, find.byType(TodoGroupFieldView));
      await tapVisible(tester, find.widgetWithText(TextButton, '취소'));

      expect(find.text('해야 할 일 목록 고르기'), findsNothing);
      expect(groupShown('업무'), findsOneWidget);
      await tester.enterText(field('할 일 제목'), '회의');
      await tapVisible(tester, find.text('생성'));
      expect(todos.created.single.todoGroupId, 'group-work');
    });

    testWidgets('하위 할 일은 할 일 그룹을 바꿀 수 없다', (tester) async {
      await open(
        tester,
        defaultParentId: 'parent-1',
        defaultTodoGroupId: 'group-work',
      );
      await tapVisible(tester, find.byType(TodoGroupFieldView));

      expect(find.text('해야 할 일 목록 고르기'), findsNothing);
      expect(groupShown('업무'), findsOneWidget);
    });

    testWidgets('할 일 그룹을 불러오지 못하면 칸에 알리고, 할 일은 그래도 만든다', (tester) async {
      todos.groupsReadError = Exception('끊김');
      await open(tester);

      expect(find.text('해야 할 일 목록을 불러오지 못했습니다'), findsOneWidget);
      await tapVisible(tester, find.byType(TodoGroupFieldView));
      expect(find.text('해야 할 일 목록 고르기'), findsNothing);

      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.text('생성'));
      expect(todos.created.single.todoGroupId, isNull);
    });

    testWidgets('완료를 고르면 완료 상태로 보낸다', (tester) async {
      await open(tester);
      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.widgetWithText(ChoiceChip, '완료'));
      await tapVisible(tester, find.text('생성'));

      expect(todos.created.single.status, TodoStatus.done);
    });

    testWidgets('선택된 태그의 x를 누르면 선택이 풀린다', (tester) async {
      await open(tester);
      await tapVisible(tester, find.widgetWithText(FilterChip, '공부'));
      await tapVisible(tester, find.byIcon(Icons.close));
      expect(find.textContaining('선택된 태그'), findsNothing);

      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.text('생성'));
      expect(todos.created.single.tagIds, isEmpty);
    });

    testWidgets('여러 태그 그룹의 태그를 함께 붙인다', (tester) async {
      await open(tester);
      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.widgetWithText(FilterChip, '집중'));
      await tapVisible(tester, find.widgetWithText(FilterChip, '독서'));
      await tapVisible(tester, find.text('생성'));

      expect(
        todos.created.single.tagIds,
        unorderedEquals(['tag-focus', 'tag-read']),
      );
    });

    testWidgets('태그 그룹이 없으면 안내를 보이고, 태그 그룹을 만들지 않고 할 일만 만든다', (tester) async {
      tags.groups.clear();
      await open(tester);

      expect(find.text('아직 태그가 없습니다'), findsOneWidget);
      await tester.enterText(field('할 일 제목'), '첫 할 일');
      await tapVisible(tester, find.text('생성'));

      expect(tags.createdGroups, isEmpty);
      expect(todos.created.single.title, '첫 할 일');
      expect(todos.created.single.tagIds, isEmpty);
    });

    testWidgets('태그 그룹이 없을 때 첫 태그 만들기는 태그 그룹부터 만들고, 그 그룹에 태그를 만들어 이어 고른다', (
      tester,
    ) async {
      tags.groups.clear();
      await open(tester);

      expect(find.textContaining('태그 그룹을 만든 뒤'), findsOneWidget);
      await tapVisible(tester, find.text('첫 태그 만들기'));
      expect(find.text('새 태그 그룹 만들기'), findsOneWidget);
      await tester.enterText(field('태그 그룹 이름'), '생활');
      await tapVisible(tester, find.widgetWithText(FilledButton, '생성').last);

      expect(tags.createdGroups.single.name, '생활');
      expect(find.text('새 태그 만들기'), findsOneWidget);
      await tester.enterText(field('태그 이름'), '운동');
      await tapVisible(tester, find.widgetWithText(FilledButton, '생성').last);

      expect(tags.createdTags.single.groupId, 'group-new-1');
      expect(find.text('새 태그 만들기'), findsNothing);
      expect(find.text('새 할 일 만들기'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, '운동'), findsOneWidget);
    });

    testWidgets(
      '첫 태그 만들기에서 태그 그룹을 만든 뒤 목록을 받지 못하면 오류를 보이고, 다시 새 태그를 누르면 만든 그룹으로 태그 폼을 연다',
      (tester) async {
        final failing = _ReadFailsAfterGroupCreate();
        tags = failing;
        await open(tester);

        await tapVisible(tester, find.text('첫 태그 만들기'));
        await tester.enterText(field('태그 그룹 이름'), '생활');
        await tapVisible(tester, find.widgetWithText(FilledButton, '생성').last);

        expect(find.text('새 태그 만들기'), findsNothing);
        expect(find.textContaining('태그를 불러오지 못했습니다'), findsOneWidget);
        expect(find.text('새 할 일 만들기'), findsOneWidget);

        await tapVisible(tester, find.text('새 태그'));
        expect(find.text('새 태그 그룹 만들기'), findsNothing);
        expect(find.text('새 태그 만들기'), findsNothing);

        failing.readError = null;
        await tapVisible(tester, find.text('새 태그'));

        expect(find.text('새 태그 그룹 만들기'), findsNothing);
        expect(find.text('새 태그 만들기'), findsOneWidget);
        expect(tags.createdGroups, hasLength(1));
        await tester.enterText(field('태그 이름'), '운동');
        await tapVisible(tester, find.widgetWithText(FilledButton, '생성').last);
        expect(tags.createdTags.single.groupId, 'group-new-1');
      },
    );

    testWidgets('처음 태그 목록을 받지 못했어도 다시 새 태그를 누르면 목록을 받아 태그 폼을 연다', (
      tester,
    ) async {
      tags.readError = Exception('연결 끊김');
      await open(tester);
      expect(find.textContaining('태그를 불러오지 못했습니다'), findsOneWidget);

      tags.readError = null;
      await tapVisible(tester, find.text('새 태그'));

      expect(find.text('새 태그 그룹 만들기'), findsNothing);
      expect(find.text('새 태그 만들기'), findsOneWidget);
    });

    testWidgets('태그 그룹이 없을 때 새 태그에서 태그 그룹 폼을 닫으면 태그 폼을 열지 않는다', (tester) async {
      tags.groups.clear();
      await open(tester);
      await tapVisible(tester, find.text('새 태그'));
      expect(find.text('새 태그 그룹 만들기'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(OutlinedButton, '취소').last);

      expect(find.text('새 태그 그룹 만들기'), findsNothing);
      expect(find.text('새 태그 만들기'), findsNothing);
      expect(tags.createdGroups, isEmpty);
      expect(find.text('새 할 일 만들기'), findsOneWidget);
    });

    testWidgets('태그 그룹이 있으면 새 태그는 바로 태그 폼을 연다', (tester) async {
      await open(tester);
      await tapVisible(tester, find.text('새 태그'));

      expect(find.text('새 태그 그룹 만들기'), findsNothing);
      expect(find.text('새 태그 만들기'), findsOneWidget);
    });

    testWidgets('보내기에 실패하면 시트를 두고 오류를 알린다', (tester) async {
      todos.writeError = Exception('서버 오류');
      await open(tester);
      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.text('생성'));

      expect(find.text('새 할 일 만들기'), findsOneWidget);
      expect(find.textContaining('할 일 생성에 실패했습니다'), findsOneWidget);
    });

    testWidgets('보내기에 실패해도 적은 값이 남아 있고, 다시 보내면 그 값으로 만든다', (tester) async {
      todos.writeError = Exception('서버 오류');
      await open(tester);
      await tester.enterText(field('할 일 제목'), '정리');
      await tester.enterText(field('설명 (선택사항)'), '책상');
      await tapVisible(tester, find.widgetWithText(FilterChip, '공부'));
      await tapVisible(tester, find.text('생성'));
      expect(todos.created, isEmpty);

      expect(find.text('정리'), findsOneWidget);
      expect(find.text('책상'), findsOneWidget);
      expect(find.text('선택된 태그 (1)'), findsOneWidget);

      todos.writeError = null;
      // 오류 알림이 사라진 뒤 다시 누른다
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tapVisible(tester, find.text('생성'));

      final body = todos.created.single;
      expect(body.title, '정리');
      expect(body.description, '책상');
      expect(body.tagIds, ['tag-study']);
      expect(find.text('새 할 일 만들기'), findsNothing);
    });

    testWidgets('취소는 보내지 않고 닫는다', (tester) async {
      await open(tester);
      await tester.enterText(field('할 일 제목'), '정리');
      await tapVisible(tester, find.widgetWithText(OutlinedButton, '취소'));

      expect(find.text('새 할 일 만들기'), findsNothing);
      expect(todos.created, isEmpty);
    });

    testWidgets('태그를 불러오지 못하면 오류를 보인다', (tester) async {
      tags.readError = Exception('끊김');
      await open(tester);

      expect(find.textContaining('태그를 불러오지 못했습니다'), findsOneWidget);
    });
  });

  group('새 할 일의 공유 설정', () {
    Finder row() => find.widgetWithText(ListTile, '공유 설정');
    Finder sheetSave() => find.widgetWithText(FilledButton, '저장');
    const deadlineNotice = '마감 일정은 함께 공유되지 않습니다. 캘린더의 일정에서 따로 공유합니다.';

    Future<void> choose(WidgetTester tester, String level) async {
      await tapVisible(tester, row());
      await tapVisible(
        tester,
        find.widgetWithText(RadioListTile<VisibilityLevel>, level),
      );
    }

    /// 할 일 목록을 지켜본다(화면에 목록이 있는 것처럼)
    void watchList(WidgetTester tester) {
      ProviderScope.containerOf(
        tester.element(find.byType(TodoFormSheet)),
      ).listen(todosProvider(null), (_, _) {});
    }

    testWidgets('처음에는 나만 보기이고, 그대로 만들면 공유 설정을 보내지 않는다', (tester) async {
      await open(tester);

      expect(
        find.descendant(of: row(), matching: find.text('나만 보기')),
        findsOneWidget,
      );
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(todos.created, hasLength(1));
      expect(visibility.calls, isEmpty);
      expect(find.text('할 일이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('친구 공개를 고르면 줄에 보이고, 알림 없이 시트만 닫히며 아직 보내지 않는다', (tester) async {
      await open(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());

      expect(find.byType(RadioListTile<VisibilityLevel>), findsNothing);
      expect(find.text('새 할 일 만들기'), findsOneWidget);
      expect(
        find.descendant(of: row(), matching: find.text('친구 공개')),
        findsOneWidget,
      );
      expect(find.text('공유 설정을 저장했습니다'), findsNothing);
      expect(visibility.calls, isEmpty);
      expect(todos.created, isEmpty);
    });

    testWidgets('친구 공개를 고르고 만들면 할 일을 만든 뒤 그 할 일 id로 PUT을 보내고 목록을 다시 읽는다', (
      tester,
    ) async {
      int? createdAtPut;
      int? readsAtPut;
      visibility.onWrite = (_, _, _) {
        createdAtPut = todos.created.length;
        readsAtPut = todos.readScopes.length;
      };
      await open(tester);
      watchList(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(createdAtPut, 1);
      expect(visibility.calls, ['put:todo/todo-new-1']);
      expect(visibility.saved.single.toJson(), {'level': 'friends'});
      expect(todos.readScopes.length, greaterThan(readsAtPut!));
      expect(find.text('새 할 일 만들기'), findsNothing);
      expect(find.text('할 일이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('선택한 친구를 고르고 만들면 고른 친구 id만 보낸다', (tester) async {
      await open(tester);
      await choose(tester, '선택한 친구');
      await tapVisible(tester, find.widgetWithText(CheckboxListTile, '영희'));
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(visibility.saved.single.toJson(), {
        'level': 'selected',
        'allowed_user_ids': ['friend-1'],
      });
    });

    testWidgets('이메일·도메인 허용을 고르고 만들면 넣은 이메일과 도메인을 보낸다', (tester) async {
      await open(tester);
      await choose(tester, '이메일·도메인 허용');
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
        'kim@example.com; school.ac.kr',
      );
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(visibility.saved.single.toJson(), {
        'level': 'allowed_emails',
        'allowed_emails': ['kim@example.com'],
        'allowed_domains': ['school.ac.kr'],
      });
    });

    testWidgets('공유 설정을 다시 열면 앞서 고른 범위와 친구가 골라져 있다', (tester) async {
      await open(tester);
      await choose(tester, '선택한 친구');
      await tapVisible(tester, find.widgetWithText(CheckboxListTile, '철수'));
      await tapVisible(tester, sheetSave());
      await tapVisible(tester, row());

      expect(
        tester
            .widget<RadioGroup<VisibilityLevel>>(
              find.byType(RadioGroup<VisibilityLevel>),
            )
            .groupValue,
        VisibilityLevel.selected,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, '철수'),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, '영희'),
            )
            .value,
        isFalse,
      );
    });

    testWidgets('친구 공개를 골랐다가 나만 보기로 되돌리고 만들면 공유 설정을 보내지 않는다', (tester) async {
      await open(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await choose(tester, '나만 보기');
      await tapVisible(tester, sheetSave());

      expect(
        find.descendant(of: row(), matching: find.text('나만 보기')),
        findsOneWidget,
      );
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(todos.created, hasLength(1));
      expect(visibility.calls, isEmpty);
    });

    testWidgets('마감일을 고른 뒤 공유 설정을 열면 마감 일정은 따로 공유한다고 알린다', (tester) async {
      await open(tester);
      await tapVisible(tester, row());
      expect(find.text(deadlineNotice), findsNothing);
      await tapVisible(tester, find.widgetWithText(OutlinedButton, '취소').last);

      await tapVisible(tester, find.text('마감일'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, row());

      expect(find.text(deadlineNotice), findsOneWidget);
    });

    testWidgets('마감일이 있는 할 일도 공유 설정은 할 일에만 보낸다', (tester) async {
      await open(tester);
      await tapVisible(tester, find.text('마감일'));
      await tapVisible(tester, find.text('확인'));
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(todos.created.single.deadline, isNotNull);
      expect(visibility.calls, ['put:todo/todo-new-1']);
    });

    testWidgets('하위 할 일을 만들 때도 공유 설정을 고르고 그 할 일에 보낸다', (tester) async {
      await open(tester, defaultParentId: 'parent-1');
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '자료 찾기');
      await tapVisible(tester, find.text('생성'));

      expect(todos.created.single.parentId, 'parent-1');
      expect(visibility.calls, ['put:todo/todo-new-1']);
    });

    testWidgets('공유 설정을 보내지 못하면 할 일은 두고 시트를 닫은 뒤 나만 보기로 만들었다고 알린다', (
      tester,
    ) async {
      visibility.writeError = Exception('서버 오류');
      await open(tester);
      watchList(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      final readsBefore = todos.readScopes.length;
      await tapVisible(tester, find.text('생성'));

      expect(todos.created, hasLength(1));
      expect(todos.todos.map((t) => t.id), contains('todo-new-1'));
      expect(todos.deleted, isEmpty);
      expect(visibility.calls, ['put:todo/todo-new-1']);
      expect(find.text('새 할 일 만들기'), findsNothing);
      expect(find.text('공유 설정을 저장하지 못했습니다. 나만 보기로 만들었습니다'), findsOneWidget);
      expect(find.text('할 일이 생성되었습니다'), findsNothing);
      expect(todos.readScopes.length, greaterThan(readsBefore));
    });

    testWidgets('할 일을 만들지 못하면 공유 설정을 보내지 않는다', (tester) async {
      todos.writeError = Exception('서버 오류');
      await open(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      await tapVisible(tester, find.text('생성'));

      expect(visibility.calls, isEmpty);
      expect(find.text('새 할 일 만들기'), findsOneWidget);
      expect(find.textContaining('할 일 생성에 실패했습니다'), findsOneWidget);
    });

    testWidgets('생성을 연달아 누르거나 공유 설정을 보내는 중에 다시 눌러도 할 일은 하나만 만든다', (
      tester,
    ) async {
      final gate = Completer<void>();
      visibility.gate = gate.future;
      await open(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      final submit = find.widgetWithText(FilledButton, '생성');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();

      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(visibility.calls, hasLength(1));
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();

      gate.complete();
      await tester.pumpAndSettle();

      expect(todos.created, hasLength(1));
      expect(visibility.calls, hasLength(1));
      expect(find.text('할 일이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('공유 설정을 보내는 중에 폼이 닫혀도 보내기를 마치고 오류 없이 끝난다', (tester) async {
      final gate = Completer<void>();
      visibility.gate = gate.future;
      await open(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('할 일 제목'), '보고서 쓰기');
      final submit = find.widgetWithText(FilledButton, '생성');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(visibility.calls, hasLength(1));

      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(todos.created, hasLength(1));
      expect(find.text('새 할 일 만들기'), findsNothing);
    });
  });

  group('할 일 수정', () {
    TodoRead existing({
      TodoStatus status = TodoStatus.unscheduled,
      DateTime? deadline,
      String? description = '메모',
      String? parentId,
    }) => TodoRead(
      id: 'todo-1',
      title: '보고서',
      description: description,
      todoGroupId: 'group-study',
      parentId: parentId,
      status: status,
      deadline: deadline,
      tags: [study],
      createdAt: DateTime.utc(2026, 1, 1),
    );

    testWidgets('수정 시트에는 공유 설정 줄이 없다', (tester) async {
      await open(tester, todo: existing());

      expect(find.text('할 일 수정'), findsOneWidget);
      expect(find.text('공유 설정'), findsNothing);
    });

    testWidgets('지금 할 일 그룹을 칸에 보이고, 바꾸지 않으면 그룹을 보내지 않는다', (tester) async {
      await open(tester, todo: existing());

      expect(groupShown('학습'), findsOneWidget);
      await tapVisible(tester, find.text('수정'));

      expect(todos.updated.single.$2.todoGroupId, isNull);
      expect(find.text('할 일이 수정되었습니다'), findsOneWidget);
      expect(find.textContaining('옮겼습니다'), findsNothing);
    });

    testWidgets('같은 할 일 그룹을 다시 고르면 그룹을 보내지 않는다', (tester) async {
      await open(tester, todo: existing());
      await tapVisible(tester, find.byType(TodoGroupFieldView));
      await tapVisible(tester, find.widgetWithText(ListTile, '학습'));
      await tapVisible(tester, find.text('수정'));

      expect(todos.updated.single.$2.todoGroupId, isNull);
    });

    testWidgets('다른 할 일 그룹을 고르면 그 그룹으로 옮긴다', (tester) async {
      await open(tester, todo: existing());
      await tapVisible(tester, find.byType(TodoGroupFieldView));

      expect(
        find.text('할 일을 옮길 해야 할 일 목록입니다. 하위 할 일이 있으면 함께 옮겨집니다.'),
        findsOneWidget,
      );
      await tapVisible(tester, find.widgetWithText(ListTile, '업무'));
      expect(groupShown('업무'), findsOneWidget);
      await tapVisible(tester, find.text('수정'));

      expect(todos.updated.single.$2.todoGroupId, 'group-work');
      expect(find.text("'업무' 해야 할 일 목록으로 옮겼습니다"), findsOneWidget);
      expect(find.text('할 일이 수정되었습니다'), findsNothing);
    });

    testWidgets('상위 할 일이 있으면 옮길 때 상위 연결이 풀린다고 알린다', (tester) async {
      await open(tester, todo: existing(parentId: 'todo-parent'));
      await tapVisible(tester, find.byType(TodoGroupFieldView));

      expect(find.textContaining('하위 할 일이 있으면 함께 옮겨집니다.'), findsOneWidget);
      expect(
        find.textContaining('상위 할 일과의 연결은 풀리고, 옮긴 해야 할 일 목록에서 맨 위 할 일이 됩니다.'),
        findsOneWidget,
      );
    });

    testWidgets('상위 할 일이 없으면 상위 연결을 말하지 않는다', (tester) async {
      await open(tester, todo: existing());
      await tapVisible(tester, find.byType(TodoGroupFieldView));

      expect(find.textContaining('상위'), findsNothing);
    });

    testWidgets('기존 값으로 채우고 바꾼 값을 보낸 뒤 닫는다', (tester) async {
      await open(tester, todo: existing(deadline: DateTime(2026, 11, 20)));

      expect(find.text('할 일 수정'), findsOneWidget);
      expect(find.text('보고서'), findsOneWidget);
      expect(find.text('메모'), findsOneWidget);
      expect(find.text('2026년 11월 20일'), findsOneWidget);
      expect(find.text('선택된 태그 (1)'), findsOneWidget);

      await tester.enterText(field('할 일 제목'), '보고서 2');
      await tapVisible(tester, find.text('수정'));

      final (id, body, options) = todos.updated.single;
      expect(id, 'todo-1');
      expect(body.title, '보고서 2');
      expect(body.description, '메모');
      expect(body.tagIds, ['tag-study']);
      expect(body.deadline, DateTime(2026, 11, 20));
      expect(explicitNullFields(options), isEmpty);
      expect(find.text('할 일 수정'), findsNothing);
      expect(find.text('할 일이 수정되었습니다'), findsOneWidget);
    });

    testWidgets('설명을 비우면 description을 null로 보내라고 표시한다', (tester) async {
      await open(tester, todo: existing());
      await tester.enterText(field('설명 (선택사항)'), '');
      await tapVisible(tester, find.text('수정'));

      final (_, body, options) = todos.updated.single;
      expect(body.description, isNull);
      expect(explicitNullFields(options), ['description']);
    });

    testWidgets('예정된 할 일의 마감일을 지우면 연결 일정 처리를 묻고 고른 정책을 보낸다', (tester) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.scheduled,
          deadline: DateTime(2026, 11, 20),
        ),
      );
      await tapVisible(tester, find.byIcon(Icons.clear));
      await tapVisible(tester, find.text('수정'));

      expect(find.text('연결된 일정 처리'), findsOneWidget);
      await tapVisible(tester, find.text('일정은 남기기'));

      final (_, body, options) = todos.updated.single;
      expect(body.linkedSchedulePolicy, LinkedSchedulePolicy.unlink);
      expect(body.deadline, isNull);
      expect(explicitNullFields(options), ['deadline']);
    });

    testWidgets('연결 일정 질문을 닫으면 보내지 않는다', (tester) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.scheduled,
          deadline: DateTime(2026, 11, 20),
        ),
      );
      await tapVisible(tester, find.byIcon(Icons.clear));
      await tapVisible(tester, find.text('수정'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(todos.updated, isEmpty);
      expect(find.text('할 일 수정'), findsOneWidget);
    });

    testWidgets('미예정 할 일의 마감일을 지우면 묻지 않고 null로 보낸다', (tester) async {
      await open(tester, todo: existing(deadline: DateTime(2026, 11, 20)));
      await tapVisible(tester, find.byIcon(Icons.clear));
      await tapVisible(tester, find.text('수정'));

      expect(find.text('연결된 일정 처리'), findsNothing);
      expect(explicitNullFields(todos.updated.single.$3), ['deadline']);
    });

    testWidgets('수정에 실패하면 시트를 두고 오류를 알린다', (tester) async {
      todos.writeError = Exception('서버 오류');
      await open(tester, todo: existing());
      await tapVisible(tester, find.text('수정'));

      expect(find.text('할 일 수정'), findsOneWidget);
      expect(find.textContaining('할 일 수정에 실패했습니다'), findsOneWidget);
    });
  });

  group('기존 일정 연결', () {
    Finder linkField() => find.widgetWithText(AppPickerField, '기존 일정 연결');
    Finder deadlineField() => find.widgetWithText(AppPickerField, '마감일');

    /// [field] 칸에 보이는 글자
    Finder shownIn(Finder field, String text) =>
        find.descendant(of: field, matching: find.text(text));

    Future<void> pickReview(WidgetTester tester) async {
      await tapVisible(tester, linkField());
      expect(find.text('일정 고르기'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(ListTile, '분기 리뷰'));
    }

    TodoRead existing({
      TodoStatus status = TodoStatus.unscheduled,
      DateTime? deadline,
      List<ScheduleRead> schedules = const [],
    }) => TodoRead(
      id: 'todo-1',
      title: '보고서',
      todoGroupId: 'group-study',
      status: status,
      deadline: deadline,
      schedules: schedules,
      createdAt: DateTime.utc(2026, 1, 1),
    );

    testWidgets('일정을 고르면 칸에 그 일정 제목이 보이고 마감일은 그 일정의 날짜가 된다', (tester) async {
      await open(tester);
      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      await pickReview(tester);

      expect(find.text('일정 고르기'), findsNothing);
      expect(shownIn(linkField(), '분기 리뷰'), findsOneWidget);
      expect(shownIn(deadlineField(), '2026년 12월 24일'), findsOneWidget);
    });

    testWidgets('일정 고르기를 닫으면 두 칸 모두 그대로다', (tester) async {
      await open(tester);
      await tapVisible(tester, linkField());
      await tapVisible(tester, find.byType(CloseButton));

      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      expect(shownIn(deadlineField(), '선택 안 함'), findsOneWidget);
    });

    testWidgets('일정을 고른 뒤 마감일을 다시 고르면 고른 일정이 풀리고 마감일로 만든다', (tester) async {
      await open(tester);
      await pickReview(tester);
      await tapVisible(tester, deadlineField());
      await tapVisible(tester, find.text('확인'));

      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      expect(shownIn(deadlineField(), '2026년 12월 24일'), findsOneWidget);
      await tester.enterText(field('할 일 제목'), '발표 준비');
      await tapVisible(tester, find.text('생성'));

      final body = todos.created.single;
      expect(body.scheduleId, isNull);
      expect(body.deadline, isNotNull);
    });

    testWidgets('일정을 고른 뒤 마감일을 지우면 고른 일정도 풀린다', (tester) async {
      await open(tester);
      await pickReview(tester);
      await tapVisible(tester, find.byTooltip('마감일 지우기'));

      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      expect(shownIn(deadlineField(), '선택 안 함'), findsOneWidget);
    });

    testWidgets('고른 일정을 지우면 마감일은 일정을 고르기 전 날짜로 돌아간다', (tester) async {
      await open(tester, todo: existing(deadline: DateTime(2026, 11, 20)));
      await pickReview(tester);
      expect(shownIn(deadlineField(), '2026년 12월 24일'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('기존 일정 연결 지우기'));

      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      expect(shownIn(deadlineField(), '2026년 11월 20일'), findsOneWidget);
    });

    testWidgets('마감일 없이 일정을 골랐다가 지우면 마감일도 다시 비어 있다', (tester) async {
      await open(tester);
      await pickReview(tester);
      await tapVisible(tester, find.byTooltip('기존 일정 연결 지우기'));

      expect(shownIn(deadlineField(), '선택 안 함'), findsOneWidget);
      await tester.enterText(field('할 일 제목'), '발표 준비');
      await tapVisible(tester, find.text('생성'));
      expect(todos.created.single.deadline, isNull);
      expect(todos.created.single.scheduleId, isNull);
    });

    testWidgets('일정을 골라 만들면 마감일 없이 그 일정을 보낸다', (tester) async {
      await open(tester);
      await pickReview(tester);
      await tester.enterText(field('할 일 제목'), '발표 준비');
      await tapVisible(tester, find.text('생성'));

      final body = todos.created.single;
      expect(body.scheduleId, 'schedule-review');
      expect(body.deadline, isNull);
      expect(body.toJson().containsKey('deadline'), isFalse);
      expect(find.text('할 일이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('마감일이 있는 할 일을 고칠 때도 이 칸은 비어 있다', (tester) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.scheduled,
          deadline: DateTime(2026, 11, 20),
        ),
      );

      expect(shownIn(linkField(), '선택 안 함'), findsOneWidget);
      expect(shownIn(deadlineField(), '2026년 11월 20일'), findsOneWidget);
    });

    testWidgets('연결된 일정이 없는 할 일에 일정을 고르고 수정하면 묻지 않고 그 일정만 보낸다', (tester) async {
      await open(tester, todo: existing(deadline: DateTime(2026, 11, 20)));
      await pickReview(tester);
      await tapVisible(tester, find.text('수정'));

      expect(find.text('연결된 일정 처리'), findsNothing);
      final (_, body, options) = todos.updated.single;
      expect(body.scheduleId, 'schedule-review');
      expect(body.deadline, isNull);
      expect(body.linkedSchedulePolicy, isNull);
      expect(explicitNullFields(options), isNot(contains('deadline')));
      expect(find.text('할 일이 수정되었습니다'), findsOneWidget);
    });

    testWidgets('연결된 일정이 있는 할 일에 다른 일정을 고르고 수정하면 지금 일정 처리를 묻고 고른 대로 보낸다', (
      tester,
    ) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.scheduled,
          deadline: DateTime(2026, 11, 20),
        ),
      );
      await pickReview(tester);
      await tapVisible(tester, find.text('수정'));

      expect(find.text('연결된 일정 처리'), findsOneWidget);
      await tapVisible(tester, find.text('일정도 삭제'));

      final (_, body, options) = todos.updated.single;
      expect(body.scheduleId, 'schedule-review');
      expect(body.linkedSchedulePolicy, LinkedSchedulePolicy.delete);
      expect(body.deadline, isNull);
      expect(explicitNullFields(options), isNot(contains('deadline')));
    });

    testWidgets('완료한 할 일에 연결된 일정이 있으면 다른 일정을 고르고 수정할 때도 지금 일정 처리를 묻는다', (
      tester,
    ) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.done,
          deadline: DateTime(2026, 11, 20),
          schedules: [makeSchedule(id: 'schedule-old')],
        ),
      );
      await pickReview(tester);
      await tapVisible(tester, find.text('수정'));
      await tapVisible(tester, find.text('일정은 남기기'));

      final (_, body, _) = todos.updated.single;
      expect(body.scheduleId, 'schedule-review');
      expect(body.linkedSchedulePolicy, LinkedSchedulePolicy.unlink);
    });

    testWidgets('연결된 일정 처리를 묻는 창을 닫으면 보내지 않고 시트를 둔다', (tester) async {
      await open(
        tester,
        todo: existing(
          status: TodoStatus.scheduled,
          deadline: DateTime(2026, 11, 20),
        ),
      );
      await pickReview(tester);
      await tapVisible(tester, find.text('수정'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(todos.updated, isEmpty);
      expect(find.text('할 일 수정'), findsOneWidget);
      expect(shownIn(linkField(), '분기 리뷰'), findsOneWidget);
    });
  });
}

/// 태그 그룹을 만든 직후부터 목록 조회가 실패하는 태그 API
class _ReadFailsAfterGroupCreate extends FakeTagsClient {
  @override
  Future<TagGroupRead> createTagGroupV1TagsGroupsPost({
    required TagGroupCreate body,
    RequestOptions? options,
  }) async {
    final created = await super.createTagGroupV1TagsGroupsPost(
      body: body,
      options: options,
    );
    readError = Exception('연결 끊김');
    return created;
  }
}
