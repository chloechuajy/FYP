// Project detail view: shows all pieces belonging to one amigurumi project
// (e.g. Lily Frog -> Head, Body, Arms, Legs) and lets you add or remove pieces.

import 'package:flutter/material.dart';

import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../data/project_store.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';
import 'home_screen.dart';
import 'step_builder_screen.dart';

class ProjectScreen extends StatefulWidget {
  final AmigurumiProject project;
  final List<PatternSummary> allPatterns;
  final ProjectState projectState;
  final Future<List<PatternSummary>> Function()? loadPatterns;
  final bool isSample;

  const ProjectScreen({
    super.key,
    required this.project,
    required this.allPatterns,
    required this.projectState,
    this.loadPatterns,
    this.isSample = false,
  });

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  final _store = ProjectStore();
  late List<PatternSummary> _allPatterns = widget.allPatterns;
  late ProjectState _state = widget.projectState;

  AmigurumiProject get _currentProject {
    for (final p in _state.projects) {
      if (p.id == widget.project.id) return p;
    }
    return widget.project;
  }

  List<PatternSummary> get _pieces => _allPatterns
      .where((p) => _state.projectIdFor(p.id) == widget.project.id)
      .toList();

  List<PatternSummary> get _unassigned =>
      _allPatterns.where((p) => _state.projectIdFor(p.id) == null).toList();

  ProjectState _mergeSampleState(ProjectState loaded, List<PatternSummary> list) {
    if (!widget.isSample) return loaded;
    final mergedProjects = <AmigurumiProject>[
      ...loaded.projects,
      if (!loaded.projects.any((p) => p.id == widget.project.id))
        widget.project,
    ];
    final mergedAssignments = <String, String>{
      ...loaded.assignments,
      for (final p in list) p.id: widget.project.id,
    };
    return ProjectState(
      projects: mergedProjects,
      assignments: mergedAssignments,
      categories: loaded.categories,
      itemCategories: loaded.itemCategories,
      categoryColors: loaded.categoryColors,
      pinnedIds: loaded.pinnedIds,
    );
  }

  Future<void> _reload() async {
    final load = widget.loadPatterns ?? PatternRepository().listPatterns;
    try {
      final list = await load();
      final nextState = _mergeSampleState(await _store.load(), list);
      if (!mounted) return;
      setState(() {
        _allPatterns = list;
        _state = nextState;
      });
    } catch (_) {
      final nextState = _mergeSampleState(await _store.load(), _allPatterns);
      if (!mounted) return;
      setState(() => _state = nextState);
    }
  }

  Future<void> _togglePin() async {
    final next = await _store.togglePin(_currentProject.id);
    if (!mounted) return;
    setState(() => _state = _mergeSampleState(next, _allPatterns));
  }

  Future<void> _editProject() async {
    final next = await editProjectDialog(
      context,
      project: _currentProject,
      state: _state,
    );
    if (next == null || !mounted) return;
    setState(() => _state = _mergeSampleState(next, _allPatterns));
  }

