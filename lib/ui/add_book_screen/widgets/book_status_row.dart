import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';

/// The statuses of a book, with ほしい (wanted, not owned yet) as one of
/// them: a book for later with the ほしい tag
class BookStatusRow extends StatelessWidget {
  const BookStatusRow({
    super.key,
    required this.animDuration,
    required this.defaultHeight,
  });

  final Duration animDuration;
  final double defaultHeight;

  static const _gap = 6.0;

  // the narrowest a button may get and still be easy to tap
  static const _minWidth = 48.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditBookCubit, Book>(
      builder: (context, state) {
        final wanted =
            state.status == BookStatus.forLater && hasTag(state, wantTag);
        final cubit = context.read<EditBookCubit>();

        final choices = [
          _Choice(
            icon: Icons.done,
            text: LocaleKeys.book_status_finished.tr(),
            selected: state.status == BookStatus.read,
            onPressed: () => cubit.setStatus(BookStatus.read),
          ),
          _Choice(
            icon: Icons.autorenew,
            text: LocaleKeys.book_status_in_progress.tr(),
            selected: state.status == BookStatus.inProgress,
            onPressed: () => cubit.setStatus(BookStatus.inProgress),
          ),
          _Choice(
            icon: Icons.timelapse,
            text: LocaleKeys.book_status_for_later.tr(),
            selected: state.status == BookStatus.forLater && !wanted,
            onPressed: () => cubit.setStatus(BookStatus.forLater),
          ),
          _Choice(
            icon: Icons.bookmark_border_rounded,
            text: LocaleKeys.book_status_wanted.tr(),
            selected: wanted,
            onPressed: cubit.setWanted,
          ),
          _Choice(
            icon: Icons.not_interested,
            text: LocaleKeys.book_status_unfinished.tr(),
            selected: state.status == BookStatus.unfinished,
            onPressed: () => cubit.setStatus(BookStatus.unfinished),
          ),
        ];
        final anySelected = choices.any((choice) => choice.selected);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: LayoutBuilder(builder: (context, constraints) {
            final available =
                constraints.maxWidth - _gap * (choices.length - 1);
            // the chosen one twice as wide, unless the others would get
            // too narrow to tap
            final unit = available / (choices.length + 1);
            final grows = anySelected && unit >= _minWidth;
            final equal = available / choices.length;

            return Row(
              children: [
                for (var i = 0; i < choices.length; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  AnimatedStatusButton(
                    duration: animDuration,
                    height: defaultHeight,
                    width:
                        grows ? (choices[i].selected ? 2 * unit : unit) : equal,
                    icon: choices[i].icon,
                    text: choices[i].text,
                    isSelected: choices[i].selected,
                    onPressed: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      choices[i].onPressed();
                    },
                  ),
                ],
              ],
            );
          }),
        );
      },
    );
  }
}

class _Choice {
  const _Choice({
    required this.icon,
    required this.text,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final bool selected;
  final VoidCallback onPressed;
}
