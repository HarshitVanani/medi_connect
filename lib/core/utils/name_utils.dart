/// Adds "Dr. " in front of a name only if it is not already there.
/// "Krish" -> "Dr. Krish", "Dr. Krish" / "dr krish" -> unchanged.
String withDr(String name) {
  final String n = name.trim();
  if (n.isEmpty) return n;
  if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(n)) return n;
  return 'Dr. $n';
}
