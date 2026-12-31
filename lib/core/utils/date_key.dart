/// Converts a [DateTime] (using its local calendar components) into a
/// timezone-safe `YYYY-MM-DD` key.
String formatDateKey(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Returns a [DateTime] stripped to midnight local time.
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Parses a `YYYY-MM-DD` key back into a local midnight [DateTime].
DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
