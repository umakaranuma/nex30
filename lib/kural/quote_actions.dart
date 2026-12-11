import 'package:flutter/material.dart';

import '../core/widgets/share.dart';
import 'collections_screen.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'pro_sheet.dart';
import 'quote.dart';
import 'quote_card.dart';
import 'sheets.dart';

/// A [QuoteCard] with sharing and details wired up.
class QuoteTile extends StatelessWidget {
  const QuoteTile({
    super.key,
    required this.quote,
    required this.controller,
    this.featured = false,
  });

  final Quote quote;
  final KuralController controller;
  final bool featured;

  @override
  Widget build(BuildContext context) => QuoteCard(
    quote: quote,
    controller: controller,
    featured: featured,
    onShare: () => showShareSheet(context, quote, controller),
    onDetails: () => showDetailsSheet(context, quote, controller),
  );
}

void showShareSheet(BuildContext context, Quote quote, KuralController c) =>
    showSheet<void>(context, _ShareContent(quote: quote, controller: c));

void showDetailsSheet(BuildContext context, Quote quote, KuralController c) =>
    showSheet<void>(context, _DetailsContent(quote: quote, controller: c));

class _DetailsContent extends StatelessWidget {
  const _DetailsContent({required this.quote, required this.controller});
  final Quote quote;
  final KuralController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionTitle(
          quote.number != null
              ? 'Thirukkural ${quote.number}'
              : quote.reference.isEmpty
              ? 'About this quote'
              : quote.reference,
        ),
        const SizedBox(height: 14),
        Text(
          quote.tamil,
          style: const TextStyle(fontFamily: 'NotoSansTamil', fontSize: 18),
        ),
        if (quote.transliteration.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            quote.transliteration,
            style: TextStyle(
              color: context.colors.muted,
              fontStyle: FontStyle.italic,
              fontSize: 12,
            ),
          ),
        ],
        if (quote.english.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(quote.english, style: TextStyle(color: context.colors.muted)),
        ],
        const SizedBox(height: 18),
        Text(quote.source),
        if (quote.chapterEnglish.isNotEmpty)
          Text(
            '${quote.bookEnglish} · ${quote.chapterEnglish}',
            style: TextStyle(color: context.colors.muted),
          ),
        TextButton.icon(
          onPressed: () {
            final root = Navigator.of(context).context;
            Navigator.pop(context);
            showShareSheet(root, quote, controller);
          },
          icon: const Icon(Icons.ios_share_rounded, size: 18),
          label: const Text('Share'),
        ),
        if (quote.id.startsWith('sagius-')) ...[
          const SizedBox(height: 8),
          Text(
            'English selection: Sagius (CC BY 4.0). Tamil rendering: Nex30.',
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
          TextButton(
            onPressed: () =>
                openLink('https://sagius.app/datasets/philosopher-quotes'),
            child: const Text('View source and license'),
          ),
        ],
        const SizedBox(height: 18),
        if (!controller.isPro)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bookmark_add_outlined),
            title: const Text('Add to a collection'),
            trailing: const Icon(Icons.lock_outline, size: 18),
            onTap: () {
              final root = Navigator.of(context).context;
              Navigator.pop(context);
              showPro(root, controller);
            },
          )
        else ...[
          const Text(
            'Collections',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final collection in controller.collections)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(collection.name),
              value: collection.quoteIds.contains(quote.id),
              onChanged: (selected) async {
                try {
                  if (selected ?? false) {
                    await controller.addToCollection(collection.id, quote);
                  } else {
                    await controller.removeFromCollection(collection.id, quote);
                  }
                } catch (error) {
                  if (context.mounted) await showError(context, error);
                }
              },
            ),
          TextButton.icon(
            onPressed: () async {
              final id = await showCollectionEditor(context, controller);
              if (id == null) return;
              try {
                await controller.addToCollection(id, quote);
              } catch (error) {
                if (context.mounted) await showError(context, error);
              }
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('New collection'),
          ),
        ],
      ],
    ),
  );
}

class _ShareContent extends StatefulWidget {
  const _ShareContent({required this.quote, required this.controller});
  final Quote quote;
  final KuralController controller;
  @override
  State<_ShareContent> createState() => _ShareContentState();
}

class _ShareContentState extends State<_ShareContent> {
  final boundary = GlobalKey();
  String style = 'Ocean';
  bool watermark = true;

  @override
  Widget build(BuildContext context) {
    final pro = widget.controller.isPro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SectionTitle('Share this thought'),
        const SizedBox(height: 16),
        RepaintBoundary(
          key: boundary,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: switch (style) {
                  'Midnight' => [
                    const Color(0xFF253653),
                    const Color(0xFF0E192C),
                  ],
                  'Mist' => [const Color(0xFF315469), const Color(0xFF21404D)],
                  _ => [const Color(0xFF194451), const Color(0xFF17253D)],
                },
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            // The picture is dark whatever theme the app is in.
            child: DefaultTextStyle.merge(
              style: TextStyle(color: KuralColors.dark.text),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (watermark)
                    Text(
                      'Nex30',
                      style: TextStyle(
                        color: KuralColors.dark.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 28),
                  Text(
                    widget.quote.tamil,
                    style: const TextStyle(
                      fontFamily: 'NotoSansTamil',
                      fontSize: 20,
                    ),
                  ),
                  if (widget.quote.english.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.quote.english,
                      style: TextStyle(color: KuralColors.dark.muted),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    widget.quote.source,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final option in ['Ocean', 'Midnight', 'Mist'])
              ChoiceChip(
                label: Text(option),
                selected: style == option,
                onSelected: (_) {
                  if (!pro && option != 'Ocean') {
                    showPro(context, widget.controller);
                    return;
                  }
                  setState(() => style = option);
                },
              ),
          ],
        ),
        if (pro)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: watermark,
            onChanged: (v) => setState(() => watermark = v),
            title: const Text('Show Nex30 mark'),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: primaryButtonStyle(),
          onPressed: () async {
            try {
              await shareImage(boundary, 'nex30-thought.png');
            } catch (error) {
              if (context.mounted) await showError(context, error);
            }
          },
          icon: const Icon(Icons.ios_share_rounded),
          label: const Text('Share image'),
        ),
      ],
    );
  }
}
