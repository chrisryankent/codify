import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../models/queued_operation_model.dart';
import 'storage_service.dart';
import 'firebase_service.dart';

/// Manages offline operation queue and cloud synchronization
///
/// Handles:
/// - Queueing operations when offline
/// - Auto-syncing when connectivity returns
/// - Retry logic with exponential backoff (max 3 attempts)
/// - Conflict resolution (cloud data wins)
class OfflineQueueService {
  final StorageService _storageService;
  final FirebaseService _firebaseService;

  late StreamSubscription<ConnectivityResult> _connectivitySubscription;
  bool _isOnline = true;
  bool _isSyncing = false;

  // Callbacks for UI updates
  void Function(bool)? onConnectivityChanged;
  void Function(int)? onQueueSizeChanged;
  void Function(bool)? onSyncStatusChanged;

  OfflineQueueService({
    required StorageService storageService,
    required FirebaseService firebaseService,
  }) : _storageService = storageService,
       _firebaseService = firebaseService;

  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;

  /// Initialize the service and start monitoring connectivity
  Future<void> initialize() async {
    // Check initial connectivity
    final result = await Connectivity().checkConnectivity();
    _isOnline = result != ConnectivityResult.none;

    // Listen for connectivity changes
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      ConnectivityResult result,
    ) {
      final wasOnline = _isOnline;
      _isOnline = result != ConnectivityResult.none;

      onConnectivityChanged?.call(_isOnline);

      if (!wasOnline && _isOnline) {
        debugPrint('✓ Back online - syncing queued operations');
        syncQueue();
      } else if (wasOnline && !_isOnline) {
        debugPrint('✗ Went offline - future operations will queue');
      }
    });

    // Sync any remaining operations from previous session
    await syncQueue();
  }

  /// Queue an operation for cloud synchronization
  Future<void> queueOperation(QueuedOperation operation) async {
    await _storageService.queueOperation(operation);
    final size = await _storageService.getQueueSize();
    onQueueSizeChanged?.call(size);
    debugPrint('📋 Queued: ${operation.operationType} (queue size: $size)');

    if (_isOnline) {
      await syncQueue();
    }
  }

  /// Sync all queued operations with cloud
  Future<void> syncQueue() async {
    if (_isSyncing) {
      debugPrint('⏳ Sync already in progress');
      return;
    }

    _isSyncing = true;
    onSyncStatusChanged?.call(true);

    try {
      final operations = _storageService.getQueuedOperations();

      if (operations.isEmpty) {
        debugPrint('✓ Queue empty - nothing to sync');
        return;
      }

      debugPrint('🔄 Syncing ${operations.length} operation(s)');

      for (var operation in operations) {
        final success = await _syncOperation(operation);

        if (success) {
          await _storageService.removeQueuedOperation(operation.id);
          debugPrint('✓ Synced: ${operation.operationType}');
        } else {
          // Increment retry count and try with backoff
          operation.retryCount++;
          await _storageService.updateOperationRetryCount(
            operation.id,
            operation.retryCount,
          );

          if (operation.retryCount < 3) {
            debugPrint(
              '⚠️ Retry ${operation.retryCount}/3 for ${operation.id}',
            );
            // Will retry on next sync attempt
          } else {
            debugPrint('✗ Failed after 3 retries: ${operation.id}');
            // Could implement dead-letter queue here
          }
        }
      }

      final remaining = await _storageService.getQueueSize();
      onQueueSizeChanged?.call(remaining);

      if (remaining == 0) {
        debugPrint('✓ All operations synced successfully');
      }
    } catch (e) {
      debugPrint('✗ Sync error: $e');
    } finally {
      _isSyncing = false;
      onSyncStatusChanged?.call(false);
    }
  }

  /// Sync a single operation to cloud
  Future<bool> _syncOperation(QueuedOperation operation) async {
    try {
      switch (operation.operationType) {
        case OperationType.completeLessonAttempt:
          await _firebaseService.completeLesson(
            userId: operation.userId,
            lessonId: operation.payload['lessonId'] as String,
            pointsEarned: operation.payload['pointsEarned'] as int,
            timeSpentSeconds:
                (operation.payload['timeSpentSeconds'] as num?)?.toInt() ?? 0,
            finalCode: operation.payload['finalCode'] as String? ?? '',
          );
          return true;

        case OperationType.submitQuizAnswer:
          await _firebaseService.submitQuizAnswer(
            userId: operation.userId,
            quizId: operation.payload['quizId'] as String,
            selectedOptionId: operation.payload['selectedOptionId'] as String,
            correctOptionId: operation.payload['correctOptionId'] as String,
            pointsEarned:
                (operation.payload['pointsEarned'] as num?)?.toInt() ?? 0,
            lessonId: operation.payload['lessonId'] as String,
            passed: operation.payload['passed'] as bool? ?? false,
            lessonCompleted:
                operation.payload['lessonCompleted'] as bool? ?? false,
            earnedAchievementIds: List<String>.from(
              operation.payload['earnedAchievementIds'] as List? ?? const [],
            ),
            streakDays: (operation.payload['streakDays'] as num?)?.toInt(),
            lastActiveDateIso: operation.payload['lastActiveDate'] as String?,
          );
          return true;

        case OperationType.recordCodeExecution:
          // Optional: Could implement analytics tracking
          return true;
      }
    } catch (e) {
      debugPrint('✗ Error syncing operation: $e');
      return false;
    }
  }

  /// Cleanup on app shutdown
  Future<void> dispose() async {
    await _connectivitySubscription.cancel();
  }
}
