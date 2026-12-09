import 'package:sqflite/sqflite.dart';

/// Columns that only Openreads JA has. They are added when the database is
/// opened instead of with a new database version, so a later version of
/// Openreads can still use its own version numbers.
const jaBookColumns = {
  'title_reading': 'TEXT',
  'author_reading': 'TEXT',
  'label': 'TEXT',
  'publication_date': 'TEXT',
  'series_name': 'TEXT',
  'series_volume': 'REAL',
  'current_page': 'INTEGER',
  'pinned': 'INTEGER DEFAULT 0',
};

Future<void> addJaBookColumns(Database db) async {
  final columns = await db.rawQuery('PRAGMA table_info(booksTable)');
  final existing = columns.map((e) => e['name']).toSet();

  for (final column in jaBookColumns.entries) {
    if (existing.contains(column.key)) continue;
    await db.execute(
      'ALTER TABLE booksTable ADD COLUMN ${column.key} ${column.value}',
    );
  }
}
