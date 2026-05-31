# 📱 Codify — Flutter Coding Learning App

A cross-platform mobile/web coding learning app built with Flutter, as designed in the Executive Summary.

---

## ✨ Features (MVP)

| Feature | Status |
|---|---|
| Multi-language support (Python, JS, Java, C++, SQL…) | ✅ |
| Interactive lessons with Markdown content | ✅ |
| Code editor with syntax highlighting | ✅ |
| Backend code execution (sandbox via REST) | ✅ (requires real backend) |
| Auto-graded quizzes (multiple choice) | ✅ |
| Progress tracking per user | ✅ |
| Gamification — points, streaks, achievements | ✅ |
| User auth (email/password) | ✅ (Firebase-backed) |
| Dark / Light theme toggle | ✅ |
| Firestore-backed lessons/quizzes/achievements | ✅ |

---

## 🏗 Architecture

```
Flutter App (Dart 3)
│
├── State Management  → Provider (ChangeNotifier)
├── Local Storage     → SharedPreferences
├── Auth              → Firebase Auth (wired in services/)
├── Database          → Cloud Firestore (wired in services/)
└── Code Execution    → REST → Docker/Lambda sandbox
```

### Folder Structure

```
lib/
├── main.dart                   # App entry, Provider setup, Navigator
├── models/
│   ├── user_model.dart
│   ├── lesson_model.dart       # + legacy seed classes (not used at runtime)
│   ├── quiz_model.dart         # + legacy seed classes (not used at runtime)
│   ├── achievement_model.dart  # + legacy seed classes (not used at runtime)
│   └── submission_model.dart
├── services/
│   └── code_execution_service.dart  # HTTP → sandbox backend
├── state/
│   └── app_state.dart          # All app-wide state
├── views/
│   ├── login_view.dart
│   ├── home_view.dart          # Language selector + lesson list
│   ├── lesson_view.dart        # Learn tab + Code editor tab
│   ├── quiz_view.dart          # Multiple-choice quiz
│   └── profile_view.dart       # Stats + achievements
├── widgets/
│   ├── language_chip.dart
│   ├── lesson_card.dart
│   └── achievement_badge.dart
└── utils/
    ├── constants.dart           # App constants + supported languages
    └── theme.dart               # Material 3 dark/light themes
```

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK ≥ 3.0
- Dart SDK ≥ 3.0

### Run

```bash
flutter pub get
flutter run
```

Firebase setup is required. The app now reads auth and learning content from Firebase instead of demo seed data.

### Connecting Firebase

1. Create a Firebase project at console.firebase.google.com
2. Add Android/iOS apps and download `google-services.json` / `GoogleService-Info.plist`
3. Run `flutterfire configure` and replace the placeholder values in `lib/firebase_options.dart`
4. Create the Firestore collections used by the app: `users`, `lessons`, `quizzes`, `achievements`, `userProgress`, and `quizResponses`

### Connecting the Code Execution Backend

Set `AppConstants.codeRunnerBaseUrl` in `lib/utils/constants.dart` to your backend URL. The app no longer simulates code execution when the backend is unavailable.

Expected API contract:

```
POST /execute
Body: { "language": "python", "code": "print('hi')", "timeout": 30 }
Response: { "output": "hi", "error": null, "durationMs": 120 }
```

See the Executive Summary for Docker/Lambda sandbox architecture options.

---

## 🗺 Roadmap

| Phase | Scope | Est. effort |
|---|---|---|
| **MVP (current)** | Python + JS, lessons, editor, quizzes, auth, progress | ~20 person-weeks |
| **Phase 2** | Java, C++, SQL; achievement notifications; offline sync | ~15 person-weeks |
| **Phase 3** | Social/forums, plagiarism check, app store release | ~15 person-weeks |

---

## 📦 Key Dependencies

| Package | Purpose |
|---|---|
| `flutter_code_editor` | Syntax-highlighted code editor |
| `flutter_markdown` | Render lesson content |
| `provider` | State management |
| `firebase_auth` | User authentication |
| `cloud_firestore` | Real-time data sync |
| `hive` | Local storage / offline cache |
| `dio` | HTTP client for code runner |
| `go_router` | Navigation |

---

## 🔐 Security Notes

- User code runs in an isolated Docker container or WASM sandbox on the backend
- Hard timeout of 30s per execution
- No network access inside sandboxes unless explicitly needed
- Tokens stored via `flutter_secure_storage`
- No secrets hardcoded in the app
