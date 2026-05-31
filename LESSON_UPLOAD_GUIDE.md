# Lesson Upload Guide

This document describes how to organize lesson plans for this app and how to upload them from the command line.

## 1. Firestore data model

The app expects lesson content in a `lessons` collection and quiz content in a `quizzes` collection.

### Lessons collection

Each Firestore doc in `lessons` should include:

- `title` — lesson title
- `description` — short lesson summary
- `languageId` — track name (`python`, `javascript`, `dart`, etc.)
- `contentMarkdown` — lesson body in Markdown
- `starterCode` — starter code shown in the editor
- `solutionCode` — expected final solution code
- `order` — integer ordering inside the language track
- `durationMinutes` — estimated read/practice time
- `points` — points earned when lesson completes
- `tags` — optional array of tags, e.g. `['basics', 'syntax']`

### Quizzes collection

Each Firestore doc in `quizzes` should include:

- `lessonId` — associated lesson document ID
- `question` — question text
- `options` — array of option objects
- `correctOptionId` — correct option ID
- `points` — points awarded for a correct answer

Example option object:

```json
{"optionId":"a","text":"print()"}
```

## 2. Lesson order and track flow

The app loads all lessons and orders them by the `order` field. The user sees lessons in ascending order within each `languageId` track.

Recommended approach:

- Use a stable lesson ID like `py-001`, `py-002`, `js-001`.
- Keep `languageId` consistent for each track.
- Set `order = 1, 2, 3, ...` for the learning path.

This makes the app behave like W3Schools-style ordered tracks.

## 3. Example lesson document

### Python lesson example

```json
{
  "title": "Hello, Python!",
  "description": "Write your first Python program.",
  "languageId": "python",
  "contentMarkdown": "## Welcome to Python 🐍\n\nPython is one of the most popular languages for beginners.\n\n```python\nprint(\"Hello, World!\")\n```\n",
  "starterCode": "print(\"Hello, World!\")",
  "solutionCode": "print(\"Hello, World!\")",
  "order": 1,
  "durationMinutes": 5,
  "points": 10,
  "tags": ["basics", "syntax"]
}
```

### Quiz example

```json
{
  "lessonId": "py-001",
  "question": "Which function prints text to the screen in Python?",
  "options": [
    {"optionId": "a", "text": "print()"},
    {"optionId": "b", "text": "input()"},
    {"optionId": "c", "text": "len()"}
  ],
  "correctOptionId": "a",
  "points": 5
}
```

## 4. Bash upload workflow

### Option A: manual upload via Firebase Console

1. Open Firebase console.
2. Go to Firestore Database.
3. Create a document in `lessons`.
4. Paste fields exactly as shown above.
5. Create matching quiz documents in `quizzes`.

### Option B: upload from bash using helper script

Use the helper script in `scripts/upload_lessons.sh` to upload a JSON file from the command line.

#### Requirements

- `python3`
- `pip install firebase-admin`
- A Firebase service account JSON key
- `GOOGLE_APPLICATION_CREDENTIALS` set to that key
- `PROJECT_ID` set to your Firebase project ID

#### Example command

```bash
bash scripts/upload_lessons.sh lessons.json quizzes.json
```

## 5. File format for uploads

Create two JSON files:

- `lessons.json` — array of lesson objects
- `quizzes.json` — array of quiz objects

Example `lessons.json`:

```json
[
  {
    "lessonId": "py-001",
    "title": "Hello, Python!",
    "description": "Write your first Python program.",
    "languageId": "python",
    "contentMarkdown": "## Welcome to Python 🐍\n\n...",
    "starterCode": "print(\"Hello, World!\")",
    "solutionCode": "print(\"Hello, World!\")",
    "order": 1,
    "durationMinutes": 5,
    "points": 10,
    "tags": ["basics", "syntax"]
  }
]
```

Example `quizzes.json`:

```json
[
  {
    "quizId": "quiz-py-001-1",
    "lessonId": "py-001",
    "question": "Which function prints text to the screen in Python?",
    "options": [
      {"optionId": "a", "text": "print()"},
      {"optionId": "b", "text": "input()"},
      {"optionId": "c", "text": "len()"}
    ],
    "correctOptionId": "a",
    "points": 5
  }
]
```

## 6. Recommended lesson plan template

Each lesson plan should include:

- `lessonId` — unique identifier
- `languageId` — track name
- `order` — position in the track
- `title` — lesson heading
- `description` — short summary
- `contentMarkdown` — detailed lesson text
- `starterCode` — sample code users edit
- `solutionCode` — final correct code
- `durationMinutes` — estimated completion time
- `points` — reward for completion
- `tags` — keywords to group lessons

## 7. How this app uses the data

- Lesson ordering: `order` field
- Track selection: `languageId`
- Quiz lookup: `AppState.quizzesForLesson(lessonId)`
- Completion state: `AppState.completeLesson(lessonId)`
- Points: `LessonModel.points` and quiz score

## 8. Notes

- Keep `lessonId` stable so quiz and progress records stay linked.
- If you change `languageId`, the lesson moves to a different track.
- Use the same `order` sequence per language to preserve learning flow.
