import 'package:flutter/material.dart';

/// Format seconds into MM:SS format
String formatDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final secs = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

/// Get dynamic color based on remaining time percentage
Color getDurationColor(int remaining, int total, BuildContext context) {
  if (total == 0) return Colors.green;

  final percentage = remaining / total;

  // Green: > 50% time remaining
  if (percentage > 0.5) {
    return Colors.green;
  }
  // Orange: 25-50% remaining
  else if (percentage > 0.25) {
    return Colors.orange;
  }
  // Red: < 25% remaining
  else {
    return Colors.red;
  }
}

/// Calculate remaining seconds from elapsed time and total duration
int getRemainingSeconds(int elapsedSeconds, int durationMinutes) {
  final totalSeconds = durationMinutes * 60;
  return (totalSeconds - elapsedSeconds).clamp(0, totalSeconds);
}
