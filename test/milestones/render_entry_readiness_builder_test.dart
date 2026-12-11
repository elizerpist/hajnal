import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/world_readiness_builder.dart';

void main() {
  testWidgets(
    'readiness selector skips equal publication but follows rendered parent state',
    (tester) async {
      final changes = ChangeNotifier();
      var ready = false;
      var builds = 0;
      Widget page() => Directionality(
        textDirection: TextDirection.ltr,
        child: WorldReadinessBuilder(
          changes: changes,
          isReady: () => ready,
          builder: (_) {
            builds++;
            return Text('$ready');
          },
        ),
      );
      await tester.pumpWidget(page());
      expect(builds, 1);
      changes.notifyListeners();
      await tester.pump();
      expect(
        builds,
        1,
        reason: 'matching camera publication has unchanged readiness',
      );
      ready = true;
      changes.notifyListeners();
      await tester.pump();
      expect(builds, 2);
      expect(find.text('true'), findsOneWidget);
      ready = false;
      await tester.pumpWidget(page());
      expect(
        builds,
        3,
        reason: 'real parent input must render its current readiness',
      );
      ready = true;
      changes.notifyListeners();
      await tester.pump();
      expect(
        builds,
        4,
        reason: 'new publication must re-enable controls rendered disabled',
      );
      expect(find.text('true'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      changes.notifyListeners();
      changes.dispose();
    },
  );
}
