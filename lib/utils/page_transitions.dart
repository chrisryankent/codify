import 'package:flutter/material.dart';
import 'animation_constants.dart';

/// Custom page route transitions for premium navigation experience
class PageTransitionBuilder {
  /// Fade + Slide transition for main navigation (primary direction)
  /// Page slides in from right with fade
  static PageRoute<T> fadeSlideTransition<T>({
    required Widget page,
    Duration duration = AnimationDurations.medium,
    Curve curve = AnimationCurves.easeOutCubic,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: curve)),
          child: FadeTransition(
            opacity: Tween<double>(begin: 0.8, end: 1).animate(
              CurvedAnimation(parent: animation, curve: curve),
            ),
            child: child,
          ),
        );
      },
      transitionDuration: duration,
    );
  }

  /// Slide from right transition (for sub-views: settings, edit profile)
  /// Page slides in only horizontally
  static PageRoute<T> slideFromRightTransition<T>({
    required Widget page,
    Duration duration = AnimationDurations.medium,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: AnimationCurves.easeOutCubic)),
          child: child,
        );
      },
      transitionDuration: duration,
    );
  }

  /// Fade transition (light, simple)
  /// Page fades in/out smoothly
  static PageRoute<T> fadeTransition<T>({
    required Widget page,
    Duration duration = AnimationDurations.short,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
      transitionDuration: duration,
    );
  }

  /// Scale + Fade transition (for modals, achievement panels)
  /// Page scales up from center while fading in
  static PageRoute<T> scaleTransition<T>({
    required Widget page,
    Duration duration = AnimationDurations.medium,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return ScaleTransition(
          scale: Tween<double>(begin: 0.8, end: 1).animate(
            CurvedAnimation(parent: animation, curve: AnimationCurves.easeOutCubic),
          ),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      transitionDuration: duration,
    );
  }
}

/// Shared axis transition for moving between related pages
/// (e.g., profile → edit profile)
class SharedAxisTransition {
  static PageRoute<T> verticalTransition<T>({
    required Widget page,
    Duration duration = AnimationDurations.medium,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: AnimationCurves.easeOutCubic)),
          child: child,
        );
      },
      transitionDuration: duration,
    );
  }
}
