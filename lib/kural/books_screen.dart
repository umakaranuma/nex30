import 'package:flutter/material.dart';

import 'books.dart';
import 'chapters_screen.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'quote.dart';
import 'quote_actions.dart';

const _tamil = TextStyle(fontFamily: 'NotoSansTamil', height: 1.5);
const _muted = TextStyle(color: KuralColors.muted, fontSize: 12);

/// The works that can be read from start to end, grouped by author.
class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key, required this.controller});
  final KuralController controller;

  void _open(BuildContext context, Book book) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => switch (book.key) {
        'kural' => ChaptersScreen(controller: controller),
        'naaladiyar' => ChaptersScreen(controller: controller, book: book),
        _ => BookScreen(controller: controller, book: book),
      },
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final quotes = controller.allVisible;
      final rows = <Widget>[];
      String? author;
      for (final book in books) {
        final count = versesOf(quotes, book).length;
        if (count == 0) continue;
        if (book.author != author) {
          author = book.author;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 8),
              child: Text(
                '${book.authorTamil} · ${book.author}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontFamilyFallback: ['NotoSansTamil'],
                  color: KuralColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }
        rows.add(
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const Icon(
                Icons.menu_book_rounded,
                color: KuralColors.accent,
              ),
              title: Text(book.tamil, style: _tamil),
              subtitle: Text(
                '${book.english} · $count ${book.unit}\n${book.about}',
                style: _muted,
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(context, book),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Books')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            ...rows,
            const SizedBox(height: 14),
            const Text(
              'Tamil texts of Avvaiyar, Bharathiyar and Naaladiyar are from '
              'Project Madurai. English meanings, where shown, are by Nex30.',
              textAlign: TextAlign.center,
              style: _muted,
            ),
          ],
        ),
      );
    },
  );
}

/// One work, read from the first line to the last.
class BookScreen extends StatelessWidget {
  const BookScreen({super.key, required this.controller, required this.book});
  final KuralController controller;
  final Book book;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final verses = versesOf(controller.allVisible, book);
      return Scaffold(
        appBar: AppBar(title: Text(book.english)),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          itemCount: verses.length,
          separatorBuilder: (_, _) =>
              const Divider(color: KuralColors.line, height: 1),
          itemBuilder: (context, i) =>
              VerseRow(quote: verses[i], controller: controller),
        ),
      );
    },
  );
}

/// A verse as a line of a book. Tapping it opens sharing and collections.
class VerseRow extends StatelessWidget {
  const VerseRow({super.key, required this.quote, required this.controller});
  final Quote quote;
  final KuralController controller;

  @override
  Widget build(BuildContext context) {
    final saved = controller.isFavorite(quote);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: 30,
        child: Text('${quote.verse}', style: _muted),
      ),
      title: Text(quote.tamil, style: _tamil),
      subtitle: quote.english.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(quote.english, style: _muted),
            ),
      trailing: IconButton(
        tooltip: saved ? 'Remove from saved' : 'Save',
        icon: Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 20,
          color: saved ? KuralColors.accent : KuralColors.muted,
        ),
        onPressed: () => controller.toggleFavorite(quote),
      ),
      onTap: () => showDetailsSheet(context, quote, controller),
    );
  }
}

/// Opens the list of [books] from anywhere.
void openBooks(BuildContext context, KuralController controller) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BooksScreen(controller: controller),
      ),
    );
