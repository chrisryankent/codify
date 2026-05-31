/// Local storage service using SharedPreferences for app data persistence.
library;

import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/user_model.dart';
import '../models/queued_operation_model.dart';

class StorageService {
  static const String _userKey = 'user_data';
  static const String _completedLessonsKey = 'completed_lessons';
  static const String _themeKey = 'dark_mode';
  static const String _languageKey = 'selected_language';
  static const String _queueKey = 'pending_operations';
  static const String _fontSizeKey = 'font_size';
  static const String _executionTimeoutKey = 'code_execution_timeout';
  static const String _lessonReminderKey = 'lesson_reminders_enabled';
  static const String _contentAlertKey = 'content_alerts_enabled';
  static const String _lessonTimerElapsedPrefix = 'lesson_timer_elapsed_';
  static const String _lessonTimerUpdatedPrefix = 'lesson_timer_updated_';

  late SharedPreferences _prefs;

  /// Initialize the storage service
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Save user data locally
  Future<void> saveUser(UserModel user) async {
    await _prefs.setString(_userKey, jsonEncode(user.toMap()));
  }

  /// Retrieve saved user data
  UserModel? getUser() {
    final data = _prefs.getString(_userKey);
    if (data == null) return null;
    final map = jsonDecode(data);
    return UserModel.fromMap(map, map['userId'] ?? 'unknown');
  }

  /// Clear user data (on logout)
  Future<void> clearUser() async {
    await _prefs.remove(_userKey);
    await _prefs.remove(_completedLessonsKey);
  }

  /// Save completed lessons list
  Future<void> saveCompletedLessons(List<String> lessonIds) async {
    await _prefs.setStringList(_completedLessonsKey, lessonIds);
  }

  /// Get completed lessons
  List<String> getCompletedLessons() {
    return _prefs.getStringList(_completedLessonsKey) ?? [];
  }

  /// Save theme preference
  Future<void> setDarkMode(bool isDark) async {
    await _prefs.setBool(_themeKey, isDark);
  }

  /// Get theme preference
  bool isDarkMode() {
    return _prefs.getBool(_themeKey) ?? true;
  }

  /// Save selected language filter
  Future<void> setSelectedLanguage(String languageId) async {
    await _prefs.setString(_languageKey, languageId);
  }

  /// Get selected language filter
  String? getSelectedLanguage() {
    return _prefs.getString(_languageKey);
  }

  /// Save font size preference
  Future<void> setFontSize(double fontSize) async {
    await _prefs.setDouble(_fontSizeKey, fontSize);
  }

  /// Get font size preference
  double getFontSize() {
    return _prefs.getDouble(_fontSizeKey) ?? 14.0;
  }

  /// Save code execution timeout preference
  Future<void> setCodeExecutionTimeout(int seconds) async {
    await _prefs.setInt(_executionTimeoutKey, seconds);
  }

  /// Get code execution timeout preference
  int getCodeExecutionTimeout() {
    return _prefs.getInt(_executionTimeoutKey) ?? 30;
  }

  Future<void> setLessonRemindersEnabled(bool enabled) async {
    await _prefs.setBool(_lessonReminderKey, enabled);
  }

  bool areLessonRemindersEnabled() {
    return _prefs.getBool(_lessonReminderKey) ?? true;
  }

  Future<void> setContentAlertsEnabled(bool enabled) async {
    await _prefs.setBool(_contentAlertKey, enabled);
  }

  bool areContentAlertsEnabled() {
    return _prefs.getBool(_contentAlertKey) ?? true;
  }

  Future<void> saveLessonTimerProgress(
    String lessonId,
    int elapsedSeconds,
  ) async {
    final safeElapsed = elapsedSeconds < 0 ? 0 : elapsedSeconds;
    await _prefs.setInt('$_lessonTimerElapsedPrefix$lessonId', safeElapsed);
    await _prefs.setString(
      '$_lessonTimerUpdatedPrefix$lessonId',
      DateTime.now().toIso8601String(),
    );
  }

  int getLessonTimerElapsed(String lessonId) {
    return _prefs.getInt('$_lessonTimerElapsedPrefix$lessonId') ?? 0;
  }

  DateTime? getLessonTimerUpdatedAt(String lessonId) {
    final value = _prefs.getString('$_lessonTimerUpdatedPrefix$lessonId');
    if (value == null) return null;
    return DateTime.tryParse(value);
  }

  Future<void> clearLessonTimerProgress(String lessonId) async {
    await _prefs.remove('$_lessonTimerElapsedPrefix$lessonId');
    await _prefs.remove('$_lessonTimerUpdatedPrefix$lessonId');
  }

  /// Clear all data
  Future<void> clearAll() async {
    await _prefs.clear();
  }

  /// Add an operation to the queue
  Future<void> queueOperation(QueuedOperation operation) async {
    final existing = _prefs.getStringList(_queueKey) ?? [];
    existing.add(jsonEncode(operation.toMap()));
    await _prefs.setStringList(_queueKey, existing);
  }

  /// Retrieve all queued operations
  List<QueuedOperation> getQueuedOperations() {
    final data = _prefs.getStringList(_queueKey) ?? [];
    return data
        .map((json) => QueuedOperation.fromMap(jsonDecode(json)))
        .toList();
  }

  /// Remove an operation from the queue (after successful sync)
  Future<void> removeQueuedOperation(String operationId) async {
    final existing = _prefs.getStringList(_queueKey) ?? [];
    existing.removeWhere((json) {
      final map = jsonDecode(json);
      return map['id'] == operationId;
    });
    await _prefs.setStringList(_queueKey, existing);
  }

  /// Update retry count for an operation
  Future<void> updateOperationRetryCount(
    String operationId,
    int retryCount,
  ) async {
    final existing = _prefs.getStringList(_queueKey) ?? [];
    final updated = existing.map((json) {
      final map = jsonDecode(json);
      if (map['id'] == operationId) {
        map['retryCount'] = retryCount;
        return jsonEncode(map);
      }
      return json;
    }).toList();
    await _prefs.setStringList(_queueKey, updated);
  }

  /// Get the total number of queued operations
  Future<int> getQueueSize() async {
    return _prefs.getStringList(_queueKey)?.length ?? 0;
  }

  /// Check if there are any offline changes queued
  Future<bool> hasOfflineChanges() async {
    return (await getQueueSize()) > 0;
  }

  /// Clear entire queue (on logout)
  Future<void> clearQueue() async {
    await _prefs.remove(_queueKey);
  }
}
