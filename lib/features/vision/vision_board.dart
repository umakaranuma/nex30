import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/vision.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'check_in_sheet.dart';
import 'covers.dart';
import 'share_board.dart';
import 'vision_editor.dart';

/// Pictures of what each resolution is for. Every card belongs to a sprint, or
/// is one of a few ideas waiting to become one.
class VisionBoard extends ConsumerWidget {
  const VisionBoard({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    if (!data.visionUnlocked) {
      return Padding(
        padding: const EdgeInsets.only(top: Gap.l),
        child: EmptyState(
          icon: Icons.lock_outline,
          title: 'Your board opens with your first sprint',
          message: 'Start one small plan, then give it a picture and a reason.',
          action: PrimaryButton(
            label: 'Start a sprint',
            onPressed: () => context.push('/add'),
          ),
        ),
      );
    }
    final cards = data.visionCards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cards.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: Gap.card),
            child: AppCard(
              padding: EdgeInsets.all(Gap.m),
              child: Text(
                'Nothing pinned yet. Give a sprint a cover and write why it '
                'matters to you.',
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, box) {
            // Very large text gets the full width.
            final columns = MediaQuery.textScalerOf(context).scale(10) <= 14
                ? 2
                : 1;
            final width = (box.maxWidth - Gap.card * (columns - 1)) / columns;
            return Wrap(
              spacing: Gap.card,
              runSpacing: Gap.card,
              children: [
                for (final goal in cards)
                  SizedBox(width: width, child: _VisionCard(goal, data)),
              ],
            );
          },
        ),
        const SizedBox(height: Gap.m),
        OutlinedButton.icon(
          onPressed: () => showVisionEditor(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.colors.primary,
            backgroundColor: context.colors.primary.withValues(alpha: 0.08),
            side: BorderSide(
              color: context.colors.primary.withValues(alpha: 0.4),
            ),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Pin Vision Idea'),
        ),
        if (cards.isNotEmpty)
          TextButton.icon(
            onPressed: () => data.isPro
                ? showShareBoard(context, cards, year)
                : context.push('/paywall'),
            icon: Icon(data.isPro ? Icons.ios_share : Icons.lock_outline),
            label: Text(data.isPro ? 'Share my board' : 'Share with Pro'),
          ),
      ],
    );
  }
}

class _VisionCard extends StatelessWidget {
  const _VisionCard(this.goal, this.data);

  final Goal goal;
  final AppData data;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final badge = visionBadge(goal, data.consistencyOf(goal));
    final detail = goal.outcome.isNotEmpty
        ? goal.outcome
        : goal.status == GoalStatus.later
        ? 'Saved for later'
        : goalNote(data.planner, goal);
    return Semantics(
      button: true,
      child: Material(
        color: c.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: () => showVisionCheckIn(context, goal.id),
          onLongPress: () => showVisionEditor(context, goal: goal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverImage(image: goal.visionImage, area: goal.area),
                    Positioned(
                      top: Gap.s,
                      left: Gap.s,
                      right: Gap.s,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: BadgeChip(badge),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Gap.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall,
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Solid, so it stays readable over any photo.
class BadgeChip extends StatelessWidget {
  const BadgeChip(this.badge, {super.key});

  final VisionBadge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, ink) = badge.quiet
        ? (c.card, c.text)
        : badge.behind
        ? (c.warning, const Color(0xFF1C1200))
        : (c.primary, c.onPrimary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(99),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          badge.text,
          style: context.texts.labelMedium?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
