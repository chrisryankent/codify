import 'package:flutter/material.dart';

/// Displays line numbers for code editor
/// Syncs scroll position with code editor via ScrollController
class LineNumberView extends StatefulWidget {
  final int lineCount;
  final ScrollController scrollController;
  final TextStyle? style;

  const LineNumberView({
    super.key,
    required this.lineCount,
    required this.scrollController,
    this.style,
  });

  @override
  State<LineNumberView> createState() => _LineNumberViewState();
}

class _LineNumberViewState extends State<LineNumberView> {
  @override
  Widget build(BuildContext context) {
    final style =
        widget.style ??
        const TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 13.5,
          height: 1.6,
          color: Color(0xFF4A5568), // Gray for line numbers
        );

    return Container(
      width: 50,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.5),
        border: Border(right: BorderSide(color: Colors.grey[700]!, width: 0.5)),
      ),
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(
            widget.lineCount,
            (index) => Text('${index + 1}', style: style),
          ),
        ),
      ),
    );
  }
}
