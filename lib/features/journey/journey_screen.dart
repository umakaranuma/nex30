import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/cheer.dart';
import '../../domain/coach.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../home/focus_header.dart';
import '../progress/scorecard.dart';
import '../today/step_note.dart';

/// How the resolution is going, one thing to improve, and what comes next.
class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.focus;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const FocusHeader(overline: 'Your journey', fallback: 'Journey'),
            Expanded(
              child: goal == null
                  ? const EmptyState(
                      icon: Icons.route_outlined,
                      title: 'Your journey starts here',
                      message:
                          'Start a resolution and see how it is going, day '
                          'by day.',
                    )
                  : PageWidth(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.m,
                          0,
                          Gap.m,
                          Gap.xl,
                        ),
                        children: _content(context, data, goal),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, AppData data, Goal goal) {
    final c = context.colors;
    final consistency = data.consistencyOf(goal);
    final sprint = consistency.sprint;
    final kept = consistency.kept;
    final check = checkGoal(data.planner, goal);
    final how = howItGoes(check.pace);
    final week = consistency.stats(addDays(data.today, -6), 7);
    final next = nextMilestone(kept);
    final notes = data.logs.values.where((l) => noteOf(l).isNotEmpty).length;
    const space = SizedBox(height: Gap.card);

    // A finished block of 30 days can be shared: on its last day, and for the
    // first few days of the next one.
    final Sprint? finished = sprint.day == sprintLength
        ? sprint
        : sprint.day <= 3 && sprint.start.isAfter(consistency.anchor)
        ? Sprint(addDays(sprint.start, -sprintLength), sprintLength)
        : null;

    Widget row(
      IconData icon,
      String title,
      String? detail,
      VoidCallback? tap,
    ) => ListTile(
      leading: Icon(icon, color: c.primary),
      title: Text(title, style: context.texts.titleSmall),
      subtitle: detail == null ? null : Text(detail),
      trailing: tap == null ? null : const Icon(Icons.chevron_right),
      onTap: tap,
    );

    return [
      AppCard(
        padding: const EdgeInsets.all(Gap.m),
        borderColor: c.primary.withValues(alpha: 0.4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(how.headline, style: context.texts.headlineSmall),
            const SizedBox(height: Gap.xs),
            Text(
              week.due == 0
                  ? how.message
                  : 'You kept ${week.met} of your last '
                        '${plural(week.due, 'day')}. ${how.message}',
            ),
            const SizedBox(height: Gap.m),
            LinearProgressIndicator(
              value: sprint.day / sprintLength,
              minHeight: 10,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: c.border,
              semanticsLabel: 'Day ${sprint.day} of $sprintLength',
            ),
            const SizedBox(height: Gap.xs),
            Text(
              'Day ${sprint.day} of $sprintLength · '
              '${plural(kept, 'day')} kept',
              style: context.texts.bodySmall,
            ),
          ],
        ),
      ),
      space,
      _Improve(goal: goal, check: check),
      space,
      GroupCard(
        children: [
          row(
            Icons.flag_outlined,
            next == null ? 'Every milestone reached' : 'Next: $next days kept',
            next == null ? null : '${next - kept} to go',
            null,
          ),
          row(
            Icons.sticky_note_2_outlined,
            'My notes',
            notes == 0 ? 'Nothing written yet' : plural(notes, 'note'),
            () => context.push('/notes'),
          ),
          row(
            Icons.tune,
            'Review my week',
            'Two minutes to adjust next week',
            () => context.push('/review'),
          ),
          row(
            Icons.history,
            'History and results',
            'Correct a day or log a result',
            () => context.push('/goal/${goal.id}'),
          ),
        ],
      ),
      if (finished != null) ...[
        space,
        FilledButton.icon(
          onPressed: () => showScorecard(
            context,
            sprint: finished,
            stats: consistency.stats(finished.start, sprintLength),
            streak: consistency.streak,
          ),
          icon: const Icon(Icons.ios_share),
          label: const Text('Share my 30 days'),
        ),
      ],
    ];
  }
}

