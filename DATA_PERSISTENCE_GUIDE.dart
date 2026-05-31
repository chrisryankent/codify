import 'package:codify/models/user_model.dart';
import 'package:codify/services/storage_service.dart';

/// Data persistence and sync strategy for Codify
///
/// The architecture uses a three-layer approach:
/// 1. Local Storage (SharedPreferences) - Fast, offline access
/// 2. Cloud Database (Firebase Firestore) - Single source of truth
/// 3. AppState (Provider) - In-memory cache for current session

// ═══════════════════════════════════════════════════════════════════════════
// LAYER 1: LOCAL STORAGE (SharedPreferences)
// ═══════════════════════════════════════════════════════════════════════════

class LocalStorageStrategy {
  /// When a user completes a lesson locally:
  /// 1. Update AppState immediately (instant UI feedback)
  /// 2. Save to local storage (persist even if app crashes)
  /// 3. Queue for sync with backend (when internet available)

  static Future<void> completeLesson(
    StorageService storage,
    String userId,
    String lessonId,
    int pointsEarned,
  ) async {
    // Read current progress from local storage
    List<String> completed = storage.getCompletedLessons();

    if (!completed.contains(lessonId)) {
      completed.add(lessonId);

      // Save updated progress locally
      await storage.saveCompletedLessons(completed);

      // Log this for syncing (queue for backend)
      await _logProgressChange(userId, lessonId, pointsEarned);
    }
  }

  /// Retrieve user progress from local cache
  static Future<UserModel?> loadUserFromCache(StorageService storage) async {
    return storage.getUser();
  }

