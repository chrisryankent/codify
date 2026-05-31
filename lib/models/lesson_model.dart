class LessonModel {
  final String lessonId;
  final String title;
  final String description;
  final String languageId;
  final String contentMarkdown;
  final String starterCode;
  final String solutionCode;
  final int order;
  final int durationMinutes;
  final int points;
  final List<String> tags;

  const LessonModel({
    required this.lessonId,
    required this.title,
    required this.description,
    required this.languageId,
    required this.contentMarkdown,
    this.starterCode = '',
    this.solutionCode = '',
    required this.order,
    this.durationMinutes = 10,
    this.points = 10,
    this.tags = const [],
  });

  factory LessonModel.fromMap(Map<String, dynamic> map, String id) =>
      LessonModel(
        lessonId: id,
        title: map['title'] ?? '',
        description: map['description'] ?? '',
        languageId: map['languageId'] ?? '',
        contentMarkdown: map['contentMarkdown'] ?? '',
        starterCode: map['starterCode'] ?? '',
        solutionCode: map['solutionCode'] ?? '',
        order: map['order'] ?? 0,
        durationMinutes: map['durationMinutes'] ?? 10,
        points: map['points'] ?? 10,
        tags: List<String>.from(map['tags'] ?? []),
      );

  Map<String, dynamic> toMap() => {
    'title': title,
    'description': description,
    'languageId': languageId,
    'contentMarkdown': contentMarkdown,
    'starterCode': starterCode,
    'solutionCode': solutionCode,
    'order': order,
    'durationMinutes': durationMinutes,
    'points': points,
    'tags': tags,
  };
}

// ── Seed data so the app works without a backend ────────────────────────────
class SeedLessons {
  static List<LessonModel> get all => [
    const LessonModel(
      lessonId: 'py-001',
      title: 'Hello, Python!',
      description: 'Write your first Python program.',
      languageId: 'python',
      order: 1,
      contentMarkdown: """
## Welcome to Python 🐍

Python is one of the most popular languages for beginners.  
It reads almost like plain English, making it great to learn first.

### Your first program

The `print()` function outputs text to the screen:

```python
print("Hello, World!")
```

**Try it!** Edit the code below and press **Run**.
""",
      starterCode: 'print("Hello, World!")',
      solutionCode: 'print("Hello, World!")',
      points: 10,
    ),
    const LessonModel(
      lessonId: 'py-002',
      title: 'Variables & Types',
      description: 'Store data in variables.',
      languageId: 'python',
      order: 2,
      contentMarkdown: """
## Variables in Python

A **variable** stores a value so you can reuse it later.

```python
name = "Alice"
age  = 25
gpa  = 3.8
is_student = True

print(name, age)
```

Python infers the type automatically — no need to declare it.
""",
      starterCode: '''name = "Alice"
age = 25
print(name, age)''',
      solutionCode: '''name = "Alice"
age = 25
print(name, age)''',
      points: 10,
    ),
    const LessonModel(
      lessonId: 'py-003',
      title: 'If / Else',
      description: 'Make decisions in your code.',
      languageId: 'python',
      order: 3,
      contentMarkdown: """
## Conditionals

Use `if` / `elif` / `else` to branch:

```python
score = 85
if score >= 90:
    print("A")
elif score >= 75:
    print("B")
else:
    print("C")
```

Indentation matters in Python!
""",
      starterCode: '''score = 85
if score >= 90:
    print("A")
elif score >= 75:
    print("B")
else:
    print("C")''',
      solutionCode: '''score = 85
if score >= 90:
    print("A")
elif score >= 75:
    print("B")
else:
    print("C")''',
      points: 15,
    ),
    const LessonModel(
      lessonId: 'js-001',
      title: 'Hello, JavaScript!',
      description: 'Write your first JS program.',
      languageId: 'js',
      order: 1,
      contentMarkdown: """
## Welcome to JavaScript 🟨

JavaScript runs in every browser and powers the web.

```javascript
console.log("Hello, World!");
```

`console.log()` prints to the output panel.
""",
      starterCode: 'console.log("Hello, World!");',
      solutionCode: 'console.log("Hello, World!");',
      points: 10,
    ),
    const LessonModel(
      lessonId: 'js-002',
      title: 'Variables: let & const',
      description: 'Modern variable declarations.',
      languageId: 'js',
      order: 2,
      contentMarkdown: """
## Declaring Variables

Use `const` for values that won't change, `let` for those that will:

```javascript
const name = "Alice";
let age = 25;
age = 26; // ok — let can be reassigned
console.log(name, age);
```

Avoid `var` in modern JS.
""",
      starterCode: '''const name = "Alice";
let age = 25;
console.log(name, age);''',
      solutionCode: '''const name = "Alice";
let age = 25;
console.log(name, age);''',
      points: 10,
    ),
  ];
}
