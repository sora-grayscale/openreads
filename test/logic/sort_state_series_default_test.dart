import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_state.dart';

void main() {
  Map<String, dynamic> saved(BookGrouping grouping, {bool? applied}) => {
        ...SortState(
          sortType: SortType.byTitle,
          isAsc: true,
          onlyFavourite: false,
          filterTagsAsAnd: false,
          grouping: grouping,
        ).toJson()!,
        if (applied != null) 'ja_series_by_default': applied,
      };

  test('a list saved before groups series once', () {
    final state =
        SortState.fromJsonWithSeriesByDefault(saved(BookGrouping.none));
    expect(state.grouping, BookGrouping.series);
    expect(state.toJsonWithSeriesByDefault()!['ja_series_by_default'], true);
  });

  test('keeps a choice made after the change, and grouping by author', () {
    expect(
      SortState.fromJsonWithSeriesByDefault(
        saved(BookGrouping.none, applied: true),
      ).grouping,
      BookGrouping.none,
    );
    expect(
      SortState.fromJsonWithSeriesByDefault(saved(BookGrouping.author))
          .grouping,
      BookGrouping.author,
    );
  });
}
