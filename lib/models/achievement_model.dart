class AchievementModel {
  final String achvId;
  final String name;
  final String description;
  final String icon;
  final int requiredPoints;

  const AchievementModel({
    required this.achvId,
    required this.name,
    required this.description,
    required this.icon,
    this.requiredPoints = 0,
  });

  factory AchievementModel.fromMap(Map<String, dynamic> map, String id) =>
      AchievementModel(
        achvId: id,
        name: map['name'] ?? '',
        description: map['description'] ?? '',
        icon: map['icon'] ?? '🏆',
        requiredPoints: (map['requiredPoints'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
    'name': name,
    'description': description,
    'icon': icon,
    'requiredPoints': requiredPoints,
  };
}

class SeedAchievements {
  static const List<AchievementModel> all = [
    AchievementModel(
      achvId: 'first-lesson',
      name: 'First Step',
      description: 'Complete your first lesson',
      icon: '🚀',
      requiredPoints: 10,
    ),
    AchievementModel(
      achvId: 'quiz-master',
      name: 'Quiz Master',
      description: 'Answer 5 quizzes correctly',
      icon: '🎯',
      requiredPoints: 100,
    ),
    AchievementModel(
      achvId: 'streak-7',
      name: '7-Day Streak',
      description: 'Log in 7 days in a row',
      icon: '🔥',
      requiredPoints: 0,
    ),
    AchievementModel(
      achvId: 'python-beginner',
      name: 'Pythonista',
      description: 'Complete all Python beginner lessons',
      icon: '🐍',
      requiredPoints: 50,
    ),
    AchievementModel(
      achvId: 'points-500',
      name: 'High Scorer',
      description: 'Earn 500 points',
      icon: '⭐',
      requiredPoints: 500,
    ),
  ];
}
