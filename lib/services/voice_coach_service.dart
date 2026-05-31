import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../models/lesson_model.dart';

/// Singleton TTS service used across quiz, lesson cards, and the voice
/// classroom.  The classroom manages its own [FlutterTts] instance for
/// fine-grained progress/completion callbacks; this service is used for
/// one-shot announcements everywhere else.
class VoiceCoachService {
  VoiceCoachService._internal();
  static final VoiceCoachService _instance = VoiceCoachService._internal();
  factory VoiceCoachService() => _instance;

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.08);
      await _tts.awaitSpeakCompletion(false);
      _initialized = true;
    } catch (e) {
      debugPrint('VoiceCoachService: TTS unavailable – $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('VoiceCoachService: stop failed – $e');
    }
  }

  // ── One-shot announcements ─────────────────────────────────────────────────

  Future<void> speak(String text) async {
    final cleaned = _clean(text);
    if (cleaned.isEmpty) return;
    await initialize();
    if (!_initialized) return;
    try {
      await _tts.stop();
      await _tts.speak(cleaned);
    } catch (e) {
      debugPrint('VoiceCoachService: speak failed – $e');
    }
  }

  Future<void> speakQuiz({
    required String question,
    required List<String> options,
  }) {
    final buf = StringBuffer('Quiz time. $question ');
    for (var i = 0; i < options.length; i++) {
      buf.write('Option ${i + 1}. ${options[i]}. ');
    }
    return speak(buf.toString());
  }

  Future<void> speakCorrect() async {
    HapticFeedback.mediumImpact();
    await SystemSound.play(SystemSoundType.alert);
    await speak('Correct. Great work. You earned progress.');
  }

  Future<void> speakIncorrect({bool finalAttempt = false}) async {
    HapticFeedback.heavyImpact();
    await SystemSound.play(SystemSoundType.click);
    await speak(
      finalAttempt
          ? 'Incorrect. Study the lesson, then try again.'
          : 'Incorrect. Try again before checking the answer.',
    );
  }

  /// Speaks a single lesson (used outside the voice classroom).
  Future<void> speakLesson({required String title, required String markdown}) {
    return speak('Lesson. $title. ${_narrate(markdown)}');
  }

  // ── Curriculum builder ─────────────────────────────────────────────────────

  /// Converts a sorted list of lessons for one language into a flat list of
  /// [VoiceSegment]s that the voice classroom streams through one by one.
  ///
  /// Each lesson produces:
  ///   • an *intro* segment  – language + lesson title + description
  ///   • one or more *content* segments – the narrated markdown body
  ///   • a brief *outro* segment – "End of lesson N."
  ///
  /// After the final lesson a *course-complete* segment is appended.
  static List<VoiceSegment> buildCurriculum({
    required List<LessonModel> lessons,
    required String languageName,
  }) {
    final sorted = List<LessonModel>.from(lessons)
      ..sort((a, b) => a.order.compareTo(b.order));

    final segments = <VoiceSegment>[];
    final total = sorted.length;

    for (var i = 0; i < total; i++) {
      final lesson = sorted[i];
      final lessonNumber = i + 1;

      // ── Intro ──────────────────────────────────────────────────────────────
      segments.add(
        VoiceSegment(
          lessonId: lesson.lessonId,
          languageName: languageName,
          lessonTitle: lesson.title,
          lessonNumber: lessonNumber,
          totalLessons: total,
          displayText: lesson.description.isNotEmpty
              ? lesson.description
              : lesson.title,
          speakText:
              '$languageName. Lesson $lessonNumber of $total. ${lesson.title}. '
              '${lesson.description.isNotEmpty ? lesson.description : ""}',
          type: VoiceSegmentType.intro,
        ),
      );

      // ── Content and code chunks ────────────────────────────────────────────
      for (final block in _markdownSpeechBlocks(lesson.contentMarkdown)) {
        if (block.isCode) {
          final displayCode = block.text.trim();
          if (displayCode.isEmpty) continue;
          for (final codeSegment in _codeSegments(
            displayCode,
            block.language,
          )) {
            segments.add(
              VoiceSegment(
                lessonId: lesson.lessonId,
                languageName: languageName,
                lessonTitle: lesson.title,
                lessonNumber: lessonNumber,
                totalLessons: total,
                displayText: codeSegment.displayText,
                speakText: codeSegment.speakText,
                type: VoiceSegmentType.code,
              ),
            );
          }
          continue;
        }

        final paragraphs = block.text
            .split(RegExp(r'\n\s*\n+'))
            .map(_cleanParagraph)
            .where((p) => p.isNotEmpty)
            .expand(_speechChunks);

        for (final chunk in paragraphs) {
          segments.add(
            VoiceSegment(
              lessonId: lesson.lessonId,
              languageName: languageName,
              lessonTitle: lesson.title,
              lessonNumber: lessonNumber,
              totalLessons: total,
              displayText: chunk,
              speakText: chunk,
              type: VoiceSegmentType.content,
            ),
          );
        }
      }

      // ── Outro ──────────────────────────────────────────────────────────────
      final outroText = i < total - 1
          ? 'End of lesson $lessonNumber. Moving to the next lesson.'
          : 'End of lesson $lessonNumber. That is the final lesson.';
      segments.add(
        VoiceSegment(
          lessonId: lesson.lessonId,
          languageName: languageName,
          lessonTitle: lesson.title,
          lessonNumber: lessonNumber,
          totalLessons: total,
          displayText: outroText,
          speakText: outroText,
          type: VoiceSegmentType.outro,
        ),
      );
    }

    // ── Course complete ────────────────────────────────────────────────────
    if (sorted.isNotEmpty) {
      final finalText =
          'Congratulations! You have completed all $total lessons in $languageName. '
          'Keep practising to master what you have learned.';
      segments.add(
        VoiceSegment(
          lessonId: 'course_complete',
          languageName: languageName,
          lessonTitle: 'Course Complete',
          lessonNumber: total,
          totalLessons: total,
          displayText: finalText,
          speakText: finalText,
          type: VoiceSegmentType.courseComplete,
        ),
      );
    }

    return segments;
  }

  // ── Text helpers ───────────────────────────────────────────────────────────

  String _clean(String text) =>
      _cleanParagraph(text).replaceAll(RegExp(r'\s+'), ' ').trim();

  String _narrate(String markdown) {
    return _markdownSpeechBlocks(markdown)
        .expand((block) {
          if (block.isCode) {
            return [_speakableCodeBlock(block.text, block.language)];
          }
          return block.text
              .split(RegExp(r'\n\s*\n+'))
              .map(_cleanParagraph)
              .where((p) => p.isNotEmpty)
              .map(_ensureSentence);
        })
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAllMapped(RegExp(r'\s+([.,!?;:])'), (m) => m.group(1)!)
        .trim();
  }

  static List<_MarkdownSpeechBlock> _markdownSpeechBlocks(String markdown) {
    final blocks = <_MarkdownSpeechBlock>[];
    final codePattern = RegExp(r'```([^\n`]*)\n?([\s\S]*?)```');
    var cursor = 0;

    for (final match in codePattern.allMatches(markdown)) {
      final before = markdown.substring(cursor, match.start).trim();
      if (before.isNotEmpty) {
        blocks.add(_MarkdownSpeechBlock.text(before));
      }

      final language = match.group(1)?.trim();
      final code = match.group(2)?.trimRight() ?? '';
      if (code.trim().isNotEmpty) {
        blocks.add(_MarkdownSpeechBlock.code(code, language));
      }
      cursor = match.end;
    }

    final rest = markdown.substring(cursor).trim();
    if (rest.isNotEmpty) {
      blocks.add(_MarkdownSpeechBlock.text(rest));
    }

    return blocks;
  }

  static String _cleanParagraph(String paragraph) {
    final lines = paragraph
        .split('\n')
        .map(_cleanLine)
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return '';
    final buf = StringBuffer();
    for (final line in lines) {
      if (buf.isNotEmpty) {
        buf.write(_endsWithPunctuation(buf.toString()) ? ' ' : ', ');
      }
      buf.write(line);
    }
    final result = buf.toString().trim();
    return _ensureSentence(result);
  }

  static String _cleanLine(String raw) {
    var line = raw.trim();
    if (line.isEmpty) return '';
    if (RegExp(r'^[-*_]{3,}$').hasMatch(line)) return '';
    if (RegExp(r'^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$').hasMatch(line)) {
      return '';
    }

    line = line
        .replaceAll(RegExp(r'^#{1,6}\s*'), '')
        .replaceAll(RegExp(r'^>\s*'), '')
        .replaceAll(RegExp(r'^[-*+]\s+'), '')
        .replaceAll(RegExp(r'^\d+[.)]\s+'), '')
        .replaceAllMapped(RegExp(r'!\[([^\]]*)\]\([^)]+\)'), (m) {
          final label = m.group(1)?.trim() ?? '';
          return label.isEmpty ? '' : label;
        })
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]+\)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAllMapped(
          RegExp(r'`([^`]+)`'),
          (m) => _speakableCode(m.group(1) ?? ''),
        )
        .replaceAll(RegExp(r'https?://\S+'), 'link')
        .replaceAll(RegExp(r'[*_~]'), '')
        .replaceAll(RegExp(r'\s*\|\s*'), ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return line;
  }

  static String _speakableCodeBlock(String code, String? language) {
    return _codeSegments(
      code,
      language,
    ).map((segment) => segment.speakText).join(' ');
  }

  static List<_CodeSpeechSegment> _codeSegments(String code, String? language) {
    final languageText = language == null || language.trim().isEmpty
        ? 'code'
        : '${language.trim()} code';
    final lines = code
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .toList();

    final segments = <_CodeSpeechSegment>[
      _CodeSpeechSegment(
        displayText: code.trim(),
        speakText: 'Code example. $languageText.',
      ),
    ];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      segments.add(
        _CodeSpeechSegment(
          displayText: line,
          speakText: 'Line ${i + 1}. ${_speakableCode(line)}.',
        ),
      );
    }
    segments.add(
      const _CodeSpeechSegment(
        displayText: 'End code example.',
        speakText: 'End code example.',
      ),
    );
    return segments;
  }

  static String _speakableCode(String code) {
    final replacements = <String, String>{
      '===': ' strictly equals ',
      '!==': ' strictly does not equal ',
      '!=': ' does not equal ',
      '==': ' equals ',
      '<=': ' less than or equal to ',
      '>=': ' greater than or equal to ',
      '=>': ' arrow returns ',
      '++': ' plus plus ',
      '--': ' minus minus ',
      '+=': ' plus equals ',
      '-=': ' minus equals ',
      '*=': ' times equals ',
      '/=': ' divided by equals ',
      '&&': ' and ',
      '||': ' or ',
      '()': ' parentheses ',
      '{': ' open brace ',
      '}': ' close brace ',
      '[': ' open bracket ',
      ']': ' close bracket ',
      '(': ' open parenthesis ',
      ')': ' close parenthesis ',
      ';': ' semicolon ',
      ':': ' colon ',
      ',': ' comma ',
      '.': ' dot ',
      '=': ' equals ',
      '<': ' less than ',
      '>': ' greater than ',
      '+': ' plus ',
      '-': ' minus ',
      '*': ' times ',
      '/': ' slash ',
    };

    var spoken = code;
    for (final entry in replacements.entries) {
      spoken = spoken.replaceAll(entry.key, entry.value);
    }
    return spoken.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<String> _speechChunks(String text) {
    const max = 430;
    if (text.length <= max) return [text];

    final sentences = RegExp(r'[^.!?]+[.!?]*')
        .allMatches(text)
        .map((m) => m.group(0)?.trim() ?? '')
        .where((s) => s.isNotEmpty);

    final chunks = <String>[];
    final buf = StringBuffer();

    for (final sentence in sentences) {
      if (sentence.length > max) {
        if (buf.isNotEmpty) {
          chunks.add(buf.toString().trim());
          buf.clear();
        }
        for (var start = 0; start < sentence.length; start += max) {
          final end = (start + max).clamp(0, sentence.length);
          chunks.add(sentence.substring(start, end).trim());
        }
        continue;
      }
      final pending = buf.isEmpty
          ? sentence.length
          : buf.length + 1 + sentence.length;
      if (pending > max) {
        chunks.add(buf.toString().trim());
        buf.clear();
      }
      if (buf.isNotEmpty) buf.write(' ');
      buf.write(sentence);
    }

    if (buf.isNotEmpty) chunks.add(buf.toString().trim());
    return chunks.where((c) => c.isNotEmpty).toList();
  }

  static String _ensureSentence(String s) =>
      RegExp(r'[.!?]$').hasMatch(s) ? s : '$s.';

  static bool _endsWithPunctuation(String s) =>
      RegExp(r'[.!?;:]$').hasMatch(s.trim());
}

