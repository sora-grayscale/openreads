import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/generated/locale_keys.g.dart';

/// e.g. the authors read the most, with the number of books of each
class TopCounts extends StatelessWidget {
  const TopCounts({
    super.key,
    required this.title,
    required this.counts,
    this.onTap,
    this.ranked = true,
  });

  final String title;
  final List<MapEntry<String, int>> counts;
  final void Function(String name)? onTap;

  // numbered as 1. 2. 3.
  final bool ranked;

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            for (var i = 0; i < counts.length; i++)
              InkWell(
                onTap: onTap != null ? () => onTap!(counts[i].key) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      if (ranked)
                        SizedBox(
                          width: 28,
                          child: Text(
                            '${i + 1}.',
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          counts[i].key,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        LocaleKeys.series_books_count
                            .tr(args: ['${counts[i].value}']),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
