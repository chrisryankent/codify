import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/lesson_model.dart';
import '../state/app_state.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';

class LessonSearchView extends StatefulWidget {
  final Function(String) onSelectLesson;
  final VoidCallback onBack;

  const LessonSearchView({
    super.key,
    required this.onSelectLesson,
    required this.onBack,
  });

  @override
  State<LessonSearchView> createState() => _LessonSearchViewState();
}

class _LessonSearchViewState extends State<LessonSearchView> {
  late TextEditingController _searchCtrl;
  String _sortBy = 'relevance';

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_LessonSearchResult> _searchLessons(List<LessonModel> lessons) {
    final query = _searchCtrl.text.trim();
    final tokens = _tokens(query);

    final results = lessons
        .map((lesson) {
          final languageName = _languageName(lesson.languageId);
          final haystack = [
            lesson.title,
            lesson.description,
            languageName,
            lesson.languageId,
            lesson.contentMarkdown,
          ].join(' ');
          final score = tokens.isEmpty
              ? 0
              : _scoreLesson(
                  lesson: lesson,
                  languageName: languageName,
                  query: query,
                  tokens: tokens,
                );
          return _LessonSearchResult(
            lesson: lesson,
            languageName: languageName,
            score: score,
            snippet: _snippetFor(haystack, tokens, lesson.description),
          );
        })
        .where((result) {
          return tokens.isEmpty || result.score > 0;
        })
        .toList();

    switch (_sortBy) {
      case 'points':
        results.sort((a, b) {
          final byPoints = b.lesson.points.compareTo(a.lesson.points);
          return byPoints != 0 ? byPoints : b.score.compareTo(a.score);
        });
        break;
      case 'newest':
        results.sort((a, b) {
          final byOrder = b.lesson.order.compareTo(a.lesson.order);
          return byOrder != 0 ? byOrder : b.score.compareTo(a.score);
        });
        break;
      case 'level':
        results.sort((a, b) {
          final byOrder = a.lesson.order.compareTo(b.lesson.order);
          return byOrder != 0 ? byOrder : b.score.compareTo(a.score);
        });
        break;
      default:
        results.sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0
              ? byScore
              : a.lesson.order.compareTo(b.lesson.order);
        });
    }

    return results;
  }

  int _scoreLesson({
    required LessonModel lesson,
    required String languageName,
    required String query,
    required List<String> tokens,
  }) {
    final normalizedQuery = _normalize(query);
    final title = _normalize(lesson.title);
    final description = _normalize(lesson.description);
    final language = _normalize('$languageName ${lesson.languageId}');
    final content = _normalize(lesson.contentMarkdown);
    var score = 0;

    if (title == normalizedQuery) score += 80;
    if (title.startsWith(normalizedQuery)) score += 45;
    if (title.contains(normalizedQuery)) score += 30;
    if (description.contains(normalizedQuery)) score += 14;
    if (language.contains(normalizedQuery)) score += 24;
    if (content.contains(normalizedQuery)) score += 8;

    for (final token in tokens) {
      if (title.startsWith(token)) score += 20;
      if (title.contains(token)) score += 14;
      if (language.contains(token)) score += 12;
      if (description.contains(token)) score += 7;
      if (content.contains(token)) score += 3;
    }

    return score;
  }

  List<String> _suggestions(AppState state) {
    final languageNames = SupportedLanguages.all
        .where((language) {
          return state.lessons.any(
            (lesson) => lesson.languageId == language['id'],
          );
        })
        .map((language) => language['name']!)
        .take(5);
    final lessonWords = state.lessons
        .expand((lesson) => _tokens(lesson.title))
        .where((word) => word.length > 3)
        .toSet()
        .take(5);
    return [...languageNames, ...lessonWords].take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final results = _searchLessons(appState.lessons);
    final query = _searchCtrl.text.trim();
    final queryActive = query.isNotEmpty;
    final suggestions = _suggestions(appState);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: _SearchHeader(
                  controller: _searchCtrl,
                  resultCount: results.length,
                  queryActive: queryActive,
                  onBack: widget.onBack,
                  onChanged: () => setState(() {}),
                  onClear: () {
                    _searchCtrl.clear();
                    setState(() {});
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _SuggestionRail(
                suggestions: suggestions,
                onPick: (value) {
                  _searchCtrl.text = value;
                  _searchCtrl.selection = TextSelection.collapsed(
                    offset: value.length,
                  );
                  setState(() {});
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Icon(
                      queryActive
                          ? Icons.manage_search_rounded
                          : Icons.travel_explore_rounded,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        queryActive ? 'Ranked results' : 'Discover lessons',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    _SortMenu(
                      value: _sortBy,
                      queryActive: queryActive,
                      onChanged: (value) => setState(() => _sortBy = value),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptySearch(queryActive: queryActive),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                sliver: SliverList.separated(
                  itemCount: results.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final result = results[index];
                    return _SearchResultCard(
                      result: result,
                      rank: index + 1,
                      completed: appState.isLessonCompleted(
                        result.lesson.lessonId,
                      ),
                      queryActive: queryActive,
                      onTap: () =>
                          widget.onSelectLesson(result.lesson.lessonId),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _languageName(String id) {
    return SupportedLanguages.all.firstWhere(
      (language) => language['id'] == id,
      orElse: () => {'name': id},
    )['name']!;
  }

  String _snippetFor(String text, List<String> tokens, String fallback) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (tokens.isEmpty) {
      return fallback.isEmpty ? clean : fallback;
    }

    final lower = clean.toLowerCase();
    var index = -1;
    for (final token in tokens) {
      index = lower.indexOf(token);
      if (index >= 0) break;
    }
    if (index < 0) return fallback.isEmpty ? clean : fallback;

    final start = (index - 46).clamp(0, clean.length);
    final end = (index + 120).clamp(0, clean.length);
    final prefix = start > 0 ? '...' : '';
    final suffix = end < clean.length ? '...' : '';
    return '$prefix${clean.substring(start, end)}$suffix';
  }

  List<String> _tokens(String value) {
    return _normalize(
      value,
    ).split(' ').where((token) => token.trim().isNotEmpty).toList();
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9+#]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class _LessonSearchResult {
  final LessonModel lesson;
  final String languageName;
  final int score;
  final String snippet;

  const _LessonSearchResult({
    required this.lesson,
    required this.languageName,
    required this.score,
    required this.snippet,
  });
}

class _SearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final int resultCount;
  final bool queryActive;
  final VoidCallback onBack;
  final VoidCallback onChanged;
  final VoidCallback onClear;

  const _SearchHeader({
    required this.controller,
    required this.resultCount,
    required this.queryActive,
    required this.onBack,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withValues(alpha: 0.96),
            AppTheme.primary.withValues(alpha: 0.70),
            const Color(0xFF172033),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.18),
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
                ),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Search Codify',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _ResultBadge(count: resultCount),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Try "python variables", "SQL joins", "loops"...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: queryActive
                  ? IconButton(
                      tooltip: 'Clear',
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
              filled: true,
              fillColor: scheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Colors.white, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionRail extends StatelessWidget {
  final List<String> suggestions;
  final ValueChanged<String> onPick;

  const _SuggestionRail({required this.suggestions, required this.onPick});

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: suggestions.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final suggestion = suggestions[index];
          return ActionChip(
            avatar: const Icon(Icons.north_west_rounded, size: 15),
            label: Text(suggestion),
            onPressed: () => onPick(suggestion),
            backgroundColor: scheme.surfaceContainerHighest.withValues(
              alpha: 0.42,
            ),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.18),
            ),
          );
        },
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  final String value;
  final bool queryActive;
  final ValueChanged<String> onChanged;

  const _SortMenu({
    required this.value,
    required this.queryActive,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: queryActive ? value : (value == 'relevance' ? 'level' : value),
        borderRadius: BorderRadius.circular(16),
        items: [
          if (queryActive)
            const DropdownMenuItem(
              value: 'relevance',
              child: Text('Relevance'),
            ),
          const DropdownMenuItem(value: 'level', child: Text('Level')),
          const DropdownMenuItem(value: 'points', child: Text('XP')),
          const DropdownMenuItem(value: 'newest', child: Text('Newest')),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  final _LessonSearchResult result;
  final int rank;
  final bool completed;
  final bool queryActive;
  final VoidCallback onTap;

  const _SearchResultCard({
    required this.result,
    required this.rank,
    required this.completed,
    required this.queryActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = completed ? AppTheme.success : AppTheme.primary;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.34),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: accent.withValues(alpha: 0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: completed
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppTheme.success,
                          )
                        : Text(
                            '$rank',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.lesson.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        result.languageName,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (queryActive)
                  _ScorePill(score: result.score)
                else
                  const Icon(Icons.chevron_right_rounded),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              result.snippet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.42,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetaChip(
                  icon: Icons.bolt_rounded,
                  label: '${result.lesson.points} XP',
                ),
                _MetaChip(
                  icon: Icons.timer_rounded,
                  label: '${result.lesson.durationMinutes} min',
                ),
                _MetaChip(
                  icon: completed
                      ? Icons.verified_rounded
                      : Icons.play_arrow_rounded,
                  label: completed ? 'Completed' : 'Open lesson',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  final int score;

  const _ScorePill({required this.score});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.secondary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'match $score',
        style: const TextStyle(
          color: AppTheme.secondary,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final int count;

  const _ResultBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _EmptySearch extends StatelessWidget {
  final bool queryActive;

  const _EmptySearch({required this.queryActive});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            queryActive ? Icons.search_off_rounded : Icons.search_rounded,
            size: 54,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            queryActive ? 'No strong matches' : 'Search the lesson library',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            queryActive
                ? 'Try a language, topic, or phrase from a lesson.'
                : 'Type a skill, topic, language, or code idea.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
