// Local grouping of saved patterns into multi-piece amigurumi projects
// (e.g. "Snowman" -> base, middle, head) plus fully customisable library
// categories (starts with "In progress" and "Done", both editable & deletable).

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const defaultInProgressCategory = 'In progress';
const defaultDoneCategory = 'Done';
const defaultCategories = <String>[
  defaultInProgressCategory,
  defaultDoneCategory,
];

/// Palette keys available for library category colours.
const categoryColorKeys = <String>[
  'moss',
  'teal',
  'rose',
  'beige',
  'lilac',
  'darkGreen',
];

class AmigurumiProject {
  final String id;
  final String name;

  const AmigurumiProject({required this.id, required this.name});

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory AmigurumiProject.fromJson(Map<String, dynamic> map) =>
      AmigurumiProject(
        id: map['id'] as String,
        name: map['name'] as String,
      );
}

class ProjectState {
  final List<AmigurumiProject> projects;

  /// Maps patternId -> projectId.
  final Map<String, String> assignments;

  /// All categories (all editable & deletable).
  final List<String> categories;

  /// Maps itemId (projectId or patternId) -> category name.
  final Map<String, String> itemCategories;

  /// Maps category name -> colour key from [categoryColorKeys].
  final Map<String, String> categoryColors;

  const ProjectState({
    this.projects = const [],
    this.assignments = const {},
    this.categories = defaultCategories,
    this.itemCategories = const {},
    this.categoryColors = const {},
  });

  List<String> get allCategories => categories;

  /// Returns the chosen colour key for [category], with sensible defaults.
  String colorKeyFor(String category) {
    final saved = categoryColors[category];
    if (saved != null && categoryColorKeys.contains(saved)) return saved;
    if (category == defaultDoneCategory) return 'moss';
    if (category == defaultInProgressCategory) return 'beige';
    return 'teal';
  }

  /// Returns the item's assigned category, falling back to the first available
  /// category (or empty string if all categories were deleted).
  String categoryFor(String itemId) {
    final fallback = categories.isNotEmpty ? categories.first : '';
    final raw = itemCategories[itemId];
    if (raw == null || raw.isEmpty) return fallback;
    if (raw == 'wip' && categories.contains(defaultInProgressCategory)) {
      return defaultInProgressCategory;
    }
    if (raw == 'done' && categories.contains(defaultDoneCategory)) {
      return defaultDoneCategory;
    }
    if (!categories.contains(raw)) return fallback;
    return raw;
  }

  String? projectIdFor(String patternId) => assignments[patternId];

  AmigurumiProject? projectFor(String patternId) {
    final pid = assignments[patternId];
    if (pid == null) return null;
    for (final p in projects) {
      if (p.id == pid) return p;
    }
    return null;
  }

  int countFor(String projectId, Iterable<String> patternIds) {
    var n = 0;
    for (final id in patternIds) {
      if (assignments[id] == projectId) n++;
    }
    return n;
  }
}

class ProjectStore {
  static const _projectsKey = 'frogless_projects_v1';
  static const _assignmentsKey = 'frogless_project_assignments_v1';
  static const _statusesKey = 'frogless_item_statuses_v1';
  static const _categoriesKey = 'frogless_categories_v2';
  static const _categoryColorsKey = 'frogless_category_colors_v1';
  static const _legacyCustomCategoriesKey = 'frogless_custom_categories_v1';

  Future<ProjectState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawProjects = prefs.getString(_projectsKey);
    final rawAssign = prefs.getString(_assignmentsKey);
    final rawStatuses = prefs.getString(_statusesKey);
    final rawCatsV2 = prefs.getString(_categoriesKey);
    final rawCatColors = prefs.getString(_categoryColorsKey);
    final rawLegacyCats = prefs.getString(_legacyCustomCategoriesKey);

