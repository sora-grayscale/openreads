import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/backup/backup.dart';
import 'package:openreads/core/helpers/library_lookup.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/default_book_tags_cubit.dart';
import 'package:openreads/logic/cubit/default_book_status_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/resources/japanese_book_service.dart';
import 'package:openreads/resources/ndl_search_service.dart';
import 'package:openreads/ui/search_ol_screen/search_ol_screen.dart';
import 'package:permission_handler/permission_handler.dart';

enum _ScanState { lookingUp, found, notFound, inLibrary, wanted }

class _ScannedBook {
  _ScannedBook(this.isbn);

  final String isbn;
  _ScanState state = _ScanState.lookingUp;
  NDLSearchResult? result;
}

/// Scans many books one after another and adds them all at once
class BulkScanScreen extends StatefulWidget {
  const BulkScanScreen({super.key, required this.status, this.wanted = false});

  final BookStatus status;

  // books added from the wanted books get the tag ほしい
  final bool wanted;

  @override
  State<BulkScanScreen> createState() => _BulkScanScreenState();
}

class _BulkScanScreenState extends State<BulkScanScreen> {
  final _books = <_ScannedBook>[];
  late BookStatus _status = widget.status;

  // NDL Search limits simultaneous requests, so books are looked up in turn
  Future<void> _lookups = Future.value();

  Future<void> _onScan(Code code) async {
    final text = code.text;
    if (!mounted || !code.isValid || text == null) return;

    // ISBN-13 always starts with 978 or 979, other EAN-13 codes are products
    if (!text.startsWith('978') && !text.startsWith('979')) return;

    // the reader keeps reporting a code while it's in view
    if (_books.any((e) => e.isbn == text)) return;

    HapticFeedback.mediumImpact();

    final book = _ScannedBook(text);
    setState(() => _books.insert(0, book));

    final library = await bookCubit.allBooks.first;
    final inLibrary = findByISBN(text, library);
    if (inLibrary.isNotEmpty) {
      // a wanted book is changed in the library instead of added again
      final isWanted = inLibrary.every((e) => hasTag(e, wantTag));
      if (mounted) {
        setState(() =>
            book.state = isWanted ? _ScanState.wanted : _ScanState.inLibrary);
      }
      return;
    }

    // an error doesn't stop the next lookups
    _lookups = _lookups.then((_) => _lookUp(book)).catchError((_) {});
  }

  Future<void> _lookUp(_ScannedBook book) async {
    // removed while waiting, or a book only Open Library might have
    if (!_books.contains(book) || !NDLSearchService.isJapaneseISBN(book.isbn)) {
      if (mounted) setState(() => book.state = _ScanState.notFound);
      return;
    }

    final lookup = await JapaneseBookService().lookupISBN(isbn: book.isbn);
    if (!mounted) return;

    setState(() {
      book.result = lookup.book;
      book.state = lookup.book != null ? _ScanState.found : _ScanState.notFound;
    });

    // NDL Search adds e.g. the number of pages a bit later, it's waited for
    // so the next lookup doesn't ask NDL Search at the same time
    final moreDetails = lookup.moreDetails;
    if (moreDetails == null) return;

    final details = await moreDetails
        .timeout(const Duration(seconds: 25), onTimeout: () => null)
        .catchError((_) => null);
    if (!mounted || details == null || book.result == null) return;

    setState(() => book.result = book.result!.mergedWith(details));
  }

  Future<void> _addAll() async {
    final found = _books.where((e) => e.state == _ScanState.found).toList();
    if (found.isEmpty) return;

    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;
    final addDate = DateTime.now();

    final books = [
      for (final scanned in found)
        Book(
          title: scanned.result!.title,
          subtitle: scanned.result!.subtitle,
          author: scanned.result!.authors.join(', '),
          pages: scanned.result!.pages,
          publisher: scanned.result!.publisher,
          publicationYear: scanned.result!.publicationYear,
          isbn: normalizeISBN(scanned.isbn) ?? scanned.isbn,
          status: _status,
          bookFormat: defaultBookFormat,
          readings: List<Reading>.empty(growable: true),
          tags: newBookTags(
            defaultTags,
            isManga: scanned.result!.isManga,
            wanted: widget.wanted && _status == BookStatus.forLater,
          ),
          dateAdded: addDate,
          dateModified: addDate,
          description: scanned.result!.description,
          titleReading: scanned.result!.titleReading,
          authorReading: scanned.result!.authorReading,
          label: scanned.result!.series,
          publicationDate: scanned.result!.publicationDate,
        ),
    ];

    final ids = await bookCubit.importAdditionalBooks(books);
    if (!mounted) return;

    setState(() => _books.removeWhere(found.contains));

    // the covers are downloaded like the covers of imported books
    BackupGeneral.showRestoreMissingCoversDialog(
        context: context, bookIDs: ids);
  }

