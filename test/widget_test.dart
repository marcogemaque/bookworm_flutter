import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookworm/database_helper.dart';
import 'package:bookworm/data_model/book.dart';
import 'package:bookworm/main.dart';
import 'package:bookworm/pages/wishlist.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    await DatabaseHelper.instance.getBooks();
  });

  testWidgets('Home screen shows the empty state and add button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Want to add some books?'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets(
    'wishlist validates titles and reloads a title without an author',
    (tester) async {
      final db = DatabaseHelper.instance;
      const page = MaterialApp(home: WishlistPage());
      await tester.pumpWidget(page);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add to wishlist'));
      await tester.pumpAndSettle();
      final title = find.byType(TextFormField).first;
      await tester.enterText(title, '   ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a book title'), findsOneWidget);
      expect(await db.getWishlistBooks(), isEmpty);
      await tester.enterText(title, '  Later  ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final wish = (await db.getWishlistBooks()).single;
      addTearDown(() => db.deleteBook(wish));
      expect(wish.title, 'Later');
      expect(wish.authors, isNull);
      expect(await db.getBooks(), isEmpty);
      expect((await db.getAllBooks()).single.toJson()['isWishlist'], isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(page);
      await tester.pumpAndSettle();
      expect(find.text('Later'), findsOneWidget);
    },
  );

  testWidgets('wishlist removal requires confirmation', (tester) async {
    final db = DatabaseHelper.instance;
    final wish = Book(
      title: 'Later',
      isWishlist: true,
      addedOnDate: DateTime(2025),
    );
    final id = await db.insertBook(wish);
    addTearDown(() => db.deleteBook(wish.copyWith(id: id)));
    await tester.pumpWidget(const MaterialApp(home: WishlistPage()));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Later'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await db.getWishlistBooks()).single.id, id);
    await tester.longPress(find.text('Later'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.byType(WishlistCard), findsNothing);
    expect(await db.getAllBooks(), isEmpty);
  });

  testWidgets(
    'failed cover lookup allows promotion; stale save cannot overwrite it',
    (tester) async {
      final db = DatabaseHelper.instance;
      final wish = Book(
        title: 'Offline book',
        isWishlist: true,
        addedOnDate: DateTime(2025),
      );
      final id = await db.insertBook(wish);
      final original = wish.copyWith(id: id);
      addTearDown(() => db.deleteBook(original));
      await tester.pumpWidget(const MaterialApp(home: WishlistPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add to My Books'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Revised title');
      // The Flutter test binding returns HTTP 400 for the Open Library request.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add to My Books'));
      await tester.pumpAndSettle();
      expect(await db.getWishlistBooks(), isEmpty);
      expect((await db.getBooks()).single.coverUrl, isNull);
      final stale = original.copyWith(isWishlist: false);
      expect(await db.updateBook(stale, fromWishlist: true), 0);
      expect(await db.deleteBook(original, fromWishlist: true), 0);
      final saved = (await db.getAllBooks()).single;
      expect(saved.id, id);
      expect(saved.title, 'Revised title');
    },
  );

  testWidgets('cancel keeps a wish; saving moves the same book to My Books', (
    tester,
  ) async {
    final db = DatabaseHelper.instance;
    final wish = Book(
      title: 'A Future Read',
      authors: ['A. Reader'],
      addedOnDate: DateTime(2025, 5, 1),
      isWishlist: true,
      coverUrl: 'https://covers.openlibrary.org/b/id/123-M.jpg',
    );
    final id = await db.insertBook(wish);
    addTearDown(() => db.deleteBook(wish.copyWith(id: id)));
    await tester.pumpWidget(const MaterialApp(home: WishlistPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to My Books'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, wish.title), findsOneWidget);
    expect(find.widgetWithText(TextField, 'A. Reader'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await db.getWishlistBooks()).single.id, id);
    await tester.tap(find.byTooltip('Add to My Books'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add to My Books'));
    await tester.pumpAndSettle();
    expect(find.byType(WishlistCard), findsNothing);
    expect(await db.getWishlistBooks(), isEmpty);
    final saved = (await db.getBooks()).single;
    expect(saved.id, id);
    expect(saved.addedOnDate, wish.addedOnDate);
    expect(saved.isRead, isFalse);
  });
}
