// Import a pattern: paste one in, frogless reads it into rounds, checks every
// round, and you fix anything flagged before saving it to your patterns.
// The reading is done by the import-pattern function (Claude); the checking
// is frogless's own (lib/import/pattern_import.dart).

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../import/pattern_import.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';

/// Sends pasted text off to be read; returns the function's JSON.
typedef PatternReader = Future<Map<String, dynamic>> Function(
  String text,
  List<String> stitches,
);

/// Saves one pattern to the library.
typedef PatternSaver = Future<void> Function(CrochetPattern pattern);

/// Something went wrong reading the pattern; [message] is for the user.
class ImportException implements Exception {
  final String message;
  ImportException(this.message);
  @override
  String toString() => message;
}

Future<Map<String, dynamic>> readWithFunction(
  String text,
  List<String> stitches,
) async {
  try {
    final res = await Supabase.instance.client.functions.invoke(
      'import-pattern',
      body: {'text': text, 'stitches': stitches},
    );
    final data = res.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ImportException('Nothing came back. Try again.');
  } on FunctionException catch (e) {
    final details = e.details;
    final message = details is Map ? details['error'] : null;
    if (message is String) throw ImportException(message);
    if (e.status == 404) {
      throw ImportException('Import isn\'t set up on the server yet.');
    }
    throw ImportException('Couldn\'t read the pattern. Try again.');
  }
}

Future<List<StitchType>> _loadStitchTypes() async {
  try {
    final rows = await Supabase.instance.client.from('stitch_types').select();
    final types = [for (final r in rows) StitchType.fromMap(r)];
    if (types.isNotEmpty) return types;
  } catch (_) {
    // Fall back to the built-in list; saving will say so if it matters.
  }
  return dummyStitchTypes;
}

int _idCounter = 0;
String _newId() =>
    'imp-${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

// ------------------------------------------------------------------ paste

/// Opens the Import pattern pop-up dialog (matching Blank and Project).
/// Returns true if a pattern was read and saved, false if cancelled.
Future<bool> showImportPatternDialog(
  BuildContext context, {
  PatternReader? reader,
  Future<List<StitchType>> Function()? loadTypes,
  PatternSaver? saver,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _ImportPatternDialog(
      reader: reader,
      loadTypes: loadTypes,
      saver: saver,
    ),
  );
  return saved == true;
}

class _ImportPatternDialog extends StatefulWidget {
  final PatternReader? reader;
  final Future<List<StitchType>> Function()? loadTypes;
  final PatternSaver? saver;

  const _ImportPatternDialog({
    this.reader,
    this.loadTypes,
    this.saver,
  });

  @override
  State<_ImportPatternDialog> createState() => _ImportPatternDialogState();
}

class _ImportPatternDialogState extends State<_ImportPatternDialog> {
  final _text = TextEditingController();
  late final Future<List<StitchType>> _types =
      (widget.loadTypes ?? _loadStitchTypes)();
  bool _reading = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste a pattern first.');
      return;
    }
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final types = await _types;
      final json = await (widget.reader ?? readWithFunction)(text, [
        for (final t in types) t.abbreviation,
      ]);
      final imported = ImportedPattern.fromJson(json);
      if (!mounted) return;
      if (imported.parts.isEmpty) {
        setState(() {
          _reading = false;
          _error =
              'No rounds found in that. Paste the part with the rounds, like "R1: 6 sc in MR (6)".';
        });
        return;
      }
      setState(() => _reading = false);
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ImportReviewScreen(
            imported: imported,
            types: types,
            saver: widget.saver,
          ),
        ),
      );
      if (saved == true && mounted) Navigator.of(context).pop(true);
    } on ImportException catch (e) {
      if (mounted) {
        setState(() {
          _reading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _reading = false;
          _error = 'Couldn\'t read the pattern. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Pond.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(
        'Import pattern',
        style: headingStyle.copyWith(fontSize: 24),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Paste from a blog or PDF and every round gets checked.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _text,
                autofocus: true,
                enabled: !_reading,
                minLines: 5,
                maxLines: 9,
                cursorColor: Pond.teal,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen,
                ),
                decoration: InputDecoration(
                  hintText:
                      'R1: 6 sc in MR (6)\nR2: 6 inc (12)\nR3: (sc, inc) x 6 (18)',
                  hintStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Pond.darkGreen.withValues(alpha: 0.35),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: cardEdge, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Pond.teal, width: 2),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.rose,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: _reading ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: _reading ? null : _read,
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
          child: _reading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Pond.beige,
                  ),
                )
              : const Text('Read pattern'),
        ),
      ],
    );
  }
}

