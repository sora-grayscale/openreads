import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/friends_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading_card.dart';
import 'package:openreads/ui/friends_screen/friend_actions.dart';
import 'package:openreads/ui/friends_screen/friend_qr_screen.dart';
import 'package:openreads/ui/friends_screen/friend_shelf_screen.dart';
import 'package:openreads/ui/friends_screen/friend_widgets.dart';

/// Friends' reading: what they read lately and the books they liked (#32)
class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FriendsCubit, FriendsState>(
      builder: (context, state) => StreamBuilder<List<Book>>(
        stream: bookCubit.allBooks,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _buildList(context, state, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildList(
      BuildContext context, FriendsState state, List<Book> books) {
    final textTheme = Theme.of(context).textTheme;
    final friends = state.friendCards;
    final events = friendEvents(friends, DateTime.now());
    final recommendations =
        recommendationsFor(friends, books, hidden: state.hidden);

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
          child: Text(text, style: textTheme.titleMedium),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        8,
        // the body is behind the app bar of the home screen
        MediaQuery.of(context).padding.top + 8,
        8,
        100,
      ),
      children: [
        _ActionsCard(state: state, books: books),
        if (state.friends.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              LocaleKeys.friends_empty.tr(),
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          header(LocaleKeys.friends.tr()),
          for (final friend in state.friends)
            _FriendTile(friend: friend, card: state.cards[friend.friendId]),
          header(LocaleKeys.friends_activity.tr()),
          if (events.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(LocaleKeys.no_friend_activity.tr()),
            ),
          for (final event in events.take(30))
            CardBookTile(
              book: event.book,
              trailing: Text(
                '${event.kind == FriendEventKind.finished ? LocaleKeys.friend_finished.tr(args: [
                        event.name
                      ]) : LocaleKeys.friend_started.tr(args: [
                        event.name
                      ])}\n${shortDate(event.date)}',
                textAlign: TextAlign.end,
                style: textTheme.bodySmall,
              ),
            ),
          if (recommendations.isNotEmpty) ...[
            header(LocaleKeys.friends_recommendations.tr()),
            for (final recommendation in recommendations)
              RecommendationTile(
                recommendation: recommendation,
                onHide: () =>
                    context.read<FriendsCubit>().hide(recommendation.keys),
              ),
          ],
        ],
      ],
    );
  }
}

/// Sending my card, with a nudge after books were finished, and importing
class _ActionsCard extends StatelessWidget {
  const _ActionsCard({required this.state, required this.books});

  final FriendsState state;
  final List<Book> books;

  String? get _nudge {
    if (state.lastSharedAt == null) {
      return LocaleKeys.send_card_first.tr();
    }
    final finished = finishedCount(books) - state.sharedFinishedCount;
    return finished > 0
        ? LocaleKeys.send_card_nudge.tr(args: ['$finished'])
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final nudge = _nudge;

    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (nudge != null) ...[
              Text(nudge),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: Builder(
                    builder: (context) => FilledButton.icon(
                      onPressed: () {
                        // iPad needs an anchor for the share popover
                        final box = context.findRenderObject() as RenderBox?;
                        shareMyCard(
                          context,
                          origin: box != null
                              ? box.localToGlobal(Offset.zero) & box.size
                              : null,
                        );
                      },
                      icon: const Icon(Icons.send_rounded),
                      label: Text(LocaleKeys.send_my_card.tr()),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => importFriendCard(context),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(LocaleKeys.import_card.tr()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FriendQrScreen()),
              ),
              icon: const Icon(Icons.qr_code_2),
              label: Text(LocaleKeys.add_friend_qr.tr()),
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({required this.friend, required this.card});

  final Friend friend;
  final ReadingCard? card;

  Future<void> _remove(BuildContext context) async {
    final cubit = context.read<FriendsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content:
            Text(LocaleKeys.remove_friend_question.tr(args: [friend.name])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(LocaleKeys.remove_friend.tr()),
          ),
        ],
      ),
    );
    if (confirmed == true) await cubit.removeFriend(friend.friendId);
  }

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    final month = card != null
        ? LocaleKeys.friend_finished_in_month.tr(args: [
            DateFormat.MMM(Intl.getCurrentLocale())
                .format(card.updatedAt.toLocal()),
            '${finishedInCardMonth(card)}',
          ])
        : null;

    return Card.outlined(
      child: ListTile(
        leading: CircleAvatar(
          child: Text(friend.name.characters.first),
        ),
        title: Row(
          children: [
            Flexible(child: Text(friend.name, overflow: TextOverflow.ellipsis)),
            if (friend.pubkey != null) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: LocaleKeys.friend_signed.tr(),
                child: const Icon(Icons.verified_user_outlined, size: 16),
              ),
            ],
          ],
        ),
        subtitle: Text(card == null
            ? LocaleKeys.friend_waiting_card.tr()
            : [
                if (month != null) month,
                LocaleKeys.friend_books_count.tr(args: ['${friend.bookCount}']),
                LocaleKeys.card_as_of.tr(args: [shortDate(friend.updatedAt)]),
              ].join(' · ')),
        onTap: card != null
            ? () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        FriendShelfScreen(friendId: friend.friendId),
                  ),
                )
            : null,
        trailing: PopupMenuButton<void>(
          itemBuilder: (_) => [
            PopupMenuItem<void>(
              onTap: () => _remove(context),
              child: Text(LocaleKeys.remove_friend.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
