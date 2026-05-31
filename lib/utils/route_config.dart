import 'package:flutter/material.dart';
import '../views/home_view.dart';
import '../views/lesson_view.dart';
import '../views/profile_view.dart';
import '../views/edit_profile_view.dart';
import '../views/settings_view.dart';
import '../views/achievements_view.dart';
import '../views/analytics_view.dart';
import '../views/lesson_search_view.dart';
import 'page_transitions.dart';

/// Route names for named navigation
class RouteNames {
  static const String home = '/home';
  static const String lesson = '/lesson';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String settings = '/settings';
  static const String achievements = '/achievements';
  static const String analytics = '/analytics';
  static const String search = '/search';
}

/// Route configuration and generation
class RouteConfig {
  /// Generate routes with animations
  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case RouteNames.home:
        return PageTransitionBuilder.fadeSlideTransition(
          page: Builder(
            builder: (context) => HomeView(
              onOpenLesson: settings.arguments as void Function(String),
              onSearch: () => navigateToSearch(context),
              onVoiceClassroom: () {},
            ),
          ),
        );

      case RouteNames.lesson:
        final args = settings.arguments as Map<String, dynamic>;
        return PageTransitionBuilder.fadeSlideTransition(
          page: LessonView(
            lessonId: args['lessonId'] as String,
            onCompleted: args['onCompleted'] as VoidCallback?,
          ),
        );

      case RouteNames.profile:
        return PageTransitionBuilder.fadeSlideTransition(
          page: const ProfileView(),
        );

      case RouteNames.editProfile:
        return PageTransitionBuilder.slideFromRightTransition(
          page: Builder(
            builder: (context) =>
                EditProfileView(onCompleted: () => Navigator.pop(context)),
          ),
        );

      case RouteNames.settings:
        return PageTransitionBuilder.slideFromRightTransition(
          page: Builder(
            builder: (context) =>
                SettingsView(onBack: () => Navigator.pop(context)),
          ),
        );

      case RouteNames.achievements:
        return PageTransitionBuilder.slideFromRightTransition(
          page: Builder(
            builder: (context) =>
                AchievementsView(onBack: () => Navigator.pop(context)),
          ),
        );

      case RouteNames.analytics:
        return PageTransitionBuilder.slideFromRightTransition(
          page: Builder(
            builder: (context) =>
                AnalyticsView(onBack: () => Navigator.pop(context)),
          ),
        );

      case RouteNames.search:
        return PageTransitionBuilder.fadeSlideTransition(
          page: Builder(
            builder: (context) => LessonSearchView(
              onSelectLesson: (lessonId) => Navigator.pop(context, lessonId),
              onBack: () => Navigator.pop(context),
            ),
          ),
        );

      default:
        return PageTransitionBuilder.fadeTransition(
          page: Scaffold(
            appBar: AppBar(title: const Text('Not Found')),
            body: const Center(child: Text('Route not found')),
          ),
        );
    }
  }

  /// Navigate to lesson with animation
  static void navigateToLesson(
    BuildContext context,
    String lessonId, {
    VoidCallback? onCompleted,
  }) {
    Navigator.push<void>(
      context,
      PageTransitionBuilder.fadeSlideTransition(
        page: LessonView(lessonId: lessonId, onCompleted: onCompleted),
      ),
    );
  }

  /// Navigate to profile sub-views
  static void navigateToEditProfile(BuildContext context) {
    final navigator = Navigator.of(context);

    navigator.push<void>(
      PageTransitionBuilder.slideFromRightTransition(
        page: EditProfileView(onCompleted: navigator.pop),
      ),
    );
  }

  static void navigateToSettings(BuildContext context) {
    final navigator = Navigator.of(context);

    navigator.push<void>(
      PageTransitionBuilder.slideFromRightTransition(
        page: SettingsView(onBack: navigator.pop),
      ),
    );
  }

  static void navigateToAchievements(BuildContext context) {
    final navigator = Navigator.of(context);

    navigator.push<void>(
      PageTransitionBuilder.slideFromRightTransition(
        page: AchievementsView(onBack: navigator.pop),
      ),
    );
  }

  static Future<String?> navigateToSearch(BuildContext context) {
    final navigator = Navigator.of(context);

    return navigator.push<String?>(
      PageTransitionBuilder.fadeSlideTransition(
        page: LessonSearchView(
          onSelectLesson: (lessonId) => navigator.pop(lessonId),
          onBack: navigator.pop,
        ),
      ),
    );
  }

  static void navigateToAnalytics(BuildContext context) {
    final navigator = Navigator.of(context);

    navigator.push<void>(
      PageTransitionBuilder.slideFromRightTransition(
        page: AnalyticsView(onBack: navigator.pop),
      ),
    );
  }
}
