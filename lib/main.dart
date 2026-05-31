import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'state/app_state.dart';
import 'utils/constants.dart';
import 'utils/theme.dart';
import 'utils/bottom_navbar.dart';
import 'utils/page_transitions.dart';
import 'utils/animation_constants.dart';
import 'utils/route_config.dart';
import 'views/login_view.dart';
import 'views/home_view.dart';
import 'views/lesson_view.dart';
import 'views/profile_view.dart';
import 'views/achievements_view.dart';
import 'views/analytics_view.dart';
import 'views/quiz_section_view.dart';
import 'views/voice_classroom_view.dart';
import 'widgets/animated_nav.dart';
import 'widgets/achievement_celebration_modal.dart';
import 'services/notification_service.dart';
import 'services/background_task_service_stub.dart'
    if (dart.library.io) 'services/background_task_service.dart';

// Global app state instance for async initialization
late AppState _appState;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupIssue;

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    startupIssue = _describeStartupIssue(e);
    debugPrint('Firebase initialization failed: $e');
  }

  _appState = AppState();
  try {
    await NotificationService().initialize();
    await initializeBackgroundTasks();
    await _appState.initialize(startupIssue: startupIssue);
  } catch (e) {
    debugPrint('AppState initialization failed: $e');
  }

  runApp(
    ChangeNotifierProvider(create: (_) => _appState, child: const CodifyApp()),
  );
}

class CodifyApp extends StatelessWidget {
  const CodifyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AppState>().isDarkMode;
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      onGenerateRoute: RouteConfig.generateRoute,
      home: const _RootNavigator(),
    );
  }
}

class _RootNavigator extends StatefulWidget {
  const _RootNavigator();

  @override
  State<_RootNavigator> createState() => _RootNavigatorState();
}

class _RootNavigatorState extends State<_RootNavigator> {
  int _tab = 0;
  bool _showingAchievementCelebration = false;
  bool _lessonReminderShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForAchievementCelebration();
      _checkForLessonReminder();
    });
  }

  void _checkForLessonReminder() {
    if (_lessonReminderShown) return;
    final state = context.read<AppState>();
    if (!state.lessonRemindersEnabled || state.filteredLessons.isEmpty) return;

    _lessonReminderShown = true;
    unawaited(NotificationService().showPracticeReminder());
  }

  void _checkForAchievementCelebration() {
    final state = context.read<AppState>();
    if (!_showingAchievementCelebration &&
        state.nextUncelebratedAchievement != null) {
      final achievement = state.nextUncelebratedAchievement!;
      _showingAchievementCelebration = true;

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AchievementCelebrationModal(
          achievement: achievement,
          onDismiss: () {
            _showingAchievementCelebration = false;
            state.markAchievementCelebrated(achievement.achvId);
            // Check for next achievement in queue
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                _checkForAchievementCelebration();
              }
            });
          },
          onViewAll: () {
            _showingAchievementCelebration = false;
            state.markAchievementCelebrated(achievement.achvId);
            // Navigate to achievements view
            Navigator.of(context).push(
              PageTransitionBuilder.slideFromRightTransition(
                page: AchievementsView(
                  onBack: () {
                    Navigator.pop(context);
                  },
                ),
                duration: AnimationDurations.medium,
              ),
            );
          },
        ),
      );
    }
  }

  void _openLesson(String lessonId) {
    Navigator.push<void>(
      context,
      PageTransitionBuilder.fadeSlideTransition(
        page: LessonView(
          lessonId: lessonId,
          onCompleted: () {
            Navigator.pop(context);
            // Check for achievements after returning from lesson
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                _checkForAchievementCelebration();
              }
            });
          },
        ),
        duration: AnimationDurations.medium,
      ),
    );
  }

  Future<void> _searchLessons() async {
    final lessonId = await RouteConfig.navigateToSearch(context);
    if (lessonId != null) {
      _openLesson(lessonId);
    }
  }

  void _openVoiceClassroom() {
    Navigator.of(context).push<void>(
      PageTransitionBuilder.slideFromRightTransition(
        page: VoiceClassroomView(onBack: () => Navigator.pop(context)),
        duration: AnimationDurations.medium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.hasBlockingStartupIssue) {
      return _StartupIssueView(message: state.startupIssue!);
    }

    if (!state.isLoggedIn) {
      return LoginView(onLoginSuccess: () => setState(() {}));
    }

    // Check for new achievements when AppState updates
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForAchievementCelebration();
      _checkForLessonReminder();
    });

    return AppBottomNavScaffold(
      currentIndex: _tab,
      onChanged: (i) => setState(() => _tab = i),
      items: const [
        BottomNavItem(
          icon: Icons.home_outlined,
          activeIcon: Icons.home,
          label: 'Learn',
        ),
        BottomNavItem(
          icon: Icons.quiz_outlined,
          activeIcon: Icons.quiz,
          label: 'Quiz',
        ),
        BottomNavItem(
          icon: Icons.insights_outlined,
          activeIcon: Icons.insights,
          label: 'Progress',
        ),
        BottomNavItem(
          icon: Icons.emoji_events_outlined,
          activeIcon: Icons.emoji_events,
          label: 'Awards',
        ),
        BottomNavItem(
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          label: 'Profile',
        ),
      ],
      body: SmoothPageSwitcher(
        duration: AnimationDurations.medium,
        child: IndexedStack(
          index: _tab,
          children: [
            HomeView(
              onOpenLesson: _openLesson,
              onSearch: _searchLessons,
              onVoiceClassroom: _openVoiceClassroom,
            ),
            const QuizSectionView(),
            AnalyticsView(onBack: () => setState(() => _tab = 0)),
            AchievementsView(onBack: () => setState(() => _tab = 0)),
            const ProfileView(),
          ],
        ),
      ),
    );
  }
}

String _describeStartupIssue(Object error) {
  if (error is UnsupportedError) {
    if (defaultTargetPlatform == TargetPlatform.linux) {
      return 'This Linux build does not include Firebase plugins. Run the app on Android, iOS, web, Windows, or macOS for sign-in and sync.';
    }

    return 'Firebase is not configured for ${defaultTargetPlatform.name}. Check your FlutterFire platform setup.';
  }

  return 'Firebase failed to initialize. Check your Firebase configuration and try again.';
}

class _StartupIssueView extends StatelessWidget {
  final String message;

  const _StartupIssueView({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 40,
                      color: scheme.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Cloud services unavailable',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(message, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 16),
                    Text(
                      'If you already have a cached signed-in session on this device, relaunch after restoring Firebase support to continue safely.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
