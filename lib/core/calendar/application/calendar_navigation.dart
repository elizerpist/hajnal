enum CalendarMove { previousMonth, nextMonth, previousYear, nextYear }

/// Browsing changes a month, never a selected day or a stored date.
class CalendarNavigation {
  CalendarNavigation({required DateTime firstDate, required DateTime lastDate})
    : firstMonth = DateTime(firstDate.year, firstDate.month),
      lastMonth = DateTime(lastDate.year, lastDate.month) {
    if (firstMonth.isAfter(lastMonth)) {
      throw ArgumentError('The calendar date range is reversed.');
    }
  }

  final DateTime firstMonth, lastMonth;

  DateTime clampMonth(DateTime date) {
    final month = DateTime(date.year, date.month);
    if (month.isBefore(firstMonth)) return firstMonth;
    if (month.isAfter(lastMonth)) return lastMonth;
    return month;
  }

  DateTime move(DateTime month, CalendarMove direction) =>
      clampMonth(switch (direction) {
        CalendarMove.previousMonth => DateTime(month.year, month.month - 1),
        CalendarMove.nextMonth => DateTime(month.year, month.month + 1),
        CalendarMove.previousYear => DateTime(month.year - 1, month.month),
        CalendarMove.nextYear => DateTime(month.year + 1, month.month),
      });
}

CalendarMove? calendarMoveForDrag(double dx, double dy) {
  final horizontal = dx.abs(), vertical = dy.abs();
  if (horizontal < 36 && vertical < 36) return null;
  if (horizontal >= vertical) {
    return dx < 0 ? CalendarMove.nextMonth : CalendarMove.previousMonth;
  }
  return dy < 0 ? CalendarMove.nextYear : CalendarMove.previousYear;
}
