import 'package:openreads/core/helpers/search_text.dart';
import 'package:openreads/model/ndl_search_result.dart';

// Text shared with the app from another app, e.g. a book page shared from
// the Amazon app or a browser: what it says about the book.

/// The most text read from a share; a book's page is far less
const maxSharedTextLength = 2000;

/// What a shared text says about a book
class SharedBook {
  const SharedBook({
    this.isbn,
    this.shortLink,
    this.title,
    this.sureOfTitle = false,
  });

  /// The ISBN-13 of the book, when the text or the link has one
  final String? isbn;

  /// An Amazon short link (amzn.asia, amzn.to, a.co) to resolve to find
  /// the book's ASIN, which is the ISBN-10 of a paper book
  final Uri? shortLink;

  /// The title of the book, perhaps with its author, as a search query
  final String? title;

  /// Whether [title] was shared in a form a store shares a title in,
  /// rather than any text that came with the link
  final bool sureOfTitle;

  bool get isEmpty => isbn == null && shortLink == null && title == null;

  SharedBook copyWith({String? isbn, String? title}) => SharedBook(
        isbn: isbn ?? this.isbn,
        shortLink: shortLink,
        title: title ?? this.title,
        sureOfTitle: sureOfTitle,
      );
}

const _shortLinkHosts = {'amzn.asia', 'amzn.to', 'a.co'};

final _url = RegExp(r'https?://[^\s<>"「」『』（）]+', caseSensitive: false);
final _asinPath = RegExp(
  r'/(?:dp|gp/product|gp/aw/d|exec/obidos/ASIN|o/ASIN)/([A-Z0-9]{10})(?:[/?#]|$)',
  caseSensitive: false,
);
final _isbn13 = RegExp(r'(?<!\d)97[89](?:-?\d){10}(?!\d)');

/// Whether [uri] is a page of Amazon's own, where the ASIN of a book is
/// read from
bool isAmazonPage(Uri uri) =>
    uri.scheme == 'https' &&
    RegExp(r'^(?:www\.|m\.)?amazon\.(?:co\.jp|com)$').hasMatch(uri.host);

/// Whether [uri] is an Amazon short link, the only links the app asks
/// where they lead
bool isAmazonShortLink(Uri uri) =>
    uri.scheme == 'https' && _shortLinkHosts.contains(uri.host.toLowerCase());

/// The ISBN-13 of the book on an Amazon page, when its ASIN is an ISBN-10
String? isbnOfAmazonPage(Uri uri) {
  if (!isAmazonPage(uri)) return null;
  final asin = _asinPath.firstMatch(uri.path)?.group(1)?.toUpperCase();
  if (asin == null || !isISBN(asin)) return null;
  return normalizeISBN(asin);
}

/// The title in the address of an Amazon page, e.g.
/// /推し、燃ゆ-河出文庫-宇佐見りん/dp/4309418000
String? _titleOfAmazonPage(Uri uri) {
  if (!isAmazonPage(uri)) return null;
  final segments = uri.pathSegments;
  final dp = segments.indexWhere((s) => s == 'dp' || s == 'gp');
  if (dp < 1) return null;
  final slug = segments[dp - 1].replaceAll('-', ' ').trim();
  // English or a product code says too little
  if (!RegExp(r'[ぁ-ヿ㐀-鿿]').hasMatch(slug)) return null;
  return _cleanTitle(slug);
}

/// Reads a shared text and its subject (EXTRA_TEXT and EXTRA_SUBJECT on
/// Android)
SharedBook parseSharedText(String text, {String? subject}) {
  text = _limit(text);
  subject = subject == null ? null : _limit(subject);

  final urls = [
    for (final m in _url.allMatches(text)) Uri.tryParse(_trimUrl(m.group(0)!)),
  ].whereType<Uri>().toList();

  String? isbn;
  Uri? shortLink;
  String? slugTitle;

  // an ISBN written in the text or in an address
  for (final m in _isbn13.allMatches(foldWidth('$text ${subject ?? ''}'))) {
    if (isISBN(m.group(0)!)) {
      isbn = normalizeISBN(m.group(0)!);
      break;
    }
  }
  for (final uri in urls) {
    isbn ??= isbnOfAmazonPage(uri);
    slugTitle ??= _titleOfAmazonPage(uri);
    if (shortLink == null && isAmazonShortLink(uri)) shortLink = uri;
  }

  // a title in a form a store shares it is the book's; then the title in
  // an Amazon address, which can be cut short; then any other text, which
  // can also be what the user wrote
  final fromText = _hintOfText(text.replaceAll(_url, ' '));
  final fromSubject = _hintOfText(subject ?? '');
  final known = [fromText, fromSubject].where((h) => h?.known == true);
  final title = known.isNotEmpty
      ? known.first!.title
      : slugTitle ?? fromText?.title ?? fromSubject?.title;

  return SharedBook(
    isbn: isbn,
    shortLink: isbn == null ? shortLink : null,
    title: title,
    sureOfTitle: known.isNotEmpty,
  );
}

