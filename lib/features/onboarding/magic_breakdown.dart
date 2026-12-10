import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';
import 'setup_screen.dart';

/// Several wishes in plain words become a few small habits, shown for review.
class MagicBreakdown extends ConsumerStatefulWidget {
  const MagicBreakdown({super.key});

  @override
  ConsumerState<MagicBreakdown> createState() => _MagicBreakdownState();
}

class _MagicBreakdownState extends ConsumerState<MagicBreakdown> {
  final _text = TextEditingController();
  var _habits = <Habit>[];
  final _off = <int>{};
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final text = _text.text.trim();
    if (text.length < 3) {
      showMessage(context, 'Write a few words about it first.');
      return;
    }
    if (mentionsAlcohol(text)) {
      showMessage(
        context,
        Env.drinkingSupport
            ? 'AI help is not offered for drinking. Choose it from the list.'
            : unsupportedDrinking,
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await runAi(
      context,
      () => ref.read(appProvider.notifier).aiBreakdown(text),
      go: context.push,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result != null) {
        _habits = result;
        _off.clear();
      }
    });
  }

  Future<void> _edit(int i) async {
    final title = await askText(
      context,
      title: 'Habit',
      initial: _habits[i].title,
      maxLength: 60,
    );
    if (title != null && mounted) {
      setState(() => _habits[i] = _habits[i].copyWith(title: title));
    }
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    var later = 0;
    for (var i = 0; i < _habits.length; i++) {
      if (_off.contains(i)) continue;
      final h = _habits[i];
      final plan = GoalPlan(
        title: h.title,
        kind: GoalKind.routine,
        area: h.area,
        actions: [
          ActionDraft.timed(
            h.title,
            h.minutes,
            smallTitle: h.smallTitle,
            smallMinutes: h.minutes < 2 ? h.minutes : 2,
          ),
        ],
      );
      // Past the free limit they are kept for later rather than refused.
      if (await app.createGoal(plan) == null) {
        await app.saveForLater([
          savedForLater(customResolution(h.title, h.area)),
        ]);
        later++;
      }
    }
    if (!mounted) return;
    showMessage(
      context,
      later == 0
          ? 'Added to your sprint.'
          : 'Added. $later saved for later: the free plan runs '
                '${AppConfig.freeActiveGoals} at a time.',
    );
    context.go('/resolutions');
  }

  @override
  Widget build(BuildContext context) {
    final left = ref.watch(appProvider.select((d) => d.aiRequestsLeft));
    return AppCard(
      borderColor: context.colors.primary,
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: context.colors.primary),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  'Build a plan with AI',
                  style: context.texts.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          Text(
            'Describe any change you want to make. Review the steps before adding them.',
            style: context.texts.bodySmall,
          ),
          const SizedBox(height: Gap.card),
          TextField(
            key: const Key('magic-field'),
            controller: _text,
            maxLength: 300,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Less screen time, gym, find side income',
              counterText: '',
            ),
          ),
          const SizedBox(height: Gap.s),
          OutlinedButton.icon(
            onPressed: _busy ? null : _run,
            icon: const Icon(Icons.auto_awesome),
            label: Text('Break it down ($left left)'),
          ),
          for (var i = 0; i < _habits.length; i++)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: !_off.contains(i),
              onChanged: (on) =>
                  setState(() => on! ? _off.remove(i) : _off.add(i)),
              title: Text(_habits[i].title),
              subtitle: Text(
                '${_habits[i].area.label} · ${_habits[i].minutes} min a day',
              ),
              secondary: IconButton(
                tooltip: 'Edit ${_habits[i].title}',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _edit(i),
              ),
            ),
          if (_habits.length > _off.length) ...[
            const SizedBox(height: Gap.s),
            PrimaryButton(
              label: 'Accept & Add to Sprint',
              busy: _busy,
              onPressed: _accept,
            ),
          ],
        ],
      ),
    );
  }
}
