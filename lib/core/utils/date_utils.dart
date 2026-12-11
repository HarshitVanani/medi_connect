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

/// "14:30" / "" -> "2:30 PM" / "10:00 AM"
String prettyTime(String hhmm) {
  final List<String> p = hhmm.split(':');
  int h = 10, m = 0;
  if (p.length == 2) {
    h = int.tryParse(p[0]) ?? 10;
    m = int.tryParse(p[1]) ?? 0;
  }
  final String ap = h >= 12 ? 'PM' : 'AM';
  final int h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $ap';
}

/// "5d 3h", "3h 20m", "12m" until [target]; "" if it has passed.
String countdownLabel(DateTime target, {DateTime? now}) {
  final Duration d = target.difference(now ?? DateTime.now());
  if (d.isNegative) return '';
  final int days = d.inDays;
  final int hours = d.inHours % 24;
  final int mins = d.inMinutes % 60;
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${mins}m';
  return '${mins < 1 ? 1 : mins}m';
}
