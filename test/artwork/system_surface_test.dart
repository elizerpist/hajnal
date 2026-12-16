import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/presentation/hajnal_system_surface.dart';

void main() {
  for (final background in [0xfff9f1f7, 0xff172822]) {
    testWidgets(
      'system surface follows background $background and keeps protected content untouched',
      (tester) async {
        final definitions = StyleDefinitions.defaults();
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(
              definitions.copyWith(
                palette: {...definitions.palette, 'background': background},
              ),
            ),
            home: const HajnalSystemSurface(child: SizedBox.expand()),
          ),
        );
        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        );
        expect(region.value.systemNavigationBarColor, Color(background));
        expect(region.value.systemNavigationBarDividerColor, Color(background));
        expect(region.value.systemNavigationBarContrastEnforced, isFalse);
        expect(region.value.statusBarColor, Colors.transparent);
        expect(
          region.value.systemNavigationBarIconBrightness,
          background == 0xff172822 ? Brightness.light : Brightness.dark,
        );
        final surface = tester.widget<ColoredBox>(
          find
              .descendant(
                of: find.byType(HajnalSystemSurface),
                matching: find.byType(ColoredBox),
              )
              .first,
        );
        expect(surface.color, Color(background));
      },
    );
  }
}
