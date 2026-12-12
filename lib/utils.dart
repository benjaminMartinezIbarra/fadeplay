/// Formate une durée en m:ss (ou h:mm:ss au-delà d'une heure).
String fmtDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${d.inMinutes}:${s.toString().padLeft(2, '0')}';
}

String fmtMs(int ms) => fmtDuration(Duration(milliseconds: ms));
