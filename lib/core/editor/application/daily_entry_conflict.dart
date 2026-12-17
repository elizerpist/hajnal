/// A safe, user-readable refusal to publish a second owner for a daily slot.
class DailyEntryConflict extends StateError {
  DailyEntryConflict(super.message);
}
