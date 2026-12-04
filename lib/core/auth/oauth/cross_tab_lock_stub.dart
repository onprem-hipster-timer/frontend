import 'package:momeet/core/auth/oauth/cross_tab_lock.dart';

/// 웹이 아니면 탭이 없으므로 잠그지 않는다
CrossTabLock createCrossTabLock(String name) => const NoCrossTabLock();