/// A single suggestion, never a list: from the AI coach when they asked it,
/// otherwise from their own records.
class _Improve extends ConsumerStatefulWidget {
  const _Improve({required this.goal, required this.check});

  final Goal goal;
  final GoalCheck check;

  @override
  ConsumerState<_Improve> createState() => _ImproveState();
}

class _ImproveState extends ConsumerState<_Improve> {
  bool _busy = false;

  Future<void> _ask() async {
    setState(() => _busy = true);
    await runAi(
      context,
      () => ref.read(appProvider.notifier).askCoach(),
      go: (route) => context.push(route),
    );
    if (mounted) setState(() => _busy = false);
  }

  /// A step that felt hard twice or more in the last week.
  GoalAction? _hard(AppData data, List<GoalAction> actions) {
    for (final a in actions) {
      var times = 0;
      for (var i = 0; i < 7; i++) {
        final key = ActionLog.keyFor(a.id, addDays(data.today, -i));
        if (data.feelings[key] == 'hard') times++;
      }
      if (times >= 2) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final app = ref.read(appProvider.notifier);
    final c = context.colors;
    final goal = widget.goal;
    final check = widget.check;
    final actions = data.planner.actionsOf(goal);
    final saved = app.coachReport;
    // Advice older than a week no longer describes the records.
    final report =
        saved != null &&
            daysBetween(DateTime.parse(saved.date), data.today) <= 7
        ? saved
        : null;
    final advice = report?.of(goal.id);

    var title = 'One thing to improve';
    var text = check.tip;
    String? change;
    String button = 'Try it';
    Future<void> Function()? apply;

    final hard = _hard(data, actions);
    if (advice != null) {
      title = 'Your coach says';
      text = [advice.message, advice.tip].where((s) => s.isNotEmpty).join(' ');
      final step = actions.where((a) => a.id == advice.actionId).firstOrNull;
      if (advice.hasChange && step != null) {
        change =
            '${step.title}, ${[if (advice.perWeek != null) '${advice.perWeek}× a week', if (advice.minutes != null) '${advice.minutes} min', if (advice.smallTitle != null) 'busy days: ${advice.smallTitle}'].join(', ')}';
        apply = () => app.applyCoach(advice);
      }
    } else if (hard != null && goal.kind != GoalKind.project) {
      text = '"${hard.title}" has felt hard lately. Smaller is still progress.';
      button = 'Make it smaller';
      apply = () => showAdjustSheet(context, hard);
    } else if (check.suggestion case final s?) {
      change = '${s.action.title}, ${s.perWeek}× a week';
      apply = () => app.adjust(s.action, perWeek: s.perWeek);
    }

    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      borderColor: c.border.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: c.primary),
              const SizedBox(width: Gap.s),
              Expanded(child: Text(title, style: context.texts.titleMedium)),
            ],
          ),
          const SizedBox(height: Gap.s),
          Text(text),
          if (change != null) ...[
            const SizedBox(height: Gap.s),
            Text('Suggested: $change', style: context.texts.labelLarge),
          ],
          if (apply != null) ...[
            const SizedBox(height: Gap.card),
            FilledButton(
              onPressed: () async {
                await apply!();
                if (change != null && context.mounted) {
                  showMessage(context, 'Plan updated.');
                }
              },
              child: Text(button),
            ),
          ],
          if (aiMayDiscuss(goal, actions)) ...[
            const SizedBox(height: Gap.xs),
            TextButton.icon(
              onPressed: _busy ? null : _ask,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome, size: 18),
              label: Text(
                report == null ? 'Ask the AI coach' : 'Ask the coach again',
              ),
            ),
            // Said before it is sent, not after.
            Text(
              '${plural(data.aiRequestsLeft, 'AI request')} left. Asking '
              'sends your step names, results and recent notes to Google '
              'Gemini.',
              textAlign: TextAlign.center,
              style: context.texts.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
