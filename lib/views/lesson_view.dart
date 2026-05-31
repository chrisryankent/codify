import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';

import '../models/lesson_model.dart';
import '../models/submission_model.dart';
import '../services/notification_service.dart';
import '../services/voice_coach_service.dart';
import '../state/app_state.dart';
import '../utils/lesson_timer_utils.dart';
import '../utils/theme.dart';
import '../widgets/lesson_completion_dialog.dart';
import '../widgets/simple_code_editor.dart';
import '../widgets/scroll_indicator.dart';
import 'quiz_view.dart';

class LessonView extends StatefulWidget {
  final String lessonId;
  final VoidCallback? onCompleted;

  const LessonView({super.key, required this.lessonId, this.onCompleted});

  @override
  State<LessonView> createState() => _LessonViewState();
}

class _LessonViewState extends State<LessonView> with WidgetsBindingObserver {
  late TextEditingController _codeCtrl;
  bool _showQuiz = false;
  Timer? _timer;
  int _secondsElapsed = 0;
  bool _completionDialogShown = false;
  bool _resumeReminderShown = false;
  bool _readingLesson = false;
  LessonModel? _cachedLesson;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lesson = _getLesson();
    _cachedLesson = lesson;
    _codeCtrl = TextEditingController(text: lesson?.starterCode ?? '');
    if (lesson != null) {
      final state = context.read<AppState>();

      // If lesson already completed, don't start timer
      if (state.isLessonCompleted(widget.lessonId)) {
        return;
      }

      _secondsElapsed = state
          .getLessonTimerElapsed(widget.lessonId)
          .clamp(0, lesson.durationMinutes * 60);
      _maybeNotifyResumeReminder(state, lesson);
      if (!state.isLessonCompleted(widget.lessonId)) {
        _startTimer(lesson.durationMinutes, reset: false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _saveTimerIfNeeded();
      _timer?.cancel();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      final lesson = _cachedLesson;
      if (lesson == null) return;

      try {
        final appState = context.read<AppState>();
        if (appState.isLessonCompleted(widget.lessonId)) {
          appState.clearLessonTimerProgress(widget.lessonId);
          return;
        }

        if (mounted) {
          setState(() {
            _secondsElapsed = appState
                .getLessonTimerElapsed(widget.lessonId)
                .clamp(0, lesson.durationMinutes * 60);
          });
        }

        _maybeNotifyResumeReminder(appState, lesson);
        _startTimer(lesson.durationMinutes, reset: false);
      } catch (_) {
        // Safely ignore if context is not available
      }
    }
  }

  void _startTimer(int durationMinutes, {bool reset = true}) {
    _timer?.cancel();
    if (reset) {
      _secondsElapsed = 0;
      try {
        context.read<AppState>().clearLessonTimerProgress(widget.lessonId);
      } catch (_) {}
    }
    _completionDialogShown = false;

    try {
      final state = context.read<AppState>();
      if (state.isLessonCompleted(widget.lessonId)) return;

      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final totalSeconds = durationMinutes * 60;
        if (_secondsElapsed < totalSeconds) {
          setState(() {
            _secondsElapsed += 1;
          });
          state.saveLessonTimerProgress(widget.lessonId, _secondsElapsed);
        }

        // Mark lesson complete and show dialog when timer hits 0
        if (_secondsElapsed >= totalSeconds && !_completionDialogShown) {
          _completionDialogShown = true;
          timer.cancel();

          // Mark lesson as completed immediately
          try {
            state.completeLessonByTimer(widget.lessonId, _cachedLesson?.points ?? 0);
            state.clearLessonTimerProgress(widget.lessonId);
          } catch (_) {}

          _showCompletionDialog();
        }
      });
    } catch (_) {
      // Safely ignore if context is not available
    }
  }

  void _maybeNotifyResumeReminder(AppState state, LessonModel lesson) {
    if (_resumeReminderShown) return;
    if (!state.shouldRemindToResumeLesson(widget.lessonId)) return;
    _resumeReminderShown = true;
    unawaited(NotificationService().showLessonResumeReminder(lesson.title));
  }

  void _saveTimerIfNeeded() {
    final lesson = _cachedLesson;
    if (lesson == null) return;
    try {
      final state = context.read<AppState>();
      if (state.isLessonCompleted(widget.lessonId)) {
        state.clearLessonTimerProgress(widget.lessonId);
        return;
      }
      final totalSeconds = lesson.durationMinutes * 60;
      if (_secondsElapsed > 0 && _secondsElapsed < totalSeconds) {
        state.saveLessonTimerProgress(widget.lessonId, _secondsElapsed);
        state.scheduleLessonResumeReminder(lesson);
      }
    } catch (_) {
      // Safely ignore if context is not available (during dispose)
    }
  }

  void _pauseTimerForExit() {
    _saveTimerIfNeeded();
    _timer?.cancel();
  }

  void _showCompletionDialog() {
    if (!mounted) return;

    final lesson = _cachedLesson;
    if (lesson == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LessonCompletionDialog(
        lessonTitle: lesson.title,
        pointsEarned: lesson.points,
        onRepeat: () {
          Navigator.pop(context);
          _codeCtrl.text = lesson.starterCode;
          _startTimer(lesson.durationMinutes);
        },
        onNextLesson: () {
          Navigator.pop(context);
          _pauseTimerForExit();
          try {
            final state = context.read<AppState>();
            final nextLesson = state.getNextLesson(widget.lessonId);
            if (nextLesson != null) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => LessonView(
                    lessonId: nextLesson.lessonId,
                    onCompleted: widget.onCompleted,
                  ),
                ),
              );
            }
          } catch (_) {}
        },
        onTakeQuiz: () {
          Navigator.pop(context);
          _pauseTimerForExit();
          setState(() => _showQuiz = true);
        },
      ),
    );
  }

  void _toggleLessonVoice(LessonModel lesson) {
    if (_readingLesson) {
      unawaited(VoiceCoachService().stop());
      setState(() => _readingLesson = false);
      return;
    }

    setState(() => _readingLesson = true);
    unawaited(
      VoiceCoachService().speakLesson(
        title: lesson.title,
        markdown: lesson.contentMarkdown,
      ),
    );
  }

  @override
  void dispose() {
    _saveTimerIfNeeded();
    unawaited(VoiceCoachService().stop());
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  LessonModel? _getLesson() {
    final state = context.read<AppState>();
    try {
      return state.lessons.firstWhere((l) => l.lessonId == widget.lessonId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lesson = state.lessons.firstWhere(
      (l) => l.lessonId == widget.lessonId,
      orElse: () => const LessonModel(
        lessonId: '',
        title: 'Not found',
        description: '',
        languageId: '',
        contentMarkdown: '',
        order: 0,
      ),
    );

    final quizzes = state.quizzesForLesson(widget.lessonId);
    final isCompleted = state.isLessonCompleted(widget.lessonId);
    final hasQuiz = quizzes.isNotEmpty;
    final previousLesson = state.getPreviousLesson(widget.lessonId);
    final nextLesson = state.getNextLesson(widget.lessonId);

    if (_showQuiz && hasQuiz) {
      return QuizView(
        quiz: quizzes.first,
        onFinished: () {
          if (!mounted) return;
          context.read<AppState>().clearLessonTimerProgress(widget.lessonId);
          widget.onCompleted?.call();
        },
      );
    }

    final progress = state.courseProgress.clamp(0.0, 1.0);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.surface,
              Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Header
              _LessonHeader(
                title: lesson.title,
                description: lesson.description.isEmpty
                    ? 'Learn by reading, coding, and checking your progress.'
                    : lesson.description,
                progress: progress,
                completed: isCompleted,
                secondsElapsed: _secondsElapsed,
                durationMinutes: lesson.durationMinutes,
                onBack: () {
                  _pauseTimerForExit();
                  Navigator.of(context).maybePop();
                },
              ),
              // Learn content - takes full space
              Expanded(
                child: _LearnTab(contentMarkdown: lesson.contentMarkdown),
              ),
              // Bottom action buttons
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _showCodeEditorModal(context, state, lesson);
                        },
                        icon: const Icon(Icons.code_rounded),
                        label: const Text('Code'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _toggleLessonVoice(lesson),
                        icon: Icon(
                          _readingLesson
                              ? Icons.stop_rounded
                              : Icons.volume_up_rounded,
                        ),
                        label: Text(_readingLesson ? 'Stop' : 'Listen'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    if (hasQuiz) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            _pauseTimerForExit();
                            setState(() => _showQuiz = true);
                          },
                          icon: const Icon(Icons.quiz_rounded),
                          label: const Text('Quiz'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Navigation buttons
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Row(
                  children: [
                    if (previousLesson != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _pauseTimerForExit();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (context) => LessonView(
                                  lessonId: previousLesson.lessonId,
                                  onCompleted: widget.onCompleted,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Previous'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                    if (previousLesson != null && nextLesson != null)
                      const SizedBox(width: 12),
                    if (nextLesson != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            _pauseTimerForExit();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (context) => LessonView(
                                  lessonId: nextLesson.lessonId,
                                  onCompleted: widget.onCompleted,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Next'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCodeEditorModal(
    BuildContext context,
    AppState state,
    LessonModel lesson,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.code_rounded),
                    const SizedBox(width: 12),
                    const Text(
                      'Practice Code',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _CodeTab(
                  codeCtrl: _codeCtrl,
                  lessonId: widget.lessonId,
                  submission: state.lastSubmission,
                  isRunning: state.isRunning,
                  onRun: () => state.runCode(
                    lessonId: widget.lessonId,
                    code: _codeCtrl.text,
                  ),
                  onClear: state.clearOutput,
                  onReset: lesson.starterCode.isEmpty
                      ? null
                      : () {
                          _codeCtrl.text = lesson.starterCode;
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonHeader extends StatelessWidget {
  final String title;
  final String description;
  final double progress;
  final bool completed;
  final int secondsElapsed;
  final int durationMinutes;
  final VoidCallback onBack;

  const _LessonHeader({
    required this.title,
    required this.description,
    required this.progress,
    required this.completed,
    required this.secondsElapsed,
    required this.durationMinutes,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).round();
    final remainingSeconds = getRemainingSeconds(
      secondsElapsed,
      durationMinutes,
    );
    final timerColor = getDurationColor(
      remainingSeconds,
      durationMinutes * 60,
      context,
    );
    final timerDisplay =
        '${formatDuration(remainingSeconds)} / ${formatDuration(durationMinutes * 60)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primary,
                    AppTheme.primary.withValues(alpha: 0.78),
                    const Color(0xFF172033),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: Colors.white,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          if (!completed) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: timerColor.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: timerColor.withValues(alpha: 0.5),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.timer_rounded,
                                    color: timerColor,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    timerDisplay,
                                    style: TextStyle(
                                      color: timerColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          _HeaderPill(
                            icon: completed
                                ? Icons.check_circle_rounded
                                : Icons.auto_awesome_rounded,
                            label: completed ? 'Completed' : '$percent%',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 13.5,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              right: -24,
              top: -20,
              child: _GlowOrb(size: 120, opacity: 0.16),
            ),
          ],
        ),
      ),
    );
  }
}

class _LearnTab extends StatefulWidget {
  final String contentMarkdown;

  const _LearnTab({required this.contentMarkdown});

  @override
  State<_LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<_LearnTab> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ScrollIndicator(
      scrollController: _scrollController,
      child: ListView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lesson content',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Read, understand, then switch to the code tab to practice.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.2),
              ),
            ),
            child: MarkdownBody(
              data: widget.contentMarkdown,
              selectable: true,
              styleSheet: MarkdownStyleSheet(
                h1: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: scheme.onSurface,
                  letterSpacing: -0.6,
                ),
                h2: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                  letterSpacing: -0.4,
                ),
                h3: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
                p: TextStyle(
                  fontSize: 14.5,
                  height: 1.7,
                  color: scheme.onSurface,
                ),
                listBullet: TextStyle(fontSize: 14.5, color: scheme.onSurface),
                code: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 13,
                  color: AppTheme.secondary,
                  backgroundColor: Color(0xFF2A2A3E),
                ),
                codeblockDecoration: BoxDecoration(
                  color: const Color(0xFF121826),
                  borderRadius: BorderRadius.circular(16),
                ),
                blockquoteDecoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: const Border(
                    left: BorderSide(color: AppTheme.primary, width: 4),
                  ),
                ),
                tableBorder: TableBorder.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeTab extends StatelessWidget {
  final TextEditingController codeCtrl;
  final String lessonId;
  final SubmissionModel? submission;
  final bool isRunning;
  final VoidCallback onRun;
  final VoidCallback onClear;
  final VoidCallback? onReset;

  const _CodeTab({
    required this.codeCtrl,
    required this.lessonId,
    required this.submission,
    required this.isRunning,
    required this.onRun,
    required this.onClear,
    required this.onReset,
  });

  LessonModel? _getLesson(BuildContext context) {
    final state = context.read<AppState>();
    try {
      return state.lessons.firstWhere((l) => l.lessonId == lessonId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isError = submission?.status == ExecutionStatus.error;
    final lesson = _getLesson(context);

    return SingleChildScrollView(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Practice workspace',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                _ToolButton(
                  icon: Icons.copy_rounded,
                  label: 'Copy',
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: codeCtrl.text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copied')),
                      );
                    }
                  },
                ),
                const SizedBox(width: 8),
                _ToolButton(
                  icon: Icons.refresh_rounded,
                  label: 'Reset',
                  onTap: onReset,
                ),
                const SizedBox(width: 8),
                _ToolButton(
                  icon: Icons.clear_rounded,
                  label: 'Clear',
                  onTap: onClear,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.terminal_rounded,
                          size: 18,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'main.dart',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'JetBrains Mono',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 360,
                    child: SimpleCodeEditor(
                      controller: codeCtrl,
                      languageId: lesson?.languageId,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: submission == null
                  ? _IdleOutputCard()
                  : _OutputCard(submission: submission!, isError: isError),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isRunning ? null : onRun,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: isRunning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(isRunning ? 'Running…' : 'Run code'),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 56,
                  width: 56,
                  child: OutlinedButton(
                    onPressed: onClear,
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      side: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.28),
                      ),
                    ),
                    child: const Icon(Icons.cleaning_services_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OutputCard extends StatelessWidget {
  final SubmissionModel submission;
  final bool isError;

  const _OutputCard({required this.submission, required this.isError});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = submission.errorMessage?.isNotEmpty == true
        ? submission.errorMessage!
        : submission.output;

    return Container(
      key: ValueKey(submission.durationMs.toString() + submission.status.name),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isError
            ? AppTheme.error.withValues(alpha: 0.10)
            : AppTheme.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isError
              ? AppTheme.error.withValues(alpha: 0.35)
              : AppTheme.success.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isError ? Icons.error_rounded : Icons.check_circle_rounded,
                color: isError ? AppTheme.error : AppTheme.success,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                isError ? 'Run failed' : 'Run successful',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isError ? AppTheme.error : AppTheme.success,
                ),
              ),
              const Spacer(),
              Text(
                '${submission.durationMs} ms',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: SelectableText(
                text.isEmpty ? 'No output' : text,
                style: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdleOutputCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.terminal_rounded,
            color: scheme.onSurfaceVariant,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Run your code to see output here.',
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        foregroundColor: enabled
            ? Theme.of(context).colorScheme.onSurface
            : Theme.of(context).disabledColor,
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeaderPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final double opacity;

  const _GlowOrb({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Colors.white.withValues(alpha: opacity),
            Colors.white.withValues(alpha: 0.01),
          ],
        ),
      ),
    );
  }
}
