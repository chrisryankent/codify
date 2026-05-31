import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';

import '../models/achievement_model.dart';
import '../models/lesson_model.dart';
import '../models/queued_operation_model.dart';
import '../models/quiz_model.dart';
import '../models/submission_model.dart';
import '../models/user_model.dart';
import '../services/code_execution_service.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart';
import '../services/offline_queue_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

class AppState extends ChangeNotifier {
  StorageService? _storageService;
  FirebaseService? _firebaseService;
  OfflineQueueService? _queueService;
  StreamSubscription<firebase_auth.User?>? _authSubscription;
  StreamSubscription<List<LessonModel>>? _lessonsSubscription;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  String? _startupIssue;
  String? get startupIssue => _startupIssue;
  bool get hasBlockingStartupIssue => _startupIssue != null && !isLoggedIn;

  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get canChangePassword =>
      _firebaseService?.currentUserCanChangePassword ?? false;
  bool get usesGoogleOnlySignIn =>
      _firebaseService?.currentUserUsesGoogleOnly ?? false;

  @visibleForTesting
  void setCurrentUserForTesting(UserModel user) {
    _currentUser = user;
  }

  bool _firebaseReady = false;
  bool get firebaseReady => _firebaseReady;

  bool _isOnline = false;
  bool get isOnline => _isOnline;

  int _pendingOperations = 0;
  int get pendingOperations => _pendingOperations;

  final List<LessonModel> _lessons = [];
  final List<QuizModel> _quizzes = [];
  final List<AchievementModel> _achievements = [];

  List<LessonModel> get lessons => List.unmodifiable(_lessons);
  List<QuizModel> get quizzes => List.unmodifiable(_quizzes);
  List<AchievementModel> get achievements => List.unmodifiable(_achievements);

  String _selectedLanguage = 'python';
  String get selectedLanguage => _selectedLanguage;

  List<LessonModel> get filteredLessons =>
      _lessons
          .where((lesson) => lesson.languageId == _selectedLanguage)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

  SubmissionModel? _lastSubmission;
  SubmissionModel? get lastSubmission => _lastSubmission;
  bool get isRunning => _lastSubmission?.status == ExecutionStatus.running;

  final CodeExecutionService _execService = CodeExecutionService();

  bool _isDarkMode = true;
  bool get isDarkMode => _isDarkMode;

  double _fontSize = 14.0; // Small: 12, Medium: 14, Large: 16
  double get fontSize => _fontSize;

  int _codeExecutionTimeout = 30; // seconds
  int get codeExecutionTimeout => _codeExecutionTimeout;

  bool _lessonRemindersEnabled = true;
  bool get lessonRemindersEnabled => _lessonRemindersEnabled;

  bool _contentAlertsEnabled = true;
  bool get contentAlertsEnabled => _contentAlertsEnabled;

  final List<String> _contentNotifications = [];
  List<String> get contentNotifications =>
      List.unmodifiable(_contentNotifications);

  final Set<String> _celebratedAchievementIds = {};
  final List<String> _uncelebratedAchievements = [];

