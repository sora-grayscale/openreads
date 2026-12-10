import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openreads/core/helpers/shared_book_text.dart';
import 'package:openreads/resources/amazon_link_service.dart';
import 'package:openreads/ui/home_screen/widgets/shared_book_sheet.dart';

import 'harness.dart';

// a button that opens the sheet, as the home screen does
Widget _opener(
  SharedBook book,
  void Function(SharedBook book, bool wanted) onAdd, {
  AmazonLinkService? links,
}) =>
    Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (_) =>
                SharedBookSheet(book: book, onAdd: onAdd, links: links),
          ),
          child: const Text('open'),
        ),
      ),
    );

void main() {
  setUpAll(setUpUi);

  testWidgets('resolves a short link, then adds the book as wanted',
      (tester) async {
    final answer = Completer<http.Response>();
    SharedBook? added;
    bool? addedWanted;
    await pumpAt(
      tester,
      _opener(
        parseSharedText('これ読みたい https://amzn.asia/d/abc'),
        (book, wanted) {
          added = book;
          addedWanted = wanted;
        },
        links: AmazonLinkService(client: MockClient((_) => answer.future)),
      ),
      width: 412,
      scale: 1.0,
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('リンクを確認しています…'), findsOneWidget);
    // a title is known, so it can be added before the check ends
    expect(find.text('これ読みたい'), findsOneWidget);
    await tester.tap(find.text('ほしい本に追加'));
    await tester.pump();
    expect(added, isNull);

    answer.complete(http.Response('', 301, headers: {
      'location': 'https://www.amazon.co.jp/dp/4334768806',
    }));
    await tester.pumpAndSettle();
    expect(added?.isbn, '9784334768805');
    expect(addedWanted, isTrue);
    expect(find.byType(SharedBookSheet), findsNothing);
  });

  testWidgets('adds a title to the pile', (tester) async {
    bool? addedWanted;
    await pumpAt(
      tester,
      _opener(
        parseSharedText('舟を編む'),
        (book, wanted) => addedWanted = wanted,
      ),
      width: 412,
      scale: 1.0,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('舟を編む'), findsOneWidget);
    await tester.tap(find.text('積読に追加'));
    await tester.pumpAndSettle();
    expect(addedWanted, isFalse);
  });

  testWidgets('says so when the link finds nothing', (tester) async {
    await pumpAt(
      tester,
      _opener(
        parseSharedText('https://amzn.asia/d/abc'),
        (_, __) {},
        links: AmazonLinkService(
          client: MockClient((_) async => http.Response('', 404)),
        ),
      ),
      width: 412,
      scale: 1.0,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('共有された内容から本が見つかりませんでした。'), findsOneWidget);
    expect(find.text('ほしい本に追加'), findsNothing);
  });

  forEachSize('fits', (tester, width, scale) async {
    await pumpAt(
      tester,
      Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          child: SharedBookSheet(
            book: const SharedBook(
              isbn: '9784334768805',
              title: 'Re:ゼロから始める異世界生活 1 とても長い副題がつく場合もある本の題名',
            ),
            onAdd: (_, __) {},
          ),
        ),
      ),
      width: width,
      scale: scale,
    );
  });
}