  // e.g. a book that wasn't found is added from the search
  void _addOne(_ScannedBook book) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchOLScreen(
          status: _status,
          isbn: book.isbn,
          wanted: widget.wanted,
        ),
      ),
    );
  }

  // the reader only logs camera errors (denied permission, no camera)
  void _onControllerCreated(CameraController? controller, Exception? error) {
    if (error == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LocaleKeys.camera_error.tr()),
        action: SnackBarAction(
          label: LocaleKeys.open_settings.tr(),
          onPressed: openAppSettings,
        ),
      ),
    );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final foundCount = _books.where((e) => e.state == _ScanState.found).length;
    final isLookingUp = _books.any((e) => e.state == _ScanState.lookingUp);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          LocaleKeys.bulk_scan.tr(),
          style: const TextStyle(fontSize: 18),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: ReaderWidget(
              onScan: _onScan,
              onControllerCreated: _onControllerCreated,
              codeFormat: Format.ean13,
              showGallery: false,
              showToggleCamera: false,
              cropPercent: 0.8,
              scanDelaySuccess: const Duration(milliseconds: 500),
            ),
          ),
          Expanded(
            flex: 3,
            child: _books.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(LocaleKeys.bulk_scan_hint.tr()),
                  )
                : ListView(
                    children: [for (final book in _books) _buildRow(book)],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  DropdownButton<BookStatus>(
                    value: _status,
                    onChanged: (value) {
                      if (value != null) setState(() => _status = value);
                    },
                    items: [
                      for (final status in BookStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(_statusLabel(status)),
                        ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: foundCount == 0 || isLookingUp ? null : _addAll,
                    child: Text(
                      LocaleKeys.add_books_count.tr(args: ['$foundCount']),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(_ScannedBook book) {
    final result = book.result;

    final String title;
    final String subtitle;
    switch (book.state) {
      case _ScanState.lookingUp:
        title = 'ISBN ${book.isbn}';
        subtitle = LocaleKeys.looking_up_book.tr();
        break;
      case _ScanState.found:
        title = [result!.title, result.subtitle]
            .whereType<String>()
            .where((e) => e.isNotEmpty)
            .join(' ');
        subtitle = result.authors.join(', ');
        break;
      case _ScanState.notFound:
        title = 'ISBN ${book.isbn}';
        subtitle = LocaleKeys.bulk_scan_not_found.tr();
        break;
      case _ScanState.inLibrary:
        title = 'ISBN ${book.isbn}';
        subtitle = LocaleKeys.in_library.tr();
        break;
      case _ScanState.wanted:
        title = 'ISBN ${book.isbn}';
        subtitle = LocaleKeys.wanted_book_in_library.tr();
        break;
    }

    return ListTile(
      dense: true,
      enabled:
          book.state != _ScanState.inLibrary && book.state != _ScanState.wanted,
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: book.state == _ScanState.notFound ? () => _addOne(book) : null,
      trailing: IconButton(
        icon: const Icon(Icons.close),
        onPressed: () => setState(() => _books.remove(book)),
      ),
    );
  }

  String _statusLabel(BookStatus status) {
    switch (status) {
      case BookStatus.read:
        return LocaleKeys.books_finished.tr();
      case BookStatus.inProgress:
        return LocaleKeys.books_in_progress.tr();
      case BookStatus.forLater:
        return LocaleKeys.books_for_later.tr();
      case BookStatus.unfinished:
        return LocaleKeys.books_unfinished.tr();
    }
  }
}
