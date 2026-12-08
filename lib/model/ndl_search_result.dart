import 'package:xml/xml.dart';

const _dcNamespace = 'http://purl.org/dc/elements/1.1/';
const _dcndlNamespace = 'http://ndl.go.jp/dcndl/terms/';
const _dctermsNamespace = 'http://purl.org/dc/terms/';
const _xsiNamespace = 'http://www.w3.org/2001/XMLSchema-instance';

/// Parses an NDL Search OpenSearch (RSS 2.0) response and returns the first
/// item that has the given ISBN, or null if there is none.
///
/// The ISBN search also matches misprinted ISBNs (dcndl:ErrorISBN),
/// so items are checked against the ISBN they really have.
NDLSearchResult? ndlSearchResultFromXml(String str, {required String isbn}) {
  final searchedIsbn = normalizeISBN(isbn);
  if (searchedIsbn == null) return null;

  for (final item in XmlDocument.parse(str).findAllElements('item')) {
    final itemIsbns =
        item.findElements('identifier', namespaceUri: _dcNamespace).where((e) {
      final type = e.getAttribute('type', namespaceUri: _xsiNamespace);
      return type == 'dcndl:ISBN' || type == 'dcndl:ISBN13';
    }).map((e) => normalizeISBN(e.innerText));

    if (itemIsbns.contains(searchedIsbn)) {
      final result = NDLSearchResult.fromXml(item);
      if (result.title.isNotEmpty) return result;
    }
  }

  return null;
}

/// Removes spaces and hyphens and converts full-width characters typed with
/// a Japanese keyboard, e.g. "９７８－４" to "9784".
String _isbnCharacters(String text) {
  final ascii = String.fromCharCodes(text.runes.map((rune) {
    // full-width digits and letters (０-９, Ａ-Ｚ, ａ-ｚ)
    if (rune >= 0xFF10 && rune <= 0xFF19 ||
        rune >= 0xFF21 && rune <= 0xFF3A ||
        rune >= 0xFF41 && rune <= 0xFF5A) {
      return rune - 0xFEE0;
    }
    return rune;
  }));

  // hyphens, dashes, the long vowel mark and the full-width space
  return ascii
      .replaceAll(RegExp('[\\s\\-\u2010-\u2015\u2212\u30FC\uFF0D\u3000]'), '')
      .toUpperCase();
}

/// Returns the ISBN-13 form of an ISBN-10 or ISBN-13 (hyphens are ignored),
/// or null if it isn't one.
String? normalizeISBN(String isbn) {
  final digits = _isbnCharacters(isbn);

  if (RegExp(r'^\d{13}$').hasMatch(digits)) return digits;
  if (!RegExp(r'^\d{9}[\dX]$').hasMatch(digits)) return null;

  final isbn13 = '978${digits.substring(0, 9)}';
  var sum = 0;
  for (var i = 0; i < isbn13.length; i++) {
    sum += int.parse(isbn13[i]) * (i.isEven ? 1 : 3);
  }

  return '$isbn13${(10 - sum % 10) % 10}';
}

/// Whether the text is an ISBN-10 or ISBN-13 with a valid check digit
/// (hyphens and spaces are ignored).
bool isISBN(String text) {
  final digits = _isbnCharacters(text);

  if (RegExp(r'^97[89]\d{10}$').hasMatch(digits)) {
    var sum = 0;
    for (var i = 0; i < 13; i++) {
      sum += int.parse(digits[i]) * (i.isEven ? 1 : 3);
    }
    return sum % 10 == 0;
  }

  if (RegExp(r'^\d{9}[\dX]$').hasMatch(digits)) {
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      sum += (digits[i] == 'X' ? 10 : int.parse(digits[i])) * (10 - i);
    }
    return sum % 11 == 0;
  }

  return false;
}

class NDLSearchResult {
  NDLSearchResult({
    required this.title,
    this.subtitle,
    required this.authors,
    this.publisher,
    this.publicationYear,
    this.pages,
    this.coverUrl,
  });

  final String title;
  final String? subtitle;
  final List<String> authors;
  final String? publisher;
  final int? publicationYear;
  final int? pages;
  // NDL Search has no covers, openBD has some
  final String? coverUrl;

  factory NDLSearchResult.fromXml(XmlElement item) {
    String? text(String name, String namespace) {
      final elements = item.findElements(name, namespaceUri: namespace);
      if (elements.isEmpty) return null;

      final value = elements.first.innerText.trim();
      return value.isNotEmpty ? value : null;
    }

    // subtitles are part of the title, e.g. "Title : Subtitle"
    final fullTitle = text('title', _dcNamespace) ?? '';
    final separator = fullTitle.indexOf(' : ');
    final title =
        separator == -1 ? fullTitle : fullTitle.substring(0, separator).trim();
    final subtitleParts = [
      if (separator != -1) fullTitle.substring(separator + 3).trim(),
      // e.g. "巻1" for a volume of a manga
      text('volume', _dcndlNamespace),
    ].whereType<String>().where((e) => e.isNotEmpty);

    final year = RegExp(r'\d{4}').firstMatch(
      text('date', _dcNamespace) ?? text('issued', _dctermsNamespace) ?? '',
    );
    final pages = RegExp(r'(\d+)\s*p').firstMatch(
      text('extent', _dcNamespace) ?? '',
    );

    return NDLSearchResult(
      title: title,
      subtitle: subtitleParts.isNotEmpty ? subtitleParts.join(' ') : null,
      authors: item
          .findElements('creator', namespaceUri: _dcNamespace)
          .map((e) => formatNDLCreator(e.innerText))
          .where((e) => e.isNotEmpty)
          .toList(),
      publisher: text('publisher', _dcNamespace),
      publicationYear: year != null ? int.parse(year.group(0)!) : null,
      pages: pages != null ? int.tryParse(pages.group(1)!) : null,
    );
  }
}

/// Converts an NDL authority heading like "夏目, 漱石, 1867-1916"
/// or "Smith, John, 1950-" to "夏目漱石" or "John Smith".
String formatNDLCreator(String creator) {
  final parts = creator
      .split(',')
      .map((e) => e.trim())
      // drop the years of birth and death
      .where((e) => e.isNotEmpty && !RegExp(r'\d').hasMatch(e))
      .toList();

  if (parts.length != 2) return parts.join(' ');

  final isCJK = RegExp(r'[぀-ヿ㐀-鿿가-힯]').hasMatch(parts.join());

  return isCJK ? '${parts[0]}${parts[1]}' : '${parts[1]} ${parts[0]}';
}
