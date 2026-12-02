import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/application_lifecycle.dart';

void main() {
  test(
    'service close waits for route cleanup and retries after failure',
    () async {
      final lifecycle = ApplicationLifecycle();
      final route = Completer<void>();
      var closed = 0;
      var fail = true;
      lifecycle.trackRoute(route.future);
      lifecycle.closeServices = () async {
        closed++;
        if (fail) throw StateError('close failed');
      };
      final closing = lifecycle.close();
      await Future<void>.delayed(Duration.zero);
      expect(closed, 0);
      route.complete();
      await expectLater(closing, throwsStateError);
      fail = false;
      await lifecycle.close();
      expect(closed, 2);
      await lifecycle.close();
      expect(closed, 2);
    },
  );
}
