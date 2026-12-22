// Save/load for patterns -> rounds -> (repeat_groups, stitch_blocks).
// Saving writes a new copy, then removes the previous copy (best effort).

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../calculator/calculator.dart';
import '../models/pattern_models.dart';
import 'project_store.dart';

/// One line in the "My patterns" list.
class PatternSummary {
  final String id;
  final String name;
  final double? hookSizeMm;
  final String? yarnWeightCategory;
  final DateTime? createdAt;

  const PatternSummary({
    required this.id,
    required this.name,
    this.hookSizeMm,
    this.yarnWeightCategory,
    this.createdAt,
  });
}

/// Ids made on the device ('local-…') or by the sample ('dummy-…') are not
/// database rows yet.
bool isSavedId(String id) => !id.startsWith('local-') && !id.startsWith('dummy-');

class PatternRepository {
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<PatternSummary>> listPatterns() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];

    final rows = await _client
        .from('patterns')
        .select('id, name, hook_size_mm, yarn_weight_category, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return [
      for (final r in rows)
        PatternSummary(
          id: r['id'] as String,
          name: r['name'] as String,
          hookSizeMm: (r['hook_size_mm'] as num?)?.toDouble(),
          yarnWeightCategory: r['yarn_weight_category'] as String?,
          createdAt: DateTime.tryParse(r['created_at']?.toString() ?? ''),
        ),
    ];
  }

  /// Saves the pattern, including repeat groups, and sets [pattern.id] to the
  /// new database id.
  Future<String> savePattern(CrochetPattern pattern) async {
    final userId = _client.auth.currentUser!.id;

    for (final round in pattern.rounds) {
      for (final b in round.blocks) {
        if (!isSavedId(b.stitchType.id)) {
          throw StateError('"${b.stitchType.abbreviation}" is not loaded from the database yet.');
        }
      }
    }

    final patternRow = await _client
        .from('patterns')
        .insert({
          'user_id': userId,
          'name': pattern.name,
          'hook_size_mm': pattern.hookSizeMm,
          'yarn_weight_category': pattern.yarnWeightCategory,
        })
        .select()
        .single();
    final newId = patternRow['id'] as String;

    for (final round in pattern.rounds) {
      final roundRow = await _client
          .from('rounds')
          .insert({'pattern_id': newId, 'round_number': round.roundNumber, 'join_type': round.joinType})
          .select()
          .single();
      final roundId = roundRow['id'] as String;

      // Groups first, so blocks can point at them.
      final groupIds = <String, String>{};
      for (final g in round.groups.values) {
        final row = await _client
            .from('repeat_groups')
            .insert({'round_id': roundId, 'repeat_count': g.repeatCount})
            .select()
            .single();
        groupIds[g.id] = row['id'] as String;
      }

      if (round.blocks.isNotEmpty) {
        await _client.from('stitch_blocks').insert([
          for (final b in round.blocks)
            <String, dynamic>{
              'round_id': roundId,
              'stitch_type_id': b.stitchType.id,
              'repeat_count': b.repeatCount,
              'sequence_order': b.sequenceOrder,
              'group_id': b.groupId == null ? null : groupIds[b.groupId],
            },
        ]);
      }
    }

    final oldId = pattern.id;
    pattern.id = newId;
    if (oldId != newId) {
      try {
        await ProjectStore().migratePatternId(oldId, newId);
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getString('last_opened_pattern') == oldId) {
          await prefs.setString('last_opened_pattern', newId);
        }
      } catch (_) {}
    }
    if (isSavedId(oldId)) {
      try {
        await _client.from('patterns').delete().eq('id', oldId);
      } catch (_) {
        // Old copy stays if the database doesn't allow the delete; not fatal.
      }
    }
    return newId;
  }

  /// Permanently deletes a saved pattern from Supabase and cleans up its
  /// local project assignment, category, pin, and last-opened record.
  Future<void> deletePattern(String patternId) async {
    if (isSavedId(patternId)) {
      await _client.from('patterns').delete().eq('id', patternId);
    }
    try {
      await ProjectStore().removePatternMetadata(patternId);
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('last_opened_pattern') == patternId) {
        await prefs.remove('last_opened_pattern');
      }
    } catch (_) {}
  }

  Future<CrochetPattern> loadPattern(String patternId, List<StitchType> stitchTypes) async {
    final patternRow = await _client.from('patterns').select().eq('id', patternId).single();
    final roundRows = await _client
        .from('rounds')
        .select()
        .eq('pattern_id', patternId)
        .order('round_number', ascending: true);

    final typeById = {for (final st in stitchTypes) st.id: st};
    final rounds = <PatternRound>[];

    for (final roundMap in roundRows) {
      final roundId = roundMap['id'] as String;

      final groupRows = await _client.from('repeat_groups').select().eq('round_id', roundId);
      final groups = <String, RepeatGroup>{
        for (final g in groupRows)
          g['id'] as String: RepeatGroup(id: g['id'] as String, repeatCount: g['repeat_count'] as int),
      };

      final blockRows = await _client
          .from('stitch_blocks')
          .select()
          .eq('round_id', roundId)
          .order('sequence_order', ascending: true);

      final blocks = <StitchBlock>[];
      for (final b in blockRows) {
        final type = typeById[b['stitch_type_id']];
        if (type == null) {
          throw StateError('Unknown stitch type ${b['stitch_type_id']}.');
        }
        blocks.add(
          StitchBlock(
            id: b['id'] as String,
            stitchType: type,
            repeatCount: b['repeat_count'] as int,
            sequenceOrder: b['sequence_order'] as int,
            groupId: b['group_id'] as String?,
          ),
        );
      }

      rounds.add(
        PatternRound(
          id: roundId,
          roundNumber: roundMap['round_number'] as int,
          joinType: roundMap['join_type'] as String?,
          blocks: blocks,
          groups: groups,
        ),
      );
    }

    return CrochetPattern(
      id: patternId,
      name: patternRow['name'] as String,
      hookSizeMm: (patternRow['hook_size_mm'] as num?)?.toDouble(),
      yarnWeightCategory: patternRow['yarn_weight_category'] as String?,
      rounds: rounds,
    );
  }

  /// Calibration rows for the pattern's yarn weight and hook, looked up by
  /// stitch abbreviation (so the built-in sample pattern works too).
  Future<CalibrationLookup> loadCalibration(CrochetPattern pattern) async {
    final yarn = pattern.yarnWeightCategory;
    final hook = pattern.hookSizeMm;
    if (yarn == null || hook == null) return (_) => null;

    final rows = await _client
        .from('stitch_calibration')
        .select('*, stitch_types(abbreviation)')
        .eq('yarn_weight_category', yarn)
        .eq('hook_size_mm', hook);

    final byAbbreviation = <String, StitchCalibration>{
      for (final r in rows)
        (r['stitch_types'] as Map<String, dynamic>)['abbreviation'] as String: StitchCalibration.fromMap(r),
    };
    return (stitchType) => byAbbreviation[stitchType.abbreviation];
  }
}
