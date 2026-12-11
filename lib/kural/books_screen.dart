import 'package:flutter/material.dart';

import 'books.dart';
import 'chapters_screen.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'plan_card.dart';
import 'quote.dart';
import 'quote_actions.dart';

const _tamil = TextStyle(fontFamily: 'NotoSansTamil', height: 1.5);
TextStyle _muted(BuildContext context) =>
    TextStyle(color: context.colors.muted, fontSize: 12);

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
      final pro = controller.isPro;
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
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontFamilyFallback: ['NotoSansTamil'],
                  color: context.colors.accent,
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
              leading: Icon(
                Icons.menu_book_rounded,
                color: context.colors.accent,
              ),
              title: Text(book.tamil, style: _tamil),
              subtitle: Text(
                '${book.english} · $count ${book.unit}\n'
                '${pro ? book.about : _freeShare(book, count)}',
                style: _muted(context),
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
            Text(
              'Tamil texts of Avvaiyar, Bharathiyar and Naaladiyar are from '
              'Project Madurai. English meanings, where shown, are by Nex30.',
              textAlign: TextAlign.center,
              style: _muted(context),
            ),
          ],
        ),
      );
    },
  );
}

String _freeShare(Book book, int count) => book.hasChapters
    ? 'First ${book.free} chapters free'
    : 'First ${book.free} of $count free';

/// One work, read from the first line to the last.
class BookScreen extends StatelessWidget {
  const BookScreen({super.key, required this.controller, required this.book});
  final KuralController controller;
  final Book book;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final all = versesOf(controller.allVisible, book);
      final verses = all.where(controller.canRead).toList();
      final locked = all.length - verses.length;
      return Scaffold(
        appBar: AppBar(title: Text(book.english)),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          itemCount: verses.length + (locked > 0 ? 1 : 0),
          separatorBuilder: (_, _) =>
              Divider(color: context.colors.line, height: 1),
          itemBuilder: (context, i) => i < verses.length
              ? VerseRow(quote: verses[i], controller: controller)
              : LockedMore(
                  controller: controller,
                  text: '$locked more ${book.unit} are part of Nex30 Pro',
                ),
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
        child: Text('${quote.verse}', style: _muted(context)),
      ),
      title: Text(quote.tamil, style: _tamil),
      subtitle: quote.english.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(quote.english, style: _muted(context)),
            ),
      trailing: IconButton(
        tooltip: saved ? 'Remove from saved' : 'Save',
        icon: Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 20,
          color: saved ? context.colors.accent : context.colors.muted,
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
