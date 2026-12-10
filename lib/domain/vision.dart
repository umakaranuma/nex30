import '../core/widgets/labels.dart';
import '../models/models.dart';
import 'sprint.dart';

/// Ideas that can wait on the board before they have a sprint.
const maxFutureCards = 3;

/// Cards with the person's own photo on the free plan.
const freePhotoCards = 1;

enum VisionResult { saved, needsPro, backlogFull }

/// The live line on a card, taken from the sprint behind it.
class VisionBadge {
  const VisionBadge(this.text, {this.behind = false, this.quiet = false});

  final String text;

  /// The pace has slipped.
  final bool behind;

  /// Nothing is running, so there is nothing to celebrate or warn about.
  final bool quiet;
}

VisionBadge visionBadge(Goal goal, Consistency consistency) {
  switch (goal.status) {
    case GoalStatus.later:
      return const VisionBadge('Future idea', quiet: true);
    case GoalStatus.paused:
      return const VisionBadge('Paused', quiet: true);
    case GoalStatus.done:
      return const VisionBadge('Finished');
    case GoalStatus.active:
      break;
  }
  final limit = goal.limit;
  if (limit != null && goal.measure.hasDailyLimit) {
    return VisionBadge(
      goal.measure == Measure.screenTime
          ? 'Under ${formatAmount(limit)}h/day'
          : 'Max ${formatAmount(limit)}/day',
    );
  }
  if (goal.milestones.isNotEmpty) {
    final done = goal.milestones.where((m) => m.done).length;
    return VisionBadge('$done/${goal.milestones.length} Milestones');
  }
  final sprint = consistency.sprint;
  final day = 'Day ${sprint.day}/$sprintLength';
  final pace = consistency.stats(sprint.start, sprintLength).pace;
  if (pace == null) return VisionBadge('$day · Just started');
  return VisionBadge(
    '$day · $pace% ${Pace.of(pace).label}',
    behind: Pace.of(pace) != Pace.onTrack,
  );
}
