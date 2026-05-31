const functions = require('firebase-functions');
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

// Send notification when achievement is unlocked
exports.onAchievementUnlocked = functions.firestore
  .document('users/{userId}/achievements/{achievementId}')
  .onCreate(async (snap, context) => {
    const { userId } = context.params;
    const achievement = snap.data();

    try {
      const userDoc = await db.collection('users').doc(userId).get();
      if (!userDoc.exists) return;

      const user = userDoc.data();
      const fcmToken = user.fcmToken;

      if (!fcmToken) {
        console.log(`No FCM token for user ${userId}`);
        return;
      }

      await messaging.send({
        token: fcmToken,
        notification: {
          title: '🏆 Achievement Unlocked!',
          body: `You earned: ${achievement.name}`,
        },
        data: {
          type: 'achievement',
          achievementId: achievement.achvId,
          points: String(achievement.points),
        },
      });

      console.log(`Achievement notification sent to user ${userId}`);
    } catch (error) {
      console.error(`Error sending achievement notification: ${error}`);
    }
  });

// Send notification when quiz is completed
exports.onQuizCompleted = functions.firestore
  .document('users/{userId}/quizAttempts/{attemptId}')
  .onCreate(async (snap, context) => {
    const { userId } = context.params;
    const attempt = snap.data();

    try {
      const userDoc = await db.collection('users').doc(userId).get();
      if (!userDoc.exists) return;

      const user = userDoc.data();
      const fcmToken = user.fcmToken;

      if (!fcmToken) {
        console.log(`No FCM token for user ${userId}`);
        return;
      }

      const score = attempt.score || 0;
      const totalPoints = attempt.totalPoints || 100;
      const percentage = Math.round((score / totalPoints) * 100);

      await messaging.send({
        token: fcmToken,
        notification: {
          title: '✅ Quiz Complete!',
          body: `You scored ${percentage}% on the quiz`,
        },
        data: {
          type: 'quiz_complete',
          quizId: attempt.quizId,
          score: String(score),
          percentage: String(percentage),
        },
      });

      console.log(`Quiz notification sent to user ${userId}`);
    } catch (error) {
      console.error(`Error sending quiz notification: ${error}`);
    }
  });

// Send daily streak reminder
exports.sendStreakReminders = functions.pubsub
  .schedule('0 18 * * *') // 6 PM daily
  .timeZone('America/New_York')
  .onRun(async (context) => {
    try {
      const usersSnapshot = await db
        .collection('users')
        .where('fcmToken', '!=', null)
        .get();

      let notificationCount = 0;

      for (const userDoc of usersSnapshot.docs) {
        const user = userDoc.data();
        const streak = user.currentStreak || 0;

        // Only send if user has active streak
        if (streak > 0) {
          try {
            await messaging.send({
              token: user.fcmToken,
              notification: {
                title: '🔥 Keep Your Streak Going!',
                body: `You have a ${streak} day streak. Complete a lesson to maintain it!`,
              },
              data: {
                type: 'streak_reminder',
                streak: String(streak),
              },
            });
            notificationCount++;
          } catch (error) {
            console.log(`Failed to send reminder to user ${userDoc.id}: ${error.message}`);
          }
        }
      }

      console.log(`Streak reminders sent to ${notificationCount} users`);
    } catch (error) {
      console.error(`Error sending streak reminders: ${error}`);
    }
  });

// Send notification when new lessons are uploaded
exports.onNewLessonsAdded = functions.firestore
  .document('lessons/{lessonId}')
  .onCreate(async (snap, context) => {
    const lesson = snap.data();

    try {
      // Send to all users interested in this language
      const usersSnapshot = await db
        .collection('users')
        .where('fcmToken', '!=', null)
        .get();

      let notificationCount = 0;

      for (const userDoc of usersSnapshot.docs) {
        const user = userDoc.data();
        const userLanguages = user.learnedLanguages || [];

        // Send to users learning this language
        if (userLanguages.includes(lesson.languageId)) {
          try {
            await messaging.send({
              token: user.fcmToken,
              notification: {
                title: '📚 New Lesson Available!',
                body: `Check out: ${lesson.title}`,
              },
              data: {
                type: 'new_lesson',
                lessonId: lesson.lessonId,
                languageId: lesson.languageId,
              },
            });
            notificationCount++;
          } catch (error) {
            console.log(`Failed to send lesson notification to user ${userDoc.id}: ${error.message}`);
          }
        }
      }

      console.log(`New lesson notifications sent to ${notificationCount} users`);
    } catch (error) {
      console.error(`Error sending new lesson notifications: ${error}`);
    }
  });

// HTTP endpoint to save/update FCM token for user
exports.saveFCMToken = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated');
  }

  const { userId } = context.auth;
  const { token } = data;

  if (!token) {
    throw new functions.https.HttpsError('invalid-argument', 'FCM token is required');
  }

  try {
    await db.collection('users').doc(userId).update({
      fcmToken: token,
      lastFCMTokenUpdate: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log(`FCM token saved for user ${userId}`);
    return { success: true, message: 'FCM token saved' };
  } catch (error) {
    console.error(`Error saving FCM token: ${error}`);
    throw new functions.https.HttpsError('internal', 'Failed to save FCM token');
  }
});

console.log('Codify Cloud Functions initialized');