// ── Data models ──────────────────────────────────────────────────────────────

enum VoiceSegmentType { intro, content, code, outro, courseComplete }

/// A single unit of speech in the voice classroom.
class VoiceSegment {
  final String lessonId;
  final String languageName;
  final String lessonTitle;
  final int lessonNumber;
  final int totalLessons;

  /// Text shown in the scrolling transcript card.
  final String displayText;

  /// Text actually passed to TTS (may differ from [displayText] for intros).
  final String speakText;

  final VoiceSegmentType type;

  const VoiceSegment({
    required this.lessonId,
    required this.languageName,
    required this.lessonTitle,
    required this.lessonNumber,
    required this.totalLessons,
    required this.displayText,
    required this.speakText,
    required this.type,
  });
}

class _MarkdownSpeechBlock {
  final String text;
  final String? language;
  final bool isCode;

  const _MarkdownSpeechBlock._({
    required this.text,
    required this.language,
    required this.isCode,
  });

  factory _MarkdownSpeechBlock.text(String text) {
    return _MarkdownSpeechBlock._(text: text, language: null, isCode: false);
  }

  factory _MarkdownSpeechBlock.code(String code, String? language) {
    return _MarkdownSpeechBlock._(text: code, language: language, isCode: true);
  }
}

class _CodeSpeechSegment {
  final String displayText;
  final String speakText;

  const _CodeSpeechSegment({
    required this.displayText,
    required this.speakText,
  });
}
