import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';

/// The top of each tab: the one resolution it is about, in their own words.
/// With more than one running, tapping it switches.
class FocusHeader extends ConsumerWidget {
  const FocusHeader({
    super.key,
    required this.overline,
    required this.fallback,
  });

  final String overline;

  /// The title while there is no resolution yet.
  final String fallback;

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final data = ref.read(appProvider);
    final choice = await showActionSheet(
      context,
      title: 'Which resolution?',
      actions: [
        for (final g in data.activeGoals)
          SheetAction(g.id, goalIcon(g), g.title),
        const SheetAction('', Icons.add, 'Add a resolution'),
      ],
    );
    if (choice == null || !context.mounted) return;
    if (choice.isEmpty) {
      await context.push('/add');
      return;
    }
    await ref.read(appProvider.notifier).setFocus(choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.focus;
    final several = data.activeGoals.length > 1;
    final title = Text(
      goal?.title ?? fallback,
      style: context.texts.headlineSmall,
    );
    return PageWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.l, Gap.s, Gap.card),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    overline,
                    style: context.texts.labelLarge?.copyWith(
                      color: context.colors.primary,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                  if (!several)
                    Semantics(header: true, child: title)
                  else
                    Tooltip(
                      message: 'Switch resolution',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _choose(context, ref),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: title),
                            Icon(
                              Icons.expand_more,
                              color: context.colors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const ProfileButton(),
          ],
        ),
      ),
    );
  }
}
