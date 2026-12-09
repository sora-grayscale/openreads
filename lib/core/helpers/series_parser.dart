/// Finds the series and volume of a book from its title and subtitle,
/// e.g. "One piece 巻1", "鬼滅の刃 23", "進撃の巨人(1)" or "ノルウェイの森 上".
///
/// Nothing is stored: books of the same series are found by their key,
/// so editing the title or subtitle is how a wrong guess is fixed.
library series_parser;

enum VolumeKind {
  // 1, 2, 3…
  number,
  // 上・中・下
  upperLower,
  // 前編・中編・後編
  firstLast,
}

class SeriesInfo {
  const SeriesInfo({
    required this.baseTitle,
    this.volume,
    this.kind,
    this.seriesKey,
  });

  /// The title without the volume, e.g. "One piece"
  final String baseTitle;

  /// e.g. 1, 2.5 (a "x.5" volume), or 1–3 for 上・中・下
  final double? volume;

  final VolumeKind? kind;

  /// Books with the same key are volumes of the same series,
  /// null if there is no volume
  final String? seriesKey;
}

/// The series of a book with the name and volume set by hand.
/// The name takes the place of the title, so books named by hand are in
/// the same series as the books with that title.
SeriesInfo withManualSeries(
  SeriesInfo parsed, {
  required String author,
  required String? name,
  required double? volume,
}) {
  if (name == null && volume == null) return parsed;

  final base = name ?? parsed.baseTitle;
  return SeriesInfo(
    baseTitle: base,
    volume: volume ?? parsed.volume,
    kind: volume != null ? VolumeKind.number : parsed.kind,
    seriesKey: seriesKeyOf(base, author),
  );
}

/// Books with the same key are volumes of the same series
String seriesKeyOf(String baseTitle, String author) =>
    '${_keyText(baseTitle)}\u0000${_keyText(firstAuthor(author))}';

// books are made again from the database after every change,
// so the same titles are parsed again and again
final _cache = <String, SeriesInfo>{};

SeriesInfo parseSeriesInfo({
  required String title,
  String? subtitle,
  required String author,
}) {
  final cacheKey = '$title\u0000${subtitle ?? ''}\u0000$author';
  final cached = _cache[cacheKey];
  if (cached != null) return cached;

  if (_cache.length > 20000) _cache.clear();
  return _cache[cacheKey] = _parse(title, subtitle, author);
}

SeriesInfo _parse(String title, String? subtitle, String author) {
  final normalizedTitle = _normalizeWidth(title).trim();
  final edition = _splitEdition(normalizedTitle);

  var candidate = edition.rest;
  _Volume? found = _volumeAtEnd(candidate);

  // e.g. "進撃の巨人(1) (講談社コミックス)"
  for (var i = 0; found == null && i < 2; i++) {
    final match = _trailingNote.firstMatch(candidate);
    if (match == null) break;
    candidate = candidate.substring(0, match.start).trim();
    found = _volumeAtEnd(candidate);
  }

  var base = found != null ? candidate.substring(0, found.start) : edition.rest;

  // NDL Search adds the volume to the subtitle, e.g. "One piece" + "巻1"
  if (found == null && subtitle != null) {
    found = _volumeOfSubtitle(_normalizeWidth(subtitle));
  }

  base = base.replaceFirst(_trailingSeparators, '').trim();

  // e.g. "完全版" is a different series, "限定版" is the same book
  if (edition.kept != null) base = '$base ${edition.kept}';

  if (found == null || base.isEmpty) {
    return SeriesInfo(baseTitle: title.trim());
  }

  return SeriesInfo(
    baseTitle: base,
    volume: found.volume,
    kind: found.kind,
    seriesKey: seriesKeyOf(base, author),
  );
}

final _authorSeparators = RegExp(r'[,、，／/;；]');

// only after a space, so "遠藤周作" keeps its last character
final _authorRole = RegExp(r'\s+(原作|作画|漫画|著|作|訳|絵|画|編|文)$');

