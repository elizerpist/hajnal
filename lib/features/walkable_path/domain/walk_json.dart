Map<String, dynamic> walkObject(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Expected walking data object');
  }
  return Map<String, dynamic>.from(value);
}

List<dynamic> walkList(Object? value) {
  if (value is! List) throw const FormatException('Expected walking data list');
  return value;
}

String walkText(Object? value) {
  if (value is! String || value.isEmpty) {
    throw const FormatException('Expected walking identifier');
  }
  return value;
}

double walkNumber(Object? value) {
  if (value is! num || !value.isFinite) {
    throw const FormatException('Expected finite walking coordinate');
  }
  return value.toDouble();
}

int walkPositiveInt(Object? value) {
  if (value is! int || value <= 0) {
    throw const FormatException('Expected positive walking count');
  }
  return value;
}
