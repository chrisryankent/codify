class AppConstants {
  static const String appName = 'Codify';
  static const String appVersion = '1.0.0';
  static const String codeRunnerBaseUrl = String.fromEnvironment(
    'CODE_RUNNER_BASE_URL',
    defaultValue: '',
  );
  static const int codeExecutionTimeoutSeconds = 30;
  static const int pointsPerLesson = 10;
  static const int pointsPerQuiz = 20;
  static const int streakBonusPoints = 5;
}

class SupportedLanguages {
  static const List<Map<String, String>> all = [
    // Web & Front-end
    {'id': 'js', 'name': 'JavaScript', 'icon': 'JS', 'category': 'Web'},
    {'id': 'typescript', 'name': 'TypeScript', 'icon': 'TS', 'category': 'Web'},
    {'id': 'php', 'name': 'PHP', 'icon': 'PHP', 'category': 'Web'},
    {'id': 'html', 'name': 'HTML', 'icon': 'HM', 'category': 'Web'},

    // Scripting & Data
    {'id': 'python', 'name': 'Python', 'icon': '🐍', 'category': 'Scripting'},
    {'id': 'ruby', 'name': 'Ruby', 'icon': '💎', 'category': 'Scripting'},
    {'id': 'perl', 'name': 'Perl', 'icon': 'PL', 'category': 'Scripting'},
    {'id': 'lua', 'name': 'Lua', 'icon': '🌙', 'category': 'Scripting'},
    {'id': 'r', 'name': 'R', 'icon': 'R', 'category': 'Data'},
    {'id': 'sql', 'name': 'SQL', 'icon': '🗄️', 'category': 'Data'},

    // Back-end
    {'id': 'java', 'name': 'Java', 'icon': '☕', 'category': 'Back-end'},
    {'id': 'go', 'name': 'Go', 'icon': 'Go', 'category': 'Back-end'},
    {'id': 'csharp', 'name': 'C#', 'icon': 'C#', 'category': 'Back-end'},
    {'id': 'swift', 'name': 'Swift', 'icon': '🍎', 'category': 'Back-end'},
    {'id': 'kotlin', 'name': 'Kotlin', 'icon': 'KT', 'category': 'Back-end'},

    // Systems & Low-level
    {'id': 'cpp', 'name': 'C++', 'icon': '⚙️', 'category': 'Systems'},
    {'id': 'c', 'name': 'C', 'icon': 'C', 'category': 'Systems'},
    {'id': 'rust', 'name': 'Rust', 'icon': 'Rs', 'category': 'Systems'},
    {'id': 'bash', 'name': 'Bash', 'icon': '💻', 'category': 'Systems'},
    {'id': 'assembly', 'name': 'Assembly', 'icon': 'ASM', 'category': 'Systems'},

    // JVM & Functional
    {'id': 'scala', 'name': 'Scala', 'icon': 'SC', 'category': 'Functional'},
    {'id': 'clojure', 'name': 'Clojure', 'icon': 'CL', 'category': 'Functional'},
    {'id': 'haskell', 'name': 'Haskell', 'icon': 'HS', 'category': 'Functional'},
    {'id': 'lisp', 'name': 'Lisp', 'icon': 'LSP', 'category': 'Functional'},

    // Other
    {'id': 'dart', 'name': 'Dart', 'icon': '🎯', 'category': 'Other'},
    {'id': 'groovy', 'name': 'Groovy', 'icon': 'GR', 'category': 'Other'},
    {'id': 'elixir', 'name': 'Elixir', 'icon': 'EX', 'category': 'Other'},
    {'id': 'erlang', 'name': 'Erlang', 'icon': 'ER', 'category': 'Other'},
    {'id': 'fsharp', 'name': 'F#', 'icon': 'F#', 'category': 'Other'},
    {'id': 'nim', 'name': 'Nim', 'icon': 'NM', 'category': 'Other'},
    {'id': 'julia', 'name': 'Julia', 'icon': 'JL', 'category': 'Other'},
    {'id': 'crystal', 'name': 'Crystal', 'icon': '💠', 'category': 'Other'},
  ];
}
