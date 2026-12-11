import 'package:flutter/material.dart';

import 'kural_controller.dart';
import 'kural_theme.dart';
import 'quote.dart';
import 'quote_actions.dart';
import 'sheets.dart';

/// Thirukkural verses by chapter number, in order.
Map<int, List<Quote>> chaptersOf(List<Quote> quotes) {
  final verses =
      quotes
          .where((q) => q.type == 'thirukkural' && q.chapterNumber != null)
          .toList()
        ..sort((a, b) => (a.number ?? 0).compareTo(b.number ?? 0));
  final chapters = <int, List<Quote>>{};
  for (final verse in verses) {
    chapters.putIfAbsent(verse.chapterNumber!, () => []).add(verse);
  }
  return chapters;
}

/// All Thirukkural chapters, grouped under the three books.
class ChaptersScreen extends StatefulWidget {
  const ChaptersScreen({super.key, required this.controller});
  final KuralController controller;
  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen> {
  late final chapters = chaptersOf(widget.controller.allVisible);
  String query = '';

  bool _matches(int number, Quote first) {
    final text = query.trim().toLowerCase();
    return text.isEmpty ||
        '$number' == text ||
        first.chapterEnglish.toLowerCase().contains(text) ||
        first.chapterTamil.contains(query.trim()) ||
        first.bookEnglish.toLowerCase().contains(text) ||
        first.bookTamil.contains(query.trim());
  }

  @override
  Widget build(BuildContext context) {
    // A String is a book heading; an int is a chapter.
    final rows = <Object>[];
    String? book;
    for (final entry in chapters.entries) {
      final first = entry.value.first;
      if (!_matches(entry.key, first)) continue;
      if (first.bookEnglish != book) {
        book = first.bookEnglish;
        rows.add('${first.bookTamil} · ${first.bookEnglish}');
      }
      rows.add(entry.key);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Thirukkural chapters')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              onChanged: (value) => setState(() => query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Chapter name or number',
              ),
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? const EmptyNote(
                    icon: Icons.search_off_rounded,
                    text: 'No chapter matches that.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      if (row is! int) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 18, bottom: 6),
                          child: Text(
                            row as String,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontFamilyFallback: ['NotoSansTamil'],
                              color: KuralColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      }
                      final first = chapters[row]!.first;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox(
                          width: 34,
                          child: Text(
                            '$row',
                            style: const TextStyle(color: KuralColors.muted),
                          ),
                        ),
                        title: Text(
                          first.chapterTamil,
                          style: const TextStyle(fontFamily: 'NotoSansTamil'),
                        ),
                        subtitle: Text(first.chapterEnglish),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ChapterScreen(
                              controller: widget.controller,
                              number: row,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({
    super.key,
    required this.controller,
    required this.number,
  });
  final KuralController controller;
  final int number;

  void _open(BuildContext context, int chapter) => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ChapterScreen(controller: controller, number: chapter),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final chapters = chaptersOf(controller.allVisible);
      final verses = chapters[number] ?? const <Quote>[];
      return Scaffold(
        appBar: AppBar(
          title: Text(
            verses.isEmpty ? 'Chapter $number' : verses.first.chapterEnglish,
          ),
        ),
        body: ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          itemCount: verses.length + 1,
          itemBuilder: (context, i) {
            if (i < verses.length) {
              return Padding(
                key: ValueKey(verses[i].id),
                padding: const EdgeInsets.only(bottom: 12),
                child: QuoteTile(quote: verses[i], controller: controller),
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (chapters.containsKey(number - 1))
                  TextButton.icon(
                    onPressed: () => _open(context, number - 1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Previous chapter'),
                  )
                else
                  const SizedBox.shrink(),
                if (chapters.containsKey(number + 1))
                  TextButton.icon(
                    iconAlignment: IconAlignment.end,
                    onPressed: () => _open(context, number + 1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Next chapter'),
                  ),
              ],
            );
          },
        ),
      );
    },
  );
}
