import 'dart:convert';

class Quote {
  const Quote({
    required this.id,
    required this.tamil,
    required this.english,
    required this.author,
    required this.source,
    required this.category,
    required this.emotions,
    required this.widgetFriendly,
    required this.pro,
    this.number,
    this.type = 'thirukkural',
    this.transliteration = '',
    this.bookTamil = '',
    this.bookEnglish = '',
    this.chapterTamil = '',
    this.chapterEnglish = '',
    this.chapterNumber,
  });

  final String id;
  final int? number;
  final String type;
  final String tamil;
  final String english;
  final String transliteration;
  final String author;
  final String source;
  final String category;
  final String bookTamil;
  final String bookEnglish;
  final String chapterTamil;
  final String chapterEnglish;
  final int? chapterNumber;
  final List<String> emotions;
  final bool widgetFriendly;
  final bool pro;

  factory Quote.fromJson(Map<String, dynamic> json) => Quote(
    id: json['id'] as String,
    number: (json['kural_number'] as num?)?.toInt(),
    type: json['quote_type'] as String? ?? 'thirukkural',
    tamil: json['text_ta'] as String? ?? '',
    english: json['text_en'] as String? ?? '',
    transliteration: json['transliteration'] as String? ?? '',
    author: json['author'] as String? ?? '',
    source: json['source_ref'] as String? ?? '',
    category: json['category'] as String? ?? 'life',
    bookTamil: json['book_ta'] as String? ?? '',
    bookEnglish: json['book_en'] as String? ?? '',
    chapterTamil: json['chapter_ta'] as String? ?? '',
    chapterEnglish: json['chapter_en'] as String? ?? '',
    chapterNumber: (json['chapter_number'] as num?)?.toInt(),
    emotions: List<String>.from(json['emotions'] as List? ?? const []),
    widgetFriendly: json['is_widget_friendly'] as bool? ?? false,
    pro: json['is_pro'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kural_number': number,
    'quote_type': type,
    'text_ta': tamil,
    'text_en': english,
    'transliteration': transliteration,
    'author': author,
    'source_ref': source,
    'category': category,
    'book_ta': bookTamil,
    'book_en': bookEnglish,
    'chapter_ta': chapterTamil,
    'chapter_en': chapterEnglish,
    'chapter_number': chapterNumber,
    'emotions': emotions,
    'is_widget_friendly': widgetFriendly,
    'is_pro': pro,
  };

  String get tamilSource =>
      number == null ? author : 'திருவள்ளுவர் · குறள் $number';

  /// Plain text for the clipboard.
  String get asText => [
    tamil,
    english,
    if (source.isNotEmpty) '— $source',
  ].where((line) => line.isNotEmpty).join('\n');

  bool matches(String query, {required bool tanglish}) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return (number?.toString() == normalized) ||
        tamil.contains(query.trim()) ||
        english.toLowerCase().contains(normalized) ||
        chapterTamil.contains(query.trim()) ||
        chapterEnglish.toLowerCase().contains(normalized) ||
        (tanglish && transliteration.toLowerCase().contains(normalized));
  }
}

class WidgetSettings {
  const WidgetSettings({
    this.language = 'bilingual',
    this.theme = 'glass_dark',
    this.font = 'noto_sans',
    this.refreshRate = 'daily',
    this.mood = 'daily',
  });

  final String language;
  final String theme;
  final String font;
  final String refreshRate;
  final String mood;

  WidgetSettings copyWith({
    String? language,
    String? theme,
    String? font,
    String? refreshRate,
    String? mood,
  }) => WidgetSettings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    font: font ?? this.font,
    refreshRate: refreshRate ?? this.refreshRate,
    mood: mood ?? this.mood,
  );

  Map<String, String> toJson() => {
    'language': language,
    'theme': theme,
    'font': font,
    'refresh_rate': refreshRate,
    'mood': mood,
  };

  factory WidgetSettings.fromString(String? source) {
    if (source == null) return const WidgetSettings();
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return WidgetSettings(
        language: json['language'] as String? ?? 'bilingual',
        theme: json['theme'] as String? ?? 'glass_dark',
        font: json['font'] as String? ?? 'noto_sans',
        refreshRate: json['refresh_rate'] as String? ?? 'daily',
        mood: json['mood'] as String? ?? 'daily',
      );
    } catch (_) {
      return const WidgetSettings();
    }
  }
}

const moods = <String>['daily', 'sad', 'focus', 'calm', 'anxious', 'angry'];
const categories = <String>['life', 'career', 'love'];

/// Keep literature and shorter quotes visible together in feeds and widgets.
List<Quote> balancedQuotes(List<Quote> quotes, {int kuralsPerOther = 2}) {
  final kurals = quotes.where((q) => q.type == 'thirukkural').toList();
  final others = quotes.where((q) => q.type != 'thirukkural').toList();
  final result = <Quote>[];
  var kuralIndex = 0;
  var otherIndex = 0;
  while (kuralIndex < kurals.length || otherIndex < others.length) {
    for (var i = 0; i < kuralsPerOther && kuralIndex < kurals.length; i++) {
      result.add(kurals[kuralIndex++]);
    }
    if (otherIndex < others.length) result.add(others[otherIndex++]);
  }
  return result;
}

/// A stable, encouraging rotation for the free daily widget and home hero.
List<Quote> dailyWidgetQuotes(List<Quote> visible) {
  final eligible = visible
      .where(
        (q) =>
            q.widgetFriendly &&
            (q.emotions.contains('focus') || q.emotions.contains('calm')) &&
            !q.emotions.contains('sad') &&
            !q.emotions.contains('angry'),
      )
      .toList();
  return balancedQuotes(eligible).take(50).toList();
}

String moodLabel(String mood) => switch (mood) {
  'sad' => 'Sad',
  'focus' => 'Focus',
  'calm' => 'Calm',
  'anxious' => 'Anxious',
  'angry' => 'Angry',
  _ => 'Daily',
};
