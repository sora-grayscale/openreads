import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/friends_cubit.dart';
import 'package:openreads/model/book.dart';

/// My name and what to share, before my card is sent
class ShareCardDialog extends StatefulWidget {
  const ShareCardDialog({super.key, required this.cubit, required this.books});

  final FriendsCubit cubit;
  final List<Book> books;

  @override
  State<ShareCardDialog> createState() => _ShareCardDialogState();
}

class _ShareCardDialogState extends State<ShareCardDialog> {
  late final _name = TextEditingController(text: widget.cubit.state.myName);
  late ShareScope _scope = widget.cubit.state.scope;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _send() {
    widget.cubit.setMyName(_name.text);
    widget.cubit.setScope(_scope);
    Navigator.pop(context, true);
  }

  Widget _switch(String label, bool value, ShareScope Function(bool) change) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      value: value,
      onChanged: (value) => setState(() => _scope = change(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.books.where(_scope.includes).length;
    final scope = _scope;

    return AlertDialog(
      title: Text(LocaleKeys.my_card_title.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              maxLength: 50,
              decoration: InputDecoration(
                labelText: LocaleKeys.my_display_name.tr(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            Text(
              LocaleKeys.share_also.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            _switch(
              LocaleKeys.books_for_later.tr(),
              scope.toRead,
              (value) => ShareScope(
                toRead: value,
                unfinished: scope.unfinished,
                wanted: scope.wanted,
              ),
            ),
            _switch(
              LocaleKeys.books_unfinished.tr(),
              scope.unfinished,
              (value) => ShareScope(
                toRead: scope.toRead,
                unfinished: value,
                wanted: scope.wanted,
              ),
            ),
            _switch(
              LocaleKeys.wanted_books.tr(),
              scope.wanted,
              (value) => ShareScope(
                toRead: scope.toRead,
                unfinished: scope.unfinished,
                wanted: value,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              LocaleKeys.share_scope_note.tr(),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(LocaleKeys.share_book_count.tr(args: ['$count'])),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(LocaleKeys.cancel.tr()),
        ),
        FilledButton(
          onPressed: _name.text.trim().isEmpty ? null : _send,
          child: Text(LocaleKeys.send.tr()),
        ),
      ],
    );
  }
}
