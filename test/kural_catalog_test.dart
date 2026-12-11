import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/books.dart';
import 'package:nex30/kural/catalog_store.dart';
import 'package:nex30/kural/chapters_screen.dart';
import 'package:nex30/kural/quote.dart';

class _Rows extends CatalogStore {
  final settings = <String, String>{};
  final rows = <String, Quote>{};

  @override
  Future<String?> setting(String key) async => settings[key];

  @override
  Future<void> setSetting(String key, String value) async =>
      settings[key] = value;

  @override
  Future<void> saveQuotes(Iterable<Quote> quotes) async =>
      rows.addAll({for (final quote in quotes) quote.id: quote});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled Thirukkural has all 1330 unique numbered verses', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    final kurals = quotes.where((q) => q.type == 'thirukkural').toList();
    expect(kurals.length, 1330);
    expect(kurals.map((q) => q.number).toSet(), {
      for (var number = 1; number <= 1330; number++) number,
    });
    // Naaladiyar is the one book without English meanings.
    expect(
      quotes.every(
        (q) =>
            q.tamil.isNotEmpty &&
            (q.english.isNotEmpty || q.id.startsWith('naaladiyar-')),
      ),
      isTrue,
    );
    expect(quotes.where((q) => q.source == 'Nex30 Originals').length, 10);
    expect(quotes.where((q) => q.id.startsWith('sagius-')).length, 50);
    for (final mood in ['sad', 'focus', 'calm', 'anxious', 'angry']) {
      expect(
        quotes
            .where(
              (q) => q.id.startsWith('sagius-') && q.emotions.contains(mood),
            )
            .length,
        10,
      );
    }
    expect(quotes.every((q) => !q.pro), isTrue);
  });

  test('the other books are complete and keep their order', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    final counts = {
      for (final book in books) book.key: versesOf(quotes, book).length,
    };
    expect(counts, {
      'kural': 1330,
      'aathichoodi': 109,
      'konrai': 91,
      'moothurai': 30,
      'nalvazhi': 40,
      'puthiya': 110,
      'pappa': 16,
      'achamillai': 2,
      // Verses 138, 364 and 399 are unreadable in the source.
      'naaladiyar': 397,
    });
    expect(chaptersOf(quotes, books.last).keys, [
      for (var chapter = 1; chapter <= 40; chapter++) chapter,
    ]);
    final first = versesOf(quotes, books[1]).first;
    expect(first.reference, 'Aathichoodi 1');
    expect(first.tamilSource, 'ஔவையார் · ஆத்திசூடி 1');
    // Left out of the source's broken letters and editor's notes.
    expect(quotes.any((q) => q.tamil.contains(RegExp(r'[0-9]'))), isFalse);
  });

  test('verses unsuited to a lock screen never rotate onto it', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    final unsuited = quotes.firstWhere((q) => q.id == 'aathichoodi-096');
    expect(unsuited.widgetFriendly, isFalse);
  });

  test('readers get every fitting line, each in their own order', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    List<String> ids(String seed) => [
      for (final q in dailyWidgetQuotes(quotes, seed: seed)) q.id,
    ];
    final mine = ids('1');
    expect(mine.length, greaterThan(300));
    expect(mine.toSet().length, mine.length);
    expect(ids('1'), mine);
    final friend = ids('2');
    expect(friend.toSet(), mine.toSet());
    // Over a month, two friends almost never see the same thought on one day.
    expect(
      [
        for (var day = 0; day < 30; day++) mine[day] == friend[day],
      ].where((same) => same).length,
      lessThan(3),
    );
    for (final mood in ['sad', 'focus', 'calm']) {
      expect(widgetPool(quotes, mood, seed: '1').length, greaterThan(80));
    }
  });

  test('the daily rotation mixes several books', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    final works = dailyWidgetQuotes(
      quotes,
    ).where((q) => q.type == 'tamil_literature').map((q) => q.bookEnglish);
    expect(works.toSet().length, greaterThanOrEqualTo(4));
  });

  test('English couplets keep a space between their two lines', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final kurals = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .where((q) => q.type == 'thirukkural');
    // "feedWith", "done?To", "lore.'Tis", "ISee"
    final joined = RegExp(r"""[a-z,;:.?!\-]['"]?[A-Z(]|\bI[A-Z]""");
    expect([
      for (final q in kurals)
        if (joined.hasMatch(q.english)) '${q.number}: ${q.english}',
    ], isEmpty);
    final byNumber = {for (final q in kurals) q.number: q.english};
    expect(byNumber[412], contains('ear to feed With trifling'));
    expect(byNumber[69], contains("wisdom's lore,' Far greater"));
    expect(byNumber[8], contains("men gain, 'Tis hard"));
  });

  test('installed apps reload corrected text once', () async {
    final store = _Rows()..settings['quotes_version'] = '4';
    await store.loadBundled();
    expect(
      store.rows['kural-0412']!.english,
      contains('ear to feed With trifling'),
    );
    expect(store.settings['quotes_version'], '4');

    store.rows.clear();
    await store.loadBundled();
    expect(store.rows, isEmpty);

    final fresh = _Rows();
    await fresh.loadBundled();
    expect(fresh.rows.length, greaterThan(1330));
    expect(fresh.settings['quotes_version'], '1');
  });

  test('free search matches Tamil, English and verse number', () {
    const quote = Quote(
      id: 'kural-1',
      number: 1,
      tamil: 'அகர முதல எழுத்தெல்லாம்',
      english: 'As the letter A is the first of all letters',
      author: 'Thiruvalluvar',
      source: 'Thirukkural 1',
      category: 'life',
      emotions: [],
      widgetFriendly: true,
      pro: false,
    );
    expect(quote.matches('1', tanglish: false), isTrue);
    expect(quote.matches('அகர', tanglish: false), isTrue);
    expect(quote.matches('letter', tanglish: false), isTrue);
    expect(quote.matches('no match', tanglish: false), isFalse);
  });

  test('daily rotation uses encouraging, widget-sized thoughts', () async {
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    final quotes = (jsonDecode(raw) as List)
        .map((item) => Quote.fromJson(item as Map<String, dynamic>))
        .toList();
    final pool = dailyWidgetQuotes(quotes);
    expect(pool.length, greaterThan(30));
    expect(pool.take(12).any((q) => q.type != 'thirukkural'), isTrue);
    expect(
      pool.every(
        (q) =>
            q.widgetFriendly &&
            !q.emotions.contains('sad') &&
            !q.emotions.contains('angry'),
      ),
      isTrue,
    );
  });
}
