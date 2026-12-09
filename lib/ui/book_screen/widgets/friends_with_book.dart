import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/friends_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/friends_screen/friend_actions.dart';
import 'package:openreads/ui/friends_screen/friend_shelf_screen.dart';

/// Friends who read the book, are reading it or have it (#36)
class FriendsWithBook extends StatelessWidget {
  const FriendsWithBook({super.key, required this.book, required this.card});

  final Book book;

  /// Puts the list in a card like the other details
  final Widget Function(Widget child) card;

  String _status(FriendBook friend) {
    final book = friend.book;
    switch (book.status) {
      case BookStatus.read:
        return LocaleKeys.book_status_finished.tr();
      case BookStatus.inProgress:
        return LocaleKeys.book_status_in_progress.tr();
      case BookStatus.unfinished:
        return LocaleKeys.book_status_unfinished.tr();
      case BookStatus.forLater:
        return book.wanted
            ? LocaleKeys.wanted_books.tr()
            : LocaleKeys.book_status_for_later.tr();
    }
  }

  String _details(FriendBook friend) {
    final book = friend.book;
    final pages = book.pages;
    final page = book.currentPage;
    return [
      _status(friend),
      if (book.rating != null) ratingText(book.rating!),
      if (book.favourite) '♥',
      if (book.status == BookStatus.inProgress && page != null && pages != null)
        '$page / $pages',
      if (book.status == BookStatus.read && book.finishDate != null)
        shortDate(book.finishDate!),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FriendsCubit, FriendsState>(
      builder: (context, state) {
        final friends = friendsWithBook(book, state.friendCards);
        if (friends.isEmpty) return const SizedBox.shrink();

        return card(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              LocaleKeys.friends_with_book.tr(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final friend in friends)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  child: Text(friend.name.characters.first),
                ),
                title: Text(friend.name),
                subtitle: Text(_details(friend)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        FriendShelfScreen(friendId: friend.friendId),
                  ),
                ),
              ),
          ],
        ));
      },
    );
  }
}
