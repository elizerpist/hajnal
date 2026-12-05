// Explicit V3/V4 fixture. Fresh V5 repositories remain genuinely empty.
import 'package:hajnal/core/database/hajnal_database.dart' show HajnalDatabase;
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';

const historicalRoot = StationFootprint(Cell(4, 6), 1, key: 'lookout');

Future<void> installHistoricalRoot(HajnalDatabase db) async {
  await db.customStatement(
    "INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',4,6,1,1)",
  );
}

// Preserve old connected-layout validation explicitly; V5 geometry permits
// disconnected components, whose reachability is checked separately.
bool historicalCompatible(
  List<WaterTile> roads, {
  Iterable<CinemaFootprint> stations = const [],
}) => PathRules.legacyCompatible([
  for (final t in roads)
    (column: t.column, row: t.row, type: t.type, turns: t.turns),
], stations: stations);
