import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math' as math;
import '../state/app_state.dart';
import '../utils/theme.dart';
import '../utils/animation_constants.dart';
import '../models/achievement_model.dart';

class AnalyticsView extends StatefulWidget {
  final VoidCallback? onBack;

  const AnalyticsView({super.key, this.onBack});

  @override
  State<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<AnalyticsView>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: AnimationDurations.medium,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final syncedCompletedLessonIds = state.lessons
        .where((lesson) => state.isLessonCompleted(lesson.lessonId))
        .map((lesson) => lesson.lessonId)
        .toList();
    final totalLessons = state.lessons.length;
    final completedLessons = syncedCompletedLessonIds.length;
    final completedQuizzes = state.currentUser?.completedQuizIds.length ?? 0;
    final earnedAwards = state.currentUser?.earnedAchievementIds.length ?? 0;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Progress',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Synced from passed quizzes and completed lessons',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed:
                                widget.onBack ?? () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minHeight: 40,
                              minWidth: 40,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _SyncedSummaryCard(
                  totalPoints: state.currentUser?.totalPoints ?? 0,
                  completedLessons: completedLessons,
                  totalLessons: totalLessons,
                  completedQuizzes: completedQuizzes,
                  earnedAwards: earnedAwards,
                  progress: state.courseProgress,
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _AnalyticsCard(
                  title: 'Current XP',
                  subtitle:
                      'Live total from correct quiz answers and achievements',
                  child: _CurrentValuePanel(
                    icon: Icons.bolt_rounded,
                    value: '${state.currentUser?.totalPoints ?? 0}',
                    label: 'XP earned',
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _AnalyticsCard(
                  title: 'Learning Streak',
                  subtitle: 'Current synced streak value',
                  child: _CurrentValuePanel(
                    icon: Icons.local_fire_department_rounded,
                    value: '${state.currentUser?.streakDays ?? 0}',
                    label: 'days',
                    color: Colors.orange,
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            /*
            Historical points/streak charts need dated progress events. The app
            currently stores current totals, so the visible screen avoids fake
            trend lines until real event history exists.
            _AnalyticsCard(
              title: 'Points Progress',
              subtitle: 'Your XP journey over time',
              child: PointsProgressChart(
                    totalPoints: state.currentUser?.totalPoints ?? 0,
                    daysElapsed: _daysElapsed(state),
                  ),
            )
            */

            // Chart 3: Language Mastery
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _AnalyticsCard(
                  title: 'Language Mastery',
                  subtitle: 'Progress by programming language',
                  child: LanguageMasteryChart(
                    lessons: state.lessons,
                    completedIds: syncedCompletedLessonIds,
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // Chart 4: Course Completion
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _AnalyticsCard(
                  title: 'Course Completion',
                  subtitle:
                      '${(state.courseProgress * 100).toStringAsFixed(1)}% complete',
                  child: CourseCompletionChart(progress: state.courseProgress),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // Chart 5: Achievement Timeline
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _AnalyticsCard(
                  title: 'Achievement Timeline',
                  subtitle:
                      '${state.currentUser?.earnedAchievementIds.length ?? 0} milestones unlocked',
                  child: AchievementTimelineChart(
                    achievements: state.achievements,
                    earnedIds: state.currentUser?.earnedAchievementIds ?? [],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 30)),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _AnalyticsCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(
                  context,
                ).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _SyncedSummaryCard extends StatelessWidget {
  final int totalPoints;
  final int completedLessons;
  final int totalLessons;
  final int completedQuizzes;
  final int earnedAwards;
  final double progress;

  const _SyncedSummaryCard({
    required this.totalPoints,
    required this.completedLessons,
    required this.totalLessons,
    required this.completedQuizzes,
    required this.earnedAwards,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).clamp(0, 100).round();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: [
              AppTheme.primary,
              AppTheme.primary.withValues(alpha: 0.78),
              const Color(0xFF172033),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Live learning snapshot',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _SnapshotChip(label: '$totalPoints XP'),
                _SnapshotChip(label: '$completedLessons/$totalLessons lessons'),
                _SnapshotChip(label: '$completedQuizzes quizzes'),
                _SnapshotChip(label: '$earnedAwards awards'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'This uses the current user profile, quiz completions, lesson list, and achievement ids.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SnapshotChip extends StatelessWidget {
  final String label;

  const _SnapshotChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CurrentValuePanel extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _CurrentValuePanel({
    required this.icon,
    required this.value,
    required this.label,
    this.color = AppTheme.primary,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 1: Points Progress
// ════════════════════════════════════════════════════════════════════════════

class PointsProgressChart extends StatelessWidget {
  final int totalPoints;
  final int daysElapsed;

  const PointsProgressChart({
    super.key,
    required this.totalPoints,
    required this.daysElapsed,
  });

  List<FlSpot> _generatePoints() {
    if (daysElapsed <= 1) {
      return [FlSpot(0, totalPoints.toDouble())];
    }

    final points = <FlSpot>[];
    for (int day = 0; day <= daysElapsed; day++) {
      final progress = day / daysElapsed;
      final pointsValue = (totalPoints * progress).toDouble();
      points.add(FlSpot(day.toDouble(), pointsValue));
    }

    return points;
  }

  @override
  Widget build(BuildContext context) {
    final spots = _generatePoints();
    final rangeX = math.max(daysElapsed.toDouble(), 1.0);
    final intervalX = math.max(rangeX / 4.0, 1.0);
    final rangeY = math.max((totalPoints * 1.1).toDouble(), 5.0);
    final intervalY = math.max((totalPoints / 4).toDouble(), 1.0);

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawHorizontalLine: true,
            drawVerticalLine: false,
            horizontalInterval: intervalY,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.1),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: intervalX,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt()}d',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt()}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                reservedSize: 40,
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.3,
              color: AppTheme.primary,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 4,
                      color: AppTheme.primary,
                      strokeWidth: 2,
                      strokeColor: Colors.white,
                    ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: AppTheme.primary.withValues(alpha: 0.1),
              ),
            ),
          ],
          minX: 0,
          maxX: rangeX,
          minY: 0,
          maxY: rangeY,
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 2: Streak Pattern
// ════════════════════════════════════════════════════════════════════════════

class StreakChart extends StatelessWidget {
  final int currentStreak;

  const StreakChart({super.key, required this.currentStreak});

  List<FlSpot> _generateStreakData() {
    final data = <FlSpot>[];
    final streakStart = (30 - currentStreak).clamp(0, 30);
    for (int day = 0; day < 30; day++) {
      final value = day < streakStart ? 0 : day - streakStart + 1;
      data.add(FlSpot(day.toDouble(), value.toDouble()));
    }

    return data;
  }

  @override
  Widget build(BuildContext context) {
    final data = _generateStreakData();

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawHorizontalLine: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.1),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 5,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt()}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt()}d',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                reservedSize: 40,
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: data,
              isCurved: true,
              color: Colors.orange,
              barWidth: 2,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 3,
                      color: Colors.orange,
                      strokeWidth: 0,
                    ),
              ),
              belowBarData: BarAreaData(show: false),
            ),
          ],
          minX: 0,
          maxX: 29,
          minY: 0,
          maxY: (currentStreak * 1.3).clamp(5, double.infinity).toDouble(),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 3: Language Mastery
// ════════════════════════════════════════════════════════════════════════════

class LanguageMasteryChart extends StatelessWidget {
  final List lessons;
  final List<String> completedIds;

  const LanguageMasteryChart({
    super.key,
    required this.lessons,
    required this.completedIds,
  });

  @override
  Widget build(BuildContext context) {
    // Group lessons by language
    final languageStats = <String, int>{};
    final languageTotals = <String, int>{};

    for (final lesson in lessons) {
      final lang = lesson.languageId ?? 'Unknown';
      languageTotals[lang] = (languageTotals[lang] ?? 0) + 1;
      if (completedIds.contains(lesson.lessonId)) {
        languageStats[lang] = (languageStats[lang] ?? 0) + 1;
      }
    }

    final languages = languageTotals.keys.toList();
    final colors = [Colors.blue, Colors.purple, Colors.green, Colors.orange];

    if (languages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No language data available yet.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    return SizedBox(
      height: 250,
      child: Column(
        children: [
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceEvenly,
                maxY: 100,
                barTouchData: BarTouchData(enabled: true),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < languages.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              languages[index],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                      reservedSize: 40,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.toInt()}%',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      reservedSize: 40,
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawHorizontalLine: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Theme.of(
                      context,
                    ).colorScheme.outline.withValues(alpha: 0.1),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (int i = 0; i < languages.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: languageTotals[languages[i]] == 0
                              ? 0
                              : ((languageStats[languages[i]] ?? 0) /
                                        languageTotals[languages[i]]! *
                                        100)
                                    .toDouble(),
                          color: colors[i % colors.length],
                          width: 40,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _LegendRow(languages: languages, colors: colors),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 4: Course Completion
// ════════════════════════════════════════════════════════════════════════════

class CourseCompletionChart extends StatelessWidget {
  final double progress;

  const CourseCompletionChart({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: Row(
        children: [
          // Pie chart
          Expanded(
            child: PieChart(
              PieChartData(
                sections: [
                  PieChartSectionData(
                    value: progress * 100,
                    color: Colors.teal,
                    radius: 60,
                    showTitle: false,
                  ),
                  PieChartSectionData(
                    value: (1 - progress) * 100,
                    color: Colors.grey.withValues(alpha: 0.3),
                    radius: 60,
                    showTitle: false,
                  ),
                ],
              ),
            ),
          ),
          // Stats
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${(progress * 100).toStringAsFixed(1)}%',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.teal,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Complete', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.teal,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Completed',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Remaining',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 5: Achievement Timeline
// ════════════════════════════════════════════════════════════════════════════

class AchievementTimelineChart extends StatelessWidget {
  final List<AchievementModel> achievements;
  final List<String> earnedIds;

  const AchievementTimelineChart({
    super.key,
    required this.achievements,
    required this.earnedIds,
  });

  @override
  Widget build(BuildContext context) {
    final earned = achievements
        .where((ach) => earnedIds.contains(ach.achvId))
        .toList();

    if (earned.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            'Complete lessons to unlock achievements!',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 4 : 2;
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 116,
          ),
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: earned.length,
          itemBuilder: (context, index) {
            final ach = earned[index];
            return _TimelineAchievementTile(achievement: ach);
          },
        );
      },
    );
  }
}

class _TimelineAchievementTile extends StatelessWidget {
  final AchievementModel achievement;

  const _TimelineAchievementTile({required this.achievement});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.amber.shade300, Colors.orange.shade400],
              ),
            ),
            width: 46,
            height: 46,
            child: Center(
              child: Text(
                achievement.icon,
                style: const TextStyle(fontSize: 24),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: Text(
              achievement.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                height: 1.1,
                fontWeight: FontWeight.w800,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CHART 6: Weekly Activity Heatmap
// ════════════════════════════════════════════════════════════════════════════

class ActivityHeatmapWidget extends StatelessWidget {
  const ActivityHeatmapWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    final activityData = List<int>.filled(28, 0);
    final completedLessons = user?.completedLessonIds.length ?? 0;
    final activeDays = completedLessons.clamp(0, activityData.length);
    for (int i = 0; i < activeDays; i++) {
      final index = activityData.length - 1 - i;
      activityData[index] = 1;
    }

    final maxActivity = activityData.isEmpty
        ? 1
        : activityData.reduce((a, b) => a > b ? a : b);
    const dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 150,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    // Day labels
                    SizedBox(
                      width: 40,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: dayLabels
                            .map(
                              (day) => Text(
                                day,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Heat map grid
                    Expanded(
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              crossAxisSpacing: 4,
                              mainAxisSpacing: 4,
                            ),
                        itemCount: 28,
                        itemBuilder: (context, index) {
                          final activity = activityData[index];
                          final intensity =
                              activity / (maxActivity == 0 ? 1 : maxActivity);
                          return Container(
                            decoration: BoxDecoration(
                              color: Color.lerp(
                                Colors.green.withValues(alpha: 0.2),
                                Colors.green.shade600,
                                intensity,
                              ),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outline.withValues(alpha: 0.1),
                              ),
                            ),
                            child: activity > 0
                                ? Center(
                                    child: Text(
                                      '$activity',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 9,
                                            color: intensity > 0.5
                                                ? Colors.white
                                                : null,
                                          ),
                                    ),
                                  )
                                : const SizedBox(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Legend
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Less', style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(width: 8),
                  ...List.generate(
                    5,
                    (i) => Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          Colors.green.withValues(alpha: 0.2),
                          Colors.green.shade600,
                          i / 4,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('More', style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Helper Widgets
// ════════════════════════════════════════════════════════════════════════════

class _LegendRow extends StatelessWidget {
  final List<String> languages;
  final List<Color> colors;

  const _LegendRow({required this.languages, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      alignment: WrapAlignment.center,
      children: [
        for (int i = 0; i < languages.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: colors[i % colors.length],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              Text(languages[i], style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
      ],
    );
  }
}
