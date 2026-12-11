import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../domain/schedule.dart';
import '../../domain/vision.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../onboarding/setup_screen.dart';
import '../today/limit_card.dart';
import 'covers.dart';
import 'vision_board.dart';
import 'vision_editor.dart';

/// From the picture straight to today's steps.
Future<void> showVisionCheckIn(BuildContext context, String goalId) =>
    showAppSheet<void>(
      context,
      (sheet) => _CheckIn(goalId: goalId, page: context),
    );

class _CheckIn extends ConsumerWidget {
  const _CheckIn({required this.goalId, required this.page});

  final String goalId;

  /// The screen underneath, which outlives the sheet.
  final BuildContext page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.goal(goalId);
    if (goal == null) return const SizedBox.shrink();
    final why = goal.visionWhy ?? '';
    final planner = data.planner;
    final items = [
      for (final i in planner.itemsOn(data.today))
        if (i.goal.id == goal.id && !i.skipped) i,
    ];

    void leave(void Function() then) {
      Navigator.pop(context);
      then();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Gap.radius),
          child: SizedBox(
            height: 170,
            child: CoverImage(
              image: goal.visionImage,
              area: goal.area,
              fallback: resolutionCover(goal.resolution, goal.title, goal.area),
            ),
          ),
        ),
        const SizedBox(height: Gap.card),
        Text(goal.title, style: context.texts.headlineSmall),
        const SizedBox(height: Gap.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: BadgeChip(visionBadge(goal, data.consistencyOf(goal))),
        ),
        if (why.isNotEmpty) ...[
          const SizedBox(height: Gap.card),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.format_quote, color: context.colors.primary),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  why,
                  style: context.texts.bodyLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: Gap.m),
        if (goal.status == GoalStatus.later) ...[
          const Text('Not started yet. One tap turns it into a 30-day sprint.'),
          const SizedBox(height: Gap.card),
          PrimaryButton(
            label: 'Start this sprint',
            onPressed: () => leave(() {
              if (!ref.read(appProvider).canAddGoal) {
                page.push('/paywall');
                return;
              }
              page.push(
                '/plan',
                extra: [SetupRequest(resolutionFor(goal), goalId: goal.id)],
              );
            }),
          ),
        ] else if (goal.isActive) ...[
          Text('Today', style: context.texts.titleMedium),
          const SizedBox(height: Gap.s),
          if (items.isEmpty && !goal.measure.hasDailyLimit)
            const Text('Nothing planned today. Rest counts too.'),
          if (items.isNotEmpty)
            GroupCard(children: [for (final i in items) _Step(i)]),
          if (goal.measure.hasDailyLimit) ...[
            if (items.isNotEmpty) const SizedBox(height: Gap.s),
            LimitCard(goal: goal, opens: false),
          ],
        ],
        const SizedBox(height: Gap.card),
        OutlinedButton(
          onPressed: () => leave(() => page.push('/goal/${goal.id}')),
          child: const Text('Open resolution'),
        ),
        TextButton.icon(
          onPressed: () => leave(() => showVisionEditor(page, goal: goal)),
          icon: const Icon(Icons.edit_outlined),
          label: Text(goal.hasVision ? 'Edit card' : 'Add a picture and a why'),
        ),
      ],
    );
  }
}

/// One of today's steps, checked off where it is.
class _Step extends ConsumerWidget {
  const _Step(this.item);

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final app = ref.read(appProvider.notifier);
    final action = item.action;
    // A savings-style step records an amount, not a tick.
    final amount =
        item.goal.kind == GoalKind.target &&
        action.type == TrackingType.targetNumber;

    Future<void> press() async {
      HapticFeedback.mediumImpact();
      if (!amount) {
        await app.toggleDone(action, date: item.date);
        return;
      }
      final value = await askAmount(
        context,
        title: 'Add amount',
        unit: item.goal.unit,
      );
      if (value != null) {
        await app.addAmount(action, value, date: item.date);
      }
    }

    return ListTile(
      onTap: press,
      title: Text(action.title),
      subtitle: Text(
        item.log == null
            ? (action.minutes == null
                  ? 'Not done yet'
                  : '${action.minutes} min')
            : logSummary(action, item.log, item.goal.kind),
      ),
      trailing: IconButton(
        tooltip: amount
            ? 'Add amount: ${action.title}'
            : item.completed
            ? 'Undo ${action.title}'
            : 'Done: ${action.title}',
        icon: Icon(
          amount
              ? Icons.add_circle_outline
              : item.completed
              ? Icons.check_circle
              : Icons.circle_outlined,
          color: item.completed ? c.primary : c.textMuted,
          size: 30,
        ),
        onPressed: press,
      ),
    );
  }
}
