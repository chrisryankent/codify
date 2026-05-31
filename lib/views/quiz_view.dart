import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/lesson_model.dart';
import '../models/quiz_model.dart';
import '../services/voice_coach_service.dart';
import '../state/app_state.dart';
import '../utils/theme.dart';
import 'lesson_view.dart';

class QuizView extends StatefulWidget {
  final QuizModel quiz;
  final VoidCallback? onFinished;

  const QuizView({super.key, required this.quiz, this.onFinished});

  @override
  State<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends State<QuizView>
    with SingleTickerProviderStateMixin {
  String? _selected;
  bool? _correct;
  bool _submitting = false;
  bool _feedbackSpeaking = false;
  int _wrongAttempts = 0; // Track wrong answers
  bool _showAnswer = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        VoiceCoachService().speakQuiz(
          question: widget.quiz.question,
          options: widget.quiz.options.map((option) => option.text).toList(),
        ),
      );
    });
  }

  @override
  void dispose() {
    unawaited(VoiceCoachService().stop());
    super.dispose();
  }

  void _submit() {
    if (_selected == null || _submitting) return;

    setState(() => _submitting = true);

    // Call async submit method
    context.read<AppState>().submitQuizAnswer(widget.quiz, _selected!).then((
      correct,
    ) {
      setState(() {
        _correct = correct;
        _submitting = false;
        _feedbackSpeaking = true;
        _showAnswer = false;

        // Track wrong attempts
        if (!correct) {
          _wrongAttempts++;
        }
      });
      unawaited(
        correct
            ? VoiceCoachService().speakCorrect()
            : VoiceCoachService().speakIncorrect(
                finalAttempt: _wrongAttempts >= 2,
              ),
      );
      Future.delayed(const Duration(milliseconds: 1300), () {
        if (mounted) {
          setState(() => _feedbackSpeaking = false);
        }
      });
    });
  }

  void _handleContinue(BuildContext context) {
    final state = context.read<AppState>();

    // If answer was wrong and less than 2 attempts, reset for retry
    if (!_correct!) {
      if (_wrongAttempts < 2) {
        // Reset for retry
        setState(() {
          _selected = null;
          _correct = null;
          _feedbackSpeaking = false;
          _showAnswer = false;
        });

        // Show snackbar notification
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Wrong answer. Try again! (${2 - _wrongAttempts} attempt${2 - _wrongAttempts == 1 ? '' : 's'} left)',
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      } else {
        // 2 wrong attempts - take to lesson
        _navigateToLesson(context, state);
        return;
      }
    }

    // If answer was correct, try to load next lesson's quiz
    final currentLesson = state.lessons.firstWhere(
      (l) => l.lessonId == widget.quiz.lessonId,
      orElse: () => const LessonModel(
        lessonId: '',
        title: '',
        description: '',
        languageId: '',
        contentMarkdown: '',
        order: 0,
      ),
    );

    final nextLesson = state.getNextLesson(widget.quiz.lessonId);

    if (nextLesson != null) {
      final nextQuiz = state.quizzesForLesson(nextLesson.lessonId).firstOrNull;
      if (nextQuiz != null) {
        // Navigate to next quiz
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) =>
                QuizView(quiz: nextQuiz, onFinished: widget.onFinished),
          ),
        );
        return;
      }
    }

    // If no more quizzes, check for language completion
    _checkLanguageCompletion(state, currentLesson.languageId);

    // Close and call onFinished
    Navigator.of(context).maybePop();
    widget.onFinished?.call();
  }

  void _navigateToLesson(BuildContext context, AppState state) {
    final currentLesson = state.lessons.firstWhere(
      (l) => l.lessonId == widget.quiz.lessonId,
      orElse: () => const LessonModel(
        lessonId: '',
        title: '',
        description: '',
        languageId: '',
        contentMarkdown: '',
        order: 0,
      ),
    );

    if (currentLesson.lessonId.isNotEmpty) {
      // Show message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Study the lesson and come back to try again!'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );

      // Navigate to lesson view
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => LessonView(
            lessonId: currentLesson.lessonId,
            onCompleted: widget.onFinished,
          ),
        ),
      );
    }
  }

  void _checkLanguageCompletion(AppState state, String languageId) {
    // Get all lessons for this language
    final languageLessons =
        state.lessons.where((l) => l.languageId == languageId).toList()
          ..sort((a, b) => a.order.compareTo(b.order));

    // Get all quizzes for these lessons
    final languageQuizzes = <String>{
      for (final lesson in languageLessons)
        ...state.quizzesForLesson(lesson.lessonId).map((q) => q.quizId),
    };

    // Get completed quiz counts
    final currentUser = state.currentUser;
    if (currentUser != null && languageQuizzes.isNotEmpty) {
      // Check if all quizzes for this language are completed (by checking if all lessons are done)
      final allLessonsCompleted = languageLessons.every(
        (lesson) => state.isLessonCompleted(lesson.lessonId),
      );

      if (allLessonsCompleted) {
        // Create language completion achievement
        state.awardLanguageCompletion(languageId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final quiz = widget.quiz;
    final scheme = Theme.of(context).colorScheme;
    final answered = _correct != null;
    final canSubmit = _selected != null && !answered && !_submitting;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              scheme.surface,
              scheme.surface.withValues(alpha: 0.96),
              AppTheme.primary.withValues(alpha: 0.05),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _QuizHeader(
                onBack: () => Navigator.of(context).maybePop(),
                title: 'Quick Quiz',
                subtitle: 'Check your understanding in seconds',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: _QuizProgressHeader(
                  selected: _selected != null,
                  answered: answered,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _QuestionCard(question: quiz.question),
                      const SizedBox(height: 16),
                      ...quiz.options.map((opt) {
                        final isSelected = _selected == opt.id;
                        final isCorrectOption = opt.id == quiz.correctOptionId;
                        final revealCorrect =
                            answered && (_correct == true || _showAnswer);

                        Color borderColor = scheme.outlineVariant.withValues(
                          alpha: 0.24,
                        );
                        Color backgroundColor = scheme.surfaceContainerHighest
                            .withValues(alpha: 0.34);
                        Color accent = scheme.onSurface;

                        if (isSelected && !answered) {
                          borderColor = AppTheme.primary.withValues(alpha: 0.6);
                          backgroundColor = AppTheme.primary.withValues(
                            alpha: 0.10,
                          );
                          accent = AppTheme.primary;
                        }

                        if (answered) {
                          if (revealCorrect && isCorrectOption) {
                            borderColor = AppTheme.success.withValues(
                              alpha: 0.8,
                            );
                            backgroundColor = AppTheme.success.withValues(
                              alpha: 0.12,
                            );
                            accent = AppTheme.success;
                          } else if (isSelected) {
                            borderColor = AppTheme.error.withValues(alpha: 0.8);
                            backgroundColor = AppTheme.error.withValues(
                              alpha: 0.12,
                            );
                            accent = AppTheme.error;
                          }
                        }

                        return _OptionCard(
                          text: opt.text,
                          selected: isSelected,
                          answered: answered,
                          accent: accent,
                          borderColor: borderColor,
                          backgroundColor: backgroundColor,
                          isCorrect: revealCorrect && isCorrectOption,
                          isSelectedWrong:
                              answered && isSelected && !isCorrectOption,
                          onTap: answered
                              ? null
                              : () {
                                  setState(() {
                                    _selected = opt.id;
                                  });
                                },
                        );
                      }),
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: answered
                            ? _FeedbackCard(
                                correct: _correct!,
                                explanation: _correct! || _showAnswer
                                    ? quiz.explanation
                                    : '',
                                answerHidden: !_correct! && !_showAnswer,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (answered && _correct == false && !_showAnswer) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final answer = widget.quiz.options.firstWhere(
                              (option) =>
                                  option.id == widget.quiz.correctOptionId,
                              orElse: () => const QuizOption(
                                id: '',
                                text: 'the highlighted answer',
                              ),
                            );
                            setState(() => _showAnswer = true);
                            unawaited(
                              VoiceCoachService().speak(
                                'The answer is ${answer.text}. ${widget.quiz.explanation}',
                              ),
                            );
                          },
                          icon: const Icon(Icons.visibility_rounded),
                          label: const Text('Show answer'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: answered
                                ? (_feedbackSpeaking
                                      ? null
                                      : () => _handleContinue(context))
                                : canSubmit
                                ? _submit
                                : null,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              backgroundColor: answered
                                  ? (_correct!
                                        ? AppTheme.success
                                        : AppTheme.primary)
                                  : AppTheme.primary,
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: _submitting
                                  ? const SizedBox(
                                      key: ValueKey('loading'),
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      key: ValueKey(
                                        answered ? 'continue' : 'submit',
                                      ),
                                      answered
                                          ? (_correct!
                                                ? (_feedbackSpeaking
                                                      ? 'Nice!'
                                                      : 'Next quiz')
                                                : (_wrongAttempts < 2
                                                      ? (_feedbackSpeaking
                                                            ? 'Listen'
                                                            : 'Try again')
                                                      : (_feedbackSpeaking
                                                            ? 'Listen'
                                                            : 'Study lesson')))
                                          : 'Submit answer',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 56,
                          width: 56,
                          child: OutlinedButton(
                            onPressed: answered
                                ? null
                                : () {
                                    setState(() => _selected = null);
                                  },
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              side: BorderSide(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.26,
                                ),
                              ),
                            ),
                            child: const Icon(Icons.restart_alt_rounded),
                          ),
                        ),
                      ],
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
}

class _QuizHeader extends StatelessWidget {
  final VoidCallback onBack;
  final String title;
  final String subtitle;

  const _QuizHeader({
    required this.onBack,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            colors: [
              AppTheme.primary,
              AppTheme.primary.withValues(alpha: 0.80),
              const Color(0xFF172033),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.20),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick Quiz',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Test your understanding in seconds',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
              ),
              child: const Text(
                '1 min',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizProgressHeader extends StatelessWidget {
  final bool selected;
  final bool answered;

  const _QuizProgressHeader({required this.selected, required this.answered});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          const _StepChip(
            icon: Icons.visibility_rounded,
            label: 'Read',
            active: true,
            done: true,
          ),
          const SizedBox(width: 10),
          _StepChip(
            icon: Icons.touch_app_rounded,
            label: 'Choose',
            active: selected,
            done: selected,
          ),
          const SizedBox(width: 10),
          _StepChip(
            icon: Icons.done_all_rounded,
            label: 'Review',
            active: answered,
            done: answered,
          ),
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final String question;

  const _QuestionCard({required this.question});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.quiz_rounded,
                  color: AppTheme.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Question',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            question,
            style: const TextStyle(
              fontSize: 18,
              height: 1.45,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String text;
  final bool selected;
  final bool answered;
  final Color accent;
  final Color borderColor;
  final Color backgroundColor;
  final bool isCorrect;
  final bool isSelectedWrong;
  final VoidCallback? onTap;

  const _OptionCard({
    required this.text,
    required this.selected,
    required this.answered,
    required this.accent,
    required this.borderColor,
    required this.backgroundColor,
    required this.isCorrect,
    required this.isSelectedWrong,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: borderColor,
              width: selected && !answered ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: answered
                      ? (isCorrect
                            ? AppTheme.success.withValues(alpha: 0.15)
                            : isSelectedWrong
                            ? AppTheme.error.withValues(alpha: 0.15)
                            : scheme.surface)
                      : (selected
                            ? AppTheme.primary.withValues(alpha: 0.14)
                            : scheme.surface),
                  border: Border.all(
                    color: answered
                        ? (isCorrect
                              ? AppTheme.success
                              : isSelectedWrong
                              ? AppTheme.error
                              : scheme.outlineVariant.withValues(alpha: 0.35))
                        : (selected
                              ? AppTheme.primary
                              : scheme.outlineVariant.withValues(alpha: 0.35)),
                  ),
                ),
                child: Icon(
                  answered
                      ? (isCorrect
                            ? Icons.check_rounded
                            : isSelectedWrong
                            ? Icons.close_rounded
                            : Icons.circle_outlined)
                      : (selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded),
                  size: 16,
                  color: answered
                      ? (isCorrect
                            ? AppTheme.success
                            : isSelectedWrong
                            ? AppTheme.error
                            : scheme.onSurfaceVariant)
                      : (selected ? AppTheme.primary : scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  final bool correct;
  final String explanation;
  final bool answerHidden;

  const _FeedbackCard({
    required this.correct,
    required this.explanation,
    this.answerHidden = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = correct ? AppTheme.success : AppTheme.error;

    return Container(
      key: ValueKey(correct),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              correct ? Icons.check_circle_rounded : Icons.error_rounded,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  correct
                      ? 'Correct answer'
                      : answerHidden
                      ? 'Not quite'
                      : 'Answer shown',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  answerHidden
                      ? 'Try again before checking the answer.'
                      : explanation.isEmpty
                      ? 'Great attempt.'
                      : explanation,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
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

class _StepChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool done;

  const _StepChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final bg = done
        ? AppTheme.primary.withValues(alpha: 0.12)
        : active
        ? scheme.surface
        : scheme.surfaceContainerHighest.withValues(alpha: 0.35);

    final fg = done || active ? AppTheme.primary : scheme.onSurfaceVariant;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: done
                ? AppTheme.primary.withValues(alpha: 0.22)
                : scheme.outlineVariant.withValues(alpha: 0.18),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