    final projects = <AmigurumiProject>[];
    if (rawProjects != null && rawProjects.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawProjects) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            projects.add(AmigurumiProject.fromJson(item));
          }
        }
      } catch (_) {}
    }

    final assignments = <String, String>{};
    if (rawAssign != null && rawAssign.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAssign) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          if (e.value is String) assignments[e.key] = e.value as String;
        }
      } catch (_) {}
    }

    List<String> categories;
    if (rawCatsV2 != null) {
      categories = <String>[];
      try {
        final decoded = jsonDecode(rawCatsV2) as List<dynamic>;
        for (final item in decoded) {
          if (item is String &&
              item.trim().isNotEmpty &&
              !categories.contains(item)) {
            categories.add(item);
          }
        }
      } catch (_) {
        categories = List.of(defaultCategories);
      }
    } else {
      // First time on v2: seed with defaults + any legacy custom categories.
      categories = List.of(defaultCategories);
      if (rawLegacyCats != null && rawLegacyCats.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawLegacyCats) as List<dynamic>;
          for (final item in decoded) {
            if (item is String &&
                item.trim().isNotEmpty &&
                !categories.contains(item)) {
              categories.add(item);
            }
          }
        } catch (_) {}
      }
    }

    final itemCategories = <String, String>{};
    if (rawStatuses != null && rawStatuses.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawStatuses) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          if (e.value is String) {
            final v = e.value as String;
            itemCategories[e.key] = v == 'wip'
                ? defaultInProgressCategory
                : v == 'done'
                ? defaultDoneCategory
                : v;
          }
        }
      } catch (_) {}
    }

    final categoryColors = <String, String>{};
    if (rawCatColors != null && rawCatColors.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCatColors) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          if (e.value is String) categoryColors[e.key] = e.value as String;
        }
      } catch (_) {}
    }

    return ProjectState(
      projects: projects,
      assignments: assignments,
      categories: categories,
      itemCategories: itemCategories,
      categoryColors: categoryColors,
    );
  }

  Future<ProjectState> createProject(String name) async {
    final current = await load();
    final trimmed = name.trim();
    if (trimmed.isEmpty) return current;
    final project = AmigurumiProject(
      id: 'proj-${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
    );
    final updated = ProjectState(
      projects: [...current.projects, project],
      assignments: current.assignments,
      categories: current.categories,
      itemCategories: current.itemCategories,
      categoryColors: current.categoryColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> deleteProject(String projectId) async {
    final current = await load();
    final nextCats = Map<String, String>.from(current.itemCategories)
      ..remove(projectId);
    final updated = ProjectState(
      projects: current.projects.where((p) => p.id != projectId).toList(),
      assignments: Map.fromEntries(
        current.assignments.entries.where((e) => e.value != projectId),
      ),
      categories: current.categories,
      itemCategories: nextCats,
      categoryColors: current.categoryColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> assignPattern(
    String patternId,
    String? projectId,
  ) async {
    final current = await load();
    final next = Map<String, String>.from(current.assignments);
    if (projectId == null) {
      next.remove(patternId);
    } else {
      next[patternId] = projectId;
    }
    final updated = ProjectState(
      projects: current.projects,
      assignments: next,
      categories: current.categories,
      itemCategories: current.itemCategories,
      categoryColors: current.categoryColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> addCategory(String name, {String? colorKey}) async {
    final current = await load();
    final trimmed = name.trim();
    if (trimmed.isEmpty) return current;
    final exists = current.categories.any(
      (c) => c.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return current;
    final nextColors = Map<String, String>.from(current.categoryColors);
    if (colorKey != null && categoryColorKeys.contains(colorKey)) {
      nextColors[trimmed] = colorKey;
    }
    final updated = ProjectState(
      projects: current.projects,
      assignments: current.assignments,
      categories: [...current.categories, trimmed],
      itemCategories: current.itemCategories,
      categoryColors: nextColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> setCategoryColor(String name, String colorKey) async {
    final current = await load();
    if (!categoryColorKeys.contains(colorKey)) return current;
    final nextColors = Map<String, String>.from(current.categoryColors)
      ..[name] = colorKey;
    final updated = ProjectState(
      projects: current.projects,
      assignments: current.assignments,
      categories: current.categories,
      itemCategories: current.itemCategories,
      categoryColors: nextColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> renameCategory(String oldName, String newName) async {
    final current = await load();
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == oldName) return current;
    final duplicate = current.categories.any(
      (c) => c.toLowerCase() == trimmed.toLowerCase() && c != oldName,
    );
    if (duplicate) return current;
    final nextCats = [
      for (final c in current.categories) c == oldName ? trimmed : c,
    ];
    final nextItems = {
      for (final e in current.itemCategories.entries)
        e.key: e.value == oldName ? trimmed : e.value,
    };
    final nextColors = Map<String, String>.from(current.categoryColors);
    if (nextColors.containsKey(oldName)) {
      nextColors[trimmed] = nextColors.remove(oldName)!;
    }
    final updated = ProjectState(
      projects: current.projects,
      assignments: current.assignments,
      categories: nextCats,
      itemCategories: nextItems,
      categoryColors: nextColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> deleteCategory(String name) async {
    final current = await load();
    final nextItems = Map<String, String>.from(current.itemCategories)
      ..removeWhere((_, v) => v == name);
    final nextColors = Map<String, String>.from(current.categoryColors)
      ..remove(name);
    final updated = ProjectState(
      projects: current.projects,
      assignments: current.assignments,
      categories: current.categories.where((c) => c != name).toList(),
      itemCategories: nextItems,
      categoryColors: nextColors,
    );
    await _save(updated);
    return updated;
  }

  Future<ProjectState> setItemCategory(String itemId, String category) async {
    final current = await load();
    final next = Map<String, String>.from(current.itemCategories);
    next[itemId] = category;
    final updated = ProjectState(
      projects: current.projects,
      assignments: current.assignments,
      categories: current.categories,
      itemCategories: next,
      categoryColors: current.categoryColors,
    );
    await _save(updated);
    return updated;
  }

  Future<void> _save(ProjectState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _projectsKey,
      jsonEncode([for (final p in state.projects) p.toJson()]),
    );
    await prefs.setString(_assignmentsKey, jsonEncode(state.assignments));
    await prefs.setString(_categoriesKey, jsonEncode(state.categories));
    await prefs.setString(_statusesKey, jsonEncode(state.itemCategories));
    await prefs.setString(
      _categoryColorsKey,
      jsonEncode(state.categoryColors),
    );
  }
}
