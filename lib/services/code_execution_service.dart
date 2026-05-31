import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/submission_model.dart';
import '../utils/constants.dart';

/// Submits user code to the sandboxed backend runner (Piston API or custom backend).
class CodeExecutionService {
  static const String pistonApiUrl = 'https://emkc.org/api/v2/piston/execute';
  static const String pistonApiToken = String.fromEnvironment(
    'PISTON_API_TOKEN',
    defaultValue: '',
  );

  final http.Client _client;

  CodeExecutionService({http.Client? client})
    : _client = client ?? http.Client();

  Future<SubmissionModel> runCode({
    required String subId,
    required String userId,
    required String lessonId,
    required String languageId,
    required String code,
    int timeoutSeconds = 30,
  }) async {
    final sub = SubmissionModel(
      subId: subId,
      userId: userId,
      lessonId: lessonId,
      languageId: languageId,
      codeText: code,
      status: ExecutionStatus.running,
      timestamp: DateTime.now(),
    );

    // Use Piston API by default, or custom backend if configured
    final baseUrl = AppConstants.codeRunnerBaseUrl.isNotEmpty
        ? AppConstants.codeRunnerBaseUrl
        : pistonApiUrl;

    return _executePiston(sub, languageId, code, baseUrl, timeoutSeconds);
  }

  Future<SubmissionModel> _executePiston(
    SubmissionModel sub,
    String languageId,
    String code,
    String baseUrl,
    int timeoutSeconds,
  ) async {
    try {
      final pistonLanguage = _mapLanguageToPiston(languageId);

      final payload = {
        'language': pistonLanguage,
        'version': '*',
        'files': [
          {
            'name': 'main.${_getFileExtension(pistonLanguage)}',
            'content': code,
          },
        ],
        'stdin': '',
      };

      final response = await _client
          .post(
            Uri.parse(baseUrl),
            headers: {
              'Content-Type': 'application/json',
              if (pistonApiToken.isNotEmpty)
                'Authorization': 'Bearer $pistonApiToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: timeoutSeconds + 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final result = data['run'] as Map<String, dynamic>? ?? {};
        final compile = data['compile'] as Map<String, dynamic>? ?? {};

        final output = result['output']?.toString() ?? '';
        final stdout = result['stdout']?.toString() ?? '';
        final stderr = result['stderr']?.toString() ?? '';
        final compileOutput = compile['output']?.toString() ?? '';
        final compileError = compile['stderr']?.toString() ?? '';
        final runCode = result['code'];
        final hasRuntimeError = runCode is int && runCode != 0;
        final errorMessage = [
          compileError,
          compileOutput,
          stderr,
        ].where((part) => part.trim().isNotEmpty).join('\n').trim();

        if (errorMessage.isNotEmpty || hasRuntimeError) {
          return sub.copyWith(
            output: output.isNotEmpty ? output : stdout,
            errorMessage: errorMessage.isNotEmpty
                ? errorMessage
                : 'Program exited with code $runCode.',
            status: ExecutionStatus.error,
            durationMs: _parseWallMs(result['wall']),
          );
        }

        final visibleOutput = output.isNotEmpty ? output : stdout;
        return sub.copyWith(
          output: visibleOutput.isNotEmpty
              ? visibleOutput
              : 'Code executed successfully (no output).',
          status: ExecutionStatus.success,
          durationMs: _parseWallMs(result['wall']),
        );
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        return _buildErrorSubmission(
          sub,
          'Piston requires authorization for this public API. Add a PISTON_API_TOKEN build define or set CODE_RUNNER_BASE_URL to your own runner.',
        );
      } else {
        return _buildErrorSubmission(
          sub,
          'Code runner returned status ${response.statusCode}. Please try again.',
        );
      }
    } on TimeoutException {
      return _buildErrorSubmission(
        sub,
        'Code execution timed out after $timeoutSeconds seconds.',
        status: ExecutionStatus.timeout,
      );
    } catch (e) {
      return _buildErrorSubmission(
        sub,
        'Error executing code: ${e.toString()}',
      );
    }
  }

  int _parseWallMs(Object? value) {
    if (value == null) return 0;
    final parsed = double.tryParse(value.toString().replaceAll('s', ''));
    if (parsed == null) return 0;
    return (parsed * 1000).round();
  }

  String _mapLanguageToPiston(String languageId) {
    const Map<String, String> langMap = {
      // Web & Front-end
      'javascript': 'javascript',
      'js': 'javascript',
      'typescript': 'typescript',
      'ts': 'typescript',
      'php': 'php',
      'html': 'html',

      // Scripting & Data
      'python': 'python',
      'py': 'python',
      'ruby': 'ruby',
      'rb': 'ruby',
      'perl': 'perl',
      'lua': 'lua',
      'r': 'r',
      'sql': 'sqlite3',

      // Back-end
      'java': 'java',
      'go': 'go',
      'csharp': 'csharp',
      'c#': 'csharp',
      'swift': 'swift',
      'kotlin': 'kotlin',
      'kt': 'kotlin',

      // Systems & Low-level
      'cpp': 'cpp',
      'c++': 'cpp',
      'c': 'c',
      'rust': 'rust',
      'rs': 'rust',
      'bash': 'bash',
      'shell': 'bash',
      'sh': 'bash',
      'assembly': 'nasm',
      'asm': 'nasm',

      // JVM & Functional
      'scala': 'scala',
      'clojure': 'clojure',
      'haskell': 'haskell',
      'lisp': 'lisp',

      // Other
      'dart': 'dart',
      'groovy': 'groovy',
      'elixir': 'elixir',
      'erlang': 'erlang',
      'fsharp': 'fsharp',
      'f#': 'fsharp',
      'nim': 'nim',
      'julia': 'julia',
      'crystal': 'crystal',
    };

    return langMap[languageId.toLowerCase()] ?? languageId.toLowerCase();
  }

  String _getFileExtension(String pistonLanguage) {
    const Map<String, String> extMap = {
      // Web & Front-end
      'javascript': 'js',
      'typescript': 'ts',
      'php': 'php',
      'html': 'html',

      // Scripting & Data
      'python': 'py',
      'ruby': 'rb',
      'perl': 'pl',
      'lua': 'lua',
      'r': 'r',
      'sqlite3': 'sql',

      // Back-end
      'java': 'java',
      'go': 'go',
      'csharp': 'cs',
      'swift': 'swift',
      'kotlin': 'kt',

      // Systems & Low-level
      'cpp': 'cpp',
      'c': 'c',
      'rust': 'rs',
      'bash': 'sh',
      'nasm': 'asm',

      // JVM & Functional
      'scala': 'scala',
      'clojure': 'clj',
      'haskell': 'hs',
      'lisp': 'lisp',

      // Other
      'dart': 'dart',
      'groovy': 'groovy',
      'elixir': 'exs',
      'erlang': 'erl',
      'fsharp': 'fs',
      'nim': 'nim',
      'julia': 'jl',
      'crystal': 'cr',
    };

    return extMap[pistonLanguage] ?? 'txt';
  }

  SubmissionModel _buildErrorSubmission(
    SubmissionModel sub,
    String message, {
    ExecutionStatus status = ExecutionStatus.error,
  }) {
    return sub.copyWith(
      output: '',
      errorMessage: message,
      status: status,
      durationMs: 0,
    );
  }
}