/// The ISBN in the address an Amazon short link led to, and the title in
/// it unless a store's own title was shared
SharedBook withAmazonPage(SharedBook book, Uri page) => book.copyWith(
      isbn: isbnOfAmazonPage(page),
      title: book.sureOfTitle ? null : _titleOfAmazonPage(page),
    );

String _limit(String text) => text.length > maxSharedTextLength
    ? text.substring(0, maxSharedTextLength)
    : text;

// punctuation that ends a sentence around an address, not part of it
String _trimUrl(String url) =>
    url.replaceFirst(RegExp(r'[.,;:!?。、！？)\]]+$'), '');

class _Hint {
  const _Hint(this.title, {required this.known});
  final String title;

  // in a form a store shares a title in, not just any text
  final bool known;
}

// words shared with a link that aren't a title
final _boilerplate = RegExp(
  r'(?:Amazon\s*で\s*)?(?:この商品|これ)\s*を?\s*チェック\s*[!！]?'
  r'|Check (?:this|it) out\s*!?'
  r'|^\s*Amazon(?:\.co\.jp)?\s*$',
  caseSensitive: false,
);

// what a store adds after the author: "本", "Kindleストア"
final _storeTail = RegExp(
  r'\s*[:：]\s*(?:本|Kindleストア|Kindle版|コミック|雑誌|洋書)\s*$',
  caseSensitive: false,
);

// the ways a book's title is shared:
// - "Amazon.co.jp: 推し、燃ゆ (河出文庫) : 宇佐見りん: 本"
// - "推し、燃ゆ (河出文庫) | 宇佐見 りん |本 | 通販 | Amazon"
// - "Amazon | 推し、燃ゆ (河出文庫) | 宇佐見 りん | 本 | 通販"
// - "「推し、燃ゆ (河出文庫)」をAmazonでチェック！"
// - "Amazonで宇佐見りんの推し、燃ゆ (河出文庫)。アマゾンならポイント還元本が多数。"
// - "推し、燃ゆ (河出文庫) eBook : 宇佐見りん : Kindleストア"
// - or just the title
_Hint? _hintOfText(String text) {
  var t = foldWidth(text).replaceAll(RegExp(r'\s+'), ' ').trim();
  final checkOut = RegExp(r'[「『](.+?)[」』]\s*を\s*Amazon').firstMatch(t);
  if (checkOut != null) return _hint(checkOut.group(1)!, known: true);

  t = t.replaceAll(_boilerplate, ' ').trim();
  if (t.isEmpty) return null;

  final description = RegExp(r'^Amazon\s*で\s*(.+?)の(.+?)。').firstMatch(t);
  if (description != null) {
    final title = _cleanTitle(description.group(2)!);
    if (title == null) return null;
    return _Hint('$title ${description.group(1)!.trim()}', known: true);
  }

  final amazonPrefix =
      RegExp(r'^Amazon\.co\.jp\s*[:：]\s*', caseSensitive: false);
  if (amazonPrefix.hasMatch(t) || _storeTail.hasMatch(t)) {
    t = t.replaceFirst(amazonPrefix, '').replaceFirst(_storeTail, '');
    // the author after the last colon
    final author = RegExp(r'^(.*\S)\s*[:：]\s+[^:：]*$').firstMatch(t);
    if (author != null) t = author.group(1)!;
    return _hint(t, known: true);
  }

  final pageTitle = RegExp(
    r'^(?:Amazon(?:\.co\.jp)?\s*[|｜]\s*)?(.+?)\s*[|｜].*(?:Amazon|通販)',
    caseSensitive: false,
  ).firstMatch(t);
  if (pageTitle != null) return _hint(pageTitle.group(1)!, known: true);

  // a sentence around the title, e.g. "この本おすすめ", says nothing more
  // than an address alone
  if (t.length > 120) return null;
  return _hint(t, known: false);
}

_Hint? _hint(String text, {required bool known}) {
  final title = _cleanTitle(text);
  return title == null ? null : _Hint(title, known: known);
}

String? _cleanTitle(String text) {
  var t = text.trim();
  // the parts after the title: author, store, "本"; also on other stores'
  // pages, e.g. "推し、燃ゆ / 宇佐見 りん【著】 - 紀伊國屋書店ウェブストア"
  t = t.split(RegExp(r'\s[:|｜/-]\s|\s?[|｜]\s?|\s:$')).first;
  t = t.replaceAll(
    RegExp(r'\s*(?:Kindle版|eBook|電子書籍|Kindleストア)\s*', caseSensitive: false),
    ' ',
  );
  // the label or series in parentheses at the end, e.g. (河出文庫)
  for (var i = 0; i < 2; i++) {
    t = t.replaceFirst(RegExp(r'\s*[(（\[［【][^()（）\[\]［］【】]*[)）\]］】]\s*$'), '');
  }
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty ||
      RegExp(r'^amazon(\.co\.jp)?$', caseSensitive: false).hasMatch(t)) {
    return null;
  }
  return t;
}
