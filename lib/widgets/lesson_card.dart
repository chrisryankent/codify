import 'package:flutter/material.dart';
import '../models/lesson_model.dart';
import '../utils/theme.dart';

class LessonCard extends StatelessWidget {
  final LessonModel lesson;
  final bool completed;
  final bool locked;
  final VoidCallback? onTap;

  const LessonCard({
    super.key,
    required this.lesson,
    this.completed = false,
    this.locked = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: locked ? null : onTap,
      child: Hero(
        tag: 'lesson_${lesson.lessonId}',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: completed
                  ? AppTheme.success
                  : locked
                      ? Colors.white12
                      : AppTheme.primary.withValues(alpha: 0.4),
              width: completed ? 2 : 1,
            ),
          ),
          child: Row(
          children: [
            _buildStatusIcon(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: locked ? Colors.white38 : AppTheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lesson.description,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.white54),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Text(
                  '+${lesson.points}',
                  style: const TextStyle(
                    color: AppTheme.secondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const Text('pts',
                    style: TextStyle(fontSize: 10, color: Colors.white38)),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildStatusIcon() {
    if (completed) {
      return Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppTheme.success,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check, color: Colors.white, size: 22),
      );
    }
    if (locked) {
      return Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Colors.white10,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.lock, color: Colors.white38, size: 20),
      );
    }
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          '${lesson.order}',
          style: const TextStyle(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}

