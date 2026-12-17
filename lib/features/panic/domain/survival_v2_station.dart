/// Storage IDs 0–3 predate the breathing/contact stations and stay compatible.
enum SurvivalV2Station {
  stop(0, 'MEGÁLLÁS', 'Állj meg egy pillanatra.'),
  smallStep(1, 'APRÓ LÉPÉS', 'Tegyél egy apró lépést.'),
  writing(2, 'ÍRÁS', 'Írd ki, ami benned van'),
  feeling(3, 'VISSZANÉZÉS', 'Hogy vagy most?'),
  breathe(4, 'LÉLEGEZZ', 'Lélegezz.'),
  connect(5, 'KAPCSOLÓDÁS', 'Nem kell egyedül maradnod.');

  const SurvivalV2Station(this.storageId, this.label, this.title);
  final int storageId;
  final String label, title;

  static const ordered = [stop, breathe, smallStep, writing, feeling, connect];
  static SurvivalV2Station fromStorage(int id) =>
      values.firstWhere((station) => station.storageId == id);
  int get position => ordered.indexOf(this);
  int get artworkId => storageId;
  SurvivalV2Station? get previous =>
      position == 0 ? null : ordered[position - 1];
  SurvivalV2Station? get next =>
      position == ordered.length - 1 ? null : ordered[position + 1];
}