/// The first of several authors, without roles like "著" or "原作"
String firstAuthor(String author) {
  final first = author.split(_authorSeparators).first.trim();
  return first.replaceFirst(_authorRole, '');
}

class _Volume {
  const _Volume(this.start, this.volume, this.kind);

  // where the volume starts in the text
  final int start;
  final double volume;
  final VolumeKind kind;
}

class _Edition {
  const _Edition(this.rest, this.kept);

  final String rest;
  final String? kept;
}

const _number = r'(\d{1,4}(?:\.5)?)';

// volumes with a marker, e.g. "1巻", "第1巻", "巻1", "vol.1"
final _markedVolumes = [
  RegExp('(?<!全\\s*|\\d)(?:第\\s*)?$_number\\s*(?:巻|集|冊)\$'),
  RegExp('第\\s*$_number\$'),
  RegExp('巻\\s*(?:の|之)?\\s*$_number\$'),
  RegExp('(?:vol\\.?|volume|no\\.|#)\\s*$_number\$', caseSensitive: false),
  // "(1)", "【1】", but not years like "(2019)"
  RegExp(r'[(\[【〈<]\s*(\d{1,3}(?:\.5)?)\s*[)\]】〉>]$'),
];

final _kanjiVolume = RegExp(r'(?<![全一二三四五六七八九十百])(?:第)?([一二三四五六七八九十百]+)巻$');

final _upperLower = [
  RegExp(r'[(\[【]?(上|中|下)巻[)\]】]?$'),
  // after a space or in brackets, so "坂の上" isn't a volume
  RegExp(r'(?:\s|[(\[【〈])(上|中|下)[)\]】〉]?$'),
];

final _firstLast = RegExp(r'(?:^|\s|[(\[【])(前|中|後)(?:編|篇)[)\]】]?$');

// a non-numeric note in brackets at the end, e.g. "(講談社コミックス)"
final _trailingNote = RegExp(r'\s*[(\[【][^)\]】\d]*[)\]】]$');

final _trailingSeparators = RegExp(r'[\s:：\-‐・,、]+$');

const _keptEditions = ['新装版', '愛蔵版', '完全版', '文庫版', '新版', '改訂版'];
const _droppedEditions = ['特装版', '限定版', '通常版'];

_Volume? _volumeAtEnd(String text) {
  for (final pattern in _markedVolumes) {
    final match = pattern.firstMatch(text);
    if (match != null) {
      return _Volume(
        match.start,
        double.parse(match.group(1)!),
        VolumeKind.number,
      );
    }
  }

  final kanji = _kanjiVolume.firstMatch(text);
  final kanjiNumber = kanji != null ? _kanjiNumber(kanji.group(1)!) : null;
  if (kanji != null && kanjiNumber != null) {
    return _Volume(kanji.start, kanjiNumber.toDouble(), VolumeKind.number);
  }

  for (final pattern in _upperLower) {
    final match = pattern.firstMatch(text);
    if (match != null) {
      return _Volume(
        match.start,
        _orderOf(match.group(1)!).toDouble(),
        VolumeKind.upperLower,
      );
    }
  }

  final firstLast = _firstLast.firstMatch(text);
  if (firstLast != null) {
    return _Volume(
      firstLast.start,
      _orderOf(firstLast.group(1)!).toDouble(),
      VolumeKind.firstLast,
    );
  }

  return _bareNumberAtEnd(text);
}

// e.g. "鬼滅の刃 23", "鬼滅の刃23", but not "1984", "PS5" or
// "ブレードランナー 2049"
final _bareNumber = RegExp(r'(\d{1,3}(?:\.5)?)$');
final _space = RegExp(r'\s');
final _japanese = RegExp(r'[\u3040-\u30ff\u3400-\u9fff]');

_Volume? _bareNumberAtEnd(String text) {
  final match = _bareNumber.firstMatch(text);
  if (match == null || match.start == 0) return null;

  final before = text[match.start - 1];
  if (!_space.hasMatch(before) && !_japanese.hasMatch(before)) return null;

  // "2049" in "ブレードランナー 2049" has 4 digits, "1984" has nothing before
  final base = text.substring(0, match.start).trim();
  if (base.isEmpty) return null;

  return _Volume(match.start, double.parse(match.group(1)!), VolumeKind.number);
}

