import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'package:wallet_test/features/auth/auth_repository.dart';

/// Дёргает `GoRouter.refresh()` на каждое изменение auth, чтобы верхнеуровневый
/// `redirect` пересчитался и вернул пользователя на сохранённый `next`.
///
/// Нотификатору нужен уже собранный [GoRouter], поэтому он создаётся после
/// роутера, а не передаётся в `refreshListenable`.
class AuthChangeNotifier extends ChangeNotifier {
  AuthChangeNotifier({
    required IAuthRepository auth,
    required GoRouter router,
  }) : _router = router {
    _subscription = auth.onAuthChanged.listen(_onAuthChanged);
  }

  final GoRouter _router;
  late final StreamSubscription<bool> _subscription;

  void _onAuthChanged(bool isAuthed) {
    notifyListeners();
    _router.refresh();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
