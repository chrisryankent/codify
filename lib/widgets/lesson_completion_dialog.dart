import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/animation_constants.dart';
import 'confetti_effect.dart';

class LessonCompletionDialog extends StatefulWidget {
  final String lessonTitle;
  final int pointsEarned;
  final VoidCallback onRepeat;
  final VoidCallback onNextLesson;
  final VoidCallback onTakeQuiz;
  final VoidCallback? onDismiss;

  const LessonCompletionDialog({
    super.key,
    required this.lessonTitle,
    required this.pointsEarned,
    required this.onRepeat,
    required this.onNextLesson,
    required this.onTakeQuiz,
    this.onDismiss,
  });

  @override
  State<LessonCompletionDialog> createState() => _LessonCompletionDialogState();
}

class _LessonCompletionDialogState extends State<LessonCompletionDialog>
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

    // Rotation animation: 0 → 360° with elasticOut
    _rotationAnimation = Tween<double>(begin: 0, end: 2 * 3.14159).animate(
      CurvedAnimation(parent: _controller, curve: AnimationCurves.elasticOut),
    );

    // Start animation
    _controller.forward();
  }

  void _handleRepeat() {
    if (_dismissed) return;
    _dismissed = true;
    Navigator.of(context).pop();
    widget.onRepeat.call();
  }

  void _handleNextLesson() {
    if (_dismissed) return;
    _dismissed = true;
    Navigator.of(context).pop();
    widget.onNextLesson.call();
  }

  void _handleTakeQuiz() {
    if (_dismissed) return;
    _dismissed = true;
    Navigator.of(context).pop();
    widget.onTakeQuiz.call();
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
            onTap: () {},
            child: Container(
              color: Colors.black54,
              child: Center(
                child: Transform.scale(
                  scale: _scaleAnimation.value,
                  child: GestureDetector(
                    onTap: () {}, // Prevent tap propagation
                    child: Container(
                      width: 320,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[900] : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Confetti effect in background
                            SizedBox(
                              height: 150,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Celebration icon with rotation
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
                                            Colors.green.shade300,
                                            Colors.green.shade500,
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.green.withValues(
                                              alpha: 0.5,
                                            ),
                                            blurRadius: 15,
                                            spreadRadius: 3,
                                          ),
                                        ],
                                      ),
                                      child: const Center(
                                        child: Text(
                                          '🎉',
                                          style: TextStyle(fontSize: 48),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Confetti falling
                                  const Positioned(
                                    top: 0,
                                    child: ConfettiEffect(
                                      duration: Duration(milliseconds: 800),
                                      particleCount: 30,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Title
                            Text(
                              'Lesson Complete!',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontSize: 14,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),

                            const SizedBox(height: 12),

                            // Lesson title
                            Text(
                              widget.lessonTitle,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),

                            const SizedBox(height: 16),

                            // Points earned badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '+${widget.pointsEarned} Points',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),

                            // Action buttons
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Repeat Lesson button
                                _ActionButton(
                                  label: 'Repeat Lesson',
                                  icon: Icons.refresh_rounded,
                                  onPressed: _handleRepeat,
                                  backgroundColor: Colors.blue.shade400,
                                  textColor: Colors.white,
                                ),

                                const SizedBox(height: 10),

                                // Next Lesson button
                                _ActionButton(
                                  label: 'Next Lesson',
                                  icon: Icons.forward_rounded,
                                  onPressed: _handleNextLesson,
                                  backgroundColor: Colors.purple.shade400,
                                  textColor: Colors.white,
                                ),

                                const SizedBox(height: 10),

                                // Take Quiz button
                                _ActionButton(
                                  label: 'Take Quiz',
                                  icon: Icons.quiz_rounded,
                                  onPressed: _handleTakeQuiz,
                                  backgroundColor: Colors.amber.shade400,
                                  textColor: Colors.white,
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            Text(
                              'Choose what to do next.',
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
          ),
        );
      },
    );
  }
}

/// Custom action button with icon and gradient
class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color backgroundColor;
  final Color textColor;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.backgroundColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [backgroundColor, backgroundColor.withValues(alpha: 0.8)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: textColor, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
