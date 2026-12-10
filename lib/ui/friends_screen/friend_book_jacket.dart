import 'dart:io';

import 'package:flutter/material.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/model/reading_card.dart';

/// The covers of my books by ISBN. A friend's book shows a cover only
/// when I have the same book: fetching one would tell cover services
/// what my friends read.
class LibraryCovers {
  LibraryCovers._(Iterable<Book> books) {
    for (final book in books) {
      final isbn = book.isbn;
      if (book.deleted || isbn == null || isbn.isEmpty) continue;
      (_byIsbn[normalizeISBN(isbn) ?? isbn] ??= []).add(book);
    }
  }

  /// The same for the same list: the screen is built again on every
  /// change of the sync and the friends
  factory LibraryCovers(List<Book> books) =>
      _cache[books] ??= LibraryCovers._(books);

  static final _cache = Expando<LibraryCovers>();

  static final empty = LibraryCovers._(const []);

  final _byIsbn = <String, List<Book>>{};
  final _files = <String, File?>{};

  File? coverOf(CardBook book) {
    final isbn = book.isbn;
    if (isbn == null) return null;
    final mine = _byIsbn[isbn];
    if (mine == null) return null;
    // of two copies of a book, the one that has a cover
    return _files.putIfAbsent(isbn, () {
      for (final book in mine) {
        final file = book.getCoverFile();
        if (file != null) return file;
      }
      return null;
    });
  }
}

/// A cover of a friend's book: mine of the same book, or its first
/// letter on a colour picked by the title
class FriendBookJacket extends StatelessWidget {
  const FriendBookJacket({
    super.key,
    required this.book,
    required this.covers,
    this.width = 40,
  });

  final CardBook book;
  final LibraryCovers covers;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = width * 1.5;
    final radius = BorderRadius.circular(width / 8);
    final cover = covers.coverOf(book);

    if (cover != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          cover,
          width: width,
          height: height,
          fit: BoxFit.cover,
          // not decoded at the size of the photo
          cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
          errorBuilder: (_, __, ___) => _letter(scheme, width, height, radius),
        ),
      );
    }
    return _letter(scheme, width, height, radius);
  }

  Widget _letter(
    ColorScheme scheme,
    double width,
    double height,
    BorderRadius radius,
  ) {
    final colors = [
      [scheme.primaryContainer, scheme.onPrimaryContainer],
      [scheme.secondaryContainer, scheme.onSecondaryContainer],
      [scheme.tertiaryContainer, scheme.onTertiaryContainer],
    ][book.title.hashCode.abs() % 3];
    final title = book.title.trim();

    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors[0], borderRadius: radius),
        child: Text(
          title.isEmpty ? '?' : title.characters.first,
          // the size of the cover, not of the text setting
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: width * 0.45,
            fontWeight: FontWeight.bold,
            color: colors[1],
          ),
        ),
      ),
    );
  }
}
