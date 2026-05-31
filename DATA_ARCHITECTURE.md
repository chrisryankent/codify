# Data Persistence Architecture for Codify

## System Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                        CODIFY APP LAYERS                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │               UI LAYER (Flutter Widgets)                │  │
│  │  [LoginView] [HomeView] [ProfileView] [LessonView]    │  │
│  └──────────────────────────────────────────────────────────┘  │
│                            ↕ (notifies)                         │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │          STATE MANAGEMENT (Provider/ChangeNotifier)     │  │
│  │              [AppState in memory cache]                 │  │
│  │  • currentUser • lessons • achievements • selectedLang │  │
│  └──────────────────────────────────────────────────────────┘  │
│           ↕ (reads/writes)    ↗ (syncs)    ↖ (subscribes)      │
│  ┌──────────────────┐  ┌──────────────┐  ┌────────────────┐   │
│  │ Storage Service  │  │Firebase      │  │  Real-time     │   │
│  │(Local Cache -    │  │Service       │  │  Listeners     │   │
│  │SharedPref)       │  │(Cloud Sync)  │  │ (Firestore)    │   │
│  │                  │  │              │  │                │   │
│  │• User profile    │  │• Auth        │  │• Sync updates  │   │
│  │• Completed       │  │• Sync data   │  │• Merge changes │   │
│  │  lessons         │  │• Awards      │  │                │   │
│  │• Theme prefs     │  │• Validate    │  │                │   │
│  │• Language choice │  │              │  │                │   │
│  └──────────────────┘  └──────────────┘  └────────────────┘   │
│         (Instant)         (Network)          (Continuous)      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
                            ↕ (Internet)
                  ┌─────────────────────────┐
                  │   FIREBASE BACKEND      │
                  ├─────────────────────────┤
                  │ • Authentication        │
                  │ • Firestore Database    │
                  │ • Real-time Sync        │
                  │ • Cloud Functions       │
                  └─────────────────────────┘
```

---

## Data Flow Scenarios

### Scenario 1: User Completes Lesson (Online)

```
User taps "Run code" → Lesson completed
        │
        ↓
    AppState.completeLesson()
        │
        ├─→ 1. Update in-memory user state
        │       (instant visual feedback)
        │
        ├─→ 2. Save to local storage
        │       (survives app crash)
        │
        ├─→ 3. Queue for Firebase sync (if online)
        │       • Record completion
        │       • Add points
        │       • Update achievements
        │
        └─→ 4. Notify UI widgets
                (UI rebuilds with new stats)

Timeline:
  Local update: ~5ms   ← User sees feedback instantly
  Storage save: ~50ms  ← Durable even if crash
  Cloud sync:   ~1-2s  ← Background, non-blocking
```

### Scenario 2: User Completes Lesson (Offline)

```
No internet connection
        │
        ↓
    User completes lesson (button still works)
        │
        ├─→ 1. Update in-memory state (instant)
        │
        ├─→ 2. Save to local storage (persisted)
        │
        ├─→ 3. Queue for sync (waits for internet)
        │
        └─→ Show "Synced" checkmark when online
```

### Scenario 3: User Logs In (Offline-First)

```
User opens app and logs in
        │
        ├─→ Step 1: Load from local cache (FAST - 0ms)
        │          [Show cached user data immediately]
        │          ✓ User name
        │          ✓ Points (last known)
        │          ✓ Completed lessons
        │          ✓ Achievements
        │
        ├─→ Step 2: Attempt cloud sync (background)
        │          • Fetch latest from Firebase
        │          • Merge with local data
        │          • Cloud data takes precedence
        │
        ├─→ IF ONLINE:
        │  └─→ Step 3: Update UI with cloud data
        │            (user sees fresh stats)
        │
        └─→ IF OFFLINE:
           └─→ Step 3: Keep showing cached data
                      (user can continue learning)
```

### Scenario 4: User Has Multiple Devices

```
PHONE              CLOUD              TABLET
┌──────┐        ┌────────┐          ┌──────┐
│ 340  │ points │ Firebase│ points  │ 320  │
│      │        │ Database│         │      │
└──────┘        │ (Source │         └──────┘
               │  of Truth)│
                └────────┘

Timeline:
1. User completes lesson on PHONE
   - Phone: 340 → 350 (instant)
   - Cloud: 340 → 350 (sync)

2. User opens TABLET
   - Tablet: Fetches from cloud
   - Cloud: Has 350
   - Tablet: 320 → 350 (merged)

3. Tablet and Phone now in SYNC
   Both show: ✓ 350 points, latest completed lessons
```

---

## Data Structure: What Gets Synced

### Layer 1: User Profile
```
{
  userId: "user-abc123",
  name: "John Learner",
  email: "john@example.com",
  totalPoints: 450,
  streakDays: 5,
  completedLessonIds: ["py-001", "py-002", "js-001"],
  earnedAchievementIds: ["first-lesson", "quiz-master"],
  createdAt: "2026-04-01T10:00:00Z",
  updatedAt: "2026-04-12T15:30:00Z"
}

Storage: Local (SharedPreferences)
Sync: Every lesson/quiz completion, every 5 minutes
Priority: Cloud > Local (merge on conflict)
```

### Layer 2: Lesson Progress
```
{
  userId: "user-abc123",
  lessonId: "py-001",
  completedAt: "2026-04-10T14:20:00Z",
  attempts: 3,
  timeSpentSeconds: 1250,
  finalCode: "print('Hello!')",
  pointsEarned: 10,
  isCompleted: true
}

