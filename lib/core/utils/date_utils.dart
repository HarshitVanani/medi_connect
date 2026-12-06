/// Today's date as "yyyy-MM-dd" (device local time). Queues are per day.
String todayKey() {
  final DateTime n = DateTime.now();
  final String m = n.month.toString().padLeft(2, '0');
  final String d = n.day.toString().padLeft(2, '0');
  return '${n.year}-$m-$d';
}
