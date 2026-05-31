import 'package:flutter/material.dart';
import '../utils/syntax_highlighter.dart';
import 'line_number_view.dart';

/// Enhanced code editor with line numbers and syntax highlighting
class EnhancedCodeEditor extends StatefulWidget {
  final TextEditingController controller;
  final ScrollController scrollController;
  final String? languageId;
  final bool readOnly;
  final VoidCallback? onChanged;

  const EnhancedCodeEditor({
    super.key,
    required this.controller,
    required this.scrollController,
    this.languageId,
    this.readOnly = false,
    this.onChanged,
  });

  @override
  State<EnhancedCodeEditor> createState() => _EnhancedCodeEditorState();
}

class _EnhancedCodeEditorState extends State<EnhancedCodeEditor> {
  late TextEditingController _internalController;
  int _lineCount = 1;

  @override
  void initState() {
    super.initState();
    _internalController = widget.controller;
    _updateLineCount();
    _internalController.addListener(_updateLineCount);
  }

  @override
  void dispose() {
    _internalController.removeListener(_updateLineCount);
    super.dispose();
  }

  void _updateLineCount() {
    final count = '\n'.allMatches(_internalController.text).length + 1;
    if (mounted && _lineCount != count) {
      setState(() => _lineCount = count);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          border: Border.all(
            color: Colors.grey[800]!.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Line numbers
            LineNumberView(
              lineCount: _lineCount,
              scrollController: widget.scrollController,
            ),
            // Code editor with syntax highlighting
            Expanded(
              child: Stack(
                children: [
                  // Syntax-highlighted background (non-interactive)
                  SingleChildScrollView(
                    controller: widget.scrollController,
                    physics: const NeverScrollableScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: RichText(
                        text: SyntaxHighlighter.highlight(
                          _internalController.text,
                          languageId: widget.languageId,
                        ),
                      ),
                    ),
                  ),
                  // Transparent text field (interactive layer)
                  TextField(
                    controller: _internalController,
                    readOnly: widget.readOnly,
                    expands: true,
                    maxLines: null,
                    minLines: null,
                    keyboardType: TextInputType.multiline,
                    onChanged: (value) {
                      widget.onChanged?.call();
                    },
                    style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 13.5,
                      height: 1.6,
                      color: Colors.transparent, // Transparent to show highlight behind
                      backgroundColor: Colors.transparent,
                    ),
                    cursorColor: Colors.white,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      hintText: 'Write your solution here...',
                      hintStyle: TextStyle(color: Colors.white38),
                      filled: false,
                    ),
                    textAlignVertical: TextAlignVertical.top,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
