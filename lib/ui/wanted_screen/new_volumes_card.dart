import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/new_volumes.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';
import 'package:openreads/ui/search_ol_screen/search_ol_screen.dart';

/// Looks for the next volumes of the series that aren't complete
class NewVolumesCard extends StatefulWidget {
  const NewVolumesCard({super.key});

  @override
  State<NewVolumesCard> createState() => _NewVolumesCardState();
}

class _NewVolumesCardState extends State<NewVolumesCard>
    with AutomaticKeepAliveClientMixin {
  // the check goes on while the list is scrolled
  @override
  bool get wantKeepAlive => true;

  // NDL Search can take long for each series
  static const _maxSeries = 30;

  bool _checking = false;
  bool _checked = false;
  bool _failed = false;
  int _done = 0;
  int _total = 0;
  final _found = <MapEntry<SeriesToCheck, NDLSearchResult>>[];

  Future<void> _check() async {
    final series =
        seriesToCheck(await bookCubit.allBooks.first).take(_maxSeries).toList();
    if (!mounted) return;

    setState(() {
      _checking = true;
      _checked = false;
      _failed = false;
      _done = 0;
      _total = series.length;
      _found.clear();
    });

    final service = NDLSearchService();
    for (final item in series) {
      // one request at a time, NDL Search limits simultaneous requests
      final results = await service.searchSince(
        title: item.title,
        creator: item.author,
        from: item.from,
      );
      if (!mounted) return;

      if (results == null) {
        setState(() => _failed = true);
        break;
      }

      final next = findNextVolume(item, results);
      setState(() {
        _done++;
        if (next != null) _found.add(MapEntry(item, next));
      });
    }

    if (mounted) {
      setState(() {
        _checking = false;
        _checked = true;
      });
    }
  }

  void _addToWanted(MapEntry<SeriesToCheck, NDLSearchResult> entry) {
    setState(() => _found.remove(entry));

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchOLScreen(
          status: BookStatus.forLater,
          isbn: entry.value.isbn,
          wanted: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
                    _checking
                        ? LocaleKeys.checking_new_volumes
                            .tr(args: ['$_done', '$_total'])
                        : LocaleKeys.new_volumes_hint.tr(),
                    style: textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _checking ? null : _check,
                  child: Text(LocaleKeys.check_new_volumes.tr()),
                ),
              ],
            ),
            if (_checking) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _total > 0 ? _done / _total : null,
              ),
            ],
            if (_failed) ...[
              const SizedBox(height: 8),
              Text(LocaleKeys.new_volumes_failed.tr()),
            ],
            if (_found.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                LocaleKeys.new_volumes_found.tr(),
                style: textTheme.titleSmall,
              ),
              for (final entry in _found) _buildFound(entry),
            ] else if (_checked && !_failed) ...[
              const SizedBox(height: 8),
              Text(LocaleKeys.no_new_volumes.tr()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFound(MapEntry<SeriesToCheck, NDLSearchResult> entry) {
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
            onPressed: () => _addToWanted(entry),
            child: Text(LocaleKeys.add_to_wanted.tr()),
          ),
      ],
    );
  }
}
