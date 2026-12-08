import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/reading_stats.dart';
import 'package:openreads/logic/cubit/display_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/books_screen/widgets/widgets.dart';

/// The books finished in a month, e.g. from the chart of the statistics
class FinishedBooksScreen extends StatelessWidget {
  const FinishedBooksScreen({
    super.key,
    required this.title,
    required this.month,
    this.year,
  });

  final String title;
  final int month;

  // any year if null
  final int? year;

  List<Book> _finishedBooks(List<Book> books) {
    final finished = books.where((e) => e.status == BookStatus.read).toList();
    final result = booksFinishedIn(finished, year: year, month: month);

    // in the order they were finished
    DateTime lastFinished(Book book) => book.readings
        .map((e) => e.finishDate)
        .whereType<DateTime>()
        .where((e) => e.month == month && (year == null || e.year == year))
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return result..sort((a, b) => lastFinished(a).compareTo(lastFinished(b)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 18)),
      ),
      body: StreamBuilder<List<Book>>(
        stream: bookCubit.allBooks,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final books = _finishedBooks(snapshot.data!);

          return BlocBuilder<DisplayCubit, DisplayState>(
            builder: (context, displayState) {
              if (displayState.type == DisplayType.grid ||
                  displayState.type == DisplayType.detailedGrid) {
                return BooksGrid(
                  books: books,
                  listNumber: 8,
                  allBooksCount: books.length,
                  gridType: displayState.type,
                  gridSize: displayState.gridSize,
                  titleOverCover: displayState.showTitleOverCover,
                  enableSelection: false,
                );
              }

              return BooksList(
                books: books,
                listNumber: 8,
                enableSelection: false,
              );
            },
          );
        },
      ),
    );
  }
}
