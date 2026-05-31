import 'package:flutter/material.dart';

/// Simple syntax highlighter for code
/// Supports Python, JavaScript, Java, C++, and other C-like languages
class SyntaxHighlighter {
  // Color palette
  static const Color keywordColor = Color(0xFF9F7AEA); // Purple
  static const Color stringColor = Color(0xFF48BB78); // Green
  static const Color commentColor = Color(0xFF718096); // Gray
  static const Color numberColor = Color(0xFFED8936); // Orange
  static const Color functionColor = Color(0xFF38B2AC); // Teal
  static const Color operatorColor = Color(0xFFFBD38D); // Yellow

  // Common keywords across languages
  static final _keywords = RegExp(
    r'\b(if|else|elif|for|while|do|switch|case|break|continue|return|def|function|class|const|let|var|int|double|string|bool|void|static|public|private|protected|import|from|as|try|catch|finally|throw|new|this|super|extends|implements|interface|abstract|async|await|yield|import|export|package|useEffect|useState|props|children|render|component)\b',
    multiLine: true,
  );

  static final _strings = RegExp(
    r'''(['"`])(?:\\.|(?!\1).)*\1''',
  );

  static final _comments = RegExp(
    r'(//.*?$|#.*?$|/\*[\s\S]*?\*/)',
    multiLine: true,
  );

  static final _numbers = RegExp(r'\b\d+\.?\d*\b');

  static final _builtins = RegExp(
    r'\b(print|console|log|map|forEach|filter|reduce|find|slice|splice|push|pop|join|split|replace|substring|charAt|length|append|extend|insert|remove|clear|get|set|keys|values|items|enumerate|range|len|str|int|float|bool|list|dict|tuple|set|sum|min|max|abs|round)\b',
  );

  /// Convert code string to highlighted TextSpan
  static TextSpan highlight(String code, {String? languageId}) {
    final spans = <TextSpan>[];
    int lastIndex = 0;

    // Helper to add text span
    void addSpan(int start, int end, Color color, {TextStyle? baseStyle}) {
      if (start > lastIndex) {
        spans.add(TextSpan(
          text: code.substring(lastIndex, start),
          style: baseStyle ?? _baseStyle,
        ));
      }
      spans.add(TextSpan(
        text: code.substring(start, end),
        style: (baseStyle ?? _baseStyle).copyWith(color: color),
      ));
      lastIndex = end;
    }

    // Process matches in order of priority
    // Comments have highest priority (skip other highlighting inside them)
    final commentMatches = _comments.allMatches(code).toList();

    for (final match in commentMatches) {
      if (lastIndex < match.start) {
        _processLineSegment(code, lastIndex, match.start, spans);
      }
      addSpan(match.start, match.end, commentColor);
      lastIndex = match.end;
    }

    // Process remaining code
    if (lastIndex < code.length) {
      _processLineSegment(code, lastIndex, code.length, spans);
    }

    // Add any remaining text
    if (lastIndex < code.length) {
      spans.add(TextSpan(
        text: code.substring(lastIndex),
        style: _baseStyle,
      ));
    }

    return TextSpan(style: _baseStyle, children: spans.isEmpty ? [TextSpan(text: code)] : spans);
  }

  static void _processLineSegment(
    String code,
    int startIndex,
    int endIndex,
    List<TextSpan> spans,
  ) {
    final segment = code.substring(startIndex, endIndex);
    final baseStyle = _baseStyle;
    int lastIndex = 0;

    final allMatches = <_RegexMatch>[];

    // Strings
    for (final match in _strings.allMatches(segment)) {
      allMatches.add(_RegexMatch(0, match.start, match.end, stringColor));
    }

    // Numbers
    for (final match in _numbers.allMatches(segment)) {
      // Don't highlight if inside string
      if (!_isInsideString(segment, match.start, allMatches)) {
        allMatches.add(_RegexMatch(2, match.start, match.end, numberColor));
      }
    }

    // Keywords
    for (final match in _keywords.allMatches(segment)) {
      if (!_isInsideString(segment, match.start, allMatches)) {
        allMatches.add(_RegexMatch(1, match.start, match.end, keywordColor));
      }
    }

    // Builtins
    for (final match in _builtins.allMatches(segment)) {
      if (!_isInsideString(segment, match.start, allMatches)) {
        allMatches.add(_RegexMatch(3, match.start, match.end, functionColor));
      }
    }

    // Sort by position
    allMatches.sort((a, b) => a.start.compareTo(b.start));

    // Remove overlaps (keep higher priority)
    final sortedMatches = <_RegexMatch>[];
    for (final match in allMatches) {
      bool overlaps = false;
      for (final existing in sortedMatches) {
        if ((match.start >= existing.start && match.start < existing.end) ||
            (match.end > existing.start && match.end <= existing.end)) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        sortedMatches.add(match);
      }
    }

    // Build spans
    lastIndex = 0;
    for (final match in sortedMatches) {
      if (lastIndex < match.start) {
        spans.add(TextSpan(
          text: segment.substring(lastIndex, match.start),
          style: baseStyle,
        ));
      }
      spans.add(TextSpan(
        text: segment.substring(match.start, match.end),
        style: baseStyle.copyWith(color: match.color),
      ));
      lastIndex = match.end;
    }

    if (lastIndex < segment.length) {
      spans.add(TextSpan(
        text: segment.substring(lastIndex),
        style: baseStyle,
      ));
    }
  }

  static bool _isInsideString(String text, int position, List<_RegexMatch> strings) {
    for (final stringMatch in strings) {
      if (position >= stringMatch.start && position < stringMatch.end) {
        return true;
      }
    }
    return false;
  }

  static final _baseStyle = const TextStyle(
    fontFamily: 'JetBrainsMono',
    fontSize: 13.5,
    height: 1.6,
    color: Color(0xFFBBF7D0), // Mint green for default text
  );
}

class _RegexMatch {
  final int priority;
  final int start;
  final int end;
  final Color color;

  _RegexMatch(this.priority, this.start, this.end, this.color);
}
