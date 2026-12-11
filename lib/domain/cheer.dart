/// The words the app uses to encourage. They praise what was done and never
/// claim a result the records cannot show.
library;

import 'sprint.dart';

/// Days with something done that are worth marking.
const milestones = [3, 7, 14, 21, 30, 50, 75, 100, 150, 200, 300, 365];

/// The next one after [kept] days.
int? nextMilestone(int kept) => milestones.where((m) => m > kept).firstOrNull;

class Cheer {
  const Cheer(this.headline, this.message);

  final String headline;
  final String message;
}

/// What to say right after a step. [streak] is null when streaks are off.
Cheer cheerFor({
  required String resolution,
  required String why,
  required int kept,
  required int? streak,
  required bool allDone,
  required bool small,
}) {
  final String headline;
  if (small) {
    headline = 'A small step still counts.';
  } else if (kept <= 1) {
    headline = 'Day one is done.';
  } else if (streak != null && milestones.contains(streak)) {
    headline = streak == 7
        ? 'Brilliant. A whole week in a row.'
        : 'Brilliant. $streak days in a row.';
  } else if (milestones.contains(kept)) {
    headline = 'You have shown up $kept days.';
  } else if (allDone) {
    headline = 'All done for today.';
  } else {
    const warm = ['Nicely done.', 'Well done.', 'One more.', 'Good work.'];
    headline = warm[kept % warm.length];
  }
  return Cheer(
    headline,
    why.isNotEmpty
        ? 'You are doing this for: $why'
        : kept <= 1
        ? 'Starting is the hardest part of "$resolution".'
        : 'Every tick moves you towards "$resolution".',
  );
}

/// How it is going, in plain words.
Cheer howItGoes(Pace? pace) => switch (pace) {
  Pace.onTrack => const Cheer('Going well', 'Keep the plan as it is.'),
  Pace.needsFocus => const Cheer(
    'Close, with a little care',
    'A few steps slipped. One small change helps.',
  ),
  Pace.offRoute => const Cheer(
    'Let\'s make it easier',
    'The plan is heavier than your days right now. That is fixable.',
  ),
  null => const Cheer(
    'Just getting started',
    'Tick today\'s step and your journey begins.',
  ),
};