  AchievementModel? get nextUncelebratedAchievement {
    if (_uncelebratedAchievements.isEmpty) return null;
    try {
      return _achievements.firstWhere(
        (achievement) => achievement.achvId == _uncelebratedAchievements.first,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> initialize({String? startupIssue}) async {
    try {
      _startupIssue = startupIssue;
      _storageService = StorageService();
      await _storageService!.init();

      _isDarkMode = _storageService!.isDarkMode();
      _selectedLanguage = _storageService!.getSelectedLanguage() ?? 'python';
      _fontSize = _storageService!.getFontSize();
      _codeExecutionTimeout = _storageService!.getCodeExecutionTimeout();
      _lessonRemindersEnabled = _storageService!.areLessonRemindersEnabled();
      _contentAlertsEnabled = _storageService!.areContentAlertsEnabled();
      _pendingOperations = await _storageService!.getQueueSize();

      _loadBundledContent();

      _firebaseReady = Firebase.apps.isNotEmpty;
      _isOnline = _firebaseReady;

      if (_firebaseReady) {
        _firebaseService = FirebaseService();

        _queueService = OfflineQueueService(
          storageService: _storageService!,
          firebaseService: _firebaseService!,
        );
        _queueService!.onConnectivityChanged = (isOnline) {
          _isOnline = isOnline;
          notifyListeners();
        };
        _queueService!.onQueueSizeChanged = (size) {
          _pendingOperations = size;
          notifyListeners();
        };

        await _queueService!.initialize();

        // Load remote content in background to avoid blocking UI
        unawaited(_loadRemoteContentInBackground());
        _startupIssue = null;

        await _loadAuthenticatedUser(_firebaseService!.getCurrentUser());
        _listenForAuthChanges();
      } else {
        _startupIssue ??=
            'Cloud services are unavailable on this build. Use Android, iOS, web, Windows, or macOS for sign-in and sync.';
        await _storageService?.clearUser();
      }

      _syncSelectedLanguageWithContent();
      _isInitialized = true;
      notifyListeners();
    } catch (e, stackTrace) {
      _startupIssue ??= 'The app failed to initialize. Please restart it.';
      debugPrint('Initialization failed: $e\n$stackTrace');
      rethrow;
    }
  }

  Future<void> signIn(String email, String password) async {
    try {
      if (email.isEmpty || !email.contains('@')) {
        throw Exception('Invalid email address');
      }
      if (password.isEmpty) {
        throw Exception('Password cannot be empty');
      }

      final service = _requireFirebaseService();
      final credential = await service.signIn(email, password);
      final authUser = credential.user;
      if (authUser == null) {
        throw Exception('Firebase sign-in did not return user details');
      }

      _currentUser = await service.ensureUserProfile(authUser);

      await _persistCurrentUser();
      notifyListeners();
    } catch (e) {
      debugPrint('Sign in failed: $e');
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    final service = _requireFirebaseService();
    final credential = await service.signInWithGoogle();
    final authUser = credential.user;
    if (authUser == null) {
      throw Exception('Google sign-in did not return user details');
    }

    _currentUser = await service.ensureUserProfile(authUser);

    await _persistCurrentUser();
    notifyListeners();
  }

  Future<void> signUp(String name, String email, String password) async {
    try {
      if (name.trim().isEmpty) {
        throw Exception('Name cannot be empty');
      }
      if (email.isEmpty || !email.contains('@')) {
        throw Exception('Invalid email address');
      }
      if (password.length < 6) {
        throw Exception('Password must be at least 6 characters');
      }

      final service = _requireFirebaseService();
      final credential = await service.signUp(name.trim(), email, password);
      final authUser = credential.user;
      if (authUser == null) {
        throw Exception('Firebase sign-up did not return user details');
      }

      _currentUser = await service.ensureUserProfile(
        authUser,
        fallbackName: name.trim(),
      );

      await _persistCurrentUser();
      notifyListeners();
    } catch (e) {
      debugPrint('Sign up failed: $e');
      rethrow;
    }
  }

  Future<void> resetPassword(String email) async {
    if (email.isEmpty || !email.contains('@')) {
      throw Exception(
        'Please enter a valid email address to reset your password.',
      );
    }

    final service = _requireFirebaseService();
    await service.sendPasswordResetEmail(email.trim());
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (currentPassword.isEmpty) {
      throw Exception('Enter your current password.');
    }
    if (newPassword.length < 6) {
      throw Exception('New password must be at least 6 characters.');
    }
    if (newPassword == currentPassword) {
      throw Exception('New password must be different from current password.');
    }
    if (newPassword != confirmPassword) {
      throw Exception('New passwords do not match.');
    }

    final service = _requireFirebaseService();
    await service.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> signOut() async {
    try {
      if (_firebaseService != null) {
        try {
          await _firebaseService!.signOut();
        } catch (e) {
          debugPrint('Firebase sign-out error (continuing cleanup): $e');
        }
      }

      await _clearSessionState();

      notifyListeners();
    } catch (e) {
      debugPrint('Sign out failed: $e');
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String name,
    required String bio,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw Exception('No signed-in user found.');
    }

    final normalizedName = name.trim();
    final normalizedBio = bio.trim();

    if (normalizedName.isEmpty) {
      throw Exception('Name cannot be empty.');
    }
    if (normalizedBio.length > 500) {
      throw Exception('Bio cannot exceed 500 characters.');
    }

    final previousUser = user;
    _currentUser = user.copyWith(name: normalizedName, bio: normalizedBio);
    notifyListeners();

    try {
      if (_firebaseReady && _firebaseService != null) {
        await _firebaseService!.updateUserProfile(
          userId: user.userId,
          name: normalizedName,
          bio: normalizedBio,
          avatarUrl: user.avatarUrl,
        );
      }

      await _persistCurrentUser();
    } catch (e) {
      _currentUser = previousUser;
      notifyListeners();
      rethrow;
    }
  }

  void selectLanguage(String langId) {
    _selectedLanguage = langId;
    _storageService?.setSelectedLanguage(langId).ignore();
    notifyListeners();
  }

  Future<void> refreshLessonsFromFirebase() async {
    try {
      if (_firebaseService == null) {
        return;
      }

      final lessons = await _firebaseService!.fetchLessons();
      final quizzes = await _firebaseService!.fetchQuizzes();
      final achievements = await _firebaseService!.fetchAchievements();

      _mergeRemoteContent(
        lessons: lessons,
        quizzes: quizzes,
        achievements: achievements,
      );
      _startupIssue = null;
      _syncSelectedLanguageWithContent();
      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('Error refreshing remote content: $e\n$stackTrace');
    }
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    _storageService?.setDarkMode(_isDarkMode).ignore();
    notifyListeners();
  }

  void setFontSize(double size) {
    _fontSize = size;
    _storageService?.setFontSize(size).ignore();
    notifyListeners();
  }

  void setCodeExecutionTimeout(int seconds) {
    _codeExecutionTimeout = seconds;
    _storageService?.setCodeExecutionTimeout(seconds).ignore();
    notifyListeners();
  }

  void setLessonRemindersEnabled(bool enabled) {
    _lessonRemindersEnabled = enabled;
    _storageService?.setLessonRemindersEnabled(enabled).ignore();
    notifyListeners();
  }

  void setContentAlertsEnabled(bool enabled) {
    _contentAlertsEnabled = enabled;
    _storageService?.setContentAlertsEnabled(enabled).ignore();
    notifyListeners();
  }

  int getLessonTimerElapsed(String lessonId) {
    return _storageService?.getLessonTimerElapsed(lessonId) ?? 0;
  }

  DateTime? getLessonTimerUpdatedAt(String lessonId) {
    return _storageService?.getLessonTimerUpdatedAt(lessonId);
  }

  void saveLessonTimerProgress(String lessonId, int elapsedSeconds) {
    _storageService?.saveLessonTimerProgress(lessonId, elapsedSeconds).ignore();
  }

  void clearLessonTimerProgress(String lessonId) {
    _storageService?.clearLessonTimerProgress(lessonId).ignore();
    unawaited(NotificationService().cancelLessonReminder(lessonId));
  }

  void scheduleLessonResumeReminder(LessonModel lesson) {
    if (!_lessonRemindersEnabled || isLessonCompleted(lesson.lessonId)) return;
    unawaited(
      NotificationService().scheduleLessonReminder(
        lessonId: lesson.lessonId,
        lessonTitle: lesson.title,
        languageName: _languageName(lesson.languageId),
      ),
    );
  }

  bool shouldRemindToResumeLesson(
    String lessonId, {
    Duration threshold = const Duration(hours: 2),
  }) {
    if (!_lessonRemindersEnabled || isLessonCompleted(lessonId)) return false;
    final elapsed = getLessonTimerElapsed(lessonId);
    final updatedAt = getLessonTimerUpdatedAt(lessonId);
    if (elapsed <= 0 || updatedAt == null) return false;
    return DateTime.now().difference(updatedAt) >= threshold;
  }

  String? takeNextContentNotification() {
    if (_contentNotifications.isEmpty) return null;
    final notification = _contentNotifications.removeAt(0);
    notifyListeners();
    return notification;
  }

  bool isQuizCompleted(String quizId) =>
      _currentUser?.completedQuizIds.contains(quizId) ?? false;

  bool isLessonCompleted(String lessonId) {
    final user = _currentUser;
    if (user == null) return false;
    if (user.completedLessonIds.contains(lessonId)) return true;

    final lessonQuizzes = quizzesForLesson(lessonId);
    if (lessonQuizzes.isEmpty) return false;
    return lessonQuizzes.every(
      (quiz) => user.completedQuizIds.contains(quiz.quizId),
    );
  }

  /// ALL lessons are visible - no gating
  List<LessonModel> getAccessibleLessons() => filteredLessons;

  /// The next lesson the student should open for the selected language.
  /// If all lessons are complete, this returns the final lesson for review.
  LessonModel? get nextUnlockedLesson {
    final filtered = filteredLessons;
    if (filtered.isEmpty) return null;

    for (final lesson in filtered) {
      if (!isLessonCompleted(lesson.lessonId)) {
        return lesson;
      }
    }

    return filtered.last;
  }

  /// Get the next lesson after the given lessonId
  /// Next lesson always shows if it exists
  LessonModel? getNextLesson(String lessonId) {
    final filtered = filteredLessons;
    final currentIndex = filtered.indexWhere((l) => l.lessonId == lessonId);
    if (currentIndex == -1 || currentIndex >= filtered.length - 1) return null;
    return filtered[currentIndex + 1];
  }

  /// Get the previous lesson before the given lessonId
  LessonModel? getPreviousLesson(String lessonId) {
    final filtered = filteredLessons;
    final currentIndex = filtered.indexWhere((l) => l.lessonId == lessonId);
    if (currentIndex <= 0) return null;
    return filtered[currentIndex - 1];
  }

  /// Get the last learned lesson in the selected language
  /// Returns the highest-ordered completed lesson, or the first lesson if none completed
  LessonModel? get lastLearnedLesson {
    final filtered = filteredLessons;
    if (filtered.isEmpty) return null;

    // Find the highest-ordered completed lesson
    LessonModel? lastCompleted;
    for (final lesson in filtered) {
      if (isLessonCompleted(lesson.lessonId)) {
        lastCompleted = lesson;
      }
    }

    // If found a completed lesson, return it; otherwise return the first lesson
    return lastCompleted ?? filtered.first;
  }

  /// Remove completeLesson - lessons are completed via quiz passing only

  Future<bool> submitQuizAnswer(
    QuizModel quiz,
    String selectedOptionId, {
    double accuracy = 100.0, // Percentage: 0-100%
  }) async {
    if (_currentUser == null) return false;

    final correct = quiz.correctOptionId == selectedOptionId;
    final passed = correct && accuracy >= 85.0;
    final alreadyCompleted = isQuizCompleted(quiz.quizId);
    final pointsEarned = passed && !alreadyCompleted ? quiz.points : 0;

    final updatedCompletedQuizzes = passed && !alreadyCompleted
        ? [..._currentUser!.completedQuizIds, quiz.quizId]
        : _currentUser!.completedQuizIds;

    final lessonQuizzes = quizzesForLesson(quiz.lessonId);
    final lessonQuizIds = lessonQuizzes.map((q) => q.quizId).toSet();
    final lessonPassed =
        lessonQuizIds.isNotEmpty &&
        lessonQuizIds.every(
          (quizId) => updatedCompletedQuizzes.contains(quizId),
        );

    // Update user points and mark lesson complete if quiz passes
    final updatedCompletedLessons =
        lessonPassed && !isLessonCompleted(quiz.lessonId)
        ? [..._currentUser!.completedLessonIds, quiz.lessonId]
        : _currentUser!.completedLessonIds;

    final streakUpdate = passed
        ? _calculateStreakUpdate(_currentUser!, DateTime.now())
        : _StreakUpdate(
            streakDays: _currentUser!.streakDays,
            lastActiveDate: _currentUser!.lastActiveDate,
          );

    _currentUser = _currentUser!.copyWith(
      totalPoints: (_currentUser!.totalPoints + pointsEarned).clamp(0, 999999),
      completedLessonIds: updatedCompletedLessons,
      completedQuizIds: updatedCompletedQuizzes,
      streakDays: streakUpdate.streakDays,
      lastActiveDate: streakUpdate.lastActiveDate,
    );

    if (passed) {
      clearLessonTimerProgress(quiz.lessonId);
      _checkAchievements();
    }
    await _persistCurrentUser();
    notifyListeners();

    // Queue for cloud sync
    final queueService = _queueService;
    if (queueService != null) {
      final operation = QueuedOperation(
        id: 'quiz-${_currentUser!.userId}-${quiz.quizId}-${DateTime.now().millisecondsSinceEpoch}',
        operationType: OperationType.submitQuizAnswer,
        userId: _currentUser!.userId,
        lessonId: quiz.lessonId,
        payload: {
          'quizId': quiz.quizId,
          'lessonId': quiz.lessonId,
          'selectedOptionId': selectedOptionId,
          'correctOptionId': quiz.correctOptionId,
          'accuracy': accuracy,
          'passed': passed,
          'lessonCompleted': lessonPassed,
          'pointsEarned': pointsEarned,
          'earnedAchievementIds': _currentUser!.earnedAchievementIds,
          'streakDays': _currentUser!.streakDays,
          'lastActiveDate': _currentUser!.lastActiveDate?.toIso8601String(),
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
      await queueService.queueOperation(operation);
    }

    return correct;
  }

  /// Mark lesson as completed when timer finishes
  void completeLessonByTimer(String lessonId, int pointsEarned) {
    if (_currentUser == null) return;

    final updatedCompletedLessons = _currentUser!.completedLessonIds.contains(lessonId)
        ? _currentUser!.completedLessonIds
        : [..._currentUser!.completedLessonIds, lessonId];

    _currentUser = _currentUser!.copyWith(
      totalPoints: _currentUser!.totalPoints + pointsEarned,
      completedLessonIds: updatedCompletedLessons,
    );

    _checkAchievements();
    _persistCurrentUser().ignore();
    notifyListeners();
  }

  _StreakUpdate _calculateStreakUpdate(UserModel user, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final last = user.lastActiveDate;
    if (last == null) {
      return _StreakUpdate(streakDays: 1, lastActiveDate: today);
    }

    final lastDay = DateTime(last.year, last.month, last.day);
    final difference = today.difference(lastDay).inDays;
    if (difference <= 0) {
      return _StreakUpdate(
        streakDays: user.streakDays <= 0 ? 1 : user.streakDays,
        lastActiveDate: today,
      );
    }
    if (difference == 1) {
      return _StreakUpdate(
        streakDays: (user.streakDays + 1).clamp(1, 9999),
        lastActiveDate: today,
      );
    }
    return _StreakUpdate(streakDays: 1, lastActiveDate: today);
  }

  Future<void> runCode({required String lessonId, required String code}) async {
    _lastSubmission = SubmissionModel(
      subId: 'sub-${DateTime.now().millisecondsSinceEpoch}',
      userId: _currentUser?.userId ?? 'guest',
      lessonId: lessonId,
      languageId: _selectedLanguage,
      codeText: code,
      status: ExecutionStatus.running,
      timestamp: DateTime.now(),
    );
    notifyListeners();

    final result = await _execService.runCode(
      subId: _lastSubmission!.subId,
      userId: _currentUser?.userId ?? 'guest',
      lessonId: lessonId,
      languageId: _selectedLanguage,
      code: code,
      timeoutSeconds: _codeExecutionTimeout,
    );

    _lastSubmission = result;
    notifyListeners();
  }

  void clearOutput() {
    _lastSubmission = null;
    notifyListeners();
  }

  /// Course progress based on quizzes completed
  double get courseProgress {
    if (_currentUser == null) return 0;
    final languageLessons = filteredLessons;
    if (languageLessons.isEmpty) return 0;

    final languageLessonIds = languageLessons
        .map((lesson) => lesson.lessonId)
        .toSet();
    final languageQuizzes = _quizzes
        .where((quiz) => languageLessonIds.contains(quiz.lessonId))
        .toList();
    if (languageQuizzes.isEmpty) return 0;

    final completedCount = languageQuizzes
        .where((quiz) => isQuizCompleted(quiz.quizId))
        .length;
    return completedCount / languageQuizzes.length;
  }

  /// Get quizzes for a specific lesson
  List<QuizModel> quizzesForLesson(String lessonId) =>
      _quizzes.where((quiz) => quiz.lessonId == lessonId).toList();

  void markAchievementCelebrated(String achievementId) {
    _celebratedAchievementIds.add(achievementId);
    _uncelebratedAchievements.remove(achievementId);
    notifyListeners();
  }

  Future<void> _loadRemoteContent({bool notifyContentChanges = true}) async {
    final service = _firebaseService;
    if (service == null) {
      return;
    }

    final fetchedLessons = await service.fetchLessons();
    final fetchedQuizzes = await service.fetchQuizzes();
    final fetchedAchievements = await service.fetchAchievements();

    _mergeRemoteContent(
      lessons: fetchedLessons,
      quizzes: fetchedQuizzes,
      achievements: fetchedAchievements,
      notifyContentChanges: notifyContentChanges,
    );
    _syncSelectedLanguageWithContent();
  }

  Future<void> _loadRemoteContentInBackground() async {
    try {
      await _loadRemoteContent(notifyContentChanges: false);
      _listenForRemoteLessonChanges();
      notifyListeners(); // Single notification after all content is loaded
    } catch (e) {
      debugPrint('Background content loading failed: $e (non-blocking)');
    }
  }

  void _listenForRemoteLessonChanges() {
    final service = _firebaseService;
    if (service == null) return;

    _lessonsSubscription?.cancel().ignore();
    _lessonsSubscription = service.watchLessons().listen(
      (lessons) {
        _mergeRemoteContent(
          lessons: lessons,
          quizzes: const [],
          achievements: const [],
        );
        _syncSelectedLanguageWithContent();
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Remote lesson listener failed: $error\n$stackTrace');
      },
    );
  }

  void _loadBundledContent() {
    _lessons
      ..clear()
      ..addAll(SeedLessons.all);
    _quizzes
      ..clear()
      ..addAll(SeedQuizzes.all);
    _achievements
      ..clear()
      ..addAll(SeedAchievements.all);
  }

  void _mergeRemoteContent({
    required List<LessonModel> lessons,
    required List<QuizModel> quizzes,
    required List<AchievementModel> achievements,
    bool notifyContentChanges = true,
  }) {
    final oldLessonIds = _lessons.map((lesson) => lesson.lessonId).toSet();
    final oldLanguages = _lessons.map((lesson) => lesson.languageId).toSet();

    if (lessons.isNotEmpty) {
      final addedLessonList = lessons
          .where((lesson) => !oldLessonIds.contains(lesson.lessonId))
          .toList();
      final addedLessons = addedLessonList.length;
      final addedLanguages = lessons
          .map((lesson) => lesson.languageId)
          .where((languageId) => !oldLanguages.contains(languageId))
          .toSet();

      if (notifyContentChanges &&
          _contentAlertsEnabled &&
          oldLessonIds.isNotEmpty) {
        if (addedLessons == 1) {
          final lesson = addedLessonList.single;
          _queueLocalContentNotification(
            title: 'New ${_languageName(lesson.languageId)} lesson',
            body: '"${lesson.title}" is ready to study.',
          );
        } else if (addedLessons > 1) {
          final preview = addedLessonList
              .take(3)
              .map(
                (lesson) =>
                    '${_languageName(lesson.languageId)}: ${lesson.title}',
              )
              .join(', ');
          _queueLocalContentNotification(
            title: '$addedLessons new lessons added',
            body: addedLessons > 3 ? '$preview, and more.' : preview,
          );
        }
        if (addedLanguages.isNotEmpty) {
          final languageNames = addedLanguages.map(_languageName).join(', ');
          _queueLocalContentNotification(
            title: addedLanguages.length == 1
                ? 'New language track added'
                : 'New language tracks added',
            body: languageNames,
          );
        }
      }

      _lessons
        ..clear()
        ..addAll(lessons);
    }
    if (quizzes.isNotEmpty) {
      _quizzes
        ..clear()
        ..addAll(quizzes);
    }
    if (achievements.isNotEmpty) {
      _achievements
        ..clear()
        ..addAll(achievements);
    }
  }

  void _queueLocalContentNotification({
    required String title,
    required String body,
  }) {
    final message = '$title: $body';
    _contentNotifications.add(message);
    unawaited(
      NotificationService().showNewContentAlert(title: title, body: body),
    );
  }

  String _languageName(String languageId) {
    return SupportedLanguages.all.firstWhere(
      (language) => language['id'] == languageId,
      orElse: () => {'name': languageId},
    )['name']!;
  }

  void _syncSelectedLanguageWithContent() {
    if (_lessons.isEmpty) return;
    final hasSelectedLanguage = _lessons.any(
      (lesson) => lesson.languageId == _selectedLanguage,
    );
    if (hasSelectedLanguage) return;
    _selectedLanguage = _lessons.first.languageId;
  }

  Future<void> _persistCurrentUser() async {
    if (_currentUser == null || _storageService == null) {
      return;
    }

    await _storageService!.saveUser(_currentUser!);
    await _storageService!.saveCompletedLessons(
      _currentUser!.completedLessonIds,
    );
  }

  Future<void> _loadAuthenticatedUser(firebase_auth.User? authUser) async {
    if (authUser == null) {
      await _clearSessionState(clearQueue: false);
      return;
    }

    final service = _requireFirebaseService();
    _currentUser = await service.ensureUserProfile(authUser);
    await _persistCurrentUser();
  }

  void _listenForAuthChanges() {
    _authSubscription?.cancel().ignore();
    final service = _firebaseService;
    if (service == null) return;

    _authSubscription = service.authStateChanges().listen((authUser) async {
      try {
        if (authUser?.uid == _currentUser?.userId) return;
        await _loadAuthenticatedUser(authUser);
        notifyListeners();
      } catch (e, stackTrace) {
        debugPrint('Auth state sync failed: $e\n$stackTrace');
      }
    });
  }

  Future<void> _clearSessionState({bool clearQueue = true}) async {
    await _lessonsSubscription?.cancel();
    _lessonsSubscription = null;
    await _storageService?.clearUser();
    if (clearQueue) {
      await _storageService?.clearQueue();
      _pendingOperations = 0;
    }

    _currentUser = null;
    _lastSubmission = null;
    _celebratedAchievementIds.clear();
    _uncelebratedAchievements.clear();
  }

  FirebaseService _requireFirebaseService() {
    final service = _firebaseService;
    if (!_firebaseReady || service == null) {
      throw Exception(
        _startupIssue ??
            'Firebase is not configured. Update firebase_options.dart and create the Firestore collections before signing in.',
      );
    }
    return service;
  }

  void _checkAchievements() {
    if (_currentUser == null) return;

    final points = _currentUser!.totalPoints;
    final currentAchievementIds = _currentUser!.earnedAchievementIds.toSet();
    bool achievementsUnlocked = false;

    for (final achievement in _achievements) {
      // Skip already earned achievements
      if (currentAchievementIds.contains(achievement.achvId)) {
        continue;
      }

      // Check if achievement conditions are met
      if (achievement.requiredPoints > 0 &&
          points >= achievement.requiredPoints) {
        currentAchievementIds.add(achievement.achvId);

        if (!_uncelebratedAchievements.contains(achievement.achvId) &&
            !_celebratedAchievementIds.contains(achievement.achvId)) {
          _uncelebratedAchievements.add(achievement.achvId);
        }

        achievementsUnlocked = true;
      }
    }

    // Update once if any achievements were unlocked
    if (achievementsUnlocked) {
      _currentUser = _currentUser!.copyWith(
        earnedAchievementIds: currentAchievementIds.toList(),
      );
    }
  }

  /// Award user for completing all lessons/quizzes in a language
  Future<void> awardLanguageCompletion(String languageId) async {
    if (_currentUser == null) return;

    // Find or create language completion achievement
    final achievementId = 'lang-complete-$languageId';

    if (!_currentUser!.earnedAchievementIds.contains(achievementId)) {
      // Award 50 bonus points
      _currentUser = _currentUser!.copyWith(
        totalPoints: (_currentUser!.totalPoints + 50).clamp(0, 999999),
        earnedAchievementIds: [
          ..._currentUser!.earnedAchievementIds,
          achievementId,
        ],
      );

      // Queue the achievement
      if (!_uncelebratedAchievements.contains(achievementId)) {
        _uncelebratedAchievements.add(achievementId);
      }

      await _persistCurrentUser();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel().ignore();
    _lessonsSubscription?.cancel().ignore();
    _queueService?.dispose().ignore();
    super.dispose();
  }
}

class _StreakUpdate {
  final int streakDays;
  final DateTime? lastActiveDate;

  const _StreakUpdate({required this.streakDays, required this.lastActiveDate});
}
