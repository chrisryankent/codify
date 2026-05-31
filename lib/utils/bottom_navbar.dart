import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/theme.dart';

class BottomNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? badgeCount;

  const BottomNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount,
  });
}

class PremiumBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<BottomNavItem> items;
  final bool darkMode;

  const PremiumBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
    this.darkMode = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 430 || items.length > 4;
            final barHeight = compact ? 72.0 : 78.0;
            final iconSize = compact ? 22.0 : 24.0;
            final labelSize = compact ? 10.2 : 11.5;
            final itemMargin = compact
                ? const EdgeInsets.symmetric(horizontal: 2, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 6, vertical: 8);

            return ClipRRect(
              borderRadius: BorderRadius.circular(34),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: barHeight,
                  decoration: BoxDecoration(
                    gradient: darkMode
                        ? const LinearGradient(
                            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : LinearGradient(
                            colors: [
                              scheme.surface.withValues(alpha: 0.92),
                              scheme.surfaceContainerHighest.withValues(
                                alpha: 0.88,
                              ),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    borderRadius: BorderRadius.circular(34),
                    border: Border.all(
                      color: darkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : scheme.outlineVariant.withValues(alpha: 0.22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                      if (currentIndex >= 0 && currentIndex < items.length)
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.16),
                          blurRadius: 26,
                          offset: const Offset(0, 10),
                        ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Row(
                          children: List.generate(items.length, (index) {
                            final item = items[index];
                            final selected = index == currentIndex;

                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onChanged(index),
                                child: Padding(
                                  padding: itemMargin,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Icon(
                                            selected
                                                ? item.activeIcon
                                                : item.icon,
                                            size: iconSize,
                                            color: selected
                                                ? AppTheme.primary
                                                : (darkMode
                                                      ? Colors.white.withValues(
                                                          alpha: 0.62,
                                                        )
                                                      : AppTheme.textSecondary),
                                          ),
                                          if ((item.badgeCount ?? 0) > 0)
                                            Positioned(
                                              right: -10,
                                              top: -10,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.error,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: darkMode
                                                        ? Colors.black
                                                        : scheme.surface,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Text(
                                                  item.badgeCount! > 9
                                                      ? '9+'
                                                      : '${item.badgeCount}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      DefaultTextStyle(
                                        style: TextStyle(
                                          fontSize: labelSize,
                                          fontWeight: FontWeight.w600,
                                          color: darkMode
                                              ? Colors.white.withValues(
                                                  alpha: 0.62,
                                                )
                                              : AppTheme.textSecondary,
                                        ),
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.fade,
                                          softWrap: false,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 18,
                        right: 18,
                        child: Container(
                          height: 1,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(
                                  alpha: darkMode ? 0.14 : 0.10,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class AppBottomNavScaffold extends StatelessWidget {
  final Widget body;
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<BottomNavItem> items;

  const AppBottomNavScaffold({
    super.key,
    required this.body,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: body,
      extendBody: true,
      bottomNavigationBar: PremiumBottomNavBar(
        currentIndex: currentIndex,
        onChanged: onChanged,
        items: items,
        darkMode: Theme.of(context).brightness == Brightness.dark,
      ),
    );
  }
}
