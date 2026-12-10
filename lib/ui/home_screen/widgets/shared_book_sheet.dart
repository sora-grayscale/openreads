import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/helpers/shared_book_text.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/resources/amazon_link_service.dart';

/// A book shared from another app, e.g. from the Amazon app: what was
/// found in it, to add it as wanted or to the pile
class SharedBookSheet extends StatefulWidget {
  const SharedBookSheet({
    super.key,
    required this.book,
    required this.onAdd,
    this.links,
  });

  final SharedBook book;

  /// Called with the book and whether it's wanted, after the sheet closed
  final void Function(SharedBook book, bool wanted) onAdd;

  final AmazonLinkService? links;

  @override
  State<SharedBookSheet> createState() => _SharedBookSheetState();
}

class _SharedBookSheetState extends State<SharedBookSheet> {
  late SharedBook _book = widget.book;
  bool _resolving = false;
  Future<void>? _resolved;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    final link = _book.shortLink;
    if (_book.isbn == null && link != null) _resolved = _resolve(link);
  }

  // the ASIN of an Amazon short link is the ISBN-10 of a paper book
  Future<void> _resolve(Uri link) async {
    setState(() => _resolving = true);
    final page = await (widget.links ?? AmazonLinkService()).resolve(link);
    if (!mounted) return;
    setState(() {
      if (page != null) _book = withAmazonPage(_book, page);
      _resolving = false;
    });
  }

  // a book with a title can be added before the link is checked; it's
  // added with the ISBN when the check ends
  Future<void> _add(bool wanted) async {
    if (_adding) return;
    _adding = true;
    await _resolved;
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onAdd(_book, wanted);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = _book.isbn != null || _book.title != null;
    final canAdd = found && !_adding;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LocaleKeys.shared_book_title.tr(),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (_book.title != null)
              Text(
                _book.title!,
                style: theme.textTheme.bodyLarge,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            if (_book.isbn != null)
              Text(
                '${LocaleKeys.isbn.tr()} ${_book.isbn}',
                style: theme.textTheme.bodySmall,
              ),
            if (_resolving) ...[
              if (found) const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(LocaleKeys.shared_book_checking_link.tr()),
                  ),
                ],
              ),
            ] else if (!found)
              Text(LocaleKeys.shared_book_not_found.tr()),
            const SizedBox(height: 16),
            if (found) ...[
              FilledButton(
                onPressed: canAdd ? () => _add(true) : null,
                child: Text(LocaleKeys.add_to_wanted.tr()),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: canAdd ? () => _add(false) : null,
                child: Text(LocaleKeys.add_to_pile.tr()),
              ),
            ],
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                found || _resolving
                    ? LocaleKeys.cancel.tr()
                    : LocaleKeys.ok.tr(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