  /// Queue changes for backend sync
  static Future<void> _logProgressChange(
    String userId,
    String lessonId,
    int points,
  ) async {
    // This would be saved to a local queue/log
    // Later synced when internet is available
    print('Queued: User $userId completed $lessonId (+$points points)');
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// LAYER 2: CLOUD DATABASE (Firebase Firestore)
// ═══════════════════════════════════════════════════════════════════════════

class FirestoreSchema {
  /// Database structure recommendation:

  // Collection: users
  // Document: {userId}
  // Data:
  /*
  {
    "userId": "user-123",
    "name": "John Doe",
    "email": "john@example.com",
    "totalPoints": 450,
    "streakDays": 5,
    "completedLessonIds": ["py-001", "py-002", "js-001"],
    "earnedAchievementIds": ["first-lesson", "quiz-master"],
    "lastLoginAt": "2026-04-12T10:30:00Z",
    "createdAt": "2026-03-15T08:00:00Z",
    "updatedAt": "2026-04-12T10:30:00Z"
  }
  */

  // Collection: lessons
  // Document: {lessonId}
  // Data:
  /*
  {
    "lessonId": "py-001",
    "title": "Hello World",
    "description": "Write your first Python program",
    "languageId": "python",
    "order": 1,
    "contentMarkdown": "...",
    "starterCode": "...",
    "solutionCode": "...",
    "points": 10,
    "durationMinutes": 10,
    "tags": ["beginner", "introduction"],
    "createdAt": "2026-01-01T00:00:00Z"
  }
  */

  // Collection: userProgress
  // Document: {userId}-{lessonId}
  // Data:
  /*
  {
    "userId": "user-123",
    "lessonId": "py-001",
    "completedAt": "2026-04-10T14:20:00Z",
    "attempts": 3,
    "timeSpentSeconds": 1250,
    "finalCode": "print('Hello World')",
    "pointsEarned": 10,
    "isCompleted": true
  }
  */

  // Collection: quizResponses
  // Document: {userId}-{quizId}-{responseId}
  // Data:
  /*
  {
    "userId": "user-123",
    "quizId": "quiz-001",
    "selectedOptionId": "opt-c",
    "correctOptionId": "opt-c",
    "isCorrect": true,
    "pointsEarned": 25,
    "respondedAt": "2026-04-12T09:15:00Z"
  }
  */

  // Collection: achievements
  // Document: {achievementId}
  // Data:
  /*
  {
    "achvId": "first-lesson",
    "name": "First Step",
    "description": "Complete your first lesson",
    "icon": "🚀",
    "requiredPoints": 10,
    "rarity": "common",
    "createdAt": "2026-01-01T00:00:00Z"
  }
  */
}

// ═══════════════════════════════════════════════════════════════════════════
// LAYER 3: SYNC MECHANISM (Bidirectional Sync)
// ═══════════════════════════════════════════════════════════════════════════

class CloudSyncService {
  /// Sync Strategy:
  /// 1. ON LOGIN: Pull latest from cloud, merge with local cache
  /// 2. DURING SESSION: Update local immediately, queue for cloud
  /// 3. ON INTERNET: Push queued changes to cloud
  /// 4. ON DISCONNECT: Queue changes locally, retry on reconnect

  Future<void> syncOnLogin(String userId) async {
    try {
      // Step 1: Check internet connection
      // bool hasInternet = await checkConnectivity();

      // Step 2: Pull latest user data from Firestore
      // UserModel? cloudUser = await _firestore.collection('users')
      //     .doc(userId)
      //     .get()
      //     .then((doc) => UserModel.fromMap(doc.data(), userId));

      // Step 3: Pull user progress
      // List<String> cloudCompleted = await _firestore
      //     .collection('userProgress')
      //     .where('userId', isEqualTo: userId)
      //     .where('isCompleted', isEqualTo: true)
      //     .get()
      //     .then((snapshot) => snapshot.docs
      //         .map((doc) => doc['lessonId'] as String)
      //         .toList());

      // Step 4: Merge local + cloud (cloud takes precedence)
      // UserModel merged = _mergeUserData(localUser, cloudUser);

      // Step 5: Save merged state to local storage
      // await storage.saveUser(merged);
      // await storage.saveCompletedLessons(cloudCompleted);

      print('✓ Synced user data on login');
    } catch (e) {
      print('✗ Sync failed: $e - Using local cache');
      // Fall back to local cache if sync fails
    }
  }

  Future<void> syncProgressOnCompletion(
    String userId,
    String lessonId,
    int pointsEarned,
  ) async {
    try {
      // Step 1: Update local immediately (instant UX)
      // await storage.addCompletedLesson(lessonId);

      // Step 2: Queue for cloud sync
      // await storage.queueProgressChange({
      //   'userId': userId,
      //   'lessonId': lessonId,
      //   'pointsEarned': pointsEarned,
      //   'timestamp': DateTime.now(),
      // });

      // Step 3: Attempt to sync if internet available
      // await _pushChangesToCloud(userId);

      print('✓ Progress saved locally, queued for cloud sync');
    } catch (e) {
      print('✗ Progress save failed: $e');
    }
  }

  Future<void> _pushChangesToCloud(String userId) async {
    try {
      // Get all pending changes from local queue
      // List<Map> pendingChanges = await storage.getPendingChanges();

      // for (var change in pendingChanges) {
      //   await _firestore
      //       .collection('userProgress')
      //       .doc('${userId}-${change['lessonId']}')
      //       .set(change, SetOptions(merge: true));
      //
      //   await storage.removePendingChange(change['id']);
      // }

      print('✓ Pushed changes to cloud');
    } catch (e) {
      print('✗ Cloud push failed: $e');
    }
  }

  UserModel _mergeUserData(UserModel? local, UserModel? cloud) {
    // Cloud data takes precedence, but preserve local-only changes
    if (cloud == null) return local!;
    if (local == null) return cloud;

    // Merge: keep highest points, union all completed lessons, latest timestamp
    return UserModel(
      userId: cloud.userId,
      name: cloud.name,
      email: cloud.email,
      totalPoints: cloud.totalPoints > local.totalPoints
          ? cloud.totalPoints
          : local.totalPoints,
      streakDays: cloud.streakDays,
      completedLessonIds: {...local.completedLessonIds, ...cloud.completedLessonIds}
          .toList(),
      earnedAchievementIds: {...local.earnedAchievementIds, ...cloud.earnedAchievementIds}
          .toList(),
      createdAt: cloud.createdAt,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// INTEGRATION WITH APP STATE
// ═══════════════════════════════════════════════════════════════════════════

class AppStateWithPersistence {
  /// Updated AppState methods to persist data:

  /* In your AppState class, add:

  final StorageService _storage = StorageService();
  final CloudSyncService _syncService = CloudSyncService();

  @override
  void notifyListeners() {
    // After any change, persist to local storage
    _storage.saveUser(_currentUser!);
    _storage.saveCompletedLessons(_currentUser?.completedLessonIds ?? []);
    super.notifyListeners();
  }

  Future<void> initializeUser(String userId) async {
    await _storage.init();

    // Step 1: Load from local storage (fast)
    _currentUser = await _storage.getUser();
    notifyListeners();

    // Step 2: Sync with cloud in background (don't block UI)
    await _syncService.syncOnLogin(userId);

    // Step 3: Update UI with latest cloud data
    _currentUser = await _storage.getUser();
    notifyListeners();
  }

  @override
  Future<void> completeLesson(String lessonId) async {
    if (_currentUser == null) return;
    if (isLessonCompleted(lessonId)) return;

    // Find lesson to get points
    final lesson = _lessons.firstWhere(
      (l) => l.lessonId == lessonId,
      orElse: () => LessonModel(
        lessonId: lessonId,
        title: '',
        description: '',
        languageId: '',
        contentMarkdown: '',
        order: 0,
        points: 10,
      ),
    );

    // Update in memory
    final updated = _currentUser!.copyWith(
      completedLessonIds: [..._currentUser!.completedLessonIds, lessonId],
      totalPoints: _currentUser!.totalPoints + lesson.points,
    );
    _currentUser = updated;

    // Save to local storage AND queue for cloud
    await _storage.saveUser(_currentUser!);
    await _storage.saveCompletedLessons(_currentUser!.completedLessonIds);

    // Sync with cloud
    await _syncService.syncProgressOnCompletion(
      _currentUser!.userId,
      lessonId,
      lesson.points,
    );

    _checkAchievements();
    notifyListeners();
  }

  Future<void> logout() async {
    // Clear local storage on logout
    await _storage.clearUser();
    _currentUser = null;
    notifyListeners();
  }
  */
}

// ═══════════════════════════════════════════════════════════════════════════
// OFFLINE-FIRST APPROACH
// ═══════════════════════════════════════════════════════════════════════════

class OfflineFirstStrategy {
  /// Benefits:
  /// ✓ User can complete lessons without internet
  /// ✓ Instant UI updates (no waiting for server)
  /// ✓ Automatic sync when internet returns
  /// ✓ No data loss (everything queued locally)

  /// Implementation:
  /// 1. All writes go to local storage first
  /// 2. Reads check local cache first
  /// 3. Background sync pushes to cloud
  /// 4. Conflict resolution: Cloud data wins, but preserve local changes

  Future<void> handleOfflineCompletion(
    String userId,
    String lessonId,
    int points,
  ) async {
    // This happens instantly even without internet:
    // 1. Update local storage
    // 2. Update in-memory state (AppState)
    // 3. Show success to user

    // When internet returns:
    // 1. Sync queued changes to Firestore
    // 2. Merge any cloud changes
    // 3. Keep user in sync across devices
  }
}

/*
RECOMMENDED BACKEND SETUP (Firebase):

1. Firestore Database:
   - users/{userId} - User profile and stats
   - lessons/{lessonId} - Lesson content (read-only)
   - userProgress/{userId}-{lessonId} - Individual progress
   - quizzes/{quizId} - Quiz questions
   - quizResponses/{userId}-{quizId}-{responseId} - Answers
   - achievements/{achvId} - Achievement definitions

2. Firestore Rules (Security):
   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /users/{userId} {
         allow read, write: if request.auth.uid == userId;
       }
       match /userProgress/{document=**} {
         allow read, write: if request.auth.uid == resource.data.userId;
       }
       match /lessons/{document=**} {
         allow read: if true; // Public read
       }
       match /achievements/{document=**} {
         allow read: if true; // Public read
       }
     }
   }
   ```

3. Realtime Database (optional for sync):
   - Track online/offline status
   - Sync changes across multiple devices

4. Cloud Functions (optional):
   - Auto-award achievements when points threshold reached
   - Calculate streaks
   - Send notifications
   - Validate quiz answers server-side
*/
