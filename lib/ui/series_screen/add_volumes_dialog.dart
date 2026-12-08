import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/series_volumes.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/book.dart';

/// Asks which volumes of the series to add, returns the books to add
class AddVolumesDialog extends StatefulWidget {
  const AddVolumesDialog({super.key, required this.seriesBooks});

  final List<Book> seriesBooks;

  @override
  State<AddVolumesDialog> createState() => _AddVolumesDialogState();
}

class _AddVolumesDialogState extends State<AddVolumesDialog> {
  late final _from = TextEditingController(
    text: '${nextVolumeToAdd(widget.seriesBooks)}',
  );
  late final _to = TextEditingController(text: _from.text);
  var _status = BookStatus.forLater;
  var _wanted = true;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  List<Book> get _books {
    final from = int.tryParse(_from.text);
    final to = int.tryParse(_to.text);
    if (from == null || to == null) return const [];

    return volumesToAdd(
      widget.seriesBooks,
      from: from,
      to: to,
      status: _status,
      wanted: _status == BookStatus.forLater && _wanted,
      now: DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final books = _books;

    return AlertDialog(
      title: Text(LocaleKeys.add_volumes.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: _buildNumber(_from, LocaleKeys.add_volumes_from)),
                const SizedBox(width: 16),
                Expanded(child: _buildNumber(_to, LocaleKeys.add_volumes_to)),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButton<BookStatus>(
              value: _status,
              isExpanded: true,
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
            if (_status == BookStatus.forLater)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(LocaleKeys.wanted_book.tr()),
                value: _wanted,
                onChanged: (value) => setState(() => _wanted = value),
              ),
            const SizedBox(height: 8),
            Text(
              LocaleKeys.add_volumes_hint.tr(args: ['$maxVolumesAdded']),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(LocaleKeys.cancel.tr()),
        ),
        FilledButton(
          onPressed:
              books.isEmpty ? null : () => Navigator.of(context).pop(books),
          child: Text(LocaleKeys.add_books_count.tr(args: ['${books.length}'])),
        ),
      ],
    );
  }

  Widget _buildNumber(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        // volumes of 4 digits aren't found in titles
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(labelText: label.tr()),
      onChanged: (_) => setState(() {}),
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
