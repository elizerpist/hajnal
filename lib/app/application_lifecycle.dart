import 'dart:async';

/// Drains route teardown and then closes the detached service instance.
class ApplicationLifecycle {
  final Set<Future<void>> _routes = {};
  Future<void> Function()? closeServices;

  void trackRoute(Future<void> route) {
    _routes.add(route);
    route.then(
      (_) => _routes.remove(route),
      onError: (Object _, StackTrace stack) => _routes.remove(route),
    );
  }

  Future<void> close() async {
    while (_routes.isNotEmpty) {
      await Future.wait(_routes.toList());
    }
    final close = closeServices;
    if (close != null) {
      await close();
      closeServices = null;
    }
  }
}
