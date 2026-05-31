import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/achievement_model.dart';
import '../utils/animation_constants.dart';
import 'confetti_effect.dart';

class AchievementCelebrationModal extends StatefulWidget {
  final AchievementModel achievement;
  final VoidCallback? onDismiss;
  final VoidCallback? onViewAll;
  final Duration autoDismissDuration;

  const AchievementCelebrationModal({
    super.key,
    required this.achievement,
    this.onDismiss,
    this.onViewAll,
    this.autoDismissDuration = const Duration(seconds: 3),
  });

  @override
  State<AchievementCelebrationModal> createState() =>
      _AchievementCelebrationModalState();
}

class _AchievementCelebrationModalState
    extends State<AchievementCelebrationModal>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();

    // Haptic feedback
    HapticFeedback.mediumImpact();

    _controller = AnimationController(
      duration: AnimationDurations.medium,
      vsync: this,
    );

    // Scale animation: 0 → 1 with elasticOut
    _scaleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: AnimationCurves.elasticOut),
    );

    // Rotation animation: 0 → 360° with elasticOut (slower)
    _rotationAnimation = Tween<double>(begin: 0, end: 2 * 3.14159).animate(
      CurvedAnimation(parent: _controller, curve: AnimationCurves.elasticOut),
    );

    // Start animation
    _controller.forward();

    // Auto-dismiss timer
    Future.delayed(widget.autoDismissDuration, () {
      if (mounted && !_dismissed) {
        _dismiss();
      }
    });
  }

  void _dismiss() {
    if (_dismissed) return;
    _dismissed = true;

    // Fade out
    _controller.reverse().then((_) {
      if (mounted) {
        Navigator.of(context).pop();
        widget.onDismiss?.call();
      }
    });
  }

  void _viewAll() {
    if (_dismissed) return;
    _dismissed = true;

    Navigator.of(context).pop();
    widget.onViewAll?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _controller.value,
          child: GestureDetector(
            onTap: _dismiss,
            child: Container(
              color: Colors.black54,
              child: Center(
                child: Transform.scale(
                  scale: _scaleAnimation.value,
                  child: GestureDetector(
                    onTap: () {}, // Prevent tap propagation
                    child: Container(
                      width: 300,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.grey[900]
                            : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Confetti effect in background
                          SizedBox(
                            height: 150,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Achievement icon with rotation
                                Transform.rotate(
                                  angle: _rotationAnimation.value,
                                  child: Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.amber.shade300,
                                          Colors.orange.shade400,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.orange
                                              .withValues(alpha: 0.5),
                                          blurRadius: 15,
                                          spreadRadius: 3,
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Text(
                                        widget.achievement.icon,
                                        style: const TextStyle(
                                          fontSize: 48,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Confetti falling
                                const Positioned(
                                  top: 0,
                                  child: ConfettiEffect(
                                    duration: Duration(
                                        milliseconds: 800),
                                    particleCount: 25,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Title
                          Text(
                            'Achievement Unlocked!',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontSize: 14,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 12),

                          // Achievement name
                          Text(
                            widget.achievement.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 12),

                          // Description
                          Text(
                            widget.achievement.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isDark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 24),

                          // Points
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '+${widget.achievement.requiredPoints} Points',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: Colors.amber.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Buttons
                          Row(
                            children: [
                              // View All button
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.blue.shade400,
                                        Colors.blue.shade600,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: _viewAll,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        child: Center(
                                          child: Text(
                                            'View All',
                                            style: theme.textTheme
                                                .labelMedium?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // Skip/Dismiss button
                              Expanded(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: _dismiss,
                                    borderRadius: BorderRadius.circular(10),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Awesome!',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          // Auto-dismiss hint
                          Text(
                            'Auto-dismissing in 3 seconds...',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isDark
                                  ? Colors.grey[500]
                                  : Colors.grey[500],
                              fontSize: 11,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
