# Firebase Cloud Messaging (FCM) Setup Guide

## What's Been Implemented

✅ **FirebaseMessaging** package integrated
✅ **Notification Service** - centralized FCM management
✅ **Background message handler** - receives notifications when app is closed
✅ **Foreground message handler** - displays notifications when app is open
✅ **Android permissions** added (POST_NOTIFICATIONS)
✅ **iOS ready** - firebase_messaging auto-configured

## How It Works

### Message Flow
1. **Foreground** → Custom snackbar in app
2. **Background** → System notification + handler executes
3. **Terminated** → System notification + handler when app launches

### Key Files
- `lib/services/notification_service.dart` - Main FCM service
- `lib/services/background_message_handler.dart` - Background message handling
- `lib/widgets/fcm_debug_widget.dart` - Debug widget to show FCM token
- `lib/main.dart` - FCM initialization

## Testing Notifications

### 1. Get Your FCM Token
Add the debug widget to your app (temporarily in a settings or debug screen):

```dart
import 'package:codify/widgets/fcm_debug_widget.dart';

// Add to any view
const FCMDebugWidget(),
```

The widget displays your device's FCM token. Copy this token.

### 2. Send Test Notification via Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project: **codify-641cd**
3. Navigate to **Cloud Messaging** → **Messaging** (left sidebar)
4. Click **Create campaign** → **Firebase Notification**
5. Enter notification details:
   - **Title**: "Test Notification"
   - **Text**: "This is a test from Firebase"
6. Click **Send test message**
7. Paste your FCM token
8. Click **Test**

You should see:
- **App open**: Snackbar appears in-app
- **App backgrounded**: System notification
- **App closed**: System notification on next launch

### 3. Send Test via CLI (Alternative)

```bash
curl -X POST "https://fcm.googleapis.com/v1/projects/codify-641cd/messages:send" \
  -H "Authorization: Bearer $(gcloud auth application-default print-access-token)" \
  -H "Content-Type: application/json" \
  -d '{
    "message": {
      "token": "YOUR_FCM_TOKEN",
      "notification": {
        "title": "Lesson Complete!",
        "body": "Great job on completing the Python basics lesson"
      },
      "data": {
        "lessonId": "lesson_1",
        "type": "lesson_complete"
      }
    }
  }'
```

## Notification Types You Can Send

The system is ready to handle these notification types:

```dart
// Achievement Unlocked
{
  "notification": {
    "title": "Achievement Unlocked! 🏆",
    "body": "You earned the 'Quick Learner' badge"
  },
  "data": {
    "type": "achievement",
    "achievementId": "quick_learner"
  }
}

// Lesson Reminder
{
  "notification": {
    "title": "Keep your streak going! 🔥",
    "body": "Complete a lesson to maintain your learning streak"
  },
  "data": {
    "type": "lesson_reminder"
  }
}

// Quiz Complete
{
  "notification": {
    "title": "Quiz Complete!",
    "body": "You scored 85/100 on the Python Basics quiz"
  },
  "data": {
    "type": "quiz_complete",
    "score": "85"
  }
}
```

## Next Steps (Optional Enhancements)

1. **Custom Notification Handling**
   - Navigate to specific screens based on notification type
   - Update `_handleMessageOpenedApp()` in NotificationService

2. **Large Icons/Images**
   - Add image URLs in notification data
   - Custom handlers in background_message_handler.dart

3. **Topic Subscriptions**
   - Subscribe users to topics: `NotificationService().subscribeToTopic('all_users')`
   - Send to topics instead of individual tokens

4. **Sound/Vibration**
   - Add custom channels on Android
   - Modify notification urgency/priority

## Troubleshooting

### Notifications not appearing
- Check notification permissions granted on device (Settings → Apps → Codify → Notifications)
- Ensure Firebase security rules allow notifications
- Check app is using correct Firebase project

### FCM Token keeps changing
- Normal behavior on first launch and after app reinstall
- Store token in user profile when user logs in

### Background handler not executing
- Ensure function has `@pragma('vm:entry-point')` decorator
- Check device has background execution enabled
- Android: Some manufacturers disable background execution
