enum ExecutionStatus { idle, running, success, error, timeout }

class SubmissionModel {
  final String subId;
  final String userId;
  final String lessonId;
  final String languageId;
  final String codeText;
  final String output;
  final String? errorMessage;
  final ExecutionStatus status;
  final int durationMs;
  final DateTime timestamp;

  const SubmissionModel({
    required this.subId,
    required this.userId,
    required this.lessonId,
    required this.languageId,
    required this.codeText,
    this.output = '',
    this.errorMessage,
    this.status = ExecutionStatus.idle,
    this.durationMs = 0,
    required this.timestamp,
  });

  SubmissionModel copyWith({
    String? output,
    String? errorMessage,
    ExecutionStatus? status,
    int? durationMs,
  }) => SubmissionModel(
    subId: subId,
    userId: userId,
    lessonId: lessonId,
    languageId: languageId,
    codeText: codeText,
    output: output ?? this.output,
    errorMessage: errorMessage ?? this.errorMessage,
    status: status ?? this.status,
    durationMs: durationMs ?? this.durationMs,
    timestamp: timestamp,
  );
}
