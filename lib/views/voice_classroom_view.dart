import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/lesson_model.dart';
import '../services/voice_coach_service.dart';
import '../state/app_state.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';

// ── Persistence keys ──────────────────────────────────────────────────────────
// One slot per language so progress is never lost when the user switches.
String _segIndexKey(String langId) => 'vc_seg_index_$langId';
String _charOffsetKey(String langId) => 'vc_char_offset_$langId';
const String _lastLanguageKey = 'vc_last_language';

class VoiceClassroomView extends StatefulWidget {
  final VoidCallback onBack;
  const VoiceClassroomView({super.key, required this.onBack});

  @override
  State<VoiceClassroomView> createState() => _VoiceClassroomViewState();
}

class _VoiceClassroomViewState extends State<VoiceClassroomView>
    with TickerProviderStateMixin {
  // ── TTS ──────────────────────────────────────────────────────────────────
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _speechCompleter;

  // ── Animations ───────────────────────────────────────────────────────────
  late AnimationController _talkController; // mouth / bounce
  late AnimationController _waveController; // microphone sound-wave rings
  late AnimationController _pulseController; // avatar glow when speaking

  // ── State ─────────────────────────────────────────────────────────────────
  List<VoiceSegment> _segments = const [];
  int _currentIndex = 0;
  int _charOffset = 0;
  int _speakingStartOffset = 0;
  bool _playing = false;
  bool _paused = false;
  bool _ready = false;
  bool _finished = false;
  int _playbackToken = 0;
  String? _selectedLanguageId;

  final ScrollController _scrollController = ScrollController();

  // ── Init ──────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _talkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    unawaited(_setup());
  }

  Future<void> _setup() async {
    // Stop any ambient TTS from other parts of the app
    await VoiceCoachService().stop();

    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(1.08);
      await _tts.awaitSpeakCompletion(false);
      _tts.setCompletionHandler(_completeSpeech);
      _tts.setErrorHandler((message) => _completeSpeech());

      _tts.setProgressHandler((text, startOffset, endOffset, word) {
        if (!_playing || !mounted) return;
        final seg = _segments[_currentIndex];
        _charOffset = (_speakingStartOffset + endOffset).clamp(
          0,
          seg.speakText.length,
        );
        unawaited(_savePosition());
      });

      _tts.setCancelHandler(() {
        if (!mounted) return;
        _stopAnimations();
        _completeSpeech();
      });
    } catch (_) {
      // Desktop / test environments may have no TTS engine.
    }

    final prefs = await SharedPreferences.getInstance();
    _selectedLanguageId = prefs.getString(_lastLanguageKey);

    // Restore per-language position if a language was previously selected
    if (_selectedLanguageId != null) {
      _currentIndex = prefs.getInt(_segIndexKey(_selectedLanguageId!)) ?? 0;
      _charOffset = prefs.getInt(_charOffsetKey(_selectedLanguageId!)) ?? 0;
    }

    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _completeSpeech();
    unawaited(_tts.stop());
    _talkController.dispose();
    _waveController.dispose();
    _pulseController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── Persistence ───────────────────────────────────────────────────────────

  Future<void> _savePosition() async {
    final langId = _selectedLanguageId;
    if (langId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_segIndexKey(langId), _currentIndex);
    await prefs.setInt(_charOffsetKey(langId), _charOffset);
    await prefs.setString(_lastLanguageKey, langId);
  }

  Future<void> _clearPosition(String langId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_segIndexKey(langId));
    await prefs.remove(_charOffsetKey(langId));
  }

  // ── Language selection ────────────────────────────────────────────────────

  Future<void> _selectLanguage(String languageId) async {
    _playbackToken += 1;
    await _tts.stop();
    _stopAnimations();

    final prefs = await SharedPreferences.getInstance();
    final savedIndex = prefs.getInt(_segIndexKey(languageId)) ?? 0;
    final savedOffset = prefs.getInt(_charOffsetKey(languageId)) ?? 0;

    setState(() {
      _selectedLanguageId = languageId;
      _currentIndex = savedIndex;
      _charOffset = savedOffset;
      _playing = false;
      _paused = savedIndex > 0 || savedOffset > 0; // show Resume if mid-way
      _finished = false;
    });
    await prefs.setString(_lastLanguageKey, languageId);
  }

  Future<void> _changeLanguage() async {
    _playbackToken += 1;
    await _tts.stop();
    _stopAnimations();
    setState(() {
      _selectedLanguageId = null;
      _playing = false;
      _paused = false;
      _finished = false;
    });
  }

  // ── Playback ──────────────────────────────────────────────────────────────

  Future<void> _play() async {
    if (_segments.isEmpty) return;
    _playbackToken += 1;
    final token = _playbackToken;
    if (_finished) {
      _currentIndex = 0;
      _charOffset = 0;
    }
    _currentIndex = _currentIndex.clamp(0, _segments.length - 1);
    await _tts.stop();
    await _readCurriculum(token);
  }

  Future<void> _readCurriculum(int token) async {
    setState(() {
      _playing = true;
      _paused = false;
      _finished = false;
    });
    _startAnimations();

    while (mounted &&
        _playing &&
        token == _playbackToken &&
        _currentIndex < _segments.length) {
      final seg = _segments[_currentIndex];
      final rawStart = _charOffset.clamp(0, seg.speakText.length);
      final remaining = seg.speakText.substring(rawStart);
      final leadingSpaces = remaining.length - remaining.trimLeft().length;
      final start = (rawStart + leadingSpaces).clamp(0, seg.speakText.length);
      final text = seg.speakText.substring(start).trimRight();

      if (text.isEmpty) {
        _advanceAfterSpeech();
        continue;
      }

      _speakingStartOffset = start;
      _scrollToCurrent();
      await _savePosition();

      try {
        await _speakAndWait(text, token, seg.type);
      } catch (e) {
        debugPrint('Voice classroom TTS failed: $e');
      }

      if (!mounted || !_playing || token != _playbackToken) return;
      _advanceAfterSpeech();
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
  }

  Future<void> _speakAndWait(
    String text,
    int token,
    VoiceSegmentType segmentType,
  ) async {
    final previous = _speechCompleter;
    if (previous != null && !previous.isCompleted) {
      previous.complete();
    }
    final completer = Completer<void>();
    _speechCompleter = completer;

    await _tts.speak(text);

    final timeout = _speechTimeout(text, segmentType);
    await completer.future.timeout(timeout, onTimeout: () {});

    if (_speechCompleter == completer) {
      _speechCompleter = null;
    }
    if (token != _playbackToken) return;
  }

  Duration _speechTimeout(String text, VoiceSegmentType segmentType) {
    final words = RegExp(r'\S+').allMatches(text).length;
    final isCode = segmentType == VoiceSegmentType.code;
    final perCharMs = isCode ? 260 : 125;
    final perWordMs = isCode ? 1100 : 620;
    final estimate = math.max(text.length * perCharMs, words * perWordMs);
    final minimum = isCode ? 8000 : 5000;
    return Duration(milliseconds: estimate.clamp(minimum, 420000).toInt());
  }

  void _completeSpeech() {
    final completer = _speechCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  Future<void> _pause() async {
    if (!_playing) return;
    _playbackToken += 1;
    await _tts.stop();
    _stopAnimations();
    setState(() {
      _playing = false;
      _paused = true;
    });
    await _savePosition();
  }

  Future<void> _resume() => _play();

  Future<void> _reset() async {
    _playbackToken += 1;
    await _tts.stop();
    _stopAnimations();
    final langId = _selectedLanguageId;
    if (langId != null) await _clearPosition(langId);
    setState(() {
      _currentIndex = 0;
      _charOffset = 0;
      _playing = false;
      _paused = false;
      _finished = false;
    });
    _scrollToCurrent();
    await _savePosition();
  }

  void _advanceAfterSpeech() {
    if (_currentIndex >= _segments.length - 1) {
      _stopAnimations();
      setState(() {
        _playing = false;
        _paused = false;
        _finished = true;
        _charOffset = 0;
      });
      unawaited(_savePosition());
      return;
    }

    setState(() {
      _currentIndex += 1;
      _charOffset = 0;
    });
    _scrollToCurrent();
    unawaited(_savePosition());
  }

  // ── Animations ────────────────────────────────────────────────────────────

  void _startAnimations() {
    _talkController.repeat(reverse: true);
    _waveController.repeat();
    _pulseController.repeat(reverse: true);
  }

  void _stopAnimations() {
    _talkController.stop();
    _waveController.stop();
    _pulseController.stop();
  }

  // ── Scroll ────────────────────────────────────────────────────────────────

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = (_currentIndex * 86.0).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // ── Segment builder ───────────────────────────────────────────────────────

  List<VoiceSegment> _buildSegments(AppState state) {
    final langId = _selectedLanguageId;
    if (langId == null) return const [];

    final lessons = state.lessons.where((l) => l.languageId == langId).toList();

    if (lessons.isEmpty) return const [];

    return VoiceCoachService.buildCurriculum(
      lessons: lessons,
      languageName: _languageName(langId),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _languageName(String id) {
    return SupportedLanguages.all.firstWhere(
      (l) => l['id'] == id,
      orElse: () => {'name': id},
    )['name']!;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final selectedLangId = _selectedLanguageId;

    if (selectedLangId == null) {
      return Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppBar(
          backgroundColor: scheme.surface,
          elevation: 0,
          leading: IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text('Voice Classroom'),
        ),
        body: SafeArea(
          top: false,
          child: _LanguagePicker(
            lessons: state.lessons,
            onSelectLanguage: _selectLanguage,
          ),
        ),
      );
    }

    // Re-build segments every time state changes (new lessons fetched, etc.)
    _segments = _buildSegments(state);
    if (_segments.isNotEmpty && _currentIndex >= _segments.length) {
      _currentIndex = _segments.length - 1;
    }
    final current = _segments.isEmpty ? null : _segments[_currentIndex];
    final currentLessonNum = current?.lessonNumber ?? 1;
    final totalLessons = current?.totalLessons ?? 0;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ── Teaching Stage (lady + mic) ─────────────────────────────
            Expanded(
              flex: 40,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _TeachingStage(
                  playing: _playing,
                  paused: _paused,
                  finished: _finished,
                  talkController: _talkController,
                  waveController: _waveController,
                  pulseController: _pulseController,
                  currentLessonTitle: current?.lessonTitle ?? 'Voice Classroom',
                  currentLessonNumber: currentLessonNum,
                  totalLessons: totalLessons,
                  languageName: _languageName(selectedLangId),
                  onBack: widget.onBack,
                  onChangeLanguage: _changeLanguage,
                ),
              ),
            ),

            // ── Scrolling transcript ────────────────────────────────────
            Expanded(
              flex: 60,
              child: _segments.isEmpty
                  ? const _EmptyClassroom()
                  : _CurriculumTranscript(
                      controller: _scrollController,
                      segments: _segments,
                      currentIndex: _currentIndex,
                    ),
            ),

            // ── Controls ────────────────────────────────────────────────
            _ClassroomControls(
              ready: _ready,
              playing: _playing,
              paused: _paused,
              finished: _finished,
              currentSegment: _currentIndex,
              totalSegments: _segments.length,
              currentLesson: currentLessonNum,
              totalLessons: totalLessons,
              onPlayPause: _playing
                  ? _pause
                  : (_paused || _finished ? _resume : _play),
              onReset: _reset,
              onChangeLanguage: _changeLanguage,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Teaching Stage
// ═══════════════════════════════════════════════════════════════════════════════

class _TeachingStage extends StatelessWidget {
  final bool playing;
  final bool paused;
  final bool finished;
  final AnimationController talkController;
  final AnimationController waveController;
  final AnimationController pulseController;
  final String currentLessonTitle;
  final int currentLessonNumber;
  final int totalLessons;
  final String languageName;
  final VoidCallback onBack;
  final VoidCallback onChangeLanguage;

  const _TeachingStage({
    required this.playing,
    required this.paused,
    required this.finished,
    required this.talkController,
    required this.waveController,
    required this.pulseController,
    required this.currentLessonTitle,
    required this.currentLessonNumber,
    required this.totalLessons,
    required this.languageName,
    required this.onBack,
    required this.onChangeLanguage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            AppTheme.primary,
            AppTheme.primary.withValues(alpha: 0.78),
            const Color(0xFF172033),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Top bar ─────────────────────────────────────────────────────
          Row(
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                ),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const Spacer(),
              // Lesson pill
              if (totalLessons > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Lesson $currentLessonNumber / $totalLessons',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onChangeLanguage,
                icon: const Icon(Icons.translate_rounded, size: 16),
                label: const Text('Change'),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
              ),
            ],
          ),

          // ── Animated lady ───────────────────────────────────────────────
          Expanded(
            child: Center(
              child: _AnimatedCoach(
                talkController: talkController,
                pulseController: pulseController,
                active: playing && !paused,
                finished: finished,
              ),
            ),
          ),

          // ── Mic + info row ───────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AnimatedMic(
                waveController: waveController,
                active: playing && !paused,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      finished ? '🎉 Class Complete!' : 'Voice Classroom',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$languageName • $currentLessonTitle',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Animated Coach (lady with bouncing + mouth)
// ═══════════════════════════════════════════════════════════════════════════════

class _AnimatedCoach extends StatelessWidget {
  final AnimationController talkController;
  final AnimationController pulseController;
  final bool active;
  final bool finished;

  const _AnimatedCoach({
    required this.talkController,
    required this.pulseController,
    required this.active,
    required this.finished,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([talkController, pulseController]),
      builder: (context, child) {
        final mouthH = active
            ? 5.0 + math.sin(talkController.value * math.pi) * 13.0
            : 5.0;
        final bounce = active
            ? math.sin(talkController.value * math.pi) * 7.0
            : 0.0;
        final glow = active ? pulseController.value * 0.28 : 0.0;

        return Transform.translate(
          offset: Offset(0, -bounce),
          child: Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16 + glow),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22 + glow),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: glow * 0.5),
                  blurRadius: 28,
                  spreadRadius: glow * 10,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 20,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: finished
                ? const Center(
                    child: Text('🎉', style: TextStyle(fontSize: 52)),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.face_3_rounded,
                        color: Colors.white,
                        size: 70,
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 80),
                        width: 28,
                        height: mouthH,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Animated Mic with sound-wave rings
// ═══════════════════════════════════════════════════════════════════════════════

class _AnimatedMic extends StatelessWidget {
  final AnimationController waveController;
  final bool active;

  const _AnimatedMic({required this.waveController, required this.active});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: waveController,
      builder: (context, child) {
        return SizedBox(
          width: 60,
          height: 60,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Wave ring 1
              if (active)
                _WaveRing(
                  scale: 1.0 + waveController.value * 0.6,
                  opacity: (1.0 - waveController.value).clamp(0, 1) * 0.4,
                ),
              // Wave ring 2 (offset phase)
              if (active)
                _WaveRing(
                  scale: 1.0 + ((waveController.value + 0.4) % 1.0) * 0.6,
                  opacity:
                      (1.0 - ((waveController.value + 0.4) % 1.0)).clamp(0, 1) *
                      0.3,
                ),
              // Mic button
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.26)
                      : Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  active ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WaveRing extends StatelessWidget {
  final double scale;
  final double opacity;

  const _WaveRing({required this.scale, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: opacity),
            width: 2,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Continuous curriculum transcript
// ═══════════════════════════════════════════════════════════════════════════════

class _CurriculumTranscript extends StatelessWidget {
  final ScrollController controller;
  final List<VoiceSegment> segments;
  final int currentIndex;

  const _CurriculumTranscript({
    required this.controller,
    required this.segments,
    required this.currentIndex,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
      child: ListView.builder(
        controller: controller,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        itemCount: segments.length,
        itemBuilder: (context, index) {
          final segment = segments[index];
          final active = index == currentIndex;
          final isIntro = segment.type == VoiceSegmentType.intro;
          final isCode = segment.type == VoiceSegmentType.code;
          final isOutro = segment.type == VoiceSegmentType.outro;
          final isComplete = segment.type == VoiceSegmentType.courseComplete;
          final accent = active ? AppTheme.primary : scheme.onSurfaceVariant;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: EdgeInsets.only(
              top: isIntro && index != 0 ? 14 : 0,
              bottom: isIntro || isComplete ? 14 : 9,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: active ? 12 : 0,
              vertical: active ? 10 : 0,
            ),
            decoration: BoxDecoration(
              color: active
                  ? AppTheme.primary.withValues(alpha: 0.11)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: active
                  ? Border.all(color: AppTheme.primary.withValues(alpha: 0.30))
                  : null,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 30,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      isComplete
                          ? Icons.emoji_events_rounded
                          : isIntro
                          ? Icons.menu_book_rounded
                          : isCode
                          ? Icons.code_rounded
                          : isOutro
                          ? Icons.check_circle_outline_rounded
                          : active
                          ? Icons.volume_up_rounded
                          : Icons.notes_rounded,
                      color: accent,
                      size: isIntro || active || isComplete ? 20 : 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isIntro || isComplete) ...[
                        Text(
                          isComplete
                              ? '${segment.languageName} class complete'
                              : 'Lesson ${segment.lessonNumber}: ${segment.lessonTitle}',
                          style: TextStyle(
                            color: accent,
                            fontSize: isComplete ? 16 : 15,
                            fontWeight: FontWeight.w900,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        segment.displayText,
                        style: TextStyle(
                          color: scheme.onSurface,
                          height: isCode ? 1.45 : 1.55,
                          fontFamily: isCode ? 'monospace' : null,
                          fontSize: active
                              ? 15.5
                              : isIntro || isComplete
                              ? 14.5
                              : 13.7,
                          fontWeight: active
                              ? FontWeight.w800
                              : isIntro || isCode || isOutro || isComplete
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (isOutro && !isComplete)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Divider(
                            height: 1,
                            color: scheme.outlineVariant.withValues(
                              alpha: 0.18,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Classroom Controls
// ═══════════════════════════════════════════════════════════════════════════════

class _ClassroomControls extends StatelessWidget {
  final bool ready;
  final bool playing;
  final bool paused;
  final bool finished;
  final int currentSegment;
  final int totalSegments;
  final int currentLesson;
  final int totalLessons;
  final VoidCallback onPlayPause;
  final VoidCallback onReset;
  final VoidCallback onChangeLanguage;

  const _ClassroomControls({
    required this.ready,
    required this.playing,
    required this.paused,
    required this.finished,
    required this.currentSegment,
    required this.totalSegments,
    required this.currentLesson,
    required this.totalLessons,
    required this.onPlayPause,
    required this.onReset,
    required this.onChangeLanguage,
  });

  String get _playLabel {
    if (playing) return 'Pause';
    if (finished) return 'Replay class';
    if (paused) return 'Resume';
    return 'Start class';
  }

  IconData get _playIcon {
    if (playing) return Icons.pause_rounded;
    if (finished) return Icons.replay_rounded;
    return Icons.play_arrow_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = ready && totalSegments > 0;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.18),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Segment progress bar ────────────────────────────────────
            LinearProgressIndicator(
              value: totalSegments == 0
                  ? 0
                  : ((currentSegment + 1) / totalSegments).clamp(0, 1),
              minHeight: 5,
              borderRadius: BorderRadius.circular(999),
            ),
            const SizedBox(height: 10),

            // ── Main controls ───────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: enabled ? onPlayPause : null,
                    icon: Icon(_playIcon),
                    label: Text(_playLabel),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: totalSegments > 0 ? onReset : null,
                  icon: const Icon(Icons.restart_alt_rounded),
                  tooltip: 'Restart class',
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: onChangeLanguage,
                  icon: const Icon(Icons.language_rounded),
                  tooltip: 'Change language',
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Status text ─────────────────────────────────────────────
            Text(
              totalSegments == 0
                  ? 'No lessons available'
                  : finished
                  ? '✅ All $totalLessons lessons completed!'
                  : playing
                  ? 'Teaching lesson $currentLesson of $totalLessons'
                  : paused
                  ? 'Paused – lesson $currentLesson of $totalLessons'
                  : 'Lesson $currentLesson of $totalLessons ready',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Language Picker
// ═══════════════════════════════════════════════════════════════════════════════

class _LanguagePicker extends StatelessWidget {
  final List<LessonModel> lessons;
  final ValueChanged<String> onSelectLanguage;

  const _LanguagePicker({
    required this.lessons,
    required this.onSelectLanguage,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lessonCounts = <String, int>{};
    for (final l in lessons) {
      lessonCounts[l.languageId] = (lessonCounts[l.languageId] ?? 0) + 1;
    }
    final languages = SupportedLanguages.all
        .where((l) => lessonCounts.containsKey(l['id']))
        .toList();

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── Hero banner ───────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0EA5A4), Color(0xFF2563EB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.record_voice_over_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose your voice class',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Pick a language and the teacher will read '
                          'every lesson in order. Your progress is saved '
                          'per language.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Language grid ─────────────────────────────────────────────────
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: languages.isEmpty
              ? const SliverFillRemaining(
                  child: Center(child: Text('No lessons available yet.')),
                )
              : SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 240,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.35,
                  ),
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final lang = languages[index];
                    final id = lang['id']!;
                    final count = lessonCounts[id] ?? 0;
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => onSelectLanguage(id),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lang['icon'] ?? '🎧',
                              style: const TextStyle(fontSize: 30),
                            ),
                            const Spacer(),
                            Text(
                              lang['name'] ?? id,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$count ${count == 1 ? 'lesson' : 'lessons'}',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Empty state
// ═══════════════════════════════════════════════════════════════════════════════

class _EmptyClassroom extends StatelessWidget {
  const _EmptyClassroom();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.menu_book_rounded, size: 52, color: Colors.grey),
          SizedBox(height: 12),
          Text(
            'No lessons available yet.',
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
