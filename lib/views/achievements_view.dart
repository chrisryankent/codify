import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievement_model.dart';
import '../state/app_state.dart';
import '../utils/theme.dart';

class AchievementsView extends StatefulWidget {
  final VoidCallback onBack;

  const AchievementsView({super.key, required this.onBack});

  @override
  State<AchievementsView> createState() => _AchievementsViewState();
}

class _AchievementsViewState extends State<AchievementsView> {
  String _filterType = 'all';

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final achievements = appState.achievements;
    final earnedIds = appState.currentUser?.earnedAchievementIds ?? [];
    final earnedSet = earnedIds.toSet();
    final unlockedCount = achievements
        .where((achievement) => earnedSet.contains(achievement.achvId))
        .length;
    final progress = achievements.isEmpty
        ? 0.0
        : unlockedCount / achievements.length;

    final filtered = achievements.where((achievement) {
      final unlocked = earnedSet.contains(achievement.achvId);
      if (_filterType == 'unlocked') return unlocked;
      if (_filterType == 'locked') return !unlocked;
      return true;
    }).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _AwardsHeader(
                  unlocked: unlockedCount,
                  total: achievements.length,
                  progress: progress,
                  onBack: widget.onBack,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'All',
                        selected: _filterType == 'all',
                        onSelected: () => setState(() => _filterType = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Unlocked $unlockedCount',
                        selected: _filterType == 'unlocked',
                        onSelected: () =>
                            setState(() => _filterType = 'unlocked'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Locked ${achievements.length - unlockedCount}',
                        selected: _filterType == 'locked',
                        onSelected: () =>
                            setState(() => _filterType = 'locked'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyAwards(filterType: _filterType),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.crossAxisExtent >= 680 ? 3 : 2;
                    return SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 182,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final achievement = filtered[index];
                        final unlocked = earnedSet.contains(achievement.achvId);
                        return _AchievementCard(
                          achievement: achievement,
                          unlocked: unlocked,
                          onTap: () => _showAchievementDetails(
                            context,
                            achievement,
                            unlocked,
                          ),
                        );
                      }, childCount: filtered.length),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showAchievementDetails(
    BuildContext context,
    AchievementModel achievement,
    bool unlocked,
  ) {
    final scheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: scheme.surface,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: _AwardIcon(
                icon: achievement.icon,
                unlocked: unlocked,
                size: 84,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              achievement.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              achievement.description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            _RequirementTile(
              unlocked: unlocked,
              points: achievement.requiredPoints,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AwardsHeader extends StatelessWidget {
  final int unlocked;
  final int total;
  final double progress;
  final VoidCallback onBack;

  const _AwardsHeader({
    required this.unlocked,
    required this.total,
    required this.progress,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            AppTheme.primary,
            AppTheme.primary.withValues(alpha: 0.78),
            const Color(0xFF172033),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.20),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const Spacer(),
              _HeaderBadge(label: '$unlocked/$total unlocked'),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Awards',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Earn achievements by passing quizzes and building your score.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.14),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$percent% complete',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  final String label;

  const _HeaderBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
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

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: AppTheme.primary.withValues(alpha: 0.16),
      backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      side: BorderSide(
        color: selected
            ? AppTheme.primary.withValues(alpha: 0.45)
            : scheme.outlineVariant.withValues(alpha: 0.22),
      ),
      labelStyle: TextStyle(
        color: selected ? AppTheme.primary : scheme.onSurfaceVariant,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final AchievementModel achievement;
  final bool unlocked;
  final VoidCallback onTap;

  const _AchievementCard({
    required this.achievement,
    required this.unlocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: unlocked
                ? AppTheme.primary.withValues(alpha: 0.08)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: unlocked
                  ? AppTheme.primary.withValues(alpha: 0.34)
                  : scheme.outlineVariant.withValues(alpha: 0.18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _AwardIcon(icon: achievement.icon, unlocked: unlocked),
                  const Spacer(),
                  Icon(
                    unlocked ? Icons.check_circle_rounded : Icons.lock_rounded,
                    color: unlocked
                        ? AppTheme.success
                        : scheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                achievement.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                unlocked
                    ? 'Unlocked'
                    : '${achievement.requiredPoints} points required',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AwardIcon extends StatelessWidget {
  final String icon;
  final bool unlocked;
  final double size;

  const _AwardIcon({
    required this.icon,
    required this.unlocked,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: unlocked
            ? AppTheme.primary.withValues(alpha: 0.16)
            : Colors.grey.withValues(alpha: 0.16),
      ),
      child: Center(
        child: Text(icon, style: TextStyle(fontSize: size * 0.45)),
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  final bool unlocked;
  final int points;

  const _RequirementTile({required this.unlocked, required this.points});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            unlocked ? Icons.check_circle_rounded : Icons.flag_rounded,
            color: unlocked ? AppTheme.success : AppTheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              unlocked
                  ? 'Unlocked on this account'
                  : 'Reach $points points to unlock',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAwards extends StatelessWidget {
  final String filterType;

  const _EmptyAwards({required this.filterType});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium_outlined,
            size: 54,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            filterType == 'unlocked'
                ? 'No unlocked awards yet'
                : 'No awards found',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
