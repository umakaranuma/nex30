import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'magic_breakdown.dart';
import 'resolution_grid.dart';
import 'setup_screen.dart';

/// Add another resolution at any time of the year.
class AddScreen extends ConsumerStatefulWidget {
  const AddScreen({super.key});

  @override
  ConsumerState<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends ConsumerState<AddScreen> {
  final _own = TextEditingController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _open(SetupRequest request) {
    if (!ref.read(appProvider).canAddGoal) {
      context.push('/paywall');
      return;
    }
    context.pushReplacement('/plan', extra: [request]);
  }

  void _addOwn() {
    final text = _own.text.trim();
    if (text.length < 3) {
      showMessage(context, 'Write a few words about it first.');
      return;
    }
    if (!mentionsAlcohol(text)) {
      _open(SetupRequest(customResolution(text)));
    } else if (Env.drinkingSupport) {
      _open(SetupRequest(drinking));
    } else {
      showMessage(context, unsupportedDrinking);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final taken = {for (final g in data.goals) g.resolution};
    final later = [
      for (final g in data.goals)
        if (g.status == GoalStatus.later) g,
    ];
    final all = catalog(includeDrinking: Env.drinkingSupport);
    // The areas they said they care about come first.
    final areas = [
      ...data.about.areas,
      for (final a in LifeArea.values)
        if (!data.about.areas.contains(a)) a,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Add a resolution')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(Gap.m),
          children: [
            const MagicBreakdown(),
            const SectionTitle('Or add one yourself'),
            TextField(
              controller: _own,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'In your own words',
                counterText: '',
                suffixIcon: IconButton(
                  tooltip: 'Plan it',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _addOwn,
                ),
              ),
              onSubmitted: (_) => _addOwn(),
            ),
            if (later.isNotEmpty) ...[
              const SectionTitle('Saved for later'),
              ResolutionGrid(
                resolutions: [for (final g in later) resolutionFor(g)],
                onTap: (r) {
                  final g = later.firstWhere(
                    (g) => resolutionFor(g).title == r.title,
                  );
                  _open(SetupRequest(r, goalId: g.id));
                },
              ),
            ],
            for (final area in areas)
              if (all.any((r) => r.area == area && !taken.contains(r.id))) ...[
                SectionTitle(area.label),
                ResolutionGrid(
                  resolutions: [
                    for (final r in all)
                      if (r.area == area && !taken.contains(r.id)) r,
                  ],
                  onTap: (r) => _open(SetupRequest(r)),
                ),
              ],
          ],
        ),
      ),
    );
  }
}
