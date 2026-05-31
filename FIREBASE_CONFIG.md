# Firebase Configuration for Codify

## ✅ Current Status

- ✓ Firebase CLI installed and configured
- ✓ Firebase project created: `cn-tech-movies`
- ✓ Firestore Database initialized
- ✓ Authentication configured (Email/Password, Google Sign-In)
- ✓ FlutterFire CLI configured
- ✓ firebase_options.dart generated

---

## Step 1: Get Your Firebase Configuration Values

### From Firebase Console:

1. Go to https://console.firebase.google.com
2. Select your project: **cn-tech-movies**
3. Click the **gear icon** → **Project Settings**
4. Go to **"Your apps"** section
5. Find your web app (codify-web)
6. Click **"Config"** button
7. Copy the entire config object

Example:
```javascript
const firebaseConfig = {
  apiKey: "AIzaSyDxxxxxxxxxxxxxxx",
  authDomain: "cn-tech-movies.firebaseapp.com",
  projectId: "cn-tech-movies",
  storageBucket: "cn-tech-movies.appspot.com",
  messagingSenderId: "123456789012",
  appId: "1:123456789012:web:abcdef123456"
};
```

---

## Step 2: Update firebase_options.dart

The `firebase_options.dart` file was auto-generated but may need the actual values. To update it with real Firebase credentials:

```bash
export PATH="$PATH:$HOME/.pub-cache/bin"
flutterfire configure --project=cn-tech-movies
```

Select platforms when prompted:
- ✓ Android
- ✓ iOS
- ✓ Web

This will populate `firebase_options.dart` with the correct credentials for each platform.

---

## Step 3: Verify Firestore Rules

In Firebase Console → Firestore → Rules tab, ensure this is set:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow read/write only for authenticated users and their own data
    match /users/{userId} {
      allow read, write: if request.auth.uid == userId;
    }

    match /userProgress/{document=**} {
      allow read, write: if request.auth.uid == resource.data.userId;
      allow create: if request.auth.uid == request.resource.data.userId;
    }

    match /quizResponses/{document=**} {
      allow read, write: if request.auth.uid == resource.data.userId;
      allow create: if request.auth.uid == request.resource.data.userId;
    }

    match /lessons/{document=**} {
      allow read: if true;
      allow write: if false;
    }

    match /achievements/{document=**} {
      allow read: if true;
      allow write: if false;
    }
  }
}
```

Click **Publish** to save.

---

## Step 4: Enable Authentication Methods

In Firebase Console → Authentication → Sign-in method tab:

Enable:
- ✓ Email/Password
- ✓ Google Sign-In (optional)

---

## Step 5: Test the Connection

```bash
flutter run
```

**Test Flow:**
1. Tap "Sign Up"
2. Enter email: `test@codify.com`
3. Enter password: `Test123456`
4. Create account

**Verify in Firebase Console:**
1. Go to **Firestore Database** → **Collection browser**
2. Look for **"users"** collection
3. Should see a document with your user data
4. Click the document to see:
   ```json
   {
     "userId": "firebase-uid",
     "email": "test@codify.com",
     "name": "Test User",
     "totalPoints": 0,
     "streakDays": 0,
     "completedLessonIds": [],
     "earnedAchievementIds": [],
     "createdAt": "2026-04-12T...",
     "updatedAt": "2026-04-12T..."
   }
   ```

---

## Step 6: Test Lesson Completion

1. Sign in with your test account
2. Open any lesson
3. Click **"Mark Complete"**

**Verify in Firebase:**
1. Go to Firestore → Collection browser
2. You should now see:
   - **users** collection with updated `totalPoints`
   - **userProgress** collection with lesson completion records

---

## Common Issues & Solutions

### Issue: Firebase initialization fails
**Solution:**
- Check that firebase_options.dart has the correct values
- Run: `flutterfire configure --project=cn-tech-movies`
- Ensure Firebase Core dependency is in pubspec.yaml

### Issue: "Permission denied" when writing to Firestore
**Solution:**
- Check Firestore security rules (see Step 3)
- Ensure user is authenticated (check `request.auth.uid`)
- Check user ID matches document path

### Issue: "Too many requests from IP address"
**Solution:**
- Wait 5-10 minutes
- Use a different network/VPN
- Check Firebase quota limits in Console → Quotas

### Issue: Web app config not found
**Solution:**
1. Firebase Console → Project Settings
2. Scroll to "Your apps"
3. Click the web app → "Config"
4. Copy credentials

---

## Files Configuration

### firebase.json
Already created with:
- Firestore rules
- Realtime Database rules
- Authentication configuration

### .firebaserc
Created with project reference:
```json
{
  "projects": {
    "default": "cn-tech-movies"
  }
}
```

### firestore.rules
Security rules downloaded from Firebase Console

### firestore.indexes.json
Index definitions for Firestore

---

## Next Steps

1. ✅ Firebase project created
2. ✅ Flutter configured with firebase_options.dart
3. ✅ Authentication methods enabled
4. ✅ Firestore rules set
5. → **Run app and test sign-up/login**
6. → **Test lesson completion and data sync**
7. → **Deploy to Firebase Hosting (optional)**

---

## Deploy to Firebase Hosting (Optional)

```bash
# Build Flutter web
flutter build web --release

# Deploy to Firebase
export PATH="$PATH:$HOME/.npm-global/bin:$PATH"
firebase deploy

# Your app will be at:
# https://cn-tech-movies.web.app
```

---

## Commands Cheat Sheet

```bash
# Set paths
export PATH="$PATH:$HOME/.pub-cache/bin:$HOME/.npm-global/bin"

# Firebase CLI
firebase login
firebase init
firebase emulators:start
firebase deploy

# FlutterFire
flutterfire configure --project=cn-tech-movies

# Flutter
flutter clean
flutter pub get
flutter run
flutter build web --release
```

---

**Your Codify app is now configured with Firebase!** 🎉

Test it by running `flutter run` and creating an account.
