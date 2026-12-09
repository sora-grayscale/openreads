import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/book.dart';

/// The page being read now, for a book that is being read
class ReadingProgressCard extends StatefulWidget {
  const ReadingProgressCard({
    super.key,
    required this.book,
    required this.onChanged,
  });

  final Book book;

  // when the slider is let go
  final void Function(int page) onChanged;

  @override
  State<ReadingProgressCard> createState() => _ReadingProgressCardState();
}

class _ReadingProgressCardState extends State<ReadingProgressCard> {
  late double _page = _savedPage;

  int get _pages => widget.book.pages!;

  double get _savedPage =>
      (widget.book.currentPage ?? 0).clamp(0, _pages).toDouble();

  @override
  void didUpdateWidget(covariant ReadingProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.currentPage != widget.book.currentPage ||
        oldWidget.book.pages != widget.book.pages) {
      _page = _savedPage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page.round();
    final percent = (_page / _pages * 100).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                LocaleKeys.reading_progress.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text(
                '${LocaleKeys.page_of.tr(args: ['$page', '$_pages'])}'
                ' ($percent%)',
              ),
            ],
          ),
          Slider(
            value: _page,
            max: _pages.toDouble(),
            divisions: _pages <= 2000 ? _pages : null,
            label: '$page',
            onChanged: (value) => setState(() => _page = value),
            onChangeEnd: (value) => widget.onChanged(value.round()),
          ),
        ],
      ),
    );
  }
}
