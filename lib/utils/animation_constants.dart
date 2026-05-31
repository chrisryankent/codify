import 'package:flutter/material.dart';

/// Shared animation constants and curves used throughout Codify
class AnimationDurations {
  static const Duration shortest = Duration(milliseconds: 100);
  static const Duration short = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 500);
  static const Duration veryLong = Duration(milliseconds: 800);
}

class AnimationCurves {
  /// Smooth, natural easing out
  static const easeOut = Curves.easeOut;

  /// Cubic easing out - snappy and professional
  static const easeOutCubic = Curves.easeOutCubic;

  /// Elastic/bouncy effect for celebration animations
  static const elasticOut = Curves.elasticOut;

  /// Quick snappy effect with slight overshoot
  static const snappy = Curves.easeOutBack;

  /// Linear for constant speed (progress bars, rotations)
  static const linear = Curves.linear;

  /// Bounce/spring effect
  static const bounce = Curves.bounceOut;
}
