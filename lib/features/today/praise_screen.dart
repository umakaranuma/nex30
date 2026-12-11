import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../domain/cheer.dart';
import '../../domain/schedule.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import 'step_note.dart';

/// Records something with [act] and, when that finishes the step (or its small
/// version), says well done.
///
/// The card that was tapped may leave the screen, so everything needed
/// afterwards is taken first.
Future<void> runStep(
  BuildContext context,
  DayItem item,
  Future<void> Function() act,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context, rootNavigator: true);
  bool shown() =>
      container.read(appProvider).logFor(item.action.id, item.date)?.showedUp ??
      false;
  final before = shown();
  await act();
  if (before || !shown() || !navigator.mounted) return;
  ScaffoldMessenger.maybeOf(navigator.context)?.hideCurrentSnackBar();
  await navigator.push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PraiseScreen(item: item),
    ),
  );
}

/// The moment after a step: praise, how far they are, and how it felt.
class PraiseScreen extends ConsumerWidget {
  const PraiseScreen({super.key, required this.item});

  final DayItem item;

  static const _feelings = {'easy': 'Easy', 'okay': 'Okay', 'hard': 'Hard'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final app = ref.read(appProvider.notifier);
    final c = context.colors;
    final goal = data.goal(item.goal.id) ?? item.goal;
    final consistency = data.consistencyOf(goal);
    final day = consistency.sprint.day;
    final log = data.logFor(item.action.id, item.date);
    final felt = data.feelings[ActionLog.keyFor(item.action.id, item.date)];
    final cheer = cheerFor(
      resolution: goal.title,
      why: goal.visionWhy ?? '',
      kept: consistency.kept,
      streak: data.showStreaks ? consistency.streak : null,
      allDone: data.planner
          .itemsOn(data.today)
          .where((i) => i.goal.id == goal.id)
          .every((i) => i.completed || i.skipped),
      small: log?.status == LogStatus.small,
    );

    return Scaffold(
      body: SafeArea(
        child: PageWidth(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Gap.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.4, end: 1),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 450),
                            curve: Curves.easeOutBack,
                            builder: (_, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                            child: Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.primary.withValues(alpha: 0.14),
                              ),
                              child: Icon(
                                Icons.emoji_events,
                                size: 52,
                                color: c.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: Gap.l),
                        Semantics(
                          header: true,
                          child: Text(
                            cheer.headline,
                            textAlign: TextAlign.center,
                            style: context.texts.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: Gap.s),
                        Text(cheer.message, textAlign: TextAlign.center),
                        const SizedBox(height: Gap.l),
                        LinearProgressIndicator(
                          value: day / sprintLength,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(99),
                          backgroundColor: c.border,
                          semanticsLabel: 'Day $day of $sprintLength',
                        ),
                        const SizedBox(height: Gap.xs),
                        Text(
                          'Day $day of $sprintLength',
                          textAlign: TextAlign.center,
                          style: context.texts.bodySmall,
                        ),
                        const SizedBox(height: Gap.l),
                        Text(
                          'How did it feel?',
                          textAlign: TextAlign.center,
                          style: context.texts.titleSmall,
                        ),
                        const SizedBox(height: Gap.s),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: Gap.s,
                          children: [
                            for (final f in _feelings.entries)
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text(f.value),
                                selected: felt == f.key,
                                onSelected: (_) => app.setFeeling(
                                  item.action,
                                  item.date,
                                  f.key,
                                ),
                              ),
                          ],
                        ),
                        if (felt == 'hard' && goal.kind != GoalKind.project)
                          TextButton.icon(
                            onPressed: () =>
                                showAdjustSheet(context, item.action),
                            icon: const Icon(Icons.spa_outlined),
                            label: const Text('Make it easier next time'),
                          ),
                        TextButton.icon(
                          onPressed: () => editNote(
                            context,
                            app,
                            item.action,
                            item.date,
                            initial: noteOf(log),
                          ),
                          icon: const Icon(Icons.edit_note),
                          label: Text(
                            noteOf(log).isEmpty ? 'Add a note' : 'Edit my note',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
                child: SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: 'Continue',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