// not 4 digits, e.g. "ブレードランナー" + "2049"
final _wholeNumber = RegExp(r'^[(\[【]?(\d{1,3}(?:\.5)?)[)\]】]?$');
final _wholeUpperLower = RegExp(r'^(上|中|下)巻?$');
final _volumeAtStart = RegExp(
  '^(?:巻\\s*$_number|(?:第\\s*)?$_number\\s*巻|vol\\.?\\s*$_number)(?:\\s|\$)',
  caseSensitive: false,
);

_Volume? _volumeOfSubtitle(String subtitle) {
  final text = subtitle.trim();
  if (text.isEmpty) return null;

  // the whole subtitle, e.g. "1", "(1)", "上", "前編"
  final whole = _wholeNumber.firstMatch(text);
  if (whole != null) {
    return _Volume(0, double.parse(whole.group(1)!), VolumeKind.number);
  }
  final wholeUpperLower = _wholeUpperLower.firstMatch(text);
  if (wholeUpperLower != null) {
    return _Volume(
      0,
      _orderOf(wholeUpperLower.group(1)!).toDouble(),
      VolumeKind.upperLower,
    );
  }

  // at the start, e.g. "巻1 東の海編", "第1巻 始まり"
  final atStart = _volumeAtStart.firstMatch(text);
  if (atStart != null) {
    final number =
        atStart.group(1) ?? atStart.group(2) ?? atStart.group(3) ?? '';
    return _Volume(0, double.parse(number), VolumeKind.number);
  }

  // at the end, e.g. "東の海編 巻1" or "東の海編 1" (NDL adds the volume
  // after the subtitle)
  final atEnd = _volumeAtEnd(text);
  return atEnd != null ? _Volume(0, atEnd.volume, atEnd.kind) : null;
}

final _editions = {
  for (final edition in [..._keptEditions, ..._droppedEditions])
    edition: RegExp('[\\s(\\[【]*${RegExp.escape(edition)}[)\\]】]?\$'),
};

_Edition _splitEdition(String title) {
  for (final edition in _editions.keys) {
    final match = _editions[edition]!.firstMatch(title);
    if (match == null || match.start == 0) continue;

    // only an edition after the volume, e.g. "ドラゴンボール 1 新装版"
    final rest = title.substring(0, match.start).trim();
    if (_volumeAtEnd(rest) == null) continue;

    return _Edition(rest, _keptEditions.contains(edition) ? edition : null);
  }

  return _Edition(title, null);
}

int _orderOf(String mark) {
  switch (mark) {
    case '上':
    case '前':
      return 1;
    case '中':
      return 2;
    default:
      return 3;
  }
}

int? _kanjiNumber(String text) {
  const digits = {
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
  };

  var total = 0;
  var current = 0;
  for (final char in text.split('')) {
    final digit = digits[char];
    if (digit != null) {
      current = digit;
    } else if (char == '十') {
      total += (current == 0 ? 1 : current) * 10;
      current = 0;
    } else if (char == '百') {
      total += (current == 0 ? 1 : current) * 100;
      current = 0;
    } else {
      return null;
    }
  }

  total += current;
  return total > 0 ? total : null;
}

// full-width letters, digits and brackets, the ideographic space and
// circled numbers like ①
String _normalizeWidth(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0xFF01 && rune <= 0xFF5E) {
      buffer.writeCharCode(rune - 0xFEE0);
    } else if (rune == 0x3000) {
      buffer.write(' ');
    } else if (rune >= 0x2460 && rune <= 0x2473) {
      buffer.write(rune - 0x2460 + 1);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

String _keyText(String text) =>
    _normalizeWidth(text).toLowerCase().replaceAll(_notKeyCharacters, '');

final _notKeyCharacters = RegExp(r'[\p{P}\p{S}\s]', unicode: true);
