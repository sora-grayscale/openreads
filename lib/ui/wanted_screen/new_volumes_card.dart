import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/new_volumes.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/ja/new_volumes_checker.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/ui/search_ol_screen/search_ol_screen.dart';

/// Looks for the next volumes of the series that aren't complete
class NewVolumesCard extends StatelessWidget {
  const NewVolumesCard({super.key});

  NewVolumesChecker get _checker => NewVolumesChecker.instance;

  Future<void> _addToWanted(
    BuildContext context,
    MapEntry<SeriesToCheck, NDLSearchResult> entry,
  ) async {
    final isbn = entry.value.isbn!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchOLScreen(
          status: BookStatus.forLater,
          isbn: isbn,
          wanted: true,
        ),
      ),
    );

    // kept if the book wasn't added
    final key = normalizeISBN(isbn) ?? isbn;
    final library = await bookCubit.allBooks.first;
    if (library.any((e) => e.isbn != null && e.isbn == key)) {
      _checker.remove(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _checker,
      builder: (context, _) => _buildCard(context),
    );
  }

  Widget _buildCard(BuildContext context) {
    final checker = _checker;
    final textTheme = Theme.of(context).textTheme;

    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    checker.checking
                        ? LocaleKeys.checking_new_volumes.tr(
                            args: ['${checker.done}', '${checker.total}'],
                          )
                        : LocaleKeys.new_volumes_hint.tr(),
                    style: textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: checker.checking
                      ? null
                      : () => checker.check(bookCubit.allBooks.first),
                  child: Text(LocaleKeys.check_new_volumes.tr()),
                ),
              ],
            ),
            if (checker.checking) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: checker.total > 0 ? checker.done / checker.total : null,
              ),
            ],
            if (checker.failed) ...[
              const SizedBox(height: 8),
              Text(LocaleKeys.new_volumes_failed.tr()),
            ],
            if (checker.found.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                LocaleKeys.new_volumes_found.tr(),
                style: textTheme.titleSmall,
              ),
              for (final entry in checker.found)
                _buildFound(context, entry, checker.checking),
            ] else if (checker.checked && !checker.failed) ...[
              const SizedBox(height: 8),
              Text(LocaleKeys.no_new_volumes.tr()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFound(
    BuildContext context,
    MapEntry<SeriesToCheck, NDLSearchResult> entry,
    bool checking,
  ) {
    final result = entry.value;
    final title = [result.title, result.subtitle]
        .whereType<String>()
        .where((e) => e.isNotEmpty)
        .join(' ');

    return Row(
      children: [
        Expanded(
          child: Text(
            [title, result.publicationDate]
                .whereType<String>()
                .where((e) => e.isNotEmpty)
                .join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (result.isbn != null)
          TextButton(
            // adding looks the book up in NDL Search, which would run
            // alongside the check
            onPressed: checking ? null : () => _addToWanted(context, entry),
            child: Text(LocaleKeys.add_to_wanted.tr()),
          ),
      ],
    );
  }
}
