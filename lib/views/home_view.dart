import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'dart:math' as math;

import '../models/lesson_model.dart';
import '../state/app_state.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/language_chip.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Coach quips – shown in the frustrated-coach bubble (cycled randomly)
// ─────────────────────────────────────────────────────────────────────────────
const List<String> _coachQuips = [
  'Easy. Pick one lesson.',
  'Slow down, champ!',
  'One step at a time!',
  'Focus mode: ON 🎯',
  'Speed-scrolling won\'t help!',
  'You missed something good!',
  'Hey! Eyes on the lesson!',
];

// ─────────────────────────────────────────────────────────────────────────────
// Motivational pop-ups shown after the user pauses scrolling
// ─────────────────────────────────────────────────────────────────────────────
const List<String> _cheerMessages = [
  '🔥 You\'re on a roll!',
  '⚡ Keep the momentum!',
  '🚀 Code warrior energy!',
  '💪 Look at you go!',
  '🎯 Stay locked in!',
];

class HomeView extends StatefulWidget {
  final void Function(String lessonId) onOpenLesson;
  final VoidCallback onSearch;
  final VoidCallback onVoiceClassroom;

  const HomeView({
    super.key,
    required this.onOpenLesson,
    required this.onSearch,
    required this.onVoiceClassroom,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with TickerProviderStateMixin {
  Timer? _coachTimer;
  Timer? _cheerTimer;
  double? _lastScrollPixels;
  DateTime? _lastScrollAt;
  bool _coachFrustrated = false;
  String _currentQuip = _coachQuips[0];
  bool _showCheer = false;
  String _currentCheer = _cheerMessages[0];
  int _quipIndex = 0;
  bool _particlesBurst = false;

  // ── Cheer entrance animation ──────────────────────────────────────────────
  late AnimationController _cheerController;
  late Animation<Offset> _cheerSlide;

  final _random = math.Random();

  @override
  void initState() {
    super.initState();
    _cheerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _cheerSlide = Tween<Offset>(begin: const Offset(1.4, 0), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _cheerController, curve: Curves.elasticOut),
        );

    // Trigger the XP particle burst shortly after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _particlesBurst = true);
    });
  }

  @override
  void dispose() {
    _coachTimer?.cancel();
    _cheerTimer?.cancel();
    _cheerController.dispose();
    super.dispose();
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification) return false;

    final now = DateTime.now();
    final pixels = notification.metrics.pixels;
    final previousPixels = _lastScrollPixels;
    final previousAt = _lastScrollAt;
    _lastScrollPixels = pixels;
    _lastScrollAt = now;

    if (previousPixels == null || previousAt == null) return false;
    final elapsedMs = now.difference(previousAt).inMilliseconds.clamp(1, 9999);
    final speed = (pixels - previousPixels).abs() / elapsedMs;

    if (speed > 2.4) {
      _showFrustratedCoach();
    }

