import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/friends_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/friends_screen/friend_widgets.dart';

/// The books friends liked most that I don't have, all of them are on the
/// friends page
class FriendRecommendationsCard extends StatelessWidget {
  const FriendRecommendationsCard({super.key, required this.library});

  final List<Book> library;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FriendsCubit, FriendsState>(
      builder: (context, state) {
        final recommendations = recommendationsFor(
          state.friendCards,
          library,
          hidden: state.hidden,
        );
        if (recommendations.isEmpty) return const SizedBox.shrink();

        return Card.filled(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 0, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  LocaleKeys.friends_recommendations.tr(),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final recommendation in recommendations.take(_shown))
                  RecommendationTile(
                    recommendation: recommendation,
                    onHide: () =>
                        context.read<FriendsCubit>().hide(recommendation.keys),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
