import 'package:momeet/core/auth/oauth/pending_authorization.dart';

/// 웹이 아니면 메모리에만 둔다
TabStorage createTabStorage() => InMemoryTabStorage();
