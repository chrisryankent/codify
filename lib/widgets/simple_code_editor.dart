import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

/// Enhanced code editor with syntax highlighting, line numbers, and smart features
class SimpleCodeEditor extends StatefulWidget {
  final TextEditingController controller;
  final String? languageId;
  final bool readOnly;
  final VoidCallback? onChanged;

  const SimpleCodeEditor({
    super.key,
    required this.controller,
    this.languageId,
    this.readOnly = false,
    this.onChanged,
  });

  @override
  State<SimpleCodeEditor> createState() => _SimpleCodeEditorState();
}

class _SimpleCodeEditorState extends State<SimpleCodeEditor> {
  late ScrollController _scrollController;
  late TextEditingController _lineController;
  int _lineCount = 1;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _lineController = TextEditingController();
    _updateLineCount();
    widget.controller.addListener(_updateLineCount);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _lineController.dispose();
    widget.controller.removeListener(_updateLineCount);
    super.dispose();
  }

  void _updateLineCount() {
    final lines = widget.controller.text.split('\n').length;
    setState(() => _lineCount = lines);
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = context.watch<AppState>().fontSize;

    return Container(
      color: const Color(0xFF0F172A),
      child: Column(
        children: [
          // Header with file info and line count
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.terminal_rounded,
                  size: 16,
                  color: Colors.white70,
                ),
                const SizedBox(width: 8),
                Text(
                  'main.${widget.languageId ?? 'py'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  'Lines: $_lineCount',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Chars: ${widget.controller.text.length}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Code editor area
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: MediaQuery.of(context).size.width - 20,
                child: TextField(
                  controller: widget.controller,
                  readOnly: widget.readOnly,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  keyboardType: TextInputType.multiline,
                  onChanged: (value) {
                    widget.onChanged?.call();
                    _updateLineCount();
                    _handleSmartIndent();
                  },
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: fontSize,
                    height: 1.6,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                  cursorColor: const Color(0xFF64B5F6),
                  cursorWidth: 2,
                  cursorRadius: const Radius.circular(1),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                    hintText: 'Write your code here...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.25),
                      fontFamily: 'JetBrainsMono',
                      fontSize: fontSize,
                    ),
                    filled: false,
                    isDense: false,
                  ),
                  textAlignVertical: TextAlignVertical.top,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleSmartIndent() {
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    final cursorPos = selection.baseOffset;

    if (cursorPos <= 0 || cursorPos > text.length) return;

    // Check if we just added a newline
    if (cursorPos < 2 || text[cursorPos - 1] != '\n') return;

    // Get the previous line
    final textBeforeCursor = text.substring(0, cursorPos - 1);
    final lastNewlineIndex = textBeforeCursor.lastIndexOf('\n');
    final prevLine = lastNewlineIndex == -1
        ? textBeforeCursor
        : textBeforeCursor.substring(lastNewlineIndex + 1);

    // Count leading spaces from previous line
    int leadingSpaces = 0;
    for (int i = 0; i < prevLine.length; i++) {
      if (prevLine[i] == ' ') {
        leadingSpaces++;
      } else if (prevLine[i] == '\t') {
        leadingSpaces += 4;
      } else {
        break;
      }
    }

    // Add extra indent if line ends with {, (, [, or :
    final trimmed = prevLine.trim();
    if (trimmed.endsWith('{') ||
        trimmed.endsWith('(') ||
        trimmed.endsWith('[') ||
        trimmed.endsWith(':')) {
      leadingSpaces += 4;
    }

    if (leadingSpaces > 0) {
      final indent = ' ' * leadingSpaces;
      final newText =
          text.substring(0, cursorPos) + indent + text.substring(cursorPos);
      widget.controller.text = newText;
      widget.controller.selection = TextSelection.collapsed(
        offset: cursorPos + indent.length,
      );
    }
  }
}
