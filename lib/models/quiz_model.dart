enum QuizType { multipleChoice, fillInBlank, codeOutput }

class QuizOption {
  final String id;
  final String text;
  const QuizOption({required this.id, required this.text});
  factory QuizOption.fromMap(Map<String, dynamic> m) =>
      QuizOption(id: m['id'] ?? m['optionId'] ?? '', text: m['text'] ?? '');
  Map<String, dynamic> toMap() => {'id': id, 'text': text};
}

class QuizModel {
  final String quizId;
  final String lessonId;
  final String question;
  final QuizType type;
  final List<QuizOption> options;
  final String correctOptionId;
  final String explanation;
  final int points;

  const QuizModel({
    required this.quizId,
    required this.lessonId,
    required this.question,
    this.type = QuizType.multipleChoice,
    this.options = const [],
    required this.correctOptionId,
    this.explanation = '',
    this.points = 20,
  });

  factory QuizModel.fromMap(Map<String, dynamic> map, String id) => QuizModel(
    quizId: id,
    lessonId: map['lessonId'] ?? '',
    question: map['question'] ?? map['description'] ?? map['title'] ?? '',
    type: QuizType.values.firstWhere(
      (e) => e.name == (map['type'] ?? 'multipleChoice'),
      orElse: () => QuizType.multipleChoice,
    ),
    options: (map['options'] as List? ?? const [])
        .map((o) => QuizOption.fromMap(Map<String, dynamic>.from(o as Map)))
        .toList(),
    correctOptionId: map['correctOptionId'] ?? '',
    explanation: map['explanation'] ?? '',
    points: (map['points'] as num?)?.toInt() ?? 20,
  );

  Map<String, dynamic> toMap() => {
    'lessonId': lessonId,
    'question': question,
    'type': type.name,
    'options': options.map((option) => option.toMap()).toList(),
    'correctOptionId': correctOptionId,
    'explanation': explanation,
    'points': points,
  };
}

class SeedQuizzes {
  static List<QuizModel> get all => [
    const QuizModel(
      quizId: 'q-py-001',
      lessonId: 'py-001',
      question: 'Which function prints text to the screen in Python?',
      options: [
        QuizOption(id: 'a', text: 'echo()'),
        QuizOption(id: 'b', text: 'print()'),
        QuizOption(id: 'c', text: 'console.log()'),
        QuizOption(id: 'd', text: 'write()'),
      ],
      correctOptionId: 'b',
      explanation: "print() is Python's built-in function to display output.",
      points: 20,
    ),
    const QuizModel(
      quizId: 'q-py-002',
      lessonId: 'py-002',
      question: 'What keyword is used to store a value in Python?',
      options: [
        QuizOption(id: 'a', text: 'var'),
        QuizOption(id: 'b', text: 'let'),
        QuizOption(id: 'c', text: 'No keyword needed'),
        QuizOption(id: 'd', text: 'const'),
      ],
      correctOptionId: 'c',
      explanation:
          'Python does not require a keyword — just assign: name = "Alice".',
      points: 20,
    ),
    const QuizModel(
      quizId: 'q-js-001',
      lessonId: 'js-001',
      question: 'Which method outputs to the browser console in JavaScript?',
      options: [
        QuizOption(id: 'a', text: 'print()'),
        QuizOption(id: 'b', text: 'echo()'),
        QuizOption(id: 'c', text: 'console.log()'),
        QuizOption(id: 'd', text: 'document.write()'),
      ],
      correctOptionId: 'c',
      explanation: 'console.log() writes to the developer console.',
      points: 20,
    ),
  ];
}
