class Formatters {
  /// Format seconds into mm:ss or hh:mm:ss
  static String formatSeconds(int totalSeconds) {
    if (totalSeconds < 0) totalSeconds = 0;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      final hStr = hours.toString().padLeft(2, '0');
      final mStr = minutes.toString().padLeft(2, '0');
      final sStr = seconds.toString().padLeft(2, '0');
      return '$hStr:$mStr:$sStr';
    } else {
      final mStr = minutes.toString().padLeft(2, '0');
      final sStr = seconds.toString().padLeft(2, '0');
      return '$mStr:$sStr';
    }
  }

  /// Format duration for progress/history (e.g., "1h 25m", "45m")
  static String formatDurationHuman(int totalSeconds) {
    if (totalSeconds <= 0) return '0m';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    if (hours > 0 && minutes > 0) {
      return '${hours}h ${minutes}m';
    } else if (hours > 0) {
      return '${hours}h';
    } else {
      return '${minutes}m';
    }
  }

  /// Format percentage: 0.65 -> "65%"
  static String formatPercent(double ratio) {
    final pct = (ratio * 100).clamp(0, 100).round();
    return '$pct%';
  }

  /// Format proportional completion percentage from exact counts so:
  /// - 0 of N -> "0%"
  /// - N of N -> "100%"
  /// - 1 of 100 -> "1%", 25 of 100 -> "25%", 50 of 100 -> "50%"
  /// - Partial counts never falsely round to 0% or 100% (e.g. 1/200 -> "0.5%", 199/200 -> "99.5%").
  static String formatExactCompletionPercent(int completed, int total) {
    if (total <= 0 || completed <= 0) return '0%';
    if (completed >= total) return '100%';
    final exact = (completed * 100.0) / total;
    if (exact < 1.0 || exact > 99.0) {
      final oneDec = double.parse(exact.toStringAsFixed(1));
      if (oneDec <= 0.0) return '0.1%';
      if (oneDec >= 100.0) return '99.9%';
      return oneDec == oneDec.roundToDouble()
          ? '${oneDec.round()}%'
          : '${oneDec.toStringAsFixed(1)}%';
    }
    return '${exact.round().clamp(1, 99)}%';
  }
}
