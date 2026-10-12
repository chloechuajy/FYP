// Displays buildReport() for the current pattern, using calibration rows
// for the pattern's yarn weight and hook size.

import 'package:flutter/material.dart';
import '../calculator/calculator.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';

class ResultsScreen extends StatefulWidget {
  final CrochetPattern pattern;
  const ResultsScreen({super.key, required this.pattern});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  PatternReport? _report;
  String? _errorMessage;
  String? _loadNote;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    CalibrationLookup cal = (_) => null;
    try {
      cal = await PatternRepository().loadCalibration(widget.pattern);
    } catch (e) {
      _loadNote = 'Could not load calibration data: $e';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      try {
        _report = buildReport(widget.pattern, cal);
      } on InvalidPatternException catch (e) {
        _errorMessage = e.message;
      }
    });
  }

  String _m(double v) => v.toStringAsFixed(1);
  String _cm(double v) => v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final p = widget.pattern;
    return Scaffold(
      appBar: AppBar(title: const Text('Pattern Report')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('${p.yarnWeightCategory ?? 'no yarn weight'}, '
                    '${p.hookSizeMm?.toString() ?? '?'} mm hook'),
                if (_loadNote != null) _note(_loadNote!),
                const SizedBox(height: 12),
                if (_errorMessage != null)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Pattern error: $_errorMessage',
                        style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                      ),
                    ),
                  ),
                if (_report != null) ..._reportWidgets(_report!),
              ],
            ),
    );
  }

  Widget _note(String text) =>
      Text(text, style: const TextStyle(fontStyle: FontStyle.italic));

  List<Widget> _reportWidgets(PatternReport r) {
    final title = Theme.of(context).textTheme.titleMedium;
    return [
      for (final w in r.warnings)
        Card(
          color: Colors.amber.shade100,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text('⚠ ${w.message}', style: const TextStyle(color: Colors.black87)),
          ),
        ),
      Text('Total stitches: ${r.totalStitches}', style: title),
      const Divider(),
      for (final c in r.perRound)
        Text('Round ${c.roundNumber}: ${c.produced} sts '
            '(works into ${c.consumedFromPrevious})'),
      const SizedBox(height: 16),
      Text('Yarn estimate', style: title),
      if (r.yarn != null) ...[
        Text(r.yarn!.minMetres == r.yarn!.maxMetres
            ? '${_m(r.yarn!.metres)} m'
            : '${_m(r.yarn!.minMetres)}–${_m(r.yarn!.maxMetres)} m '
                '(best estimate ${_m(r.yarn!.metres)} m)'),
        if (r.yarn!.usesPlaceholders)
          _note('Uses placeholder values that have not been measured yet.'),
      ] else
        _note(r.yarnNote ?? 'No estimate.'),
      const SizedBox(height: 16),
      Text('Size estimate (stuffed)', style: title),
      if (r.dimensions != null) ...[
        Text('${_cm(r.dimensions!.widthCm)} cm wide × '
            '${_cm(r.dimensions!.heightCm)} cm tall'),
        if (r.dimensions!.minHeightCm != r.dimensions!.maxHeightCm)
          Text('Height range: ${_cm(r.dimensions!.minHeightCm)}–'
              '${_cm(r.dimensions!.maxHeightCm)} cm (mixed stitch heights)'),
        if (r.dimensions!.flatRounds.isNotEmpty)
          _note('Rounds ${r.dimensions!.flatRounds.join(', ')} widen faster than they rise, '
              'so the model adds no height for them.'),
      ] else
        _note(r.dimensionsNote ?? 'No estimate.'),
    ];
  }
}