Storage: Cloud only (retrieved on demand)
Sync: On completion
Retrieval: Pull from cloud on login
```

### Layer 3: Quiz Responses
```
{
  userId: "user-abc123",
  quizId: "quiz-001",
  selectedOptionId: "opt-c",
  correctOptionId: "opt-c",
  isCorrect: true,
  pointsEarned: 25,
  respondedAt: "2026-04-12T09:15:00Z"
}

Storage: Cloud (analytics/history)
Sync: Immediately after submission
Retrieval: On quiz history view
```

### Layer 4: Achievements
```
{
  achvId: "first-lesson",
  name: "First Step",
  description: "Complete your first lesson",
  icon: "🚀",
  requiredPoints: 10,
  rarity: "common"
}

Storage: Both Local (metadata) + Cloud (user progress)
Local: Achievement definitions (SeedAchievements)
Cloud: Which user has earned which achievements
Sync: Auto-awarded when threshold met
```

---

## Synchronization Strategy

### Immediate Sync (Network Calls)
Triggered immediately when:
- ✅ User completes a lesson
- ✅ User submits a quiz
- ✅ Achievement threshold reached
- ✅ User profile updated

### Periodic Sync
Triggered every 5 minutes (or configurable):
- User data consistency check
- Pull latest achievements
- Verify points
- Check for any conflicts

### On-Demand Sync
Triggered when:
- ✅ User opens app (on login)
- ✅ User pulls to refresh
- ✅ User switches tabs
- ✅ App comes to foreground

### Real-Time Sync (Listeners)
Firestore listeners monitor:
- User profile changes (from other devices)
- Achievement unlocks
- Leaderboard updates
- Notifications

---

## Conflict Resolution

When user is offline then comes online:

```
SCENARIO: Different data on phone vs cloud

Cloud:     350 points, 5 completed lessons
Local:     360 points, 6 completed lessons (offline work)

RESOLUTION:
1. Pull cloud data (source of truth)
2. Check local for any new work (lessons completed offline)
3. Merge: Take MAX points, UNION lesson IDs
4. Result: 360 points, 6 lessons (keeps offline work)
5. Push merged result back to cloud
6. Sync complete ✓
```

---

## Recovery Scenarios

### App Crash
```
Progress saved in local storage → On restart, auto-load
User sees: ✓ Latest progress (no data loss)
```

### Network Failure
```
Queued changes in memory/disk → Retry on reconnect
User can: Continue learning offline
On reconnect: Auto-sync queued changes
```

### Local Storage Corruption
```
Firestore is source of truth → Fetch fresh copy
User sees: ✓ Data recovered from cloud
```

### Account on Multiple Devices
```
Device A: completes lesson 1
Device B: completes lesson 2
Cloud: Merges - both lessons marked complete
Both devices: Sync and see both completions
```

---

## Implementation Checklist

- [ ] Add Firebase dependencies to pubspec.yaml
  ```yaml
  firebase_core: ^2.24.0
  cloud_firestore: ^4.13.0
  firebase_auth: ^4.10.0
  ```

- [ ] Initialize Firebase in main.dart
  ```dart
  await Firebase.initializeApp();
  ```

- [ ] Create Firebase project
  - Enable Authentication (Email/Password)
  - Enable Firestore Database
  - Set security rules

- [ ] Implement FirebaseService
  - [x] Authentication methods
  - [x] User profile CRUD
  - [x] Lesson progress tracking
  - [x] Quiz answer recording
  - [x] Achievement checking

- [ ] Integrate with AppState
  - [ ] Load from local on startup
  - [ ] Sync with cloud on login
  - [ ] Save locally after every action
  - [ ] Queue for cloud sync
  - [ ] Handle offline gracefully

- [ ] Add real-time listeners
  - [ ] Watch user profile changes
  - [ ] Watch lesson progress
  - [ ] Auto-merge changes

- [ ] Test offline scenarios
  - [ ] Complete lesson without internet
  - [ ] Verify data persisted locally
  - [ ] Bring online, verify sync
  - [ ] Check cloud has new data

---

## Performance Tips

1. **Local Cache First** - Always read from SharedPreferences first for speed
2. **Background Sync** - Don't block UI during Firebase operations
3. **Batch Operations** - Use Firestore batch writes for multiple updates
4. **Index Firestore** - Create indexes for common queries
5. **Pagination** - Load quiz history/lessons in chunks, not all at once
6. **Lazy Loading** - Load lesson content only when needed
7. **Cache Invalidation** - Clear cache when user signs out

---

## Data Security

Firestore Security Rules:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Users can only read/write their own data
    match /users/{userId} {
      allow read, write: if request.auth.uid == userId;
    }

    // User progress is private
    match /userProgress/{document=**} {
      allow read, write: if request.auth.uid == resource.data.userId;
    }

    // Lessons are public (read-only)
    match /lessons/{document=**} {
      allow read: if true;
    }

    // Achievements are public (read-only)
    match /achievements/{document=**} {
      allow read: if true;
    }
  }
}
```

---

## Future Enhancements

1. **Offline Queue Manager** - Track which operations pending
2. **Conflict Resolution UI** - Show user when conflicts occur
3. **Analytics** - Track time spent, attempts, learning patterns
4. **Notifications** - Push alerts for achievements, reminders
5. **Leaderboards** - Real-time rankings across users
6. **Cloud Backup** - Periodic backup of user data
7. **Export Data** - Let users download their progress
