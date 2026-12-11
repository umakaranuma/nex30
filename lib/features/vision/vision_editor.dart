import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../domain/vision.dart';
import '../../models/models.dart';
import '../../services/vision_photos.dart';
import '../../state/app_controller.dart';
import '../onboarding/setup_screen.dart';
import 'covers.dart';

/// Makes or changes a card. Without [goal], it first asks what the card is for.
Future<void> showVisionEditor(BuildContext context, {Goal? goal}) =>
    showAppSheet<void>(context, (sheet) => _Editor(goal: goal, page: context));

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.goal, required this.page});

  final Goal? goal;
  final BuildContext page;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late Goal? _goal = widget.goal;
  bool _idea = false;
  late String? _image = widget.goal?.hasVision ?? false
      ? widget.goal!.visionImage
      : null;
  late final _why = TextEditingController(text: widget.goal?.visionWhy ?? '');
  final _title = TextEditingController();

  /// Read up front: dispose can no longer reach [ref].
  late final VisionPhotos _photos;

  /// Chosen in this sheet and not saved yet.
  String? _unsaved;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _photos = ref.read(visionPhotosProvider);
    // With every resolution on the board, an idea is the only choice left.
    _idea =
        widget.goal == null &&
        !ref
            .read(appProvider)
            .goals
            .any((g) => !g.hasVision && g.status != GoalStatus.done);
  }

  @override
  void dispose() {
    _why.dispose();
    _title.dispose();
    _photos.delete(_unsaved);
    super.dispose();
  }

  void _upgrade() {
    Navigator.pop(context);
    widget.page.push('/paywall');
  }

  Future<void> _pickPhoto() async {
    // Asked before choosing, so nobody picks a photo they cannot use.
    final goal = _goal ?? _blank;
    if (ref.read(appProvider).visionBlock(goal, '${photoPrefix}new.jpg') ==
        VisionResult.needsPro) {
      _upgrade();
      return;
    }
    try {
      final photo = await _photos.pick();
      if (photo == null || !mounted) return;
      await _photos.delete(_unsaved);
      setState(() => _image = _unsaved = photo);
    } catch (e) {
      if (mounted) setState(() => _error = 'That photo could not be opened.');
    }
  }

  /// Stands in for an idea that has no resolution yet.
  Goal get _blank => Goal(
    id: '',
    userId: '',
    title: '',
    kind: GoalKind.routine,
    status: GoalStatus.later,
    startDate: ref.read(appProvider).today,
  );

  Future<void> _save() async {
    final app = ref.read(appProvider.notifier);
    final goal = _goal;
    final area = goal?.area ?? LifeArea.other;
    final image = _image ?? defaultCover(area).id;

    GoalPlan? idea;
    if (goal == null) {
      final text = _title.text.trim();
      if (!_idea) {
        setState(() => _error = 'Choose what this card is for.');
        return;
      }
      if (text.length < 3) {
        setState(() => _error = 'Write a few words about the idea first.');
        return;
      }
      if (mentionsAlcohol(text) && !Env.drinkingSupport) {
        setState(() => _error = unsupportedDrinking);
        return;
      }
      idea = savedForLater(
        mentionsAlcohol(text) ? drinking : customResolution(text),
      );
    }

    setState(() => _busy = true);
    final result = goal == null
        ? await app.pinFutureIdea(idea!, image: image, why: _why.text)
        : await app.saveVision(goal, image: image, why: _why.text);
    if (!mounted) return;
    switch (result) {
      case VisionResult.saved:
        // A photo on the card stays; one they swapped away from is dropped.
        if (_unsaved == image) _unsaved = null;
        Navigator.pop(context);
      case VisionResult.needsPro:
        _upgrade();
      case VisionResult.backlogFull:
        setState(() {
          _busy = false;
          _error =
              '$maxFutureCards future ideas is the limit. Start or remove one '
              'first.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final goal = _goal;
    final area = goal?.area ?? LifeArea.other;
    final selected = _image ?? defaultCover(area).id;
    final editing = widget.goal?.hasVision ?? false;
    final open = [
      for (final g in data.goals)
        if (!g.hasVision && g.status != GoalStatus.done) g,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          editing ? 'Edit vision card' : 'Pin a vision idea',
          style: context.texts.titleLarge,
        ),
        if (widget.goal == null) ...[
          const SizedBox(height: Gap.card),
          Text('What is it for?', style: context.texts.titleSmall),
          const SizedBox(height: Gap.xs),
          Wrap(
            spacing: Gap.s,
            children: [
              for (final g in open)
                ChoiceChip(
                  label: Text(g.title),
                  selected: goal?.id == g.id,
                  onSelected: (_) => setState(() {
                    _goal = g;
                    _idea = false;
                    _error = null;
                  }),
                ),
              ChoiceChip(
                label: const Text('A future idea'),
                selected: _idea,
                onSelected: (_) => setState(() {
                  _goal = null;
                  _idea = true;
                  _error = null;
                }),
              ),
            ],
          ),
          if (_idea) ...[
            const SizedBox(height: Gap.s),
            TextField(
              key: const Key('idea-title'),
              controller: _title,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'For example, visit Japan',
                counterText: '',
              ),
            ),
          ],
        ] else
          Text(widget.goal!.title, style: context.texts.bodySmall),
        const SizedBox(height: Gap.card),
        ClipRRect(
          borderRadius: BorderRadius.circular(Gap.radius),
          child: SizedBox(
            height: 140,
            child: CoverImage(image: selected, area: area),
          ),
        ),
        const SizedBox(height: Gap.card),
        SizedBox(
          height: 60,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: covers.length,
            separatorBuilder: (_, _) => const SizedBox(width: Gap.s),
            itemBuilder: (_, i) {
              final cover = covers[i];
              final on = cover.id == selected;
              return Semantics(
                button: true,
                selected: on,
                label: 'Cover: ${cover.label}',
                child: GestureDetector(
                  key: ValueKey(cover.id),
                  onTap: () => setState(() => _image = cover.id),
                  child: Container(
                    width: 60,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        width: 2,
                        color: on ? c.primary : Colors.transparent,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CoverArt(cover),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: Gap.s),
        OutlinedButton.icon(
          onPressed: _busy ? null : _pickPhoto,
          icon: const Icon(Icons.photo_outlined),
          label: const Text('Use my own photo'),
        ),
        Text(
          'Your photo is shrunk and kept on this phone only.',
          textAlign: TextAlign.center,
          style: context.texts.bodySmall,
        ),
        const SizedBox(height: Gap.card),
        TextField(
          key: const Key('vision-why'),
          controller: _why,
          maxLength: 140,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Why does this matter to you? (optional)',
          ),
        ),
        if (_error != null) ...[
          Text(_error!, style: TextStyle(color: c.danger)),
          const SizedBox(height: Gap.s),
        ],
        PrimaryButton(label: 'Save card', busy: _busy, onPressed: _save),
        if (editing)
          TextButton(
            onPressed: () async {
              final remove = await confirm(
                context,
                title: 'Remove this vision card?',
                message: 'The card and its photo will be removed.',
                action: 'Remove card',
                cancelLabel: 'Keep card',
              );
              if (!remove || !mounted || !context.mounted) return;
              final app = ref.read(appProvider.notifier);
              Navigator.pop(context);
              await app.removeVision(widget.goal!);
            },
            child: Text('Remove card', style: TextStyle(color: c.danger)),
          ),
      ],
    );
  }
}
