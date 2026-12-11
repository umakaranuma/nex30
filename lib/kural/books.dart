import 'quote.dart';

/// A work that can be read in order. Its quotes have ids starting with [key].
class Book {
  const Book({
    required this.key,
    required this.tamil,
    required this.english,
    required this.authorTamil,
    required this.author,
    required this.about,
    this.unit = 'lines',
    required this.free,
    this.hasChapters = false,
  });

  final String key;
  final String tamil;
  final String english;
  final String authorTamil;
  final String author;
  final String about;

  /// What one entry of the book is called.
  final String unit;

  /// How much a free reader can open from the start: chapters in a book that
  /// has them, otherwise lines or verses.
  final int free;
  final bool hasChapters;

  bool freeToRead(Quote quote) {
    final place = hasChapters ? quote.chapterNumber : quote.verse;
    return place == null || place <= free;
  }
}

/// In the order they are listed, with each author's works together.
const books = <Book>[
  Book(
    key: 'kural',
    free: 20,
    hasChapters: true,
    tamil: 'திருக்குறள்',
    english: 'Thirukkural',
    authorTamil: 'திருவள்ளுவர்',
    author: 'Thiruvalluvar',
    about: 'Couplets on virtue, wealth and love',
    unit: 'couplets',
  ),
  Book(
    key: 'aathichoodi',
    free: 30,
    tamil: 'ஆத்திசூடி',
    english: 'Aathichoodi',
    authorTamil: 'ஔவையார்',
    author: 'Avvaiyar',
    about: 'One-line rules for a good life',
  ),
  Book(
    key: 'konrai',
    free: 25,
    tamil: 'கொன்றை வேந்தன்',
    english: 'Konrai Vendhan',
    authorTamil: 'ஔவையார்',
    author: 'Avvaiyar',
    about: 'Short sayings, one for every letter',
  ),
  Book(
    key: 'moothurai',
    free: 10,
    tamil: 'மூதுரை',
    english: 'Moothurai',
    authorTamil: 'ஔவையார்',
    author: 'Avvaiyar',
    about: 'Old wisdom told through nature',
    unit: 'verses',
  ),
  Book(
    key: 'nalvazhi',
    free: 10,
    tamil: 'நல்வழி',
    english: 'Nalvazhi',
    authorTamil: 'ஔவையார்',
    author: 'Avvaiyar',
    about: 'The good path, in four-line verses',
    unit: 'verses',
  ),
  Book(
    key: 'puthiya',
    free: 30,
    tamil: 'புதிய ஆத்திசூடி',
    english: 'Pudhiya Aathichoodi',
    authorTamil: 'பாரதியார்',
    author: 'Subramania Bharati',
    about: 'Bharathiyar’s bold new Aathichoodi',
  ),
  Book(
    key: 'pappa',
    free: 8,
    tamil: 'பாப்பா பாட்டு',
    english: 'Pappa Paattu',
    authorTamil: 'பாரதியார்',
    author: 'Subramania Bharati',
    about: 'The song for children',
    unit: 'verses',
  ),
  Book(
    key: 'achamillai',
    free: 1,
    tamil: 'அச்சமில்லை',
    english: 'Achamillai',
    authorTamil: 'பாரதியார்',
    author: 'Subramania Bharati',
    about: 'The song of fearlessness',
    unit: 'verses',
  ),
  Book(
    key: 'naaladiyar',
    free: 5,
    hasChapters: true,
    tamil: 'நாலடியார்',
    english: 'Naaladiyar',
    authorTamil: 'சமண முனிவர்கள்',
    author: 'Jain monks',
    about: 'Four-line verses in 40 chapters. Tamil only',
    unit: 'verses',
  ),
];

/// Every verse of [book] that this reader has, in order.
List<Quote> versesOf(List<Quote> quotes, Book book) =>
    quotes.where((q) => q.id.startsWith('${book.key}-')).toList()
      ..sort((a, b) => (a.verse ?? 0).compareTo(b.verse ?? 0));

/// True unless the quote sits further into a book than free readers can go.
/// Quotes outside the books are not limited here.
bool freeToRead(Quote quote) => books
    .where((book) => quote.id.startsWith('${book.key}-'))
    .every((book) => book.freeToRead(quote));
