import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/reading_card.dart';

Book _mine(
  String title, {
  String author = '吾峠呼世晴',
  String? isbn,
  BookStatus status = BookStatus.read,
  String? tags,
  bool deleted = false,
  List<Reading> readings = const [],
}) =>
    Book(
      title: title,
      author: author,
      isbn: isbn,
      status: status,
      tags: tags,
      deleted: deleted,
      readings: readings,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

CardBook _theirs(
  String title, {
  String author = '吾峠呼世晴',
  String? isbn,
  BookStatus status = BookStatus.read,
  int? rating,
  bool favourite = false,
  bool wanted = false,
  DateTime? start,
  DateTime? finish,
}) =>
    CardBook(
      title: title,
      author: author,
      isbn: isbn,
      status: status,
      rating: rating,
      favourite: favourite,
      wanted: wanted,
      startDate: start,
      finishDate: finish,
    );

FriendCard _friend(String name, List<CardBook> books, {DateTime? updated}) =>
    FriendCard(
      friendId: name,
      card: ReadingCard(
        fromId: '0123456789abcdef0123456789abcdef',
        fromName: name,
        updatedAt: updated ?? DateTime(2026, 12, 9),
        books: books,
      ),
    );

void main() {
  group('buildCard', () {
    test('shares read books and books being read by default', () {
      final books = [
        _mine('読了'),
        _mine('読書中', status: BookStatus.inProgress),
        _mine('積読', status: BookStatus.forLater),
        _mine('ほしい', status: BookStatus.forLater, tags: 'ほしい'),
        _mine('中断', status: BookStatus.unfinished),
        _mine('非公開', tags: '非公開'),
        _mine('削除', deleted: true),
      ];
      List<String> titles(ShareScope scope) => buildCard(
            books,
            scope: scope,
            id: 'id',
            name: 'me',
            now: DateTime(2026),
          ).books.map((e) => e.title).toList();

      expect(titles(const ShareScope()), ['読了', '読書中']);
      expect(
        titles(const ShareScope(toRead: true, unfinished: true, wanted: true)),
        ['読了', '読書中', '積読', 'ほしい', '中断'],
      );
      expect(titles(const ShareScope(wanted: true)), ['読了', '読書中', 'ほしい']);
    });
  });

  group('matchKeys', () {
    test('the same book with another ISBN matches by title and author', () {
      final mine = matchKeys(_mine('コンビニ人間', author: '村田沙耶香', isbn: '1'));
      final theirs =
          matchKeys(_theirs('コンビニ人間', author: '村田 沙耶香 著', isbn: '2').book);
      expect(mine.intersection(theirs), isNotEmpty);
    });

    test('ISBN-10 and ISBN-13 match', () {
      final mine = matchKeys(_mine('a', author: '', isbn: '4088807235'));
      final theirs =
          matchKeys(_theirs('b', author: '', isbn: '978-4-08-880723-2').book);
      expect(mine.intersection(theirs), isNotEmpty);
    });

    test('other volumes of a series don\'t match', () {
      final mine = matchKeys(_mine('鬼滅の刃 1'));
      final theirs = matchKeys(_theirs('鬼滅の刃 2').book);
      expect(mine.intersection(theirs), isEmpty);
    });
  });

  group('recommendationsFor', () {
    test('books rated 4 or more or favourites I don\'t have', () {
      final friend = _friend('A', [
        _theirs('良い本', author: 'x', rating: 40),
        _theirs('好きな本', author: 'y', favourite: true),
        _theirs('普通の本', author: 'z', rating: 30),
        _theirs('持っている本', author: 'w', rating: 50),
        _theirs('ほしい本', author: 'v', rating: 50, wanted: true),
        _theirs('積読', author: 'u', status: BookStatus.forLater, rating: 50),
      ]);
      final found = recommendationsFor(
        [friend],
        [_mine('持っている本', author: 'w', status: BookStatus.forLater)],
      );
      expect(found.map((e) => e.title), ['良い本', '好きな本']);
    });

    test('a series is one recommendation from the first volume', () {
      final friend = _friend('A', [
        _theirs('鬼滅の刃 3', rating: 50),
        _theirs('鬼滅の刃 2', rating: 40),
        _theirs('鬼滅の刃 1'),
      ]);
      final found = recommendationsFor([friend], []);
      expect(found, hasLength(1));
      expect(found.single.isSeries, isTrue);
      expect(found.single.book.title, '鬼滅の刃 1');
      expect(found.single.rating, 50);
    });

    test('the first volume any friend has', () {
      final a = _friend('A', [_theirs('鬼滅の刃 5', rating: 50)]);
      final b = _friend('B', [
        _theirs('鬼滅の刃 2', rating: 40),
        _theirs('鬼滅の刃 1'),
      ]);
      final found = recommendationsFor([a, b], []);
      expect(found.single.book.title, '鬼滅の刃 1');
      expect(found.single.from, ['A', 'B']);
    });

    test('the same ISBN with another title is one recommendation', () {
      final a = _friend('A', [
        _theirs('コンビニ人間', author: '村田沙耶香', isbn: '9784167911300', rating: 50),
      ]);
      final b = _friend('B', [
        _theirs('コンビニ人間（文春文庫）',
            author: '村田沙耶香', isbn: '9784167911300', rating: 40),
      ]);
      final found = recommendationsFor([a, b], []);
      expect(found, hasLength(1));
      expect(found.single.from, ['A', 'B']);
      expect(recommendationsFor([b], [], hidden: found.single.keys), isEmpty);
    });

    test('not a series I have a volume of', () {
      final friend = _friend('A', [_theirs('鬼滅の刃 5', rating: 50)]);
      expect(recommendationsFor([friend], [_mine('鬼滅の刃 1')]), isEmpty);
    });

    test('books liked by more friends first, and hidden ones are left out', () {
      final a = _friend('A', [
        _theirs('一人', author: 'x', rating: 50),
        _theirs('二人', author: 'y', rating: 40),
      ]);
      final b = _friend('B', [_theirs('二人', author: 'y', rating: 40)]);

      final found = recommendationsFor([a, b], []);
      expect(found.map((e) => e.title), ['二人', '一人']);
      expect(found.first.from, ['A', 'B']);

      final hidden = recommendationsFor([a, b], [], hidden: found.first.keys);
      expect(hidden.map((e) => e.title), ['一人']);
    });
  });

  group('friendEvents', () {
    test('books finished or started in the last 30 days, latest first', () {
      final friend = _friend('A', [
        _theirs('読了', finish: DateTime(2026, 12, 1)),
        _theirs('古い', finish: DateTime(2026, 10, 1)),
        _theirs('読書中',
            status: BookStatus.inProgress, start: DateTime(2026, 12, 5)),
        _theirs('積読',
            status: BookStatus.forLater, start: DateTime(2026, 12, 6)),
      ]);
      final events = friendEvents([friend], DateTime(2026, 12, 9, 12));
      expect(events.map((e) => e.book.title), ['読書中', '読了']);
      expect(events.first.kind, FriendEventKind.started);
      expect(events.last.kind, FriendEventKind.finished);
    });
  });

  test('friends with the same book, the ones reading first', () {
    final a = _friend('A', [_theirs('鬼滅の刃 1', finish: DateTime(2026))]);
    final b = _friend('B', [
      _theirs('鬼滅の刃 2'),
      _theirs('鬼滅の刃 1', status: BookStatus.inProgress),
    ]);
    final c = _friend('C', [_theirs('鬼滅の刃 2')]);
    final found = friendsWithBook(_mine('鬼滅の刃 1'), [a, b, c]);
    expect(found.map((e) => e.name), ['B', 'A']);
  });

  test('a friend with two editions shows the one read', () {
    final a = _friend('A', [
      _theirs('コンビニ人間',
          author: '村田沙耶香',
          isbn: '1',
          wanted: true,
          status: BookStatus.forLater),
      _theirs('コンビニ人間', author: '村田沙耶香', isbn: '2'),
    ]);
    final found =
        friendsWithBook(_mine('コンビニ人間', author: '村田沙耶香', isbn: '3'), [a]);
    expect(found.single.book.status, BookStatus.read);
  });

  test('books finished in the month of the card', () {
    final friend = _friend(
        'A',
        [
          _theirs('a', finish: DateTime(2026, 11, 30)),
          _theirs('b', finish: DateTime(2026, 11, 2)),
          _theirs('c', finish: DateTime(2026, 10, 30)),
        ],
        updated: DateTime(2026, 11, 30, 12));
    expect(finishedInCardMonth(friend.card), 2);
  });

  test('finished count counts every reading of books not deleted', () {
    expect(
      finishedCount([
        _mine('a', readings: [
          Reading(finishDate: DateTime(2026)),
          Reading(finishDate: DateTime(2026, 2)),
        ]),
        _mine('b', readings: [Reading(startDate: DateTime(2026))]),
        _mine('c',
            deleted: true, readings: [Reading(finishDate: DateTime(2026))]),
      ]),
      2,
    );
  });
}
