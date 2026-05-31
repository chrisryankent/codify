import 'package:flutter/material.dart';

/// Displays a scroll indicator showing there's more content below
class ScrollIndicator extends StatefulWidget {
  final ScrollController scrollController;
  final Widget child;

  const ScrollIndicator({
    super.key,
    required this.scrollController,
    required this.child,
  });

  @override
  State<ScrollIndicator> createState() => _ScrollIndicatorState();
}

class _ScrollIndicatorState extends State<ScrollIndicator> {
  bool _showIndicator = true;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_updateIndicator);
    // Check after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateIndicator());
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_updateIndicator);
    super.dispose();
  }

  void _updateIndicator() {
    if (!mounted) return;

    final position = widget.scrollController.position;
    final isAtBottom = position.pixels >= position.maxScrollExtent - 50;

    setState(() {
      _showIndicator = !isAtBottom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        widget.child,
        // Bottom scroll indicator
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 60,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _showIndicator ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      scheme.surface.withValues(alpha: 0),
                      scheme.surface.withValues(alpha: 0.3),
                      scheme.surface.withValues(alpha: 0.8),
                    ],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Scroll for more',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 18,
                          color: scheme.onSurface.withValues(alpha: 0.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
