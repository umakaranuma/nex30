import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/option_icons.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../today/step_note.dart';

/// Every note the person has written, newest first.
class NotesView extends ConsumerStatefulWidget {
  const NotesView({super.key});

  @override
  ConsumerState<NotesView> createState() => _NotesViewState();
}

class _NotesViewState extends ConsumerState<NotesView> {
  String? _goal;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final actions = {for (final a in data.actions) a.id: a};
    final all = <(Goal, GoalAction, ActionLog)>[
      for (final log in data.logs.values)
        if (noteOf(log).isNotEmpty)
          if (actions[log.actionId] case final action?)
            if (data.goal(action.goalId) case final goal?) (goal, action, log),
    ]..sort((a, b) => b.$3.date.compareTo(a.$3.date));

    if (all.isEmpty) {
      return const EmptyState(
        icon: Icons.sticky_note_2_outlined,
        title: 'No notes yet',
        message:
            'Tick a step, then tap Add note. Everything you write is kept here.',
      );
    }

    final goals = {for (final (goal, _, _) in all) goal.id: goal};
    final chosen = goals.containsKey(_goal) ? _goal : null;
    final shown = [
      for (final entry in all)
        if (chosen == null || entry.$1.id == chosen) entry,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.xl),
      children: [
        if (goals.length > 1)
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: chosen == null,
                onSelected: (_) => setState(() => _goal = null),
              ),
              for (final goal in goals.values)
                ChoiceChip(
                  label: Text(goal.title),
                  selected: chosen == goal.id,
                  onSelected: (_) => setState(() => _goal = goal.id),
                ),
            ],
          ),
        for (var i = 0; i < shown.length; i++) ...[
          if (i == 0 || shown[i].$3.date != shown[i - 1].$3.date)
            SectionTitle(dayLabel(shown[i].$3.date, data.today))
          else
            const SizedBox(height: Gap.s),
          Builder(
            builder: (context) {
              final (goal, action, log) = shown[i];
              final (icon, _) = actionArt(
                action.title,
                goal.resolution,
                goal.title,
                goal.area,
              );
              final app = ref.read(appProvider.notifier);
              return AppCard(
                padding: const EdgeInsets.fromLTRB(
                  Gap.card,
                  Gap.card,
                  Gap.xs,
                  Gap.card,
                ),
                borderColor: c.border.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ExcludeSemantics(
                          child: IconTile(icon, color: c.primary, size: 36),
                        ),
                        const SizedBox(width: Gap.card),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                action.title,
                                style: context.texts.titleSmall,
                              ),
                              Text(goal.title, style: context.texts.bodySmall),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit note',
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: c.textMuted,
                          ),
                          onPressed: () => editNote(
                            context,
                            app,
                            action,
                            log.date,
                            initial: noteOf(log),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete note',
                          icon: Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: c.textMuted,
                          ),
                          onPressed: () async {
                            final yes = await confirm(
                              context,
                              title: 'Delete this note?',
                              message: noteOf(log),
                              action: 'Delete',
                            );
                            if (yes) {
                              await app.addNote(action, '', date: log.date);
                            }
                          },
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, Gap.s, Gap.s, 0),
                      child: Text(noteOf(log), style: context.texts.bodyLarge),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
