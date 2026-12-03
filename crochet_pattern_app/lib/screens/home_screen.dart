// "My patterns": start a new pattern, open the sample, or reopen a saved one.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/yarn_mark.dart';
import 'login_screen.dart';
import 'step_builder_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = PatternRepository();
  List<PatternSummary>? _patterns;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final list = await _repository.listPatterns();
      if (!mounted) return;
      setState(() {
        _patterns = list;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not load your patterns: $e');
    }
  }

  Future<void> _open(StepBuilderScreen screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _refresh();
  }

  Future<void> _newPattern() async {
    final pattern = await showDialog<CrochetPattern>(
      context: context,
      builder: (_) => const _NewPatternDialog(),
    );
    if (pattern != null && mounted) _open(StepBuilderScreen(initialPattern: pattern));
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final patterns = _patterns;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.linen,
        titleSpacing: 20,
        title: const Row(
          children: [
            YarnMark(size: 30),
            SizedBox(width: 10),
            Text('StitchLogic', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newPattern,
        icon: const Icon(Icons.add),
        label: const Text('New pattern'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            Text('Your patterns',
                style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 4),
            Text('Build a pattern round by round and check it before you crochet.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 20),
            _SampleCard(onTap: () => _open(StepBuilderScreen(initialPattern: buildDummyPattern()))),
            const SizedBox(height: 28),
            Text('Saved', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (_error != null)
              Text(_error!, style: TextStyle(color: scheme.error))
            else if (patterns == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (patterns.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Nothing saved yet. Tap "New pattern" to start one, or open the sample and save it.',
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              )
            else
              for (final p in patterns)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${yarnLabel(p.yarnWeightCategory)}, ${hookLabel(p.hookSizeMm)}'
                        '${p.createdAt == null ? '' : '\nSaved ${shortDate(p.createdAt)}'}',
                      ),
                      isThreeLine: p.createdAt != null,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(StepBuilderScreen(patternId: p.id)),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _SampleCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SampleCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.mossSoft,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const YarnMark(size: 52),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Try the sample sphere',
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.moss)),
                    const SizedBox(height: 4),
                    Text('Three rounds: 6, 12 and 18 stitches, worsted on a 3.5 mm hook.',
                        style: text.bodyMedium?.copyWith(color: AppColors.ink)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.moss),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewPatternDialog extends StatefulWidget {
  const _NewPatternDialog();

  @override
  State<_NewPatternDialog> createState() => _NewPatternDialogState();
}

class _NewPatternDialogState extends State<_NewPatternDialog> {
  final _name = TextEditingController();
  final _hook = TextEditingController(text: '3.5');
  String _yarn = 'worsted';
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
    Navigator.of(context).pop(CrochetPattern(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      hookSizeMm: hook,
      yarnWeightCategory: _yarn,
      rounds: [],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('New pattern'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Bee body',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _hook,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Hook size',
                suffixText: 'mm',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Text('Yarn weight', style: text.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in yarnWeightLabels.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _yarn == entry.key,
                    onSelected: (_) => setState(() => _yarn = entry.key),
                  ),
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: 12),
              Text(_problem!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _create, child: const Text('Create')),
      ],
    );
  }
}
