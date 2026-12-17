import '../domain/survival_v2_station.dart';

/// The application selects a scoped session store and its number of stages.
enum SurvivalVariant {
  legacy(1),
  v2(2);

  const SurvivalVariant(this.sessionKey);
  final int sessionKey;
  int get stepCount => this == legacy ? 7 : SurvivalV2Station.ordered.length;
}
