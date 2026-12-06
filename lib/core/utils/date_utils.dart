/// A date as "yyyy-MM-dd" (device local time).
String dateKey(DateTime d) {
  final String m = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

/// Today's date as "yyyy-MM-dd". Queues are per day.
String todayKey() => dateKey(DateTime.now());

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-12-06" becomes "6 Dec 2026".
String prettyDate(String key) {
  final List<String> parts = key.split('-');
  if (parts.length != 3) return key;
  final int? month = int.tryParse(parts[1]);
  final int? day = int.tryParse(parts[2]);
  if (month == null || day == null || month < 1 || month > 12) return key;
  return '$day ${_months[month - 1]} ${parts[0]}';
}
