/// Compile-safe integration reference for the live Firebase-backed app.
///
/// This replaces the old demo-oriented example that initialized seed lessons,
/// quizzes, and achievements in memory. The real app should now rely on:
/// - Firebase Auth for sign-in/sign-up
/// - Firestore collections for lessons, quizzes, and achievements
/// - SharedPreferences for local user/session cache
/// - OfflineQueueService for deferred sync when connectivity returns
library;

import 'package:firebase_core/firebase_core.dart';

import 'lib/firebase_options.dart';
import 'lib/state/app_state.dart';

/// Mirrors the startup flow used by `lib/main.dart`.
Future<AppState> buildLiveAppState() async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final appState = AppState();
  await appState.initialize();
  return appState;
}

/// Firestore collections expected by the live integration.
const Map<String, String> kRequiredFirestoreCollections = {
  'users': 'Per-user profiles and aggregate progress',
  'lessons': 'Authoritative lesson content shown in the learning path',
  'quizzes': 'Quiz questions linked to lesson IDs',
  'achievements': 'Achievement definitions and point thresholds',
  'userProgress': 'Lesson completion records per user',
  'quizResponses': 'Submitted quiz answers per user',
};