    // After scroll slows, maybe show a cheer
    _scheduleCheerIfIdle();
    return false;
  }

  void _showFrustratedCoach() {
    _quipIndex = (_quipIndex + 1) % _coachQuips.length;
    if (!_coachFrustrated && mounted) {
      setState(() {
        _coachFrustrated = true;
        _currentQuip = _coachQuips[_quipIndex];
      });
    } else if (mounted) {
      setState(() => _currentQuip = _coachQuips[_quipIndex]);
    }
    _coachTimer?.cancel();
    _coachTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _coachFrustrated = false);
    });
  }

  void _scheduleCheerIfIdle() {
    _cheerTimer?.cancel();
    _cheerTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || _coachFrustrated) return;
      // Only show cheer occasionally (1-in-4 chance after idle)
      if (_random.nextInt(4) != 0) return;
      final idx = _random.nextInt(_cheerMessages.length);
      setState(() {
        _currentCheer = _cheerMessages[idx];
        _showCheer = true;
      });
      _cheerController.forward(from: 0);
      Timer(const Duration(milliseconds: 2200), () {
        if (mounted) setState(() => _showCheer = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    final allLessons = state.filteredLessons;
    final lastLesson = state.lastLearnedLesson;
    final scheme = Theme.of(context).colorScheme;

    final progress = state.courseProgress.clamp(0.0, 1.0);
    final completedLessons = allLessons
        .where((l) => state.isLessonCompleted(l.lessonId))
        .length;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: RefreshIndicator(
        onRefresh: () async {
          await state.refreshLessonsFromFirebase();
        },
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // ── Main scrollable content ──────────────────────────────────
              NotificationListener<ScrollNotification>(
                onNotification: _handleScroll,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                        child: _HeaderBar(
                          userName: user?.name ?? 'Learner',
                          points: user?.totalPoints ?? 0,
                          streakDays: user?.streakDays ?? 0,
                          onThemeTap: state.toggleTheme,
                          onSearchTap: widget.onSearch,
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _HeroPanel(
                          languageName: _langName(state.selectedLanguage),
                          progress: progress,
                          points: user?.totalPoints ?? 0,
                          streakDays: user?.streakDays ?? 0,
                          completedLessons: completedLessons,
                          totalLessons: allLessons.length,
                          onVoiceClassroom: widget.onVoiceClassroom,
                          burstParticles: _particlesBurst,
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: _QuestStrip(
                          completedLessons: completedLessons,
                          totalLessons: allLessons.length,
                          nextLessonTitle: lastLesson?.title,
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(child: SizedBox(height: 24)),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Choose language',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              '${SupportedLanguages.all.length} tracks',
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(child: SizedBox(height: 12)),

                    // ── Language chips with staggered entrance ─────────────
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 52,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          scrollDirection: Axis.horizontal,
                          itemCount: SupportedLanguages.all.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final lang = SupportedLanguages.all[index];
                            return _StaggeredChip(
                              delay: Duration(milliseconds: 60 * index),
                              child: LanguageChip(
                                language: lang,
                                selected: lang['id'] == state.selectedLanguage,
                                onTap: () => state.selectLanguage(lang['id']!),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(child: SizedBox(height: 24)),

                    if (allLessons.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _LearningArcadePanel(
                            languageName: _langName(state.selectedLanguage),
                            completedLessons: completedLessons,
                            totalLessons: allLessons.length,
                            continueLesson: lastLesson ?? allLessons.first,
                            surpriseLesson:
                                allLessons[(completedLessons + 2) %
                                    allLessons.length],
                            progress: progress,
                            onContinue: () => widget.onOpenLesson(
                              (lastLesson ?? allLessons.first).lessonId,
                            ),
                            onSurprise: () => widget.onOpenLesson(
                              allLessons[(completedLessons + 2) %
                                      allLessons.length]
                                  .lessonId,
                            ),
                            onVoiceClassroom: widget.onVoiceClassroom,
                          ),
                        ),
                      )
                    else
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: _EmptyStateCard(
                            languageName: _langName(state.selectedLanguage),
                          ),
                        ),
                      ),

                    const SliverToBoxAdapter(child: SizedBox(height: 92)),
                  ],
                ),
              ),

              // ── Frustrated coach ─────────────────────────────────────────
              Positioned(
                right: 18,
                bottom: 96,
                child: _FrustratedCoach(
                  visible: _coachFrustrated,
                  message: _currentQuip,
                ),
              ),

              // ── Cheer banner (slides in from right) ──────────────────────
              if (_showCheer)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 96,
                  child: SlideTransition(
                    position: _cheerSlide,
                    child: _CheerBanner(message: _currentCheer),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _langName(String id) {
    return SupportedLanguages.all.firstWhere(
      (l) => l['id'] == id,
      orElse: () => {'name': id},
    )['name']!;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Cheer Banner
// ═══════════════════════════════════════════════════════════════════════════════

class _CheerBanner extends StatelessWidget {
  final String message;
  const _CheerBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withValues(alpha: 0.92),
            const Color(0xFF172033).withValues(alpha: 0.92),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Staggered chip entrance wrapper
// ═══════════════════════════════════════════════════════════════════════════════

class _StaggeredChip extends StatefulWidget {
  final Duration delay;
  final Widget child;
  const _StaggeredChip({required this.delay, required this.child});

  @override
  State<_StaggeredChip> createState() => _StaggeredChipState();
}

class _StaggeredChipState extends State<_StaggeredChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Header Bar (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _HeaderBar extends StatelessWidget {
  final String userName;
  final int points;
  final int streakDays;
  final VoidCallback onThemeTap;
  final VoidCallback onSearchTap;

  const _HeaderBar({
    required this.userName,
    required this.points,
    required this.streakDays,
    required this.onThemeTap,
    required this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                AppTheme.primary.withValues(alpha: 0.95),
                AppTheme.primary.withValues(alpha: 0.55),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.22),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: const Icon(Icons.code_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, $userName',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                "Let's level up your coding skills today.",
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          style: IconButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHighest.withValues(
              alpha: 0.65,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.search_rounded),
          onPressed: onSearchTap,
          tooltip: 'Search lessons',
        ),
        IconButton.filledTonal(
          style: IconButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHighest.withValues(
              alpha: 0.65,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.brightness_6_rounded),
          onPressed: onThemeTap,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Hero Panel
// ═══════════════════════════════════════════════════════════════════════════════

class _HeroPanel extends StatelessWidget {
  final String languageName;
  final double progress;
  final int points;
  final int streakDays;
  final int completedLessons;
  final int totalLessons;
  final VoidCallback onVoiceClassroom;
  final bool burstParticles;

  const _HeroPanel({
    required this.languageName,
    required this.progress,
    required this.points,
    required this.streakDays,
    required this.completedLessons,
    required this.totalLessons,
    required this.onVoiceClassroom,
    required this.burstParticles,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).clamp(0, 100).toStringAsFixed(0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primary,
                  AppTheme.primary.withValues(alpha: 0.84),
                  const Color(0xFF172033),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.24),
                  blurRadius: 32,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Streak badge with fire animation
                    _AnimatedStreakBadge(streakDays: streakDays),
                    const SizedBox(width: 10),
                    _MiniBadge(
                      icon: Icons.emoji_events_rounded,
                      label: '$points XP',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Typing headline
                const _TypingHeadline(text: 'Win today\'s coding quest'),
                const SizedBox(height: 8),
                Text(
                  '$percent% complete in $languageName',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: _AnimatedProgressBar(progress: progress),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Metric(value: '$completedLessons', label: 'done'),
                    const SizedBox(width: 18),
                    _Metric(value: '$totalLessons', label: 'lessons'),
                    const SizedBox(width: 18),
                    _Metric(
                      value: '${(progress * 100).round()}%',
                      label: 'progress',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Voice classroom button with pulse ring
                _PulsingVoiceButton(onTap: onVoiceClassroom),
              ],
            ),
          ),
          const Positioned(
            right: -22,
            top: -22,
            child: _GlowOrb(size: 120, opacity: 0.20),
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: _DancingCodeBuddy(progress: progress),
          ),
          // XP particle burst on load
          if (burstParticles)
            Positioned.fill(
              child: IgnorePointer(
                child: _XpParticleBurst(active: burstParticles),
              ),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Typing headline
// ═══════════════════════════════════════════════════════════════════════════════

class _TypingHeadline extends StatefulWidget {
  final String text;
  const _TypingHeadline({required this.text});

  @override
  State<_TypingHeadline> createState() => _TypingHeadlineState();
}

class _TypingHeadlineState extends State<_TypingHeadline> {
  String _displayed = '';
  Timer? _timer;
  int _index = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), _type);
  }

  void _type() {
    _timer = Timer.periodic(const Duration(milliseconds: 38), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_index >= widget.text.length) {
        t.cancel();
        setState(() => _done = true);
        return;
      }
      setState(() {
        _displayed = widget.text.substring(0, _index + 1);
        _index++;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: _displayed,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              height: 1.05,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          // Blinking cursor until done
          if (!_done) const WidgetSpan(child: _BlinkingCursor()),
        ],
      ),
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Opacity(
        opacity: _c.value,
        child: const Text(
          '|',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w300,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Animated progress bar (fills up on first render)
// ═══════════════════════════════════════════════════════════════════════════════

class _AnimatedProgressBar extends StatefulWidget {
  final double progress;
  const _AnimatedProgressBar({required this.progress});

  @override
  State<_AnimatedProgressBar> createState() => _AnimatedProgressBarState();
}

class _AnimatedProgressBarState extends State<_AnimatedProgressBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _anim = Tween<double>(
      begin: 0,
      end: widget.progress,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => LinearProgressIndicator(
        value: _anim.value,
        minHeight: 11,
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        valueColor: const AlwaysStoppedAnimation(Colors.white),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Animated streak badge with fire shimmer
// ═══════════════════════════════════════════════════════════════════════════════

class _AnimatedStreakBadge extends StatefulWidget {
  final int streakDays;
  const _AnimatedStreakBadge({required this.streakDays});

  @override
  State<_AnimatedStreakBadge> createState() => _AnimatedStreakBadgeState();
}

class _AnimatedStreakBadgeState extends State<_AnimatedStreakBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.streakDays > 0) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final flicker = widget.streakDays > 0 ? 0.85 + _c.value * 0.15 : 1.0;
        return Opacity(opacity: flicker, child: child);
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _MiniBadge(
            icon: Icons.local_fire_department_rounded,
            label: '${widget.streakDays} day streak',
          ),
          if (widget.streakDays > 0)
            Positioned(
              top: -6,
              right: -4,
              child: _TinyFireParticle(controller: _c),
            ),
        ],
      ),
    );
  }
}

class _TinyFireParticle extends StatelessWidget {
  final AnimationController controller;
  const _TinyFireParticle({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        final rise = controller.value * 8;
        final fade = (1.0 - controller.value).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -rise),
          child: Opacity(
            opacity: fade,
            child: const Text('🔥', style: TextStyle(fontSize: 11)),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Pulsing voice classroom button
// ═══════════════════════════════════════════════════════════════════════════════

class _PulsingVoiceButton extends StatefulWidget {
  final VoidCallback onTap;
  const _PulsingVoiceButton({required this.onTap});

  @override
  State<_PulsingVoiceButton> createState() => _PulsingVoiceButtonState();
}

class _PulsingVoiceButtonState extends State<_PulsingVoiceButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final glow = _c.value * 0.28;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: glow),
                blurRadius: 18,
                spreadRadius: 2,
              ),
            ],
          ),
          child: child,
        );
      },
      child: FilledButton.icon(
        onPressed: widget.onTap,
        icon: const Icon(Icons.record_voice_over_rounded),
        label: const Text('Voice Classroom'),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// XP particle burst (floats upward on load)
// ═══════════════════════════════════════════════════════════════════════════════

class _XpParticleBurst extends StatefulWidget {
  final bool active;
  const _XpParticleBurst({required this.active});

  @override
  State<_XpParticleBurst> createState() => _XpParticleBurstState();
}

class _XpParticleBurstState extends State<_XpParticleBurst>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  final _random = math.Random(42);
  late List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _particles = List.generate(12, (i) => _Particle(_random));
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        if (_c.value == 0 || _c.value >= 1) return const SizedBox.shrink();
        return Stack(
          children: _particles.map((p) {
            final t = ((_c.value - p.delay) / (1 - p.delay))
                .clamp(0, 1)
                .toDouble();
            final opacity = t < 0.5 ? t * 2 : (1 - t) * 2;
            final dy = -p.riseHeight * t;
            final dx = p.driftX * t;
            return Positioned(
              left: p.startX,
              bottom: p.startY,
              child: Transform.translate(
                offset: Offset(dx, dy),
                child: Opacity(
                  opacity: opacity.clamp(0, 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      p.label,
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: p.size,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _Particle {
  final double startX;
  final double startY;
  final double riseHeight;
  final double driftX;
  final double delay;
  final double size;
  final String label;

  static const _labels = ['+XP', '⚡', '🔥', '+10', '✨', '💡', '🎯', '+5'];

  _Particle(math.Random r)
    : startX = r.nextDouble() * 240,
      startY = 20 + r.nextDouble() * 80,
      riseHeight = 60 + r.nextDouble() * 80,
      driftX = (r.nextDouble() - 0.5) * 50,
      delay = r.nextDouble() * 0.45,
      size = 9 + r.nextDouble() * 4,
      label = _labels[r.nextInt(_labels.length)];
}

// ═══════════════════════════════════════════════════════════════════════════════
// Dancing code buddy — now with wink + emoji reactions
// ═══════════════════════════════════════════════════════════════════════════════

class _DancingCodeBuddy extends StatefulWidget {
  final double progress;
  const _DancingCodeBuddy({required this.progress});

  @override
  State<_DancingCodeBuddy> createState() => _DancingCodeBuddyState();
}

class _DancingCodeBuddyState extends State<_DancingCodeBuddy>
    with TickerProviderStateMixin {
  late AnimationController _bounceController;
  late AnimationController _reactionController;

  Timer? _reactionTimer;
  String _reaction = '';
  bool _showReaction = false;

  static const _reactions = ['😎', '🤓', '💪', '🎉', '⚡', '🚀', '🔥'];
  final _random = math.Random();

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _reactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _scheduleReaction();
  }

  void _scheduleReaction() {
    final delay = Duration(milliseconds: 3000 + _random.nextInt(4000));
    _reactionTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() {
        _reaction = _reactions[_random.nextInt(_reactions.length)];
        _showReaction = true;
      });
      _reactionController.forward(from: 0);
      Timer(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => _showReaction = false);
        _scheduleReaction();
      });
    });
  }

  @override
  void dispose() {
    _bounceController.dispose();
    _reactionController.dispose();
    _reactionTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bounceController,
      builder: (context, child) {
        final bounce = math.sin(_bounceController.value * math.pi) * 8;
        final tilt = math.sin(_bounceController.value * math.pi * 2) * 0.08;
        return Transform.translate(
          offset: Offset(0, -bounce),
          child: Transform.rotate(
            angle: tilt,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Opacity(
                  opacity: 0.24,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.smart_toy_rounded,
                        color: Colors.white,
                        size: 78,
                      ),
                      Positioned(
                        bottom: 4,
                        child: Text(
                          '${(widget.progress * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Reaction bubble
                if (_showReaction)
                  Positioned(
                    top: -28,
                    right: -8,
                    child: ScaleTransition(
                      scale: CurvedAnimation(
                        parent: _reactionController,
                        curve: Curves.elasticOut,
                      ),
                      child: Text(
                        _reaction,
                        style: const TextStyle(fontSize: 22),
                      ),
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
// Frustrated Coach (updated with rotating quips + shake)
// ═══════════════════════════════════════════════════════════════════════════════

class _FrustratedCoach extends StatefulWidget {
  final bool visible;
  final String message;
  const _FrustratedCoach({required this.visible, required this.message});

  @override
  State<_FrustratedCoach> createState() => _FrustratedCoachState();
}

class _FrustratedCoachState extends State<_FrustratedCoach>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void didUpdateWidget(covariant _FrustratedCoach oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: widget.visible ? 1 : 0,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final shake = math.sin(_controller.value * math.pi * 2) * 5;
            return Transform.translate(offset: Offset(shake, 0), child: child);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppTheme.secondary.withValues(alpha: 0.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sentiment_very_dissatisfied_rounded,
                  color: AppTheme.secondary,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.message,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Empty state card (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _EmptyStateCard extends StatelessWidget {
  final String languageName;
  const _EmptyStateCard({required this.languageName});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primary.withValues(alpha: 0.95),
                    AppTheme.primary.withValues(alpha: 0.55),
                  ],
                ),
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No lessons yet',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your $languageName learning path will show here once content is added.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Quest Strip — bolt icon with energy shimmer
// ═══════════════════════════════════════════════════════════════════════════════

class _QuestStrip extends StatefulWidget {
  final int completedLessons;
  final int totalLessons;
  final String? nextLessonTitle;

  const _QuestStrip({
    required this.completedLessons,
    required this.totalLessons,
    required this.nextLessonTitle,
  });

  @override
  State<_QuestStrip> createState() => _QuestStripState();
}

class _QuestStripState extends State<_QuestStrip>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final remaining = (widget.totalLessons - widget.completedLessons).clamp(
      0,
      widget.totalLessons,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, child) {
              return Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.secondary.withValues(
                    alpha: 0.10 + _c.value * 0.10,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.secondary.withValues(
                        alpha: _c.value * 0.22,
                      ),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: child,
              );
            },
            child: const Icon(
              Icons.bolt_rounded,
              color: AppTheme.secondary,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daily quest',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  remaining == 0
                      ? 'Track cleared. Review a lesson to stay sharp.'
                      : widget.nextLessonTitle == null
                      ? 'Complete one lesson to start your streak.'
                      : 'Finish "${widget.nextLessonTitle}" and bank the XP.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$remaining left',
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Learning Arcade — playful action panel instead of a lesson list
// ═══════════════════════════════════════════════════════════════════════════════

class _LearningArcadePanel extends StatefulWidget {
  final String languageName;
  final int completedLessons;
  final int totalLessons;
  final LessonModel continueLesson;
  final LessonModel surpriseLesson;
  final double progress;
  final VoidCallback onContinue;
  final VoidCallback onSurprise;
  final VoidCallback onVoiceClassroom;

  const _LearningArcadePanel({
    required this.languageName,
    required this.completedLessons,
    required this.totalLessons,
    required this.continueLesson,
    required this.surpriseLesson,
    required this.progress,
    required this.onContinue,
    required this.onSurprise,
    required this.onVoiceClassroom,
  });

  @override
  State<_LearningArcadePanel> createState() => _LearningArcadePanelState();
}

class _LearningArcadePanelState extends State<_LearningArcadePanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (widget.progress * 100).round().clamp(0, 100);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(
                      0,
                      -3 * math.sin(_controller.value * math.pi),
                    ),
                    child: child,
                  );
                },
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF14B8A6), Color(0xFFF59E0B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.secondary.withValues(alpha: 0.20),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.sports_esports_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Learning arcade',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.languageName} • ${widget.completedLessons}/${widget.totalLessons} cleared',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: widget.progress.clamp(0, 1),
                      strokeWidth: 6,
                      backgroundColor: scheme.outlineVariant.withValues(
                        alpha: 0.18,
                      ),
                    ),
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ArcadeAction(
            icon: Icons.play_circle_fill_rounded,
            title: 'Continue run',
            subtitle: widget.continueLesson.title,
            color: AppTheme.primary,
            onTap: widget.onContinue,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ArcadeMiniAction(
                  icon: Icons.casino_rounded,
                  title: 'Surprise',
                  subtitle: '${widget.surpriseLesson.durationMinutes} min',
                  color: AppTheme.secondary,
                  onTap: widget.onSurprise,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ArcadeMiniAction(
                  icon: Icons.record_voice_over_rounded,
                  title: 'Listen',
                  subtitle: 'Voice class',
                  color: const Color(0xFF14B8A6),
                  onTap: widget.onVoiceClassroom,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArcadeAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ArcadeAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_rounded, color: color),
          ],
        ),
      ),
    );
  }
}

class _ArcadeMiniAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ArcadeMiniAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 112),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 18),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
// Path lesson tile — with sparkle burst on completed
// ═══════════════════════════════════════════════════════════════════════════════

class _PathLessonTile extends StatefulWidget {
  final LessonModel lesson;
  final int index;
  final bool completed;
  final bool current;
  final VoidCallback onTap;

  const _PathLessonTile({
    required this.lesson,
    required this.index,
    required this.completed,
    required this.current,
    required this.onTap,
  });

  @override
  State<_PathLessonTile> createState() => _PathLessonTileState();
}

class _PathLessonTileState extends State<_PathLessonTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _sparkleController;
  bool _sparkled = false;

  @override
  void initState() {
    super.initState();
    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.completed && !_sparkled) {
      Future.delayed(Duration(milliseconds: 200 + widget.index * 120), () {
        if (mounted) {
          _sparkleController.forward();
          _sparkled = true;
        }
      });
    }
  }

  @override
  void dispose() {
    _sparkleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.completed
        ? AppTheme.success
        : widget.current
        ? AppTheme.secondary
        : AppTheme.primary;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: widget.current
                  ? accent.withValues(alpha: 0.10)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: widget.current
                    ? accent.withValues(alpha: 0.42)
                    : scheme.outlineVariant.withValues(alpha: 0.18),
              ),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(
                        widget.completed
                            ? Icons.check_rounded
                            : widget.current
                            ? Icons.play_arrow_rounded
                            : Icons.flag_rounded,
                        color: accent,
                      ),
                    ),
                    if (widget.current)
                      const Positioned(
                        right: -10,
                        top: -10,
                        child: _TinyPulseDot(),
                      ),
                  ],
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.lesson.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.completed
                            ? 'Cleared'
                            : widget.current
                            ? 'Your next move'
                            : 'Stage ${widget.index + 1} • ${widget.lesson.durationMinutes} min',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '+${widget.lesson.points}',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          // Sparkle particles for completed tiles
          if (widget.completed)
            Positioned.fill(
              child: IgnorePointer(
                child: _SparkleBurst(controller: _sparkleController),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Sparkle burst overlay ─────────────────────────────────────────────────────

class _SparkleBurst extends StatelessWidget {
  final AnimationController controller;
  const _SparkleBurst({required this.controller});

  static const _sparks = ['✨', '⭐', '💫', '✨', '⭐'];
  static const _positions = [
    Offset(0.1, 0.2),
    Offset(0.85, 0.1),
    Offset(0.5, 0.8),
    Offset(0.75, 0.7),
    Offset(0.2, 0.75),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        final t = controller.value;
        if (t == 0 || t >= 1) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: List.generate(_sparks.length, (i) {
                final pos = _positions[i];
                final delay = i * 0.12;
                final localT = ((t - delay) / (1 - delay))
                    .clamp(0, 1)
                    .toDouble();
                final opacity = localT < 0.4
                    ? localT / 0.4
                    : (1 - localT) / 0.6;
                final rise = localT * 22;
                return Positioned(
                  left: pos.dx * constraints.maxWidth,
                  top: pos.dy * constraints.maxHeight - rise,
                  child: Opacity(
                    opacity: opacity.clamp(0, 1),
                    child: Text(
                      _sparks[i],
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                );
              }),
            );
          },
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Tiny pulse dot (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _TinyPulseDot extends StatefulWidget {
  const _TinyPulseDot();

  @override
  State<_TinyPulseDot> createState() => _TinyPulseDotState();
}

class _TinyPulseDotState extends State<_TinyPulseDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween<double>(
        begin: 0.82,
        end: 1.12,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: AppTheme.secondary,
          shape: BoxShape.circle,
          border: Border.all(color: Theme.of(context).colorScheme.surface),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Mini badge (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _MiniBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MiniBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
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
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Metric (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  const _Metric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Glow orb (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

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

// ═══════════════════════════════════════════════════════════════════════════════
// Lesson single card (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _LessonSingleCard extends StatefulWidget {
  final LessonModel lesson;
  final bool completed;
  final VoidCallback onTap;

  const _LessonSingleCard({
    required this.lesson,
    required this.completed,
    required this.onTap,
  });

  @override
  State<_LessonSingleCard> createState() => _LessonSingleCardState();
}

class _LessonSingleCardState extends State<_LessonSingleCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: _LessonSingleCardContent(
          lesson: widget.lesson,
          completed: widget.completed,
          onTap: widget.onTap,
        ),
      ),
    );
  }
}

class _LessonSingleCardContent extends StatelessWidget {
  final LessonModel lesson;
  final bool completed;
  final VoidCallback onTap;

  const _LessonSingleCardContent({
    required this.lesson,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.34),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: completed
                    ? Colors.green.withValues(alpha: 0.24)
                    : scheme.outlineVariant.withValues(alpha: 0.28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary.withValues(alpha: 0.95),
                        AppTheme.primary.withValues(alpha: 0.62),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(
                    completed
                        ? Icons.check_circle_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              lesson.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (!completed)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.secondary.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Next',
                                style: TextStyle(
                                  color: AppTheme.secondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lesson.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${lesson.points} XP',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${lesson.durationMinutes} min',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: scheme.onSurfaceVariant,
                            size: 20,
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
        if (!completed)
          const Positioned(right: 18, top: -18, child: _PointingGuide()),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Pointing guide (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _PointingGuide extends StatefulWidget {
  const _PointingGuide();

  @override
  State<_PointingGuide> createState() => _PointingGuideState();
}

class _PointingGuideState extends State<_PointingGuide>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final dx = math.sin(_controller.value * math.pi) * 8;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppTheme.secondary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: AppTheme.secondary.withValues(alpha: 0.30),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.touch_app_rounded, color: Colors.white, size: 16),
            SizedBox(width: 5),
            Text(
              'Start here',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
