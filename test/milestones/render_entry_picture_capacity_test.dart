import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('both theme versions of every catalog ground fit the route cache', () {
    final catalog =
        jsonDecode(
              File(
                'assets/artwork/milestones/forest/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final artworks = [
      ...catalog['tiles'] as List<dynamic>,
      ...catalog['stations'] as List<dynamic>,
    ].cast<Map<String, dynamic>>();
    final grounds = artworks.map((art) => art['ground'] as String).toSet();
    final shores = <String>{
      for (final art in artworks)
        for (final slot in (art['shoreSlots'] as List<dynamic>? ?? []))
          slot['sprite'] as String,
    };
    // Conservatively add three basic roads, sand, and both cinema sizes.
    // Counting both complete themes separately can only overestimate overlap.
    final twoThemeUpperBound = 2 * (grounds.length + shores.length + 6);
    expect(twoThemeUpperBound, lessThanOrEqualTo(128));
  });
}
