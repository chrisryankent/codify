# Firebase Setup Guide for Codify

## Step 1: Firebase Console Project Creation

Follow these steps in Firebase Console (https://console.firebase.google.com):

### 1.1 Create New Project
1. Go to https://console.firebase.google.com
2. Click "Add project"
3. Name: **Codify**
4. Analytics: Enable/Disable (optional)
5. Create project

### 1.2 Create Web App
1. In project dashboard, click "</> Web" (Web app icon)
2. App name: **codify-web**
3. Check "Also setup Firebase Hosting for this app"
4. Click "Register app"
5. **Copy the Firebase config** (you'll need it)

### 1.3 Enable Authentication
1. Left sidebar → Authentication → Get Started
2. Enable: **Email/Password**
   - Allow password sign-up
   - Email enumeration protection: OFF (for testing)
3. Users tab: Will show registered users after testing

### 1.4 Create Firestore Database
1. Left sidebar → Firestore Database
2. Click "Create database"
3. **Location:** us-central1 (or closest to you)
4. **Start in test mode** (for development)

### 1.5 Set Firestore Security Rules
In Firestore → Rules tab:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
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

## Step 2: Local Firebase Init

```bash
cd /home/chriskent/Desktop/codify
export PATH="$HOME/.npm-global/bin:$PATH"
firebase init
```

Select:
- Firestore
- Authentication
- Hosting (optional)
- Use existing project: Select "Codify"
- Public directory: "build/web"

## Step 3: Configure Flutter for Firebase

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Select your Codify project and platforms (Android, iOS, Web).

## Step 4: Update main.dart

```dart
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final appState = AppState();
  await appState.initialize();
  runApp(MyApp(appState: appState));
}
```

## Step 5: Test Firebase Connection

Run the app and create a test user. Check Firebase Console → Firestore to see the user document created!

---

See full guide for detailed implementation and troubleshooting.
