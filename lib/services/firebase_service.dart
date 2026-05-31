/// Firebase service for syncing user data, lessons, achievements, and quiz progress
///
/// Add to pubspec.yaml:
/// firebase_core: ^2.24.0
/// cloud_firestore: ^4.13.0
/// firebase_auth: ^4.10.0
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import '../models/lesson_model.dart';
import '../models/achievement_model.dart';
import '../models/quiz_model.dart';

class FirebaseService {
  static const String _googleWebClientId =
      '720466093263-iogk3g2cavnrfarnjdsgb24ivdtpsu17.apps.googleusercontent.com';
  static const String _googleIosClientId =
      '720466093263-iq6pne07l240s337t6vu8pl0gll25k7f.apps.googleusercontent.com';

  static final FirebaseService _instance = FirebaseService._internal();

  factory FirebaseService() {
    return _instance;
  }

  FirebaseService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool get canUseGoogleSignIn {
    if (kIsWeb) return true;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return true;
      default:
        return false;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // AUTH
  // ─────────────────────────────────────────────────────────────────────────

  /// Sign in with email and password
  Future<UserCredential> signIn(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
    } on FirebaseAuthException catch (e) {
      throw Exception('Sign in failed: ${_friendlyAuthMessage(e)}');
    } catch (e) {
      throw Exception('Sign in failed: $e');
    }
  }

