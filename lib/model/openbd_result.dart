import 'dart:convert';

import 'package:openreads/model/ndl_search_result.dart';

/// Parses an openBD response (https://api.openbd.jp/v1/get?isbn=...),
/// which is a list with null for every ISBN that isn't found.
/// Returns the book with the given ISBN in the same form as NDL Search.
NDLSearchResult? openBDResultFromJson(String str, {required String isbn}) {
  final searchedIsbn = normalizeISBN(isbn);
  if (searchedIsbn == null) return null;

  final records = json.decode(str);
  if (records is! List) return null;

  for (final record in records) {
    if (record is! Map) continue;

    final summary = record['summary'];
    if (summary is! Map) continue;
    if (normalizeISBN('${summary['isbn'] ?? ''}') != searchedIsbn) continue;

    final result = _fromRecord(record, summary);
    if (result.title.isNotEmpty) return result;
  }

  return null;
}

NDLSearchResult _fromRecord(Map record, Map summary) {
  final onix = _map(record['onix']);
  final details = _map(onix?['DescriptiveDetail']);
  final titleElement =
      _map(_first(_map(details?['TitleDetail'])?['TitleElement']));

  // subtitles can also be part of the title, e.g. "Title : Subtitle"
  final fullTitle = _text(_map(titleElement?['TitleText'])?['content']) ??
      _text(summary['title']) ??
      '';
  final separator = fullTitle.indexOf(' : ');
  final title =
      separator == -1 ? fullTitle : fullTitle.substring(0, separator).trim();
  final subtitleParts = [
    if (separator != -1) fullTitle.substring(separator + 3).trim(),
    _text(_map(titleElement?['Subtitle'])?['content']),
    // summary['volume'] is the number in a series like "マ-47-1", not a volume
  ].whereType<String>().where((e) => e.isNotEmpty);

  final authors = _list(details?['Contributor'])
      .map((e) => _text(_map(_map(e)?['PersonName'])?['content']))
      .whereType<String>()
      // some records separate the family and given names with "／"
      .map((e) => formatNDLCreator(e.replaceAll('／', ',')))
      .where((e) => e.isNotEmpty)
      .toList();

  final year = RegExp(r'^\d{4}').firstMatch(_text(summary['pubdate']) ?? '');

  // ExtentType 11 is the number of pages
  final pages = _list(details?['Extent'])
      .map((e) => _map(e))
      .where((e) => e?['ExtentType'] == '11')
      .map((e) => int.tryParse('${e?['ExtentValue'] ?? ''}'))
      .whereType<int>();

  final contributors = _list(details?['Contributor']);

  // 03 is the description, 02 a short one (04 is the table of contents)
  final texts = _list(_map(onix?['CollateralDetail'])?['TextContent'])
      .map((e) => _map(e))
      .whereType<Map>();
  String? textOfType(String type) {
    for (final text in texts) {
      final value = _text(text['Text']);
      if (text['TextType'] == type && value != null) return value;
    }
    return null;
  }

  final description = textOfType('03') ?? textOfType('02');

  // e.g. "紅雲町珈琲屋こよみ :"
  final series = _text(summary['series'])?.replaceFirst(RegExp(r'\s*:$'), '');

  return NDLSearchResult(
    title: title,
    subtitle: subtitleParts.isNotEmpty ? subtitleParts.join(' ') : null,
    authors: authors,
    publisher: _text(summary['publisher']),
    publicationYear: year != null ? int.parse(year.group(0)!) : null,
    pages: pages.isNotEmpty ? pages.first : null,
    coverUrl: _text(summary['cover']),
    series: series != null && series.isNotEmpty ? series : null,
    titleReading: formatTitleReading(
      _text(_map(titleElement?['TitleText'])?['collationkey']),
    ),
    authorReading: formatAuthorReading(
      contributors.isNotEmpty
          ? _text(
              _map(_map(contributors.first)?['PersonName'])?['collationkey'])
          : null,
    ),
    publicationDate: formatPublicationDate(_text(summary['pubdate'])),
    description: description,
  );
}

Map? _map(Object? value) => value is Map ? value : null;

List _list(Object? value) => value is List ? value : const [];

Object? _first(Object? value) =>
    value is List ? (value.isNotEmpty ? value.first : null) : value;

String? _text(Object? value) {
  final text = value is String ? value.trim() : null;
  return text != null && text.isNotEmpty ? text : null;
}
