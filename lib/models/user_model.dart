import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String userId;
  final String name;
  final String email;
  final String bio;
  final String? avatarUrl;
  final String role; // 'learner' | 'instructor'
  final int totalPoints;
  final int streakDays;
  final List<String> completedLessonIds;
  final List<String> completedQuizIds;
  final List<String> earnedAchievementIds;
  final DateTime createdAt;
  final DateTime? lastActiveDate;

  const UserModel({
    required this.userId,
    required this.name,
    required this.email,
    this.bio = '',
    this.avatarUrl,
    this.role = 'learner',
    this.totalPoints = 0,
    this.streakDays = 0,
    this.completedLessonIds = const [],
    this.completedQuizIds = const [],
    this.earnedAchievementIds = const [],
    required this.createdAt,
    this.lastActiveDate,
  });

  UserModel copyWith({
    String? name,
    String? bio,
    String? avatarUrl,
    int? totalPoints,
    int? streakDays,
    List<String>? completedLessonIds,
    List<String>? completedQuizIds,
    List<String>? earnedAchievementIds,
    DateTime? lastActiveDate,
  }) => UserModel(
    userId: userId,
    name: name ?? this.name,
    email: email,
    bio: bio ?? this.bio,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    role: role,
    totalPoints: totalPoints ?? this.totalPoints,
    streakDays: streakDays ?? this.streakDays,
    completedLessonIds: completedLessonIds ?? this.completedLessonIds,
    completedQuizIds: completedQuizIds ?? this.completedQuizIds,
    earnedAchievementIds: earnedAchievementIds ?? this.earnedAchievementIds,
    createdAt: createdAt,
    lastActiveDate: lastActiveDate ?? this.lastActiveDate,
  );

  factory UserModel.fromMap(Map<String, dynamic> map, String id) => UserModel(
    userId: map['userId'] ?? id,
    name: map['name'] ?? '',
    email: map['email'] ?? '',
    bio: map['bio'] ?? '',
    avatarUrl: map['avatarUrl'],
    role: map['role'] ?? 'learner',
    totalPoints: (map['totalPoints'] as num?)?.toInt() ?? 0,
    streakDays: (map['streakDays'] as num?)?.toInt() ?? 0,
    completedLessonIds: List<String>.from(
      map['completedLessonIds'] ?? const [],
    ),
    completedQuizIds: List<String>.from(map['completedQuizIds'] ?? const []),
    earnedAchievementIds: List<String>.from(
      map['earnedAchievementIds'] ?? const [],
    ),
    createdAt: _parseDateTime(map['createdAt']),
    lastActiveDate: _parseNullableDateTime(map['lastActiveDate']),
  );

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'name': name,
    'email': email,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'role': role,
    'totalPoints': totalPoints,
    'streakDays': streakDays,
    'completedLessonIds': completedLessonIds,
    'completedQuizIds': completedQuizIds,
    'earnedAchievementIds': earnedAchievementIds,
    'createdAt': createdAt.toIso8601String(),
    'lastActiveDate': lastActiveDate?.toIso8601String(),
  };

  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  static DateTime? _parseNullableDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }
}