  /// Sign in with Google
  Future<UserCredential> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile')
          ..setCustomParameters({'prompt': 'select_account'});
        return await _auth.signInWithPopup(provider);
      }

      if (!canUseGoogleSignIn) {
        throw Exception(
          'Google sign-in is available on web, Android, and iOS builds only.',
        );
      }

      final googleUser = await _buildGoogleSignIn().signIn();
      if (googleUser == null) {
        throw Exception('Google sign-in was canceled.');
      }

      final googleAuth = await googleUser.authentication;
      if (googleAuth.idToken == null || googleAuth.idToken!.isEmpty) {
        throw Exception(
          'Google authentication did not return an ID token. Check your OAuth client configuration.',
        );
      }

      return await _auth.signInWithCredential(
        GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        ),
      );
    } on FirebaseAuthException catch (e) {
      throw Exception('Google sign in failed: ${_friendlyAuthMessage(e)}');
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Google sign in failed: $e');
    }
  }

  /// Create new account
  Future<UserCredential> signUp(
    String name,
    String email,
    String password,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw Exception('Firebase sign-up did not return a user.');
      }

      await user.updateDisplayName(name.trim());
      await createUserProfile(
        UserModel(
          userId: user.uid,
          name: name.trim(),
          email: email.trim(),
          bio: '',
          avatarUrl: user.photoURL,
          totalPoints: 0,
          streakDays: 0,
          completedLessonIds: const [],
          completedQuizIds: const [],
          earnedAchievementIds: const [],
          createdAt: user.metadata.creationTime ?? DateTime.now(),
          lastActiveDate: null,
        ),
      );

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception('Sign up failed: ${_friendlyAuthMessage(e)}');
    } catch (e) {
      throw Exception('Sign up failed: $e');
    }
  }

  Future<void> createUserProfile(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.userId).set({
        'userId': user.userId,
        'name': user.name,
        'email': user.email,
        'bio': user.bio,
        'avatarUrl': user.avatarUrl,
        'role': user.role,
        'totalPoints': user.totalPoints,
        'streakDays': user.streakDays,
        'completedLessonIds': user.completedLessonIds,
        'completedQuizIds': user.completedQuizIds,
        'earnedAchievementIds': user.earnedAchievementIds,
        'lastActiveDate': user.lastActiveDate?.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Create user profile failed: $e');
    }
  }

  /// Send a password reset email for the given account
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      final details = (e.message?.trim().isNotEmpty ?? false)
          ? e.message!
          : e.code;
      throw Exception('Password reset failed (${e.code}): $details');
    } catch (e) {
      throw Exception('Password reset failed: $e');
    }
  }

  /// Get currently signed in user
  User? getCurrentUser() => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  bool get currentUserCanChangePassword {
    final user = _auth.currentUser;
    if (user == null) return false;
    return user.providerData.any(
      (provider) => provider.providerId == EmailAuthProvider.PROVIDER_ID,
    );
  }

  bool get currentUserUsesGoogleOnly {
    final user = _auth.currentUser;
    if (user == null) return false;
    final providers = user.providerData.map((provider) => provider.providerId);
    return providers.contains(GoogleAuthProvider.PROVIDER_ID) &&
        !providers.contains(EmailAuthProvider.PROVIDER_ID);
  }

  Future<UserModel> ensureUserProfile(
    User authUser, {
    String? fallbackName,
  }) async {
    final existingProfile = await fetchUserProfile(authUser.uid);
    if (existingProfile != null) {
      return existingProfile;
    }

    final createdProfile = UserModel(
      userId: authUser.uid,
      name: _resolvedName(authUser, fallbackName),
      email: authUser.email ?? '',
      bio: '',
      avatarUrl: authUser.photoURL,
      totalPoints: 0,
      streakDays: 0,
      completedLessonIds: const [],
      earnedAchievementIds: const [],
      completedQuizIds: const [],
      createdAt: authUser.metadata.creationTime ?? DateTime.now(),
      lastActiveDate: null,
    );
    await createUserProfile(createdProfile);
    return createdProfile;
  }

  /// Sign out the current user
  Future<void> signOut() async {
    try {
      await _auth.signOut();

      if (!kIsWeb && canUseGoogleSignIn) {
        try {
          final googleSignIn = _buildGoogleSignIn();
          if (await googleSignIn.isSignedIn()) {
            await googleSignIn.signOut();
          }
        } catch (e) {
          debugPrint('Google sign-out error (non-blocking): $e');
        }
      }
    } catch (e) {
      throw Exception('Sign out failed: $e');
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth.currentUser;
      final email = user?.email;
      if (user == null || email == null || email.isEmpty) {
        throw Exception('No email and password account is signed in.');
      }

      if (!currentUserCanChangePassword) {
        throw Exception(
          'This account uses Google sign-in, so it does not have an app password. Manage your password in your Google Account.',
        );
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw Exception('Password update failed: ${_friendlyPasswordMessage(e)}');
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Password update failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // USER PROFILE
  // ─────────────────────────────────────────────────────────────────────────

  /// Fetch user profile from Firestore
  Future<UserModel?> fetchUserProfile(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();

      if (!doc.exists) return null;

      return UserModel.fromMap(doc.data()!, userId);
    } catch (e) {
      debugPrint('Error fetching user: $e');
      return null;
    }
  }

  /// Update user profile
  Future<void> updateUserProfile({
    required String userId,
    required String name,
    required String bio,
    String? avatarUrl,
  }) async {
    try {
      final data = <String, dynamic>{
        'name': name,
        'bio': bio,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (avatarUrl != null && avatarUrl.isNotEmpty) {
        data['avatarUrl'] = avatarUrl;
      }
      await _firestore
          .collection('users')
          .doc(userId)
          .set(data, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Update profile failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LESSONS & PROGRESS
  // ─────────────────────────────────────────────────────────────────────────

  /// Mark lesson as completed
  Future<void> completeLesson({
    required String userId,
    required String lessonId,
    required int pointsEarned,
    required int timeSpentSeconds,
    required String finalCode,
  }) async {
    try {
      final batch = _firestore.batch();

      // 1. Record lesson completion
      final progressRef = _firestore
          .collection('userProgress')
          .doc('$userId-$lessonId');

      batch.set(progressRef, {
        'userId': userId,
        'lessonId': lessonId,
        'completedAt': FieldValue.serverTimestamp(),
        'attempts': FieldValue.increment(1),
        'timeSpentSeconds': timeSpentSeconds,
        'finalCode': finalCode,
        'pointsEarned': pointsEarned,
        'isCompleted': true,
      }, SetOptions(merge: true));

      // 2. Update user stats
      final userRef = _firestore.collection('users').doc(userId);
      batch.update(userRef, {
        'totalPoints': FieldValue.increment(pointsEarned),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 3. Add to completed lessons array
      batch.update(userRef, {
        'completedLessonIds': FieldValue.arrayUnion([lessonId]),
      });

      await batch.commit();
      debugPrint('✓ Lesson $lessonId completed');
    } catch (e) {
      throw 'Lesson completion failed: $e';
    }
  }

  /// Get user's completed lessons
  Future<List<String>> getCompletedLessons(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      return List<String>.from(doc.data()?['completedLessonIds'] ?? []);
    } catch (e) {
      debugPrint('Error fetching completed lessons: $e');
      return [];
    }
  }

  /// Get detailed progress for a lesson
  Future<Map<String, dynamic>?> getLessonProgress(
    String userId,
    String lessonId,
  ) async {
    try {
      final doc = await _firestore
          .collection('userProgress')
          .doc('$userId-$lessonId')
          .get();

      return doc.data();
    } catch (e) {
      debugPrint('Error fetching lesson progress: $e');
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // QUIZZES & ANSWERS
  // ─────────────────────────────────────────────────────────────────────────

  /// Submit quiz answer
  Future<void> submitQuizAnswer({
    required String userId,
    required String quizId,
    required String selectedOptionId,
    required String correctOptionId,
    required int pointsEarned,
    required String lessonId,
    required bool passed,
    required bool lessonCompleted,
    required List<String> earnedAchievementIds,
    int? streakDays,
    String? lastActiveDateIso,
  }) async {
    try {
      final responseId =
          '${DateTime.now().millisecondsSinceEpoch}-${selectedOptionId.hashCode}';

      await _firestore
          .collection('quizResponses')
          .doc('$userId-$quizId-$responseId')
          .set({
            'userId': userId,
            'quizId': quizId,
            'lessonId': lessonId,
            'selectedOptionId': selectedOptionId,
            'correctOptionId': correctOptionId,
            'isCorrect': passed,
            'pointsEarned': passed ? pointsEarned : 0,
            'respondedAt': FieldValue.serverTimestamp(),
          });

      // Award points if correct
      if (passed) {
        final data = <String, dynamic>{
          'totalPoints': FieldValue.increment(pointsEarned),
          'completedQuizIds': FieldValue.arrayUnion([quizId]),
        };
        if (streakDays != null) {
          data['streakDays'] = streakDays;
        }
        if (lastActiveDateIso != null) {
          data['lastActiveDate'] = lastActiveDateIso;
        }
        if (lessonCompleted) {
          data['completedLessonIds'] = FieldValue.arrayUnion([lessonId]);
        }
        if (earnedAchievementIds.isNotEmpty) {
          data['earnedAchievementIds'] = FieldValue.arrayUnion(
            earnedAchievementIds,
          );
        }
        await _firestore.collection('users').doc(userId).update(data);
      }

      debugPrint('✓ Quiz response recorded');
    } catch (e) {
      throw 'Quiz submission failed: $e';
    }
  }

  /// Get user's quiz history
  Future<List<Map<String, dynamic>>> getQuizHistory(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('quizResponses')
          .where('userId', isEqualTo: userId)
          .orderBy('respondedAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      debugPrint('Error fetching quiz history: $e');
      return [];
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ACHIEVEMENTS
  // ─────────────────────────────────────────────────────────────────────────

  /// Check and award achievements
  Future<void> checkAndAwardAchievements(
    String userId, {
    List<AchievementModel>? availableAchievements,
  }) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final userData = userDoc.data()!;
      final currentPoints = userData['totalPoints'] as int;
      final earnedIds = List<String>.from(
        userData['earnedAchievementIds'] ?? [],
      );
      final achievements = availableAchievements ?? await fetchAchievements();

      // Check each achievement
      for (final achievement in achievements) {
        // Skip if already earned
        if (earnedIds.contains(achievement.achvId)) continue;

        // Award if requirements met
        if (achievement.requiredPoints > 0 &&
            currentPoints >= achievement.requiredPoints) {
          await _firestore.collection('users').doc(userId).update({
            'earnedAchievementIds': FieldValue.arrayUnion([achievement.achvId]),
          });

          debugPrint('🏆 Awarded achievement: ${achievement.name}');
        }
      }
    } catch (e) {
      debugPrint('Error checking achievements: $e');
    }
  }

  /// Get user's achievements
  Future<List<String>> getEarnedAchievements(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      return List<String>.from(doc.data()?['earnedAchievementIds'] ?? []);
    } catch (e) {
      debugPrint('Error fetching achievements: $e');
      return [];
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LESSONS (READ-ONLY)
  // ─────────────────────────────────────────────────────────────────────────

  /// Fetch all lessons from Firestore
  Future<List<LessonModel>> fetchLessons() async {
    try {
      final snapshot = await _firestore
          .collection('lessons')
          .orderBy('order')
          .get();

      return snapshot.docs
          .map((doc) => LessonModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error fetching lessons with order: $e');
      try {
        final snapshot = await _firestore.collection('lessons').get();
        final lessons = snapshot.docs
            .map((doc) => LessonModel.fromMap(doc.data(), doc.id))
            .toList();
        lessons.sort((a, b) {
          final languageOrder = a.languageId.compareTo(b.languageId);
          if (languageOrder != 0) return languageOrder;
          return a.order.compareTo(b.order);
        });
        return lessons;
      } catch (innerError) {
        debugPrint('Error fetching lessons: $innerError');
        return const [];
      }
    }
  }

  Stream<List<LessonModel>> watchLessons() {
    return _firestore.collection('lessons').orderBy('order').snapshots().map((
      snapshot,
    ) {
      return snapshot.docs
          .map((doc) => LessonModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  /// Fetch all quizzes from Firestore
  Future<List<QuizModel>> fetchQuizzes() async {
    try {
      final snapshot = await _firestore.collection('quizzes').get();
      return snapshot.docs
          .map((doc) => QuizModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error fetching quizzes: $e');
      return const [];
    }
  }

  /// Fetch all achievements from Firestore
  Future<List<AchievementModel>> fetchAchievements() async {
    try {
      final snapshot = await _firestore.collection('achievements').get();
      return snapshot.docs
          .map((doc) => AchievementModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error fetching achievements: $e');
      return const [];
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // SYNC HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  /// Full user data sync on login
  Future<UserModel?> syncUserOnLogin(
    String userId, {
    User? authUser,
    String? fallbackName,
  }) async {
    try {
      final profile = await fetchUserProfile(userId);
      if (profile != null) {
        return profile;
      }
      if (authUser == null || authUser.uid != userId) {
        return null;
      }
      return await ensureUserProfile(authUser, fallbackName: fallbackName);
    } catch (e) {
      debugPrint('Sync failed: $e');
      return null;
    }
  }

  /// Real-time user data listener
  Stream<UserModel?> watchUserProfile(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists) return null;
          return UserModel.fromMap(snapshot.data()!, userId);
        })
        .handleError((e) {
          debugPrint('Error watching user: $e');
          return null;
        });
  }

  /// Real-time progress listener
  Stream<Map<String, dynamic>?> watchLessonProgress(
    String userId,
    String lessonId,
  ) {
    return _firestore
        .collection('userProgress')
        .doc('$userId-$lessonId')
        .snapshots()
        .map((snapshot) => snapshot.data())
        .handleError((e) {
          debugPrint('Error watching progress: $e');
          return null;
        });
  }

  GoogleSignIn _buildGoogleSignIn() {
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? _googleIosClientId
          : null,
      serverClientId: _googleWebClientId,
    );
  }

  String _friendlyAuthMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password. Please try again.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled for the current Firebase project.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method.';
      case 'popup-blocked':
        return 'Allow pop-ups in your browser to sign in with Google.';
      case 'popup-closed-by-user':
      case 'web-context-cancelled':
      case 'cancelled-popup-request':
        return 'Google sign-in was canceled.';
      default:
        if (e.message?.trim().isNotEmpty ?? false) {
          return e.message!.trim();
        }
        return e.code;
    }
  }

  String _friendlyPasswordMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
        return 'Current password is incorrect.';
      case 'weak-password':
        return 'New password is too weak. Use at least 6 characters.';
      case 'requires-recent-login':
        return 'Please sign in again before changing your password.';
      case 'user-mismatch':
        return 'This password does not match the signed-in account.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
      default:
        return _friendlyAuthMessage(e);
    }
  }

  String _resolvedName(User authUser, String? fallbackName) {
    final displayName = authUser.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    final explicitFallback = fallbackName?.trim();
    if (explicitFallback != null && explicitFallback.isNotEmpty) {
      return explicitFallback;
    }
    final emailPrefix = authUser.email?.split('@').first.trim();
    if (emailPrefix != null && emailPrefix.isNotEmpty) {
      return emailPrefix;
    }
    return 'Codify Learner';
  }
}
