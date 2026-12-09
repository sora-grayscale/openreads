import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/reading_card.dart';
import 'package:openreads/ui/friends_screen/friend_actions.dart';

String cardBookTitle(CardBook book) => [book.title, book.subtitle]
    .whereType<String>()
    .where((e) => e.isNotEmpty)
    .join(' ');

/// A book of a friend as text, covers would tell cover services about it
class CardBookTile extends StatelessWidget {
  const CardBookTile({super.key, required this.book, this.trailing});

  final CardBook book;
  final Widget? trailing;

  String get _details {
    final pages = book.pages;
    final page = book.currentPage;
    return [
      book.author,
      if (book.rating != null) ratingText(book.rating!),
      if (book.favourite) '♥',
      if (book.status == BookStatus.inProgress && page != null && pages != null)
        '$page / $pages',
      if (book.status == BookStatus.read && book.finishDate != null)
        shortDate(book.finishDate!),
    ].where((e) => e.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      title: Text(
        cardBookTitle(book),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(_details, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
    );
  }
}

/// A book friends liked, to add to my wanted books
class RecommendationTile extends StatelessWidget {
  const RecommendationTile({
    super.key,
    required this.recommendation,
    required this.onHide,
  });

  final Recommendation recommendation;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final book = recommendation.book;
    final volume = book.book.seriesInfo.volume;
    final title = recommendation.isSeries && volume != null
        ? LocaleKeys.recommend_series_from.tr(args: [
            recommendation.title,
            volume == volume.roundToDouble() ? '${volume.toInt()}' : '$volume',
          ])
        : recommendation.title;

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 8),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          book.author,
          if (recommendation.rating > 0) ratingText(recommendation.rating),
          LocaleKeys.recommended_by.tr(args: [recommendation.from.join('・')]),
        ].where((e) => e.isNotEmpty).join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => addFriendBookToWanted(context, book),
            child: Text(LocaleKeys.add_to_wanted.tr()),
          ),
          IconButton(
            tooltip: LocaleKeys.not_interested.tr(),
            onPressed: onHide,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
