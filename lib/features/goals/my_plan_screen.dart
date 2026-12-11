import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/option_icons.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../home/focus_header.dart';
import '../today/today_screen.dart';
import 'action_editor.dart';

/// Everything about the resolution is theirs to change, in one place.
class MyPlanScreen extends ConsumerWidget {
  const MyPlanScreen({super.key});

  static const _maxActions = 20;

  Future<void> _editWords(
    BuildContext context,
    WidgetRef ref,
    Goal goal,
  ) async {
    final text = await askText(
      context,
      title: 'My resolution, in my words',
      initial: goal.title,
      maxLength: 80,
    );
    if (text != null) {
      await ref
          .read(appProvider.notifier)
          .updateGoal(goal.copyWith(title: text));
    }
  }

  /// Adds a step, or changes [action].
  Future<void> _editStep(
    BuildContext context,
    WidgetRef ref,
    Goal goal, [
    GoalAction? action,
  ]) async {
    final draft = await showActionEditor(
      context,
      kind: goal.kind,
      initial: action?.toDraft(),
      unit: goal.unit,
    );
    if (draft == null) return;
    if (draft.reminderTime != null) {
      await ref.read(notificationProvider).requestPermission();
    }
    final app = ref.read(appProvider.notifier);
    await (action == null
        ? app.addAction(goal.id, draft)
        : app.updateAction(action, draft));
  }

