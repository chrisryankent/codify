/// Operation types that can be queued for offline/async processing
enum OperationType {
  completeLessonAttempt,  // User completed a lesson → earn points
  submitQuizAnswer,       // User answered a quiz question → earn points
  recordCodeExecution,    // User ran code → optional analytics
}

/// A user action queued for later cloud synchronization
///
/// When user completes an action offline:
/// 1. Update local state immediately (instant feedback)
/// 2. Create QueuedOperation with action details
/// 3. Save to local storage
/// 4. When online: sync to Firebase and remove from queue
class QueuedOperation {
  final String id;                    // Unique operation ID (for deduplication)
  final OperationType operationType;  // What action to sync
  final String userId;                // Which user performed this
  final String lessonId;              // Associated lesson (if applicable)
  final Map<String, dynamic> payload; // Extra data (points, quiz answers, etc)
  final DateTime createdAt;           // When this operation was queued
  int retryCount;                     // How many times sync attempted

  QueuedOperation({
    required this.id,
    required this.operationType,
    required this.userId,
    required this.lessonId,
    required this.payload,
    DateTime? createdAt,
    this.retryCount = 0,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Convert to JSON-serializable map for storage
  Map<String, dynamic> toMap() => {
    'id': id,
    'operationType': operationType.toString().split('.').last,
    'userId': userId,
    'lessonId': lessonId,
    'payload': payload,
    'createdAt': createdAt.toIso8601String(),
    'retryCount': retryCount,
  };

  /// Reconstruct from stored map
  factory QueuedOperation.fromMap(Map<String, dynamic> map) {
    return QueuedOperation(
      id: map['id'] as String,
      operationType: _parseOperationType(map['operationType'] as String),
      userId: map['userId'] as String,
      lessonId: map['lessonId'] as String,
      payload: Map<String, dynamic>.from(map['payload'] as Map),
      createdAt: DateTime.parse(map['createdAt'] as String),
      retryCount: map['retryCount'] as int? ?? 0,
    );
  }

  /// Parse operation type from string (enum name)
  static OperationType _parseOperationType(String value) {
    return OperationType.values.firstWhere(
      (e) => e.toString().split('.').last == value,
      orElse: () => OperationType.completeLessonAttempt,
    );
  }

  @override
  String toString() =>
      'QueuedOperation($operationType, lessonId: $lessonId, retries: $retryCount)';
}
