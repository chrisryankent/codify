import 'package:flutter_test/flutter_test.dart';
import 'package:codify/models/quiz_model.dart';
import 'package:codify/models/user_model.dart';
import 'package:codify/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppState', () {
    late AppState state;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.initialize(startupIssue: 'Firebase unavailable in tests.');
    });

    test('starts with bundled content and no user logged in', () {
      expect(state.isLoggedIn, isFalse);
      expect(state.lessons, isNotEmpty);
      expect(state.quizzes, isNotEmpty);
    });

    test('signIn requires Firebase configuration', () async {
      await expectLater(
        state.signIn('test@example.com', 'password'),
        throwsA(
          isA<Exception>().having(
            (error) => error.toString(),
            'message',
            contains('Firebase unavailable in tests'),
          ),
        ),
      );
    });

    test('signOut leaves user logged out', () async {
      await state.signOut();
      expect(state.isLoggedIn, isFalse);
    });

    test('submitQuizAnswer returns false when logged out', () async {
      final quiz = SeedQuizzes.all.first;
      final result = await state.submitQuizAnswer(quiz, quiz.correctOptionId);
      expect(result, isFalse);
    });

    test('wrong quiz answer gives no points and no progress', () async {
      state.setCurrentUserForTesting(
        UserModel(
          userId: 'test-user',
          name: 'Test User',
          email: 'test@example.com',
          createdAt: DateTime(2026),
        ),
      );

      final quiz = SeedQuizzes.all.first;
      final wrongOption = quiz.options
          .firstWhere((option) => option.id != quiz.correctOptionId)
          .id;

      final result = await state.submitQuizAnswer(quiz, wrongOption);

      expect(result, isFalse);
      expect(state.currentUser?.totalPoints, 0);
      expect(state.isQuizCompleted(quiz.quizId), isFalse);
      expect(state.isLessonCompleted(quiz.lessonId), isFalse);
      expect(state.courseProgress, 0);
    });

    test('correct quiz answer gives points and quiz progress', () async {
      state.setCurrentUserForTesting(
        UserModel(
          userId: 'test-user',
          name: 'Test User',
          email: 'test@example.com',
          createdAt: DateTime(2026),
        ),
      );

      final quiz = SeedQuizzes.all.first;
      final result = await state.submitQuizAnswer(quiz, quiz.correctOptionId);

      expect(result, isTrue);
      expect(state.currentUser?.totalPoints, quiz.points);
      expect(state.isQuizCompleted(quiz.quizId), isTrue);
      expect(state.isLessonCompleted(quiz.lessonId), isTrue);
      expect(state.courseProgress, greaterThan(0));
      expect(state.currentUser?.streakDays, 1);
      expect(state.currentUser?.lastActiveDate, isNotNull);
    });

    test(
      'correct quiz answer does not increment streak twice in one day',
      () async {
        final today = DateTime.now();
        state.setCurrentUserForTesting(
          UserModel(
            userId: 'test-user',
            name: 'Test User',
            email: 'test@example.com',
            streakDays: 3,
            lastActiveDate: today,
            createdAt: DateTime(2026),
          ),
        );

        final quiz = SeedQuizzes.all.first;
        await state.submitQuizAnswer(quiz, quiz.correctOptionId);

        expect(state.currentUser?.streakDays, 3);
      },
    );

    test('selectLanguage updates filtered lessons', () {
      state.selectLanguage('javascript');
      expect(
        state.filteredLessons.every((l) => l.languageId == 'javascript'),
        isTrue,
      );
    });
  });
}
