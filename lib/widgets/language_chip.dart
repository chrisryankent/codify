import 'package:flutter/material.dart';
import '../utils/theme.dart';

class LanguageChip extends StatelessWidget {
  final Map<String, String> language;
  final bool selected;
  final VoidCallback onTap;

  const LanguageChip({
    super.key,
    required this.language,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? AppTheme.primary : Colors.white24,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(language['icon']!, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(
              language['name']!,
              style: TextStyle(
                color: selected ? Colors.white : AppTheme.onSurface,
                fontWeight:
                    selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
