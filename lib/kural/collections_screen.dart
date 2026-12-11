import 'package:flutter/material.dart';

import 'kural_controller.dart';
import 'kural_theme.dart';
import 'pro_sheet.dart';
import 'quote.dart';
import 'quote_actions.dart';
import 'quote_card.dart';
import 'sheets.dart';

/// Creates a collection, or renames [existing]. Returns the collection's id.
Future<String?> showCollectionEditor(
  BuildContext context,
  KuralController controller, {
  MoodCollection? existing,
}) => showSheet<String>(
  context,
  _CollectionEditor(controller: controller, existing: existing),
);

class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key, required this.controller});
  final KuralController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final collections = controller.collections;
      return Scaffold(
        appBar: AppBar(title: const Text('Collections')),
        floatingActionButton: controller.isPro
            ? FloatingActionButton.extended(
                onPressed: () => showCollectionEditor(context, controller),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New collection'),
              )
            : null,
        body: !controller.isPro
            ? EmptyNote(
                icon: Icons.collections_bookmark_outlined,
                text:
                    'Group the words you return to. Collections are part '
                    'of Nex30 Pro.',
                action: OutlinedButton(
                  onPressed: () => showPro(context, controller),
                  child: const Text('Explore Nex30 Pro'),
                ),
              )
            : collections.isEmpty
            ? const EmptyNote(
                icon: Icons.collections_bookmark_outlined,
                text:
                    'No collections yet. Create one, then add quotes from '
                    'the ••• menu on any card.',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                itemCount: collections.length,
                itemBuilder: (context, i) {
                  final collection = collections[i];
                  final count = controller.quotesIn(collection).length;
                  final mood = collection.mood;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Icon(
                        mood == null
                            ? Icons.bookmark_outline_rounded
                            : moodIcon(mood),
                        color: context.colors.accent,
                      ),
                      title: Text(collection.name),
                      subtitle: Text(
                        [
                          if (mood != null) moodLabel(mood),
                          count == 1 ? '1 quote' : '$count quotes',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => CollectionScreen(
                            controller: controller,
                            collectionId: collection.id,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      );
    },
  );
}

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({
    super.key,
    required this.controller,
    required this.collectionId,
  });
  final KuralController controller;
  final String collectionId;

  Future<void> _delete(BuildContext context, MoodCollection collection) async {
    final sure = await confirm(
      context,
      title: 'Delete “${collection.name}”?',
      body: 'The collection is removed. The quotes stay in your library.',
      action: 'Delete collection',
      cancel: 'Keep it',
    );
    if (!sure || !context.mounted) return;
    final navigator = Navigator.of(context);
    try {
      await controller.deleteCollection(collection.id);
      navigator.pop();
    } catch (error) {
      if (context.mounted) await showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final collection = controller.collections
          .where((c) => c.id == collectionId)
          .firstOrNull;
      // It has just been deleted and this page is on its way out.
      if (collection == null) return const Scaffold();
      final quotes = controller.quotesIn(collection);
      return Scaffold(
        appBar: AppBar(
          title: Text(collection.name),
          actions: [
            PopupMenuButton<String>(
              onSelected: (value) => value == 'rename'
                  ? showCollectionEditor(
                      context,
                      controller,
                      existing: collection,
                    )
                  : _delete(context, collection),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
        body: quotes.isEmpty
            ? const EmptyNote(
                icon: Icons.bookmark_add_outlined,
                text:
                    'Nothing here yet. Open the ••• menu on any quote and '
                    'tick this collection.',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: quotes.length,
                itemBuilder: (context, i) => _CollectionEntry(
                  key: ValueKey(quotes[i].id),
                  quote: quotes[i],
                  controller: controller,
                  collectionId: collection.id,
                ),
              ),
      );
    },
  );
}

class _CollectionEntry extends StatelessWidget {
  const _CollectionEntry({
    super.key,
    required this.quote,
    required this.controller,
    required this.collectionId,
  });
  final Quote quote;
  final KuralController controller;
  final String collectionId;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        QuoteTile(quote: quote, controller: controller),
        TextButton.icon(
          onPressed: () async {
            try {
              await controller.removeFromCollection(collectionId, quote);
            } catch (error) {
              if (context.mounted) await showError(context, error);
            }
          },
          icon: const Icon(Icons.remove_circle_outline_rounded, size: 17),
          label: const Text('Remove'),
        ),
      ],
    ),
  );
}

class _CollectionEditor extends StatefulWidget {
  const _CollectionEditor({required this.controller, this.existing});
  final KuralController controller;
  final MoodCollection? existing;
  @override
  State<_CollectionEditor> createState() => _CollectionEditorState();
}

class _CollectionEditorState extends State<_CollectionEditor> {
  late final name = TextEditingController(text: widget.existing?.name);
  String? mood;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = name.text.trim();
    if (value.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      final existing = widget.existing;
      final String id;
      if (existing == null) {
        id = await widget.controller.createCollection(value, mood: mood);
      } else {
        await widget.controller.renameCollection(existing.id, value);
        id = existing.id;
      }
      if (mounted) Navigator.pop(context, id);
    } catch (error) {
      if (!mounted) return;
      setState(() => busy = false);
      await showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      SectionTitle(
        widget.existing == null ? 'New collection' : 'Rename collection',
      ),
      const SizedBox(height: 16),
      TextField(
        controller: name,
        autofocus: true,
        maxLength: 50,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: const InputDecoration(hintText: 'Collection name'),
      ),
      if (widget.existing == null) ...[
        Text('Mood (optional)', style: TextStyle(color: context.colors.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in moods.where((m) => m != 'daily'))
              ChoiceChip(
                avatar: Text(moodEmoji(value)),
                label: Text(moodLabel(value)),
                showCheckmark: false,
                selected: mood == value,
                onSelected: (selected) =>
                    setState(() => mood = selected ? value : null),
              ),
          ],
        ),
      ],
      const SizedBox(height: 18),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: busy ? null : _save,
        child: Text(widget.existing == null ? 'Create' : 'Save'),
      ),
    ],
  );
}
