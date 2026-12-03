class SelectedContact {
  const SelectedContact({required this.name, required this.phone});
  final String name;
  final String phone;
}

abstract interface class ContactPicker {
  Future<SelectedContact?> pick();
  void dispose();
}