  /// Picks a time for a daily notification and turns it on.
  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    String current,
    Future<void> Function(String) save,
  ) async {
    final parts = current.split(':');
    final time = await pickTime(
      context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (time == null) return;
    final allowed = await ref.read(notificationProvider).requestPermission();
    if (!allowed) {
      if (context.mounted) {
        showMessage(context, 'Notifications are turned off for this app.');
      }
      return;
    }
    await save(
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const FocusHeader(overline: 'My plan', fallback: 'Make it yours'),
            Expanded(
              child: PageWidth(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.xl),
                  children: _content(context, ref, data),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, WidgetRef ref, AppData data) {
    final c = context.colors;
    final app = ref.read(appProvider.notifier);
    final goal = data.focus;
    final others = [
      for (final g in data.goals)
        if (g.id != goal?.id) g,
    ];
    final actions = goal == null
        ? const <GoalAction>[]
        : data.planner.actionsOf(goal);

    Widget field(IconData icon, String label, String value, VoidCallback tap) =>
        ListTile(
          leading: Icon(icon, color: c.primary),
          title: Text(label, style: context.texts.bodySmall),
          subtitle: Text(value, style: context.texts.titleSmall),
          trailing: Icon(Icons.edit_outlined, size: 20, color: c.textMuted),
          onTap: tap,
        );

    Widget daily({
      required String title,
      required String off,
      required String suggested,
      required String? time,
      required Future<void> Function(String?) save,
    }) => ListTile(
      title: Text(title, style: context.texts.titleSmall),
      subtitle: Text(time == null ? off : 'Every day at $time'),
      onTap: () => _pick(context, ref, time ?? suggested, save),
      trailing: Switch(
        value: time != null,
        onChanged: (on) =>
            on ? _pick(context, ref, suggested, save) : save(null),
      ),
    );

    return [
      if (goal != null) ...[
        GroupCard(
          children: [
            field(
              Icons.format_quote,
              'My words',
              goal.title,
              () => _editWords(context, ref, goal),
            ),
            field(
              Icons.favorite_outline,
              'Why it matters to me',
              (goal.visionWhy ?? '').isEmpty
                  ? 'Add your reason'
                  : goal.visionWhy!,
              () => editWhy(context, ref, goal),
            ),
          ],
        ),
        SectionTitle(
          goal.kind == GoalKind.project ? 'My tasks' : 'My steps',
          trailing: actions.length < _maxActions
              ? TextButton.icon(
                  onPressed: () => _editStep(context, ref, goal),
                  icon: const Icon(Icons.add),
                  label: const Text('Add step'),
                )
              : null,
        ),
        if (actions.isEmpty)
          const Text('No steps yet. Add the first one.')
        else
          GroupCard(
            children: [
              for (final a in actions)
                ListTile(
                  leading: IconTile(
                    actionArt(
                      a.title,
                      goal.resolution,
                      goal.title,
                      goal.area,
                    ).$1,
                    color: c.primary,
                    size: 36,
                  ),
                  title: Text(a.title, style: context.texts.titleSmall),
                  subtitle: Text(
                    [
                      if (a.minutes != null) '${a.minutes} min',
                      scheduleLabel(a.weekdays, a.perWeek, monthly: a.monthly),
                      a.reminderTime == null
                          ? 'no reminder'
                          : 'reminder ${a.reminderTime}',
                    ].join(' · '),
                  ),
                  onTap: () => _editStep(context, ref, goal, a),
                  trailing: IconButton(
                    tooltip: 'Remove ${a.title}',
                    icon: Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: c.textMuted,
                    ),
                    onPressed: () async {
                      final yes = await confirm(
                        context,
                        title: 'Remove this step?',
                        message: 'Its history is removed too.',
                        action: 'Remove',
                      );
                      if (yes) await app.deleteAction(a);
                    },
                  ),
                ),
            ],
          ),
      ],
      const SectionTitle('Notifications'),
      GroupCard(
        children: [
          daily(
            title: 'Morning plan',
            off: 'What is on today',
            suggested: '08:00',
            time: data.overviewTime,
            save: app.setOverviewTime,
          ),
          daily(
            title: 'Evening check-in',
            off: '"Did you do it today?"',
            suggested: '20:00',
            time: data.eveningTime,
            save: app.setEveningTime,
          ),
          SwitchListTile(
            title: Text('Praise', style: context.texts.titleSmall),
            subtitle: const Text('A good word the morning after a good day'),
            value: data.praise,
            onChanged: app.setPraise,
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: Gap.xs),
        child: Text(
          'Each step can also have its own reminder time: tap the step.',
          style: context.texts.bodySmall,
        ),
      ),
      if (goal != null) ...[
        const SectionTitle('More'),
        GroupCard(
          children: [
            ListTile(
              leading: Icon(Icons.image_outlined, color: c.primary),
              title: const Text('My vision board'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/vision'),
            ),
            ListTile(
              leading: Icon(Icons.pause_circle_outline, color: c.primary),
              title: const Text('Pause this resolution'),
              onTap: () => app.setStatus(goal, GoalStatus.paused),
            ),
            ListTile(
              leading: Icon(Icons.more_horiz, color: c.primary),
              title: const Text('Finish, delete and history'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/goal/${goal.id}'),
            ),
          ],
        ),
      ],
      if (others.isNotEmpty) ...[
        const SectionTitle('Other resolutions'),
        GroupCard(
          children: [
            for (final g in others)
              ListTile(
                leading: Icon(goalIcon(g), color: c.primary),
                title: Text(g.title),
                subtitle: Text(switch (g.status) {
                  GoalStatus.active => 'Running · tap to focus on it',
                  GoalStatus.paused => 'Paused',
                  GoalStatus.later => 'Saved for later',
                  GoalStatus.done => 'Finished',
                }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => g.isActive
                    ? app.setFocus(g.id)
                    : context.push('/goal/${g.id}'),
              ),
          ],
        ),
      ],
      const SizedBox(height: Gap.m),
      OutlinedButton.icon(
        onPressed: () => context.push('/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add a resolution'),
      ),
      if (!data.isPro)
        Padding(
          padding: const EdgeInsets.only(top: Gap.xs),
          child: Text(
            '${data.activeGoals.length} of ${AppConfig.freeActiveGoals} free '
            'in use',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall,
          ),
        ),
    ];
  }
}
