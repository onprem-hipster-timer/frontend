// 할 일 탭(/todo) 아래의 화면 라우트

import 'package:go_router/go_router.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/features/todo/todo.dart' deferred as todo;
import 'package:momeet/shared/widgets/deferred_widget.dart';

/// 공유받은 할 일은 해야 할 일 목록 id보다 먼저 맞춘다
final todoChildRoutes = <RouteBase>[
  GoRoute(
    path: 'shared',
    name: AppRoute.sharedTodos.name,
    builder: (context, state) => DeferredWidget(
      loader: todo.loadLibrary,
      builder: (_) => todo.SharedTodosPage(),
    ),
  ),
  GoRoute(
    path: ':groupId',
    name: AppRoute.todoGroupDetail.name,
    builder: (context, state) {
      final groupId = state.pathParameters['groupId']!;
      return DeferredWidget(
        loader: todo.loadLibrary,
        builder: (_) => todo.TodoGroupDetailPage(groupId: groupId),
      );
    },
  ),
];