class ImportScreen extends StatefulWidget {
  final PatternReader? reader;
  final Future<List<StitchType>> Function()? loadTypes;
  final PatternSaver? saver;

  const ImportScreen({super.key, this.reader, this.loadTypes, this.saver});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _text = TextEditingController();
  late final Future<List<StitchType>> _types =
      (widget.loadTypes ?? _loadStitchTypes)();
  bool _reading = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste a pattern first.');
      return;
    }
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final types = await _types;
      final json = await (widget.reader ?? readWithFunction)(text, [
        for (final t in types) t.abbreviation,
      ]);
      final imported = ImportedPattern.fromJson(json);
      if (!mounted) return;
      if (imported.parts.isEmpty) {
        setState(() {
          _reading = false;
          _error = 'No rounds found in that. Paste the part of the pattern with the rounds, like "R1: 6 sc in magic ring (6)".';
        });
        return;
      }
      setState(() => _reading = false);
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ImportReviewScreen(
            imported: imported,
            types: types,
            saver: widget.saver,
          ),
        ),
      );
      if (saved == true && mounted) Navigator.of(context).pop(true);
    } on ImportException catch (e) {
      if (mounted) {
        setState(() {
          _reading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _reading = false;
          _error = 'Couldn\'t read the pattern. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              const _BackBar(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    const Text('Import a pattern', style: headingStyle),
                    const SizedBox(height: 6),
                    Text(
                      noOrphan(
                        'Paste a pattern from a blog, PDF or message. frogless reads it into rounds and checks every count before you save it.',
                      ),
                      style: _soft(15),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _text,
                      enabled: !_reading,
                      minLines: 10,
                      maxLines: 18,
                      cursorColor: Pond.teal,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                        color: Pond.darkGreen,
                      ),
                      decoration: _fieldDecoration(
                        hint: 'R1: 6 sc in magic ring (6)\nR2: inc x6 (12)\nR3: (sc, inc) x6 (18)\n…',
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _Message(
                        icon: Icons.error_outline_rounded,
                        text: _error!,
                        tone: _roseText,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      noOrphan(
                        'The text is sent to Claude, Anthropic\'s AI, to be read. Imported patterns stay private to you.',
                      ),
                      style: _soft(12.5),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: _BigButton(
                  label: _reading ? 'Reading your pattern…' : 'Read pattern',
                  busy: _reading,
                  onPressed: _reading ? null : _read,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(body: PaperBackground(child: page));
  }
}

// ----------------------------------------------------------------- review

class ImportReviewScreen extends StatefulWidget {
  final ImportedPattern imported;
  final List<StitchType> types;
  final PatternSaver? saver;
  const ImportReviewScreen({
    super.key,
    required this.imported,
    required this.types,
    this.saver,
  });

  @override
  State<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

class _ImportReviewScreenState extends State<ImportReviewScreen> {
  late final ImportedPattern _p = widget.imported;
  late final _name = TextEditingController(
    text: _p.title.isEmpty ? 'Imported pattern' : _p.title,
  );
  late final _hook = TextEditingController(
    text: _p.hookMm == null ? '' : _trimZeros(_p.hookMm!),
  );
  late String? _yarn = _p.yarnWeight;
  late final List<List<TextEditingController>> _rowText = [
    for (final part in _p.parts)
      [for (final r in part.rows) TextEditingController(text: r.text)],
  ];
  late List<List<RowReview>> _reviews = _check();
  bool _saving = false;
  String? _error;

  static String _trimZeros(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  List<List<RowReview>> _check() => [
    for (final part in _p.parts) reviewRows(part.rows, widget.types, _newId),
  ];

  @override
  void dispose() {
    _name.dispose();
    _hook.dispose();
    for (final part in _rowText) {
      for (final c in part) {
        c.dispose();
      }
    }
    super.dispose();
  }

  void _edited(int part, int row, String text) {
    _p.parts[part].rows[row].text = text;
    setState(() => _reviews = _check());
  }

  int _count(RowStatus s) =>
      _reviews.expand((r) => r).where((r) => r.status == s).length;

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the pattern a name.');
      return;
    }
    final hookText = _hook.text.trim();
    final hook = hookText.isEmpty ? null : double.tryParse(hookText);
    if (hookText.isNotEmpty && (hook == null || hook <= 0)) {
      setState(() => _error = 'Hook size must be a number in mm, like 3.5.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final save = widget.saver ?? PatternRepository().savePattern;
    final several = _p.parts.length > 1;
    try {
      for (final part in _p.parts) {
        final partName = part.name.isEmpty ? 'Part' : part.name;
        await save(
          partToPattern(
            part: part,
            name: several ? '$name: $partName' : name,
            hookMm: hook,
            yarnWeight: _yarn,
            types: widget.types,
            newId: _newId,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is StateError
            ? 'Couldn\'t load the stitch list from the server, so this can\'t be saved yet. Check your connection and try again.'
            : 'Couldn\'t save. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadable = _count(RowStatus.unreadable);
    final problems = _count(RowStatus.problem);
    final rounds = _p.parts.fold<int>(
      0,
      (sum, part) => sum + part.rows.fold<int>(0, (s, r) => s + r.times),
    );
    final several = _p.parts.length > 1;
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  const _BackBar(),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      children: [
                        const Text('Check and save', style: headingStyle),
                        const SizedBox(height: 14),
                        _Summary(
                          rounds: rounds,
                          parts: _p.parts.length,
                          unreadable: unreadable,
                          problems: problems,
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _name,
                          cursorColor: Pond.teal,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _fieldDecoration(label: 'Name'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _hook,
                          cursorColor: Pond.teal,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _fieldDecoration(
                            label: 'Hook size',
                            hint: 'Not in the pattern',
                            suffix: 'mm',
                          ),
                        ),
                        const SizedBox(height: 14),
                        const _Label('Yarn weight'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in yarnWeightLabels.entries)
                              _Chip(
                                label: e.value,
                                selected: _yarn == e.key,
                                onTap: () => setState(
                                  () => _yarn = _yarn == e.key ? null : e.key,
                                ),
                              ),
                          ],
                        ),
                        for (var pi = 0; pi < _p.parts.length; pi++) ...[
                          const SizedBox(height: 26),
                          _Label(
                            several
                                ? (_p.parts[pi].name.isEmpty
                                      ? 'Part ${pi + 1}'
                                      : _p.parts[pi].name)
                                : 'Rounds',
                          ),
                          const SizedBox(height: 10),
                          for (var ri = 0; ri < _p.parts[pi].rows.length; ri++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _RowCard(
                                row: _p.parts[pi].rows[ri],
                                review: _reviews[pi][ri],
                                controller: _rowText[pi][ri],
                                onChanged: (t) => _edited(pi, ri, t),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_error != null) ...[
                          _Message(
                            icon: Icons.error_outline_rounded,
                            text: _error!,
                            tone: _roseText,
                          ),
                          const SizedBox(height: 10),
                        ] else if (unreadable > 0) ...[
                          Text(
                            noOrphan(
                              'Fix the ${unreadable == 1 ? 'round' : 'rounds'} frogless can\'t read to save.',
                            ),
                            textAlign: TextAlign.center,
                            style: _soft(13.5),
                          ),
                          const SizedBox(height: 10),
                        ] else if (problems > 0) ...[
                          Text(
                            noOrphan(
                              'You can save with flagged rounds and fix them later in the builder.',
                            ),
                            textAlign: TextAlign.center,
                            style: _soft(13.5),
                          ),
                          const SizedBox(height: 10),
                        ],
                        _BigButton(
                          label: _saving
                              ? 'Saving…'
                              : several
                              ? 'Save ${_p.parts.length} patterns'
                              : 'Save to my patterns',
                          busy: _saving,
                          onPressed: _saving || unreadable > 0 ? null : _save,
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

class _Summary extends StatelessWidget {
  final int rounds;
  final int parts;
  final int unreadable;
  final int problems;
  const _Summary({
    required this.rounds,
    required this.parts,
    required this.unreadable,
    required this.problems,
  });

  @override
  Widget build(BuildContext context) {
    final toLook = unreadable + problems;
    final fine = toLook == 0;
    final what = parts > 1
        ? '$rounds rounds in $parts parts'
        : '$rounds ${rounds == 1 ? 'round' : 'rounds'}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fine ? Pond.beige : const Color(0xFFFBEDEA),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: fine
              ? Pond.moss.withValues(alpha: 0.35)
              : Pond.rose.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Icon(
            fine ? Icons.check_circle_rounded : Icons.flag_rounded,
            color: fine ? Pond.teal : _roseText,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fine
                      ? 'Every count adds up'
                      : '$toLook ${toLook == 1 ? 'round' : 'rounds'} to look at',
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  fine
                      ? 'Read $what. Check the name, hook and yarn, then save.'
                      : 'Read $what. Flagged rounds are marked below: edit the text to fix them.',
                  style: _soft(13.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RowCard extends StatelessWidget {
  final ImportedRow row;
  final RowReview review;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _RowCard({
    required this.row,
    required this.review,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (review.status) {
      RowStatus.fine => (Icons.check_circle_rounded, Pond.teal),
      RowStatus.problem => (Icons.flag_rounded, _roseText),
      RowStatus.unreadable => (Icons.help_rounded, _roseText),
      RowStatus.waiting => (
        Icons.hourglass_empty_rounded,
        Pond.darkGreen.withValues(alpha: 0.5),
      ),
    };
    final flagged =
        review.status == RowStatus.problem ||
        review.status == RowStatus.unreadable;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: flagged ? Pond.rose.withValues(alpha: 0.7) : cardEdge,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Pond.beige,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  row.label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  cursorColor: Pond.teal,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Pond.darkGreen,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: tone),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  noOrphan(review.message),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: tone,
                  ),
                ),
              ),
            ],
          ),
          if (row.unclear && review.status == RowStatus.fine) ...[
            const SizedBox(height: 4),
            _SmallNote(
              icon: Icons.visibility_outlined,
              text: 'Hard to read in the original: worth a look.',
            ),
          ],
          if (row.note != null) ...[
            const SizedBox(height: 4),
            _SmallNote(icon: Icons.sticky_note_2_outlined, text: row.note!),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- small bits

const _roseText = Color(0xFFB0605A); // darker rose, readable on paper

TextStyle _soft(double size) => TextStyle(
  fontSize: size,
  height: 1.45,
  fontWeight: FontWeight.w600,
  color: Pond.darkGreen.withValues(alpha: 0.68),
);

InputDecoration _fieldDecoration({
  String? label,
  String? hint,
  String? suffix,
}) => InputDecoration(
  labelText: label,
  hintText: hint,
  suffixText: suffix,
  filled: true,
  fillColor: Colors.white,
  hintStyle: TextStyle(
    fontWeight: FontWeight.w600,
    color: Pond.darkGreen.withValues(alpha: 0.35),
  ),
  labelStyle: TextStyle(
    fontWeight: FontWeight.w600,
    color: Pond.darkGreen.withValues(alpha: 0.7),
  ),
  floatingLabelStyle: const TextStyle(
    fontWeight: FontWeight.w700,
    color: Pond.teal,
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: cardEdge, width: 1.5),
  ),
  disabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: cardEdge, width: 1.5),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: Pond.teal, width: 2),
  ),
);

class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded, color: Pond.darkGreen),
      ),
    ),
  );
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: Pond.darkGreen,
    ),
  );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color tone;
  const _Message({required this.icon, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 19, color: tone),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          noOrphan(text),
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: tone,
          ),
        ),
      ),
    ],
  );
}

class _SmallNote extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SmallNote({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: Pond.darkGreen.withValues(alpha: 0.5)),
      const SizedBox(width: 6),
      Expanded(child: Text(noOrphan(text), style: _soft(12.5))),
    ],
  );
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({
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
            color: selected ? Pond.teal : cardEdge,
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

class _BigButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  const _BigButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Squish(
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Pond.darkGreen,
          foregroundColor: Pond.beige,
          disabledBackgroundColor: Pond.darkGreen.withValues(
            alpha: busy ? 0.75 : 0.12,
          ),
          disabledForegroundColor: busy
              ? Pond.beige
              : Pond.darkGreen.withValues(alpha: 0.4),
          minimumSize: const Size(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(27),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Pond.beige,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    ),
  );
}
