import 'package:flutter/material.dart';
import '../utils/animation_constants.dart';
import '../utils/bottom_navbar.dart';

/// Animated bottom navigation with smooth page transitions
class AnimatedBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<BottomNavItem> items;
  final Widget body;

  const AnimatedBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
    required this.body,
  });

  @override
  State<AnimatedBottomNav> createState() => _AnimatedBottomNavState();
}

class _AnimatedBottomNavState extends State<AnimatedBottomNav>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AnimationDurations.medium,
      vsync: this,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(AnimatedBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _controller.reset();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FadeTransition(
        opacity: _controller.drive(
          Tween<double>(begin: 0.7, end: 1.0).chain(
            CurveTween(curve: AnimationCurves.easeOutCubic),
          ),
        ),
        child: ScaleTransition(
          scale: _controller.drive(
            Tween<double>(begin: 0.98, end: 1.0).chain(
              CurveTween(curve: AnimationCurves.easeOutCubic),
            ),
          ),
          child: widget.body,
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: widget.currentIndex,
        onTap: widget.onChanged,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Theme.of(context).iconTheme.color,
        type: BottomNavigationBarType.fixed,
        items: widget.items
            .map((item) => BottomNavigationBarItem(
                  icon: Icon(item.icon),
                  activeIcon: Icon(item.activeIcon),
                  label: item.label,
                ))
            .toList(),
      ),
    );
  }
}

/// Smooth page switcher with fade transition
class SmoothPageSwitcher extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const SmoothPageSwitcher({
    super.key,
    required this.child,
    this.duration = AnimationDurations.medium,
  });

  @override
  State<SmoothPageSwitcher> createState() => _SmoothPageSwitcherState();
}

class _SmoothPageSwitcherState extends State<SmoothPageSwitcher>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(SmoothPageSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child) {
      _controller.reset();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller.drive(Tween<double>(begin: 0.8, end: 1.0)),
      child: ScaleTransition(
        scale: _controller.drive(Tween<double>(begin: 0.98, end: 1.0)),
        child: widget.child,
      ),
    );
  }
}
