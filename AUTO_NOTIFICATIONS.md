# Auto-Notifications Setup Guide

## Cloud Functions Deployed

✅ **Achievement Unlocked** - Sends notification when user gets achievement
✅ **Quiz Completed** - Sends notification with score when quiz finished  
✅ **Streak Reminders** - Daily 6 PM reminder to maintain streak
✅ **New Lessons** - Notifies users when new lessons in their language are added

## Deployment Steps

### 1. Install Dependencies
```bash
cd /home/chriskent/Desktop/codify/functions
npm install
```

### 2. Deploy Functions (requires Firebase CLI login)
```bash
cd /home/chriskent/Desktop/codify
npx firebase-tools@latest deploy --only functions
```

### 3. Update Firestore Security Rules

Add these rules to allow Cloud Functions to read/write user FCM tokens:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth.uid == userId;
      allow update: if request.auth.uid == userId && 
                      (request.resource.data.fcmToken is string ||
                       !("fcmToken" in request.writeFields));
    }
    
    match /users/{userId}/achievements/{achievementId} {
      allow create: if request.auth.uid == userId;
      allow read: if request.auth.uid == userId;
    }
    
    match /users/{userId}/quizAttempts/{attemptId} {
      allow create: if request.auth.uid == userId;
      allow read: if request.auth.uid == userId;
    }
    
    match /lessons/{lessonId} {
      allow read: if true;
      allow create, write: if request.auth.uid != null;
    }
  }
}
```

### 4. Update App to Save FCM Token

The app now automatically saves FCM token to Firestore when user logs in. Token is saved to:
```
users/{userId}/fcmToken
```

### 5. Verify Deployment

Check if functions deployed successfully:
```bash
npx firebase-tools@latest functions:list
```

View real-time logs:
```bash
npx firebase-tools@latest functions:log
```

## How It Works

### Achievement Notification
When a user document gets a new achievement added, Cloud Function automatically sends:
```
Title: "🏆 Achievement Unlocked!"
Body: "{achievement.name}"
```

### Quiz Notification
When quiz attempt is recorded, Cloud Function sends:
```
Title: "✅ Quiz Complete!"
Body: "You scored 85% on the quiz"
```

### Streak Reminder
Every day at 6 PM (EST), function sends:
```
Title: "🔥 Keep Your Streak Going!"
Body: "You have a 7 day streak. Complete a lesson to maintain it!"
```

### New Lesson Notification
When new lesson added to Firestore, users learning that language get:
```
Title: "📚 New Lesson Available!"
Body: "Check out: {lesson.title}"
```

## Data Structure Requirements

### User Document
```json
{
  "userId": "...",
  "fcmToken": "eqEPn-LcSvWt0TEpC3Dxe6:APA91bH1...",
  "currentStreak": 7,
  "learnedLanguages": ["js", "python"],
  "lastFCMTokenUpdate": "2025-05-23T..."
}
```

### Achievements Subcollection
```json
{
  "users/{userId}/achievements/{achvId}": {
    "achvId": "first_lesson",
    "name": "First Step",
    "points": 10
  }
}
```

### Quiz Attempts Subcollection
```json
{
  "users/{userId}/quizAttempts/{attemptId}": {
    "quizId": "python-001",
    "score": 85,
    "totalPoints": 100
  }
}
```

### Lessons Collection
```json
{
  "lessons/{lessonId}": {
    "lessonId": "js-001",
    "title": "Variables in JavaScript",
    "languageId": "js"
  }
}
```

## Troubleshooting

**Notifications not appearing?**
- Check FCM token is saved in Firestore for user
- Verify Cloud Functions deployed successfully
- Check app has notification permission granted
- Check network connectivity

**Functions not deploying?**
- Run `npx firebase-tools@latest login` to re-authenticate
- Check Node.js version is 20+ (`node --version`)
- Run `npm install` in functions directory

**Streak reminders not sending?**
- Cloud Scheduler job must be enabled in Firebase Console
- Check user has `currentStreak > 0` in Firestore
- Review function logs: `npx firebase-tools@latest functions:log`