  Future<void> _openPiece(PatternSummary pattern) async {
    final dummy = findDummyPattern(pattern.id);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => dummy != null
            ? StepBuilderScreen(initialPattern: dummy)
            : StepBuilderScreen(patternId: pattern.id),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _addPiece() async {
    final unassigned = _unassigned;
    final choice = await showModalBottomSheet<({bool createNew, String? patternId})>(
      context: context,
      backgroundColor: Pond.paper,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AddPieceSheet(
        projectName: _currentProject.name,
        unassigned: unassigned,
      ),
    );
    if (choice == null || !mounted) return;

    if (choice.createNew) {
      final beforeIds = {for (final p in _allPatterns) p.id};
      final pieces = _pieces;
      final defaultHook =
          _currentProject.hookSizeMm ??
          (pieces.isNotEmpty ? pieces.first.hookSizeMm : null);
      final defaultYarn =
          _currentProject.yarnWeightCategory ??
          (pieces.isNotEmpty ? pieces.first.yarnWeightCategory : null);
      await startNewPattern(
        context,
        initialHookMm: defaultHook,
        initialYarnWeight: defaultYarn,
      );
      if (!mounted) return;
      await _reload();
      // Auto-assign any newly saved pattern to this project.
      for (final p in _allPatterns) {
        if (!beforeIds.contains(p.id)) {
          final next = await _store.assignPattern(p.id, widget.project.id);
          if (mounted) {
            setState(() => _state = _mergeSampleState(next, _allPatterns));
          }
        }
      }
      return;
    }

    if (choice.patternId != null) {
      final next = await _store.assignPattern(
        choice.patternId!,
        widget.project.id,
      );
      if (mounted) setState(() => _state = next);
    }
  }

  Future<void> _removePiece(PatternSummary piece) async {
    final next = await _store.assignPattern(piece.id, null);
    if (mounted) setState(() => _state = next);
  }

  Future<void> _deleteProject() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Pond.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Delete "${_currentProject.name}"?',
          style: headingStyle.copyWith(fontSize: 20),
        ),
        content: Text(
          'Your saved patterns stay safe — they\'ll just return to your main shelf.',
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
              'Delete',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _store.deleteProject(widget.project.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final project = _currentProject;
    final pieces = _pieces;
    final first = pieces.isNotEmpty ? pieces.first : null;
    final hook = project.hookSizeMm ?? first?.hookSizeMm;
    final yarn = project.yarnWeightCategory ?? first?.yarnWeightCategory;
    final subtitle = (hook == null && yarn == null)
        ? 'No pieces added yet'
        : '${yarnLabel(yarn)} · ${hookLabel(hook)}';
    final category = _state.categoryFor(project.id);
    final pinned = _state.isPinned(project.id);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Pond.darkGreen,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: pinned ? 'Unpin project' : 'Pin project',
                          icon: Icon(
                            pinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            color: pinned
                                ? Pond.darkGreen
                                : Pond.darkGreen.withValues(alpha: 0.65),
                          ),
                          onPressed: _togglePin,
                        ),
                        if (!widget.isSample) ...[
                          IconButton(
                            tooltip: 'Edit project',
                            icon: Icon(
                              Icons.edit_outlined,
                              color: Pond.darkGreen.withValues(alpha: 0.72),
                            ),
                            onPressed: _editProject,
                          ),
                          IconButton(
                            tooltip: 'Delete project',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: Pond.darkGreen.withValues(alpha: 0.65),
                            ),
                            onPressed: _deleteProject,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: [
                        // Warm beige project summary banner
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Pond.beige,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Pond.moss.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.78,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      pieces.length == 1
                                          ? 'Project · 1 piece'
                                          : 'Project · ${pieces.length} pieces',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Pond.darkGreen,
                                      ),
                                    ),
                                  ),
                                  if (category.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Pond.darkGreen,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        category,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Pond.beige,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                project.name,
                                style: headingStyle.copyWith(fontSize: 26),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Pond.darkGreen.withValues(alpha: 0.68),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Pieces',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Pond.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (pieces.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: cardEdge, width: 1.5),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.layers_outlined,
                                  size: 28,
                                  color: Pond.moss,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  noOrphan(
                                    'Add pieces like head, body, arms or legs to keep them together.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: Pond.darkGreen.withValues(
                                      alpha: 0.72,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final piece in pieces)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Squish(
                                child: Material(
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: const BorderSide(
                                      color: cardEdge,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () => _openPiece(piece),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        14,
                                        10,
                                        14,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: Pond.paper,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              piece.name.trim().isEmpty
                                                  ? '?'
                                                  : piece.name
                                                        .trim()
                                                        .characters
                                                        .first
                                                        .toUpperCase(),
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                color: Pond.darkGreen,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  piece.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: Pond.darkGreen,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${yarnLabel(piece.yarnWeightCategory)} · ${hookLabel(piece.hookSizeMm)}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: Pond.darkGreen
                                                        .withValues(
                                                          alpha: 0.62,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Remove from project',
                                            icon: Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: Pond.darkGreen.withValues(
                                                alpha: 0.45,
                                              ),
                                            ),
                                            onPressed: () =>
                                                _removePiece(piece),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _addPiece,
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: Text('Add piece to ${project.name}'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Pond.darkGreen,
                              foregroundColor: Pond.beige,
                              minimumSize: const Size(0, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddPieceSheet extends StatelessWidget {
  final String projectName;
  final List<PatternSummary> unassigned;

  const _AddPieceSheet({required this.projectName, required this.unassigned});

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
              'Add piece to $projectName',
              style: headingStyle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).pop((createNew: true, patternId: null)),
                icon: const Icon(Icons.edit_note_rounded, size: 20),
                label: const Text('Start a new piece'),
                style: FilledButton.styleFrom(
                  backgroundColor: Pond.darkGreen,
                  foregroundColor: Pond.beige,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: bodyFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (unassigned.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Or pick an existing pattern',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: unassigned.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = unassigned[i];
                    return Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: cardEdge, width: 1.5),
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Pond.darkGreen,
                          ),
                        ),
                        subtitle: Text(
                          '${yarnLabel(p.yarnWeightCategory)} · ${hookLabel(p.hookSizeMm)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Pond.darkGreen.withValues(alpha: 0.62),
                          ),
                        ),
                        trailing: const Icon(
                          Icons.add_circle_outline_rounded,
                          color: Pond.teal,
                        ),
                        onTap: () => Navigator.of(
                          context,
                        ).pop((createNew: false, patternId: p.id)),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
