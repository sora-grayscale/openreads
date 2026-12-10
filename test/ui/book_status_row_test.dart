import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';

import 'harness.dart';

Widget _row(EditBookCubit cubit) => BlocProvider.value(
      value: cubit,
      child: const Center(
        child: BookStatusRow(
          animDuration: Duration.zero,
          defaultHeight: Constants.formHeight,
        ),
      ),
    );

EditBookCubit _cubit(BookStatus status, {bool wanted = false}) {
  final book = Book.empty();
  book.status = status;
  if (wanted) book.tags = wantTag;
  return EditBookCubit()..setBook(book);
}

void main() {
  setUpAll(setUpUi);

  for (final status in BookStatus.values) {
    forEachSize('the statuses with $status chosen',
        (tester, width, scale) async {
      await pumpAt(tester, _row(_cubit(status)), width: width, scale: scale);
      expect(find.byType(AnimatedStatusButton), findsNWidgets(5));
    });
  }

  forEachSize('the statuses with ほしい chosen', (tester, width, scale) async {
    await pumpAt(
      tester,
      _row(_cubit(BookStatus.forLater, wanted: true)),
      width: width,
      scale: scale,
    );
  });

  for (final theme in themes.entries) {
    testWidgets('readable and tappable in the ${theme.key} theme',
        (tester) async {
      await pumpAt(tester, _row(_cubit(BookStatus.read)),
          width: 320, scale: 1.0, theme: theme.value);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }

  testWidgets('ほしい and 積読 are told apart by the tag', (tester) async {
    final cubit = _cubit(BookStatus.read);
    cubit.state.currentPage = 12;
    await pumpAt(tester, _row(cubit), width: 412, scale: 1.0);

    await tester.tap(find.text('ほしい'));
    await tester.pump();
    expect(cubit.state.status, BookStatus.forLater);
    expect(hasTag(cubit.state, wantTag), isTrue);
    expect(cubit.state.currentPage, isNull);

    // bought: 積読 from ほしい drops the tag
    await tester.tap(find.text('積読'));
    await tester.pump();
    expect(cubit.state.status, BookStatus.forLater);
    expect(hasTag(cubit.state, wantTag), isFalse);

    await tester.tap(find.text('ほしい'));
    await tester.pump();
    await tester.tap(find.text('読書中'));
    await tester.pump();
    expect(cubit.state.status, BookStatus.inProgress);
    expect(hasTag(cubit.state, wantTag), isFalse);
  });

  testWidgets('other tags stay when ほしい is chosen or left', (tester) async {
    final cubit = _cubit(BookStatus.forLater);
    cubit.state.tags = joinTags(['マンガ']);
    await pumpAt(tester, _row(cubit), width: 412, scale: 1.0);

    await tester.tap(find.text('ほしい'));
    await tester.pump();
    expect(tagsOf(cubit.state), containsAll(['マンガ', wantTag]));
    await tester.tap(find.text('読了'));
    await tester.pump();
    expect(tagsOf(cubit.state), ['マンガ']);
  });
}
