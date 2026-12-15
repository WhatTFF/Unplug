/// Duration formatting shared by the dashboard and every settings screen.
///
/// These were two private helpers on two screens, which is how a bonus shown as
/// "90m" on one screen and "1h 30m" on the other becomes possible.
library;

/// `90` -> `1h 30m`, `45` -> `45m`, `0` -> `0m`.
String formatMinutes(int totalMinutes) {
  if (totalMinutes < 60) return '${totalMinutes}m';
  final h = totalMinutes ~/ 60;
  final m = totalMinutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// `90` -> `1m 30s`, `45` -> `45s`.
String formatSeconds(int totalSeconds) {
  if (totalSeconds < 60) return '${totalSeconds}s';
  final m = totalSeconds ~/ 60;
  final s = totalSeconds % 60;
  return s == 0 ? '${m}m' : '${m}m ${s}s';
}
