// "Pattern Library", the first tab: compact top bar with logo + title + 3
// quick icons (Filter, Stitch Guide, Search), dark-green Resume/Sample banner,
// category/status filter pills (All, WIP, Done, Projects), and a 2-column grid
// of 3D-preview cards whose stack layers correlate to the number of pieces.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_settings.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../data/project_store.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/tab_page_header.dart';
import 'project_screen.dart';
import 'step_builder_screen.dart';
import 'stitch_guide_screen.dart';

const _cardEdge = cardEdge;

/// The saved pattern opened most recently, for the banner at the top.
const _lastOpenedKey = 'last_opened_pattern';

class HomeScreen extends StatefulWidget {
  /// Loads the saved patterns. Defaults to Supabase; tests pass their own.
  final Future<List<PatternSummary>> Function()? loadPatterns;

  /// Fires when patterns change elsewhere (a new or imported one), so the
  /// list reloads.
  final Listenable? changes;

  /// Kept optional for compatibility with callers.
  final VoidCallback? onReplayIntro;

  /// Opens the New screen (Blank, Import, Project, or Starter Shapes).
  final VoidCallback? onOpenNew;

  const HomeScreen({
    super.key,
    this.loadPatterns,
    this.changes,
    this.onReplayIntro,
    this.onOpenNew,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _projectStore = ProjectStore();
  ProjectState _projects = const ProjectState();
  List<PatternSummary>? _patterns;
  String? _error;
  bool _searching = false;
  String _query = '';
  String? _selectedCategory; // null = All
  String? _lastOpenedId;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refresh();
    widget.changes?.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_refresh);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final projectFuture = _projectStore.load();
    try {
      final load = widget.loadPatterns ?? PatternRepository().listPatterns;
      final list = await load();
      final proj = await projectFuture;
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _patterns = list;
        _lastOpenedId = prefs.getString(_lastOpenedKey);
        _projects = proj;
        _error = null;
      });
    } catch (e) {
      final proj = await projectFuture;
      if (!mounted) return;
      setState(() {
        _projects = proj;
        _error = 'Couldn\'t load your patterns. Pull down to try again.';
      });
    }
  }

  Future<void> _openBuilder(StepBuilderScreen screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _refresh();
  }

  Future<void> _openProject(AmigurumiProject project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProjectScreen(
          project: project,
          allPatterns: _patterns ?? const [],
          projectState: _projects,
          loadPatterns: widget.loadPatterns,
        ),
      ),
    );
    if (mounted) _refresh();
  }

  /// Opens a saved pattern and remembers it for the banner.
  Future<void> _openSaved(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastOpenedKey, id);
    if (!mounted) return;
    setState(() => _lastOpenedId = id);
    await _openBuilder(StepBuilderScreen(patternId: id));
  }

  void _openStitchGuide() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StitchGuideScreen()),
    );
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchController.clear();
      }
    });
  }

  void _openSample() =>
      _openBuilder(StepBuilderScreen(initialPattern: buildDummyPattern()));

  Future<void> _manageCategories() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pond.paper,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _ManageCategoriesSheet(
        initialState: _projects,
        onAdd: (name, colorKey) async {
          final next = await _projectStore.addCategory(
            name,
            colorKey: colorKey,
          );
          if (mounted) setState(() => _projects = next);
          return next;
        },
        onSetColor: (name, colorKey) async {
          final next = await _projectStore.setCategoryColor(name, colorKey);
          if (mounted) setState(() => _projects = next);
          return next;
        },
        onRename: (oldName, newName) async {
          final next = await _projectStore.renameCategory(oldName, newName);
          if (mounted) {
            setState(() {
              _projects = next;
              if (_selectedCategory == oldName) _selectedCategory = newName;
            });
          }
          return next;
        },
        onDelete: (name) async {
          final next = await _projectStore.deleteCategory(name);
          if (mounted) {
            setState(() {
              _projects = next;
              if (_selectedCategory == name) _selectedCategory = null;
            });
          }
          return next;
        },
      ),
    );
  }

  Future<String?> _createCategory() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewCategoryDialog(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return null;
    final next = await _projectStore.addCategory(name);
    if (!mounted) return null;
    setState(() => _projects = next);
    return name.trim();
  }

  Future<void> _deleteCategory(String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Pond.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Remove "$name"?',
          style: headingStyle.copyWith(fontSize: 20),
        ),
        content: Text(
          'Your patterns and projects stay safe — only this category label is removed.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Pond.darkGreen.withValues(alpha: 0.72),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
            child: const Text(
              'Cancel',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB0605A),
              foregroundColor: Colors.white,
            ),
            child: const Text(
              'Remove',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final next = await _projectStore.deleteCategory(name);
    if (!mounted) return;
    setState(() {
      _projects = next;
      if (_selectedCategory == name) _selectedCategory = null;
    });
  }

  Future<void> _pickCategory(String itemId, String itemTitle) async {
    final current = _projects.categoryFor(itemId);
    final result =
        await showModalBottomSheet<({String? category, bool createNew})>(
          context: context,
          backgroundColor: Pond.paper,
          showDragHandle: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          builder: (_) => _PickCategorySheet(
            itemTitle: itemTitle,
            categories: _projects.allCategories,
            selected: current,
          ),
        );
    if (result == null || !mounted) return;
    String? chosen = result.category;
    if (result.createNew) {
      chosen = await _createCategory();
      if (chosen == null || !mounted) return;
    }
    if (chosen == null) return;
    final next = await _projectStore.setItemCategory(itemId, chosen);
    if (!mounted) return;
    setState(() => _projects = next);
  }

  Future<void> _assignProject(PatternSummary pattern) async {
    final currentId = _projects.projectIdFor(pattern.id);
    final result =
        await showModalBottomSheet<({String? projectId, bool createNew})>(
          context: context,
          backgroundColor: Pond.paper,
          showDragHandle: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          builder: (_) => _AssignProjectSheet(
            patternName: pattern.name,
            projects: _projects.projects,
            selectedProjectId: currentId,
          ),
        );
    if (result == null || !mounted) return;
    String? targetId = result.projectId;
    if (result.createNew) {
      final created = await createNewProject(context);
      if (created == null || !mounted) return;
      targetId = created.id;
    }
    final next = await _projectStore.assignPattern(pattern.id, targetId);
    if (!mounted) return;
    setState(() => _projects = next);
  }

  Future<void> _togglePin(String itemId) async {
    final next = await _projectStore.togglePin(itemId);
    if (!mounted) return;
    setState(() => _projects = next);
  }

  bool _matchesCategory(String itemId) {
    if (_selectedCategory == null) return true;
    return _projects.categoryFor(itemId) == _selectedCategory;
  }

  @override
  Widget build(BuildContext context) {
    final patterns = _patterns;
    final hasPatterns = patterns != null && patterns.isNotEmpty;
    // Include the built-in 3-sphere Snowman sample project in the live app
    // (skipped when tests pass a mock loadPatterns).
    final showSnowmanSample = widget.loadPatterns == null && patterns != null;
    final snowmanProject = const AmigurumiProject(
      id: snowmanProjectId,
      name: 'Snowman',
    );
    final snowmanPieces = showSnowmanSample
        ? [
            for (final sp in buildSnowmanPatterns())
              PatternSummary(
                id: sp.id,
                name: sp.name,
                hookSizeMm: sp.hookSizeMm,
                yarnWeightCategory: sp.yarnWeightCategory,
              ),
          ]
        : const <PatternSummary>[];

    final hasProjects = _projects.projects.isNotEmpty || showSnowmanSample;
    final hasAnything = hasPatterns || hasProjects;
    final q = _query.trim().toLowerCase();
    final isFiltering = _selectedCategory != null || q.isNotEmpty;

    // The pattern opened last (or newest) always stays in the dark-green hero
    // banner so filtering by category doesn't shift the page.
    final lastOpened = hasPatterns
        ? patterns.where((p) => p.id == _lastOpenedId).firstOrNull
        : null;
    final heroPattern = hasPatterns ? (lastOpened ?? patterns.first) : null;

    // Build shelf items: Snowman sample (live app) + user Projects + standalone patterns.
    final shelfItems = <_ShelfItem>[];
    if (hasAnything) {
      final allSaved = patterns ?? const <PatternSummary>[];

      // Built-in 3-sphere Snowman sample project
      if (showSnowmanSample && _matchesCategory(snowmanProject.id)) {
        final matchesQuery =
            q.isEmpty || snowmanProject.name.toLowerCase().contains(q);
        if (matchesQuery) {
          shelfItems.add(
            _ShelfProjectItem(
              project: snowmanProject,
              pieces: snowmanPieces,
              isSample: true,
            ),
          );
        }
      }

      // 1. User projects
      for (final project in _projects.projects) {
        final pieces = allSaved
            .where((p) => _projects.projectIdFor(p.id) == project.id)
            .toList();
        if (!_matchesCategory(project.id)) continue;
        if (q.isNotEmpty && !project.name.toLowerCase().contains(q)) {
          continue;
        }
        shelfItems.add(_ShelfProjectItem(project: project, pieces: pieces));
      }

      // 2. Standalone patterns (always shown in All as well as in the banner)
      for (final p in allSaved) {
        if (_projects.projectIdFor(p.id) != null) continue;
        if (!_matchesCategory(p.id)) continue;
        if (q.isNotEmpty) {
          final inName = p.name.toLowerCase().contains(q);
          final inYarn =
              p.yarnWeightCategory != null &&
              yarnLabel(p.yarnWeightCategory).toLowerCase().contains(q);
          if (!inName && !inYarn) continue;
        }
        shelfItems.add(_ShelfPatternItem(pattern: p));
      }

      // Pinned projects and patterns float to the top, preserving relative order.
      final pinned = <_ShelfItem>[];
      final unpinned = <_ShelfItem>[];
      for (final item in shelfItems) {
        final id = switch (item) {
          _ShelfProjectItem(:final project) => project.id,
          _ShelfPatternItem(:final pattern) => pattern.id,
        };
        if (_projects.isPinned(id)) {
          pinned.add(item);
        } else {
          unpinned.add(item);
        }
      }
      shelfItems
        ..clear()
        ..addAll(pinned)
        ..addAll(unpinned);
    }

    // The app shell paints the paper behind every tab.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final expandedSearchWidth = (constraints.maxWidth - 36).clamp(
                  120.0,
                  524.0,
                );
                return Stack(
                  children: [
                    Column(
                      children: [
                        _TopBar(
                          onOpenStitchGuide: _openStitchGuide,
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: Pond.teal,
                            onRefresh: _refresh,
                            child: ListView(
                              // Clear of the floating bar.
                              padding: EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                MediaQuery.paddingOf(context).bottom + 120,
                              ),
                              children: [
                                if (_error != null) ...[
                                  _SampleHeroCard(onTap: _openSample),
                                  const SizedBox(height: 16),
                                  _Notice(
                                    icon: Icons.cloud_off_rounded,
                                    text: _error!,
                                    tone: Pond.rose,
                                  ),
                                ] else if (patterns == null) ...[
                                  _SampleHeroCard(onTap: _openSample),
                                  const SizedBox(height: 24),
                                  const Padding(
                                    padding: EdgeInsets.all(28),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Pond.teal,
                                      ),
                                    ),
                                  ),
                                ] else if (!hasAnything) ...[
                                  _SampleHeroCard(onTap: _openSample),
                                  const SizedBox(height: 14),
                                  _CategoryFilterStrip(
                                    categories: _projects.allCategories,
                                    colorKeyFor: _projects.colorKeyFor,
                                    selected: _selectedCategory,
                                    onSelect: (c) =>
                                        setState(() => _selectedCategory = c),
                                    onManageCategories: _manageCategories,
                                    onDeleteCategory: _deleteCategory,
                                  ),
                                  const SizedBox(height: 16),
                                  if (widget.onOpenNew != null) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _NewLibraryTile(
                                            onTap: widget.onOpenNew!,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        const Expanded(child: SizedBox.shrink()),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  const _EmptyLibraryCard(),
                                ] else ...[
                                  if (heroPattern != null) ...[
                                    _HeroPatternCard(
                                      pattern: heroPattern,
                                      project: _projects.projectFor(
                                        heroPattern.id,
                                      ),
                                      onTap: () => _openSaved(heroPattern.id),
                                    ),
                                  ] else if (!hasPatterns) ...[
                                    _SampleHeroCard(onTap: _openSample),
                                  ],
                                  const SizedBox(height: 14),
                                  // Customisable category pills + [+] button below banner
                                  _CategoryFilterStrip(
                                    categories: _projects.allCategories,
                                    colorKeyFor: _projects.colorKeyFor,
                                    selected: _selectedCategory,
                                    onSelect: (c) =>
                                        setState(() => _selectedCategory = c),
                                    onManageCategories: _manageCategories,
                                    onDeleteCategory: _deleteCategory,
                                  ),
                                  const SizedBox(height: 16),
                                  if (shelfItems.isEmpty && isFiltering)
                                    const _Notice(
                                      icon: Icons.search_off_rounded,
                                      text:
                                          'Nothing matches that category right now.',
                                      tone: Pond.teal,
                                    )
                                  else if (shelfItems.isNotEmpty ||
                                      widget.onOpenNew != null)
                                    _ShelfGrid(
                                      items: shelfItems,
                                      onOpenNew: isFiltering
                                          ? null
                                          : widget.onOpenNew,
                                      categoryFor: _projects.categoryFor,
                                      colorKeyFor: _projects.colorKeyFor,
                                      isPinned: _projects.isPinned,
                                      onTogglePin: _togglePin,
                                      onOpenPattern: (p) => _openSaved(p.id),
                                      onOpenProject: (item) async {
                                        if (item.isSample) {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => ProjectScreen(
                                                project: item.project,
                                                allPatterns: item.pieces,
                                                projectState: ProjectState(
                                                  projects: [item.project],
                                                  assignments: {
                                                    for (final p in item.pieces)
                                                      p.id: item.project.id,
                                                  },
                                                  categories:
                                                      _projects.categories,
                                                  itemCategories:
                                                      _projects.itemCategories,
                                                  categoryColors:
                                                      _projects.categoryColors,
                                                  pinnedIds:
                                                      _projects.pinnedIds,
                                                ),
                                                loadPatterns: () async =>
                                                    item.pieces,
                                                isSample: true,
                                              ),
                                            ),
                                          );
                                          if (mounted) _refresh();
                                        } else {
                                          await _openProject(item.project);
                                        }
                                      },
                                      onPickCategory: _pickCategory,
                                      onAssignProject: _assignProject,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Expanding Search Bubble anchored right where the search
                    // icon sits — expands smoothly leftward into a pill bar
                    // with a lighter outline, drop shadow, and stationary icon.
                    Positioned(
                      top: 14,
                      right: 20,
                      child: _ExpandingSearchBubble(
                        expanded: _searching,
                        expandedWidth: expandedSearchWidth,
                        controller: _searchController,
                        onToggle: _toggleSearch,
                        onChanged: (v) => setState(() => _query = v),
                        onClear: () => setState(() {
                          _query = '';
                          _searchController.clear();
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

sealed class _ShelfItem {
  const _ShelfItem();
}

class _ShelfProjectItem extends _ShelfItem {
  final AmigurumiProject project;
  final List<PatternSummary> pieces;
  final bool isSample;
  const _ShelfProjectItem({
    required this.project,
    required this.pieces,
    this.isSample = false,
  });
}

class _ShelfPatternItem extends _ShelfItem {
  final PatternSummary pattern;
  const _ShelfPatternItem({required this.pattern});
}

/// Top bar: [Frog logo] Pattern Library + Stitch Guide icon (plus a 44px slot
/// on the far right reserved for the expanding Search bubble).
class _TopBar extends StatelessWidget {
  final VoidCallback onOpenStitchGuide;

  const _TopBar({required this.onOpenStitchGuide});

  @override
  Widget build(BuildContext context) => TabPageHeader(
    title: 'Pattern Library',
    trailing: [
      const SizedBox(width: 8),
      _HeaderIconButton(
        tooltip: 'Stitch guide',
        icon: Icons.menu_book_rounded,
        active: false,
        onTap: onOpenStitchGuide,
      ),
      // Reserves the exact footprint of the expanding Search bubble.
      const SizedBox(width: 44),
    ],
  );
}

class _HeaderIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Squish(
    child: Tooltip(
      message: tooltip,
      child: Material(
        color: active ? Pond.darkGreen : Colors.white,
        shape: CircleBorder(
          side: BorderSide(
            color: active ? Pond.darkGreen : _cardEdge,
            width: 1.5,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 18,
              color: active ? Pond.beige : Pond.darkGreen,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Circular search bubble anchored at the top-right that smoothly expands
/// leftward into a floating pill search bar while keeping the search icon
/// pinned in the exact same position.
class _ExpandingSearchBubble extends StatelessWidget {
  final bool expanded;
  final double expandedWidth;
  final TextEditingController controller;
  final VoidCallback onToggle;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _ExpandingSearchBubble({
    required this.expanded,
    required this.expandedWidth,
    required this.controller,
    required this.onToggle,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: expanded ? expandedWidth : 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Pond.darkGreen.withValues(alpha: expanded ? 0.16 : 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Pond.darkGreen.withValues(alpha: expanded ? 0.12 : 0.04),
            blurRadius: expanded ? 18 : 6,
            offset: Offset(0, expanded ? 6 : 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Positioned(
            left: 14,
            right: 36,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !expanded,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: expanded ? 1 : 0,
                child: Row(
                  children: [
                    Expanded(
                      child: expanded
                          ? TextField(
                              controller: controller,
                              autofocus: true,
                              cursorColor: Pond.teal,
                              onChanged: onChanged,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Pond.darkGreen,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Search patterns or projects…',
                                hintStyle: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Pond.darkGreen.withValues(alpha: 0.42),
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (expanded && controller.text.isNotEmpty)
                      GestureDetector(
                        onTap: onClear,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Pond.darkGreen.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 35,
            child: Tooltip(
              message: expanded ? 'Close search' : 'Search patterns',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onToggle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: expanded
                        ? Pond.darkGreen.withValues(alpha: 0.10)
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: expanded
                          ? Pond.darkGreen
                          : Pond.darkGreen.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Customisable category pills directly below the hero banner (All, user
/// categories including In progress & Done, plus a [+] container to add or
/// edit categories).
class _CategoryTone {
  final Color bg;
  final Color fg;
  final Color border;
  final Color solid;
  final Color onSolid;

  const _CategoryTone({
    required this.bg,
    required this.fg,
    required this.border,
    required this.solid,
    this.onSolid = Colors.white,
  });
}

_CategoryTone _toneForColorKey(String key) {
  return switch (key) {
    'moss' => _CategoryTone(
      bg: AppColors.mossSoft,
      fg: AppColors.moss,
      border: AppColors.moss.withValues(alpha: 0.35),
      solid: AppColors.moss,
    ),
    'rose' => _CategoryTone(
      bg: AppColors.roseSoft,
      fg: AppColors.rose,
      border: AppColors.rose.withValues(alpha: 0.35),
      solid: AppColors.rose,
    ),
    'beige' => _CategoryTone(
      bg: Pond.beige,
      fg: Pond.darkGreen,
      border: Pond.moss.withValues(alpha: 0.45),
      solid: Pond.darkGreen,
      onSolid: Pond.beige,
    ),
    'lilac' => _CategoryTone(
      bg: AppColors.lilacSoft,
      fg: AppColors.lilac,
      border: AppColors.lilac.withValues(alpha: 0.35),
      solid: AppColors.lilac,
    ),
    'darkGreen' => _CategoryTone(
      bg: Pond.darkGreen.withValues(alpha: 0.1),
      fg: Pond.darkGreen,
      border: Pond.darkGreen.withValues(alpha: 0.3),
      solid: Pond.darkGreen,
      onSolid: Pond.beige,
    ),
    _ => _CategoryTone(
      bg: Pond.teal.withValues(alpha: 0.11),
      fg: Pond.teal,
      border: Pond.teal.withValues(alpha: 0.32),
      solid: Pond.teal,
    ),
  };
}

class _CategoryFilterStrip extends StatelessWidget {
  final List<String> categories;
  final String Function(String category) colorKeyFor;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final VoidCallback onManageCategories;
  final ValueChanged<String> onDeleteCategory;

  const _CategoryFilterStrip({
    required this.categories,
    required this.colorKeyFor,
    required this.selected,
    required this.onSelect,
    required this.onManageCategories,
    required this.onDeleteCategory,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterPill(
            label: 'All',
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final cat in categories) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onLongPress: () => onDeleteCategory(cat),
              child: _FilterPill(
                label: cat,
                selected: selected == cat,
                tone: _toneForColorKey(colorKeyFor(cat)),
                onTap: () => onSelect(selected == cat ? null : cat),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Squish(
            child: Tooltip(
              message: 'Add or edit categories',
              child: Material(
                color: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  side: BorderSide(color: _cardEdge, width: 1.5),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onManageCategories,
                  child: const SizedBox(
                    width: 34,
                    height: 31,
                    child: Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: Pond.darkGreen,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final _CategoryTone? tone;
  final VoidCallback onTap;
  const _FilterPill({
    required this.label,
    required this.selected,
    this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? (tone?.solid ?? Pond.teal) : Colors.white;
    final border = selected
        ? (tone?.solid ?? Pond.teal)
        : (tone?.fg.withValues(alpha: 0.65) ?? _cardEdge);
    final fg = selected
        ? (tone?.onSolid ?? Colors.white)
        : (tone?.fg ?? Pond.darkGreen);

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark-green Craft Bench hero banner for the most recent pattern.
class _HeroPatternCard extends StatelessWidget {
  final PatternSummary pattern;
  final AmigurumiProject? project;
  final VoidCallback onTap;
  const _HeroPatternCard({
    required this.pattern,
    this.project,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = pattern.name.trim();
    final date = shortDate(pattern.createdAt);
    final badgeText = project != null
        ? (date.isEmpty ? project!.name : '${project!.name} · $date')
        : (date.isEmpty ? 'Last worked on' : date);

    return Squish(
      child: Material(
        color: Pond.darkGreen,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Pond.beige.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Pond.moss,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                badgeText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Pond.beige,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        name.isEmpty ? 'Untitled pattern' : name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: Pond.beige,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${yarnLabel(pattern.yarnWeightCategory)} · ${hookLabel(pattern.hookSizeMm)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Pond.beige.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Pond.beige,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Resume',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Pond.darkGreen,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: Pond.darkGreen,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Container(
                  width: 82,
                  height: 98,
                  decoration: BoxDecoration(
                    color: Pond.beige.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Pond.beige.withValues(alpha: 0.14),
                    ),
                  ),
                  child: _Shaded3DPreview(
                    seed: pattern.id.hashCode,
                    onDark: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark-green Craft Bench hero banner for the sample sphere when nothing is
/// saved yet.
class _SampleHeroCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SampleHeroCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Pond.darkGreen,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Try the sample sphere',
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: Pond.beige,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        noOrphan(
                          'Three rounds: 6, 12 and 18 stitches, worsted on a 3.5 mm hook.',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: Pond.beige.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Pond.beige,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Open sample',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Pond.darkGreen,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: Pond.darkGreen,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Container(
                  width: 82,
                  height: 98,
                  decoration: BoxDecoration(
                    color: Pond.beige.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Pond.beige.withValues(alpha: 0.14),
                    ),
                  ),
                  child: const _Shaded3DPreview(seed: 0, onDark: true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Calm single empty card when nothing is in the library yet.
class _EmptyLibraryCard extends StatelessWidget {
  const _EmptyLibraryCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cardEdge, width: 1.5),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Pond.moss.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.collections_bookmark_outlined,
              color: Pond.darkGreen,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            noOrphan(
              'Your library is empty. Tap + to start a pattern, or import one.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: Pond.darkGreen.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2-column shelf grid mixing dynamically-stacked Project cards, flat
/// single-piece Pattern cards, and an optional leading "New" (+) card.
class _ShelfGrid extends StatelessWidget {
  final List<_ShelfItem> items;
  final VoidCallback? onOpenNew;
  final String Function(String itemId) categoryFor;
  final String Function(String category) colorKeyFor;
  final bool Function(String itemId) isPinned;
  final ValueChanged<String> onTogglePin;
  final ValueChanged<PatternSummary> onOpenPattern;
  final ValueChanged<_ShelfProjectItem> onOpenProject;
  final void Function(String itemId, String title) onPickCategory;
  final ValueChanged<PatternSummary> onAssignProject;

  const _ShelfGrid({
    required this.items,
    this.onOpenNew,
    required this.categoryFor,
    required this.colorKeyFor,
    required this.isPinned,
    required this.onTogglePin,
    required this.onOpenPattern,
    required this.onOpenProject,
    required this.onPickCategory,
    required this.onAssignProject,
  });

  Widget _buildTile(_ShelfItem item) {
    return switch (item) {
      _ShelfProjectItem(:final project, :final pieces) => _LibraryCard(
        title: project.name,
        subtitle: pieces.length == 1
            ? '1 piece'
            : '${pieces.length} pieces',
        // Number of items correlates to the visible layers of the stack (1..4).
        stackLayers: pieces.length <= 1 ? 1 : pieces.length.clamp(2, 4),
        previewSeed: project.id.hashCode,
        categoryLabel: categoryFor(project.id),
        categoryTone: _toneForColorKey(colorKeyFor(categoryFor(project.id))),
        pinned: isPinned(project.id),
        onTogglePin: () => onTogglePin(project.id),
        onTap: () => onOpenProject(item),
        onTapCategory: () => onPickCategory(project.id, project.name),
      ),
      _ShelfPatternItem(:final pattern) => _LibraryCard(
        title: pattern.name.trim().isEmpty ? 'Untitled' : pattern.name.trim(),
        subtitle: pattern.hookSizeMm != null
            ? hookLabel(pattern.hookSizeMm)
            : yarnLabel(pattern.yarnWeightCategory),
        stackLayers: 1,
        previewSeed: pattern.id.hashCode,
        categoryLabel: categoryFor(pattern.id),
        categoryTone: _toneForColorKey(colorKeyFor(categoryFor(pattern.id))),
        pinned: isPinned(pattern.id),
        onTogglePin: () => onTogglePin(pattern.id),
        onTap: () => onOpenPattern(pattern),
        onLongPress: () => onAssignProject(pattern),
        onTapCategory: () => onPickCategory(
          pattern.id,
          pattern.name.trim().isEmpty ? 'Untitled' : pattern.name.trim(),
        ),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      if (onOpenNew != null) _NewLibraryTile(onTap: onOpenNew!),
      for (final item in items) _buildTile(item),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      final left = tiles[i];
      final right = i + 1 < tiles.length ? tiles[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < tiles.length ? 14 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: left),
              const SizedBox(width: 12),
              Expanded(child: right ?? const SizedBox.shrink()),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// First tile in the Pattern Library grid (Variation 1: Warm Lily-Pond Beige):
/// pops softly off the off-white knitted background with no outline and sharp
/// paper-sheet corners matching the project stacks beside it.
class _NewLibraryTile extends StatelessWidget {
  final VoidCallback onTap;

  const _NewLibraryTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Tooltip(
        message: 'New',
        child: Material(
          color: Pond.beige,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: Pond.moss.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: SizedBox(
              height: 164,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      color: Pond.darkGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Pond.beige,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'New',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Pond.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pattern or project',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Pond.darkGreen.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Library card matching Chloe's sketch:
/// - Dynamic stacked layers behind the card correlating to item count (1..4)
/// - Generous 3D-style shaded preview window
/// - Bottom row with title + subtitle on the left, tappable category pill
///   ("In progress", "Done", or custom category) on the right.
class _LibraryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final int stackLayers; // 1 = flat, 2..4 = stacked layers
  final int previewSeed;
  final String categoryLabel;
  final _CategoryTone categoryTone;
  final bool pinned;
  final VoidCallback onTogglePin;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onTapCategory;

  const _LibraryCard({
    required this.title,
    required this.subtitle,
    required this.stackLayers,
    required this.previewSeed,
    required this.categoryLabel,
    required this.categoryTone,
    required this.pinned,
    required this.onTogglePin,
    required this.onTap,
    this.onLongPress,
    required this.onTapCategory,
  });

  @override
  Widget build(BuildContext context) {
    final extraLayers = (stackLayers - 1).clamp(0, 3);
    const layerStepY = 5.0;
    const layerStepX = 5.0;

    return Squish(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Draw back-to-front crisp white paper stack sheets with soft drop
          // shadows instead of outlines.
          for (var i = extraLayers; i >= 1; i--)
            Positioned(
              top: (extraLayers - i) * layerStepY,
              left: i * layerStepX,
              right: i * layerStepX,
              height: 24,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Pond.darkGreen.withValues(alpha: 0.1),
                      blurRadius: 5,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          // Front paper sheet (sharp corners + subtle drop shadow, no outline)
          Padding(
            padding: EdgeInsets.only(top: extraLayers * layerStepY),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Pond.darkGreen.withValues(alpha: 0.11),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  onLongPress: onLongPress,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 3D-style preview window with top-right pin button
                        Container(
                          height: 98,
                          width: double.infinity,
                          color: Pond.paper,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: _Shaded3DPreview(
                                  seed: previewSeed,
                                  onDark: false,
                                ),
                              ),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Tooltip(
                                  message: pinned ? 'Unpin' : 'Pin to top',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: onTogglePin,
                                    child: Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: pinned
                                            ? Pond.darkGreen
                                            : Colors.white.withValues(
                                                alpha: 0.78,
                                              ),
                                        shape: BoxShape.circle,
                                        border: pinned
                                            ? null
                                            : Border.all(
                                                color: Pond.darkGreen
                                                    .withValues(alpha: 0.12),
                                              ),
                                      ),
                                      child: Icon(
                                        pinned
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        size: 13.5,
                                        color: pinned
                                            ? Pond.beige
                                            : Pond.darkGreen.withValues(
                                                alpha: 0.55,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: Pond.darkGreen,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Pond.darkGreen.withValues(
                                      alpha: 0.58,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (categoryLabel.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              flex: 0,
                              child: GestureDetector(
                                onTap: onTapCategory,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    maxWidth: 78,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: categoryTone.bg,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: categoryTone.border,
                                    ),
                                  ),
                                  child: Text(
                                    categoryLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: categoryTone.fg,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ManageCategoriesSheet extends StatefulWidget {
  final ProjectState initialState;
  final Future<ProjectState> Function(String name, String colorKey) onAdd;
  final Future<ProjectState> Function(String name, String colorKey) onSetColor;
  final Future<ProjectState> Function(String oldName, String newName) onRename;
  final Future<ProjectState> Function(String name) onDelete;

  const _ManageCategoriesSheet({
    required this.initialState,
    required this.onAdd,
    required this.onSetColor,
    required this.onRename,
    required this.onDelete,
  });

  @override
  State<_ManageCategoriesSheet> createState() => _ManageCategoriesSheetState();
}

class _ManageCategoriesSheetState extends State<_ManageCategoriesSheet> {
  final _controller = TextEditingController();
  late ProjectState _state = widget.initialState;
  String _newColorKey = 'teal';
  String? _pickingColorFor;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) return;
    final next = await widget.onAdd(trimmed, _newColorKey);
    if (!mounted) return;
    _controller.clear();
    setState(() => _state = next);
  }

  Future<void> _pickColor(String category, String colorKey) async {
    final next = await widget.onSetColor(category, colorKey);
    if (!mounted) return;
    setState(() {
      _state = next;
      _pickingColorFor = null;
    });
  }

  Future<void> _rename(String oldName) async {
    final editCtrl = TextEditingController(text: oldName);
    final updatedName = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Pond.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Rename category', style: headingStyle.copyWith(fontSize: 20)),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          cursorColor: Pond.teal,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _cardEdge, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Pond.teal, width: 2),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(editCtrl.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: Pond.darkGreen,
              foregroundColor: Pond.beige,
            ),
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    editCtrl.dispose();
    if (updatedName == null || updatedName.isEmpty || updatedName == oldName) {
      return;
    }
    final next = await widget.onRename(oldName, updatedName);
    if (mounted) setState(() => _state = next);
  }

  Future<void> _delete(String name) async {
    final next = await widget.onDelete(name);
    if (mounted) {
      setState(() {
        _state = next;
        if (_pickingColorFor == name) _pickingColorFor = null;
      });
    }
  }

  Widget _swatchRow({
    required String selectedKey,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      children: [
        for (final key in categoryColorKeys) ...[
          GestureDetector(
            onTap: () => onSelect(key),
            child: Container(
              width: 26,
              height: 26,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: key == 'beige' ? Pond.beige : _toneForColorKey(key).solid,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selectedKey == key
                      ? Pond.darkGreen
                      : Pond.darkGreen.withValues(alpha: 0.2),
                  width: selectedKey == key ? 2.4 : 1.2,
                ),
              ),
              child: selectedKey == key
                  ? Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: key == 'beige' ? Pond.darkGreen : Colors.white,
                    )
                  : null,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cats = _state.allCategories;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Categories',
                style: headingStyle.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      cursorColor: Pond.teal,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _add(),
                      decoration: InputDecoration(
                        hintText: 'Add a category (e.g. Gifts)',
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: _cardEdge,
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Pond.teal,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _add,
                    style: FilledButton.styleFrom(
                      backgroundColor: Pond.darkGreen,
                      foregroundColor: Pond.beige,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Add',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _swatchRow(
                selectedKey: _newColorKey,
                onSelect: (k) => setState(() => _newColorKey = k),
              ),
              const SizedBox(height: 16),
              if (cats.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'No categories yet — add one above.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Pond.darkGreen.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              for (final cat in cats) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _cardEdge, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Tooltip(
                              message: 'Change colour',
                              child: GestureDetector(
                                onTap: () => setState(() {
                                  _pickingColorFor =
                                      _pickingColorFor == cat ? null : cat;
                                }),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: _state.colorKeyFor(cat) == 'beige'
                                        ? Pond.beige
                                        : _toneForColorKey(
                                            _state.colorKeyFor(cat),
                                          ).solid,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Pond.darkGreen.withValues(
                                        alpha: 0.25,
                                      ),
                                      width: 1.3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                cat,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: Pond.darkGreen,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Rename',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: Pond.darkGreen.withValues(alpha: 0.7),
                              ),
                              onPressed: () => _rename(cat),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Color(0xFFB0605A),
                              ),
                              onPressed: () => _delete(cat),
                            ),
                          ],
                        ),
                        if (_pickingColorFor == cat) ...[
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: _swatchRow(
                              selectedKey: _state.colorKeyFor(cat),
                              onSelect: (k) => _pickColor(cat, k),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NewCategoryDialog extends StatefulWidget {
  const _NewCategoryDialog();

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  final _name = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _problem = 'Give the category a name.');
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Pond.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text('New category', style: headingStyle.copyWith(fontSize: 22)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Organise your library however you like (e.g. Gifts, Keychains, Plushies).',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: Pond.darkGreen.withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            autofocus: true,
            cursorColor: Pond.teal,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Category name',
              hintText: 'e.g. Gifts',
              filled: true,
              fillColor: Colors.white,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: Pond.darkGreen.withValues(alpha: 0.7),
              ),
              floatingLabelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Pond.teal,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _cardEdge, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Pond.teal, width: 2),
              ),
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 10),
            Text(
              _problem!,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFFB0605A),
              ),
            ),
          ],
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: Pond.darkGreen,
            foregroundColor: Pond.beige,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          child: const Text(
            'Add',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _PickCategorySheet extends StatelessWidget {
  final String itemTitle;
  final List<String> categories;
  final String selected;

  const _PickCategorySheet({
    required this.itemTitle,
    required this.categories,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Category for "$itemTitle"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: headingStyle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 14),
            for (final cat in categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: selected == cat ? Pond.beige : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selected == cat ? Pond.moss : _cardEdge,
                      width: 1.5,
                    ),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    title: Text(
                      cat,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Pond.darkGreen,
                      ),
                    ),
                    trailing: selected == cat
                        ? const Icon(Icons.check_rounded, color: Pond.teal)
                        : null,
                    onTap: () => Navigator.of(
                      context,
                    ).pop((category: cat, createNew: false)),
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).pop((category: null, createNew: true)),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('New category'),
                style: FilledButton.styleFrom(
                  backgroundColor: Pond.darkGreen,
                  foregroundColor: Pond.beige,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: bodyFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft 3D-shaded amigurumi silhouette placeholder, designed so the real
/// interactive 3D stitch view can drop straight into this box later.
class _Shaded3DPreview extends StatelessWidget {
  final int seed;
  final bool onDark;

  const _Shaded3DPreview({required this.seed, required this.onDark});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _Shaded3DPainter(seed: seed, onDark: onDark),
      size: Size.infinite,
    );
  }
}

class _Shaded3DPainter extends CustomPainter {
  final int seed;
  final bool onDark;

  const _Shaded3DPainter({required this.seed, required this.onDark});

  static const _palettes = <List<Color>>[
    [Color(0xFFA7BC7A), Pond.moss, Color(0xFF4D6330)], // frog moss
    [Color(0xFF3E8A9B), Pond.teal, Color(0xFF0A3945)], // yarn teal
    [Color(0xFFE5B4AC), Pond.rose, Color(0xFFA26158)], // dusty rose
    [Color(0xFFFDFBE7), Pond.beige, Color(0xFFC8BE8C)], // warm cream
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.48;
    final r = math.min(size.width, size.height) * 0.31;
    final shape = seed.abs() % 3; // 0 = sphere, 1 = oval/bee, 2 = plushie head
    final colors = _palettes[seed.abs() % _palettes.length];

    // Soft ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + r * 0.96),
        width: r * 1.65,
        height: r * 0.34,
      ),
      Paint()
        ..color = (onDark ? Colors.black : Pond.darkGreen).withValues(
          alpha: onDark ? 0.28 : 0.10,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    final rx = shape == 1 ? r * 1.16 : r;
    final ry = shape == 2 ? r * 0.92 : r * 0.98;
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: rx * 2,
      height: ry * 2,
    );

    // 3D radial shading
    final bodyPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 1.05,
        colors: colors,
        stops: const [0.0, 0.58, 1.0],
      ).createShader(bodyRect);

    canvas.drawOval(bodyRect, bodyPaint);

    // Subtle crochet round contour rings (gives the 3D stitch-round feel)
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.26)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.save();
    canvas.clipPath(Path()..addOval(bodyRect));
    for (final frac in const [-0.45, -0.15, 0.15, 0.45]) {
      final y = cy + ry * frac;
      final ringRect = Rect.fromCenter(
        center: Offset(cx, y),
        width: rx * 2.05,
        height: ry * 0.42,
      );
      canvas.drawArc(ringRect, 0.15, math.pi - 0.3, false, ringPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Shaded3DPainter old) =>
      old.seed != seed || old.onDark != onDark;
}

/// A soft message in place of the list: empty filter, or couldn't load.
class _Notice extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color tone;
  const _Notice({required this.icon, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _cardEdge, width: 1.5),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            noOrphan(text),
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: Pond.darkGreen.withValues(alpha: 0.75),
            ),
          ),
        ),
      ],
    ),
  );
}

typedef _ProjectFormResult = ({
  String name,
  String? category,
  double? hookSizeMm,
  String? yarnWeightCategory,
  bool pinned,
});

/// Asks for a project name, category, default hook & yarn, and optional pin,
/// then creates an amigurumi project in [ProjectStore].
Future<AmigurumiProject?> createNewProject(BuildContext context) async {
  final store = ProjectStore();
  final state = await store.load();
  if (!context.mounted) return null;
  final result = await showDialog<_ProjectFormResult>(
    context: context,
    builder: (_) => _ProjectFormDialog(
      title: 'New amigurumi project',
      submitLabel: 'Create',
      categories: state.allCategories,
      initialCategory: state.allCategories.isNotEmpty
          ? state.allCategories.first
          : null,
      initialHookMm: AppSettings.defaultHookMm.value,
      initialYarnWeight: AppSettings.defaultYarnWeight.value,
      initialPinned: false,
    ),
  );
  if (result == null || result.name.trim().isEmpty) return null;
  final next = await store.createProject(
    result.name,
    category: result.category,
    hookSizeMm: result.hookSizeMm,
    yarnWeightCategory: result.yarnWeightCategory,
    pinned: result.pinned,
  );
  return next.projects.isNotEmpty ? next.projects.last : null;
}

/// Opens the project editor dialog to update name, category, default hook &
/// yarn, and pin status of an existing [AmigurumiProject].
Future<ProjectState?> editProjectDialog(
  BuildContext context, {
  required AmigurumiProject project,
  required ProjectState state,
}) async {
  final result = await showDialog<_ProjectFormResult>(
    context: context,
    builder: (_) => _ProjectFormDialog(
      title: 'Edit project',
      submitLabel: 'Save',
      categories: state.allCategories,
      initialName: project.name,
      initialCategory: state.categoryFor(project.id),
      initialHookMm: project.hookSizeMm ?? AppSettings.defaultHookMm.value,
      initialYarnWeight:
          project.yarnWeightCategory ?? AppSettings.defaultYarnWeight.value,
      initialPinned: state.isPinned(project.id),
    ),
  );
  if (result == null || result.name.trim().isEmpty) return null;
  return ProjectStore().updateProject(
    project.copyWith(
      name: result.name,
      hookSizeMm: result.hookSizeMm,
      yarnWeightCategory: result.yarnWeightCategory,
    ),
    category: result.category,
    pinned: result.pinned,
  );
}

/// Opens the pattern details dialog to edit a single piece's name, category,
/// hook size, yarn weight, and pin status. Returns the updated fields or null
/// if cancelled.
Future<({
  String name,
  String? category,
  double? hookSizeMm,
  String? yarnWeightCategory,
  bool pinned,
})?> editPatternDetailsDialog(
  BuildContext context, {
  required CrochetPattern pattern,
}) async {
  final store = ProjectStore();
  final state = await store.load();
  if (!context.mounted) return null;
  final result = await showDialog<_ProjectFormResult>(
    context: context,
    builder: (_) => _ProjectFormDialog(
      title: 'Edit piece',
      submitLabel: 'Save',
      categories: state.allCategories,
      initialName: pattern.name,
      initialCategory: state.categoryFor(pattern.id),
      initialHookMm: pattern.hookSizeMm ?? AppSettings.defaultHookMm.value,
      initialYarnWeight:
          pattern.yarnWeightCategory ?? AppSettings.defaultYarnWeight.value,
      initialPinned: state.isPinned(pattern.id),
      nameLabel: 'Piece name',
      nameHint: 'e.g. Nose',
      hookLabelText: 'Hook size',
      yarnLabelText: 'Yarn weight',
    ),
  );
  if (result == null || result.name.trim().isEmpty) return null;
  if (result.category != null && result.category!.isNotEmpty) {
    await store.setItemCategory(pattern.id, result.category!);
  }
  final wasPinned = state.isPinned(pattern.id);
  if (result.pinned != wasPinned) {
    await store.togglePin(pattern.id);
  }
  return result;
}

class _ProjectFormDialog extends StatefulWidget {
  final String title;
  final String submitLabel;
  final List<String> categories;
  final String initialName;
  final String? initialCategory;
  final double initialHookMm;
  final String initialYarnWeight;
  final bool initialPinned;
  final String nameLabel;
  final String nameHint;
  final String hookLabelText;
  final String yarnLabelText;

  const _ProjectFormDialog({
    required this.title,
    required this.submitLabel,
    required this.categories,
    this.initialName = '',
    this.initialCategory,
    required this.initialHookMm,
    required this.initialYarnWeight,
    required this.initialPinned,
    this.nameLabel = 'Project name',
    this.nameHint = 'e.g. Lily Frog',
    this.hookLabelText = 'Default hook size',
    this.yarnLabelText = 'Default yarn weight',
  });

  @override
  State<_ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends State<_ProjectFormDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  late final _hook = TextEditingController(
    text: widget.initialHookMm.toString(),
  );
  late String? _category = widget.initialCategory;
  late String _yarn = widget.initialYarnWeight;
  late bool _pinned = widget.initialPinned;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _hook.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _problem = 'Give the project a name.');
      return;
    }
    final hook = double.tryParse(_hook.text.trim());
    if (hook == null || hook <= 0) {
      setState(() => _problem = 'Hook size must be a number in mm, like 3.5.');
      return;
    }
    Navigator.of(context).pop((
      name: trimmed,
      category: _category,
      hookSizeMm: hook,
      yarnWeightCategory: _yarn,
      pinned: _pinned,
    ));
  }

  InputDecoration _field(String label, {String? hint, String? suffix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        filled: true,
        fillColor: Colors.white,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: Pond.darkGreen.withValues(alpha: 0.7),
        ),
        floatingLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Pond.teal,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _cardEdge, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Pond.teal, width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Pond.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(widget.title, style: headingStyle.copyWith(fontSize: 22)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.initialName.isEmpty,
              cursorColor: Pond.teal,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _submit(),
              decoration: _field(widget.nameLabel, hint: widget.nameHint),
            ),
            if (widget.categories.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Category',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in widget.categories)
                    _YarnChip(
                      label: cat,
                      selected: _category == cat,
                      onTap: () => setState(() => _category = cat),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _hook,
              cursorColor: Pond.teal,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: _field(widget.hookLabelText, suffix: 'mm'),
            ),
            const SizedBox(height: 16),
            Text(
              widget.yarnLabelText,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Pond.darkGreen,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in yarnWeightLabels.entries)
                  _YarnChip(
                    label: entry.value,
                    selected: _yarn == entry.key,
                    onTap: () => setState(() => _yarn = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _pinned = !_pinned),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      _pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 18,
                      color: Pond.darkGreen,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Pin to top of library',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Pond.darkGreen,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: _pinned,
                      activeTrackColor: Pond.darkGreen,
                      onChanged: (v) => setState(() => _pinned = v),
                    ),
                  ],
                ),
              ),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 10),
              Text(
                _problem!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB0605A),
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: Pond.darkGreen,
            foregroundColor: Pond.beige,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          child: Text(
            widget.submitLabel,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _AssignProjectSheet extends StatelessWidget {
  final String patternName;
  final List<AmigurumiProject> projects;
  final String? selectedProjectId;

  const _AssignProjectSheet({
    required this.patternName,
    required this.projects,
    required this.selectedProjectId,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Move "$patternName" to a project',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: headingStyle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 14),
            if (projects.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'No projects yet. Create one to group pieces of the same amigurumi.',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Pond.darkGreen.withValues(alpha: 0.68),
                  ),
                ),
              ),
            for (final project in projects)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: selectedProjectId == project.id
                      ? Pond.beige
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selectedProjectId == project.id
                          ? Pond.moss
                          : _cardEdge,
                      width: 1.5,
                    ),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    leading: const Icon(
                      Icons.layers_outlined,
                      color: Pond.darkGreen,
                    ),
                    title: Text(
                      project.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Pond.darkGreen,
                      ),
                    ),
                    trailing: selectedProjectId == project.id
                        ? const Icon(Icons.check_rounded, color: Pond.teal)
                        : null,
                    onTap: () => Navigator.of(
                      context,
                    ).pop((projectId: project.id, createNew: false)),
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).pop((projectId: null, createNew: true)),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('New amigurumi project'),
                style: FilledButton.styleFrom(
                  backgroundColor: Pond.darkGreen,
                  foregroundColor: Pond.beige,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: bodyFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a name, hook and yarn, then opens the builder on the new
/// pattern. Returns true if a pattern was created, false if cancelled.
Future<bool> startNewPattern(
  BuildContext context, {
  double? initialHookMm,
  String? initialYarnWeight,
}) async {
  final pattern = await showDialog<CrochetPattern>(
    context: context,
    builder: (_) => _NewPatternDialog(
      initialHookMm: initialHookMm,
      initialYarnWeight: initialYarnWeight,
    ),
  );
  if (pattern == null || !context.mounted) return false;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StepBuilderScreen(initialPattern: pattern),
    ),
  );
  return true;
}

class _NewPatternDialog extends StatefulWidget {
  final double? initialHookMm;
  final String? initialYarnWeight;

  const _NewPatternDialog({this.initialHookMm, this.initialYarnWeight});

  @override
  State<_NewPatternDialog> createState() => _NewPatternDialogState();
}

class _NewPatternDialogState extends State<_NewPatternDialog> {
  final _name = TextEditingController();
  late final _hook = TextEditingController(
    text: (widget.initialHookMm ?? AppSettings.defaultHookMm.value).toString(),
  );
  late String _yarn =
      widget.initialYarnWeight ?? AppSettings.defaultYarnWeight.value;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _hook.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    final hook = double.tryParse(_hook.text.trim());
    if (name.isEmpty) {
      setState(() => _problem = 'Give the pattern a name.');
      return;
    }
    if (hook == null || hook <= 0) {
      setState(() => _problem = 'Hook size must be a number in mm, like 3.5.');
      return;
    }
    Navigator.of(context).pop(
      CrochetPattern(
        id: 'local-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        hookSizeMm: hook,
        yarnWeightCategory: _yarn,
        rounds: [],
      ),
    );
  }

  InputDecoration _field(String label, {String? hint, String? suffix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        filled: true,
        fillColor: Colors.white,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: Pond.darkGreen.withValues(alpha: 0.7),
        ),
        floatingLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Pond.teal,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _cardEdge, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Pond.teal, width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Pond.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text('New pattern', style: headingStyle.copyWith(fontSize: 24)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              cursorColor: Pond.teal,
              textCapitalization: TextCapitalization.sentences,
              decoration: _field('Name', hint: 'e.g. Bee body'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _hook,
              cursorColor: Pond.teal,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: _field('Hook size', suffix: 'mm'),
            ),
            const SizedBox(height: 18),
            const Text(
              'Yarn weight',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Pond.darkGreen,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in yarnWeightLabels.entries)
                  _YarnChip(
                    label: entry.value,
                    selected: _yarn == entry.key,
                    onTap: () => setState(() => _yarn = entry.key),
                  ),
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: 14),
              Text(
                _problem!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB0605A),
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: _create,
          style: FilledButton.styleFrom(
            backgroundColor: Pond.darkGreen,
            foregroundColor: Pond.beige,
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(23),
            ),
            textStyle: const TextStyle(
              fontFamily: bodyFont,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _YarnChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _YarnChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Pond.teal : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Pond.teal : _cardEdge,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Pond.darkGreen,
          ),
        ),
      ),
    ),
  );
}
