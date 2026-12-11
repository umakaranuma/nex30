import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/quote.dart';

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
    expect(
      quotes.every((q) => q.tamil.isNotEmpty && q.english.isNotEmpty),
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
