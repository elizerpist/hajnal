/// The application selects a scoped session store and its number of stages.
enum SurvivalVariant {
  legacy(1, 7),
  v2(2, 4);

  const SurvivalVariant(this.sessionKey, this.stepCount);
  final int sessionKey, stepCount;
}
