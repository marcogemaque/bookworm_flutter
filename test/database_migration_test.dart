import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookworm/database_helper.dart';
import 'package:bookworm/data_model/book.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  for (final oldVersion in [1, 2, 3, 4]) {
    test(
      'upgrades database v$oldVersion to v5 and preserves book data',
      () async {
        final db = await openDatabase(
          inMemoryDatabasePath,
          version: oldVersion,
          onCreate: (db, version) async {
            await _createLegacyBooksTable(db, oldVersion);
            if (oldVersion >= 3) await _createVocabularyTable(db);
            await _insertLegacyBook(db, oldVersion);
            if (oldVersion >= 3) {
              await db.insert('vocabulary', {
                'word': 'archive',
                'definition': 'A collection of records',
                'bookId': 1,
              });
            }
          },
        );

        await DatabaseHelper.upgradeDatabaseForTesting(db, oldVersion, 5);

        final columns = (await db.rawQuery('PRAGMA table_info(books)'))
            .map((column) => column['name'])
            .toSet();
        expect(columns, containsAll(['isAudiobook', 'coverImagePath']));

        final books = await db.query('books');
        expect(books, hasLength(1));
        expect(books.single['title'], 'Legacy book');
        expect(books.single['isRead'], 1);
        expect(books.single['isWishlist'], 0);
        expect(books.single['notes'], 'Keep this note');
        expect(books.single['isAudiobook'], isNull);
        expect(books.single['coverImagePath'], isNull);

        final vocabTables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='vocabulary'",
        );
        expect(vocabTables, hasLength(1));
        if (oldVersion >= 3) {
          expect(await db.query('vocabulary'), hasLength(1));
        }

        await db.close();
      },
    );
  }

  test(
    'fresh v5 database keeps wishlist books unread until promoted',
    () async {
      final db = await openDatabase(
        inMemoryDatabasePath,
        version: 5,
        onCreate: DatabaseHelper.createDatabaseForTesting,
      );
      final wish = Book(
        title: 'Later',
        isWishlist: true,
        addedOnDate: DateTime.now(),
      );
      final id = await db.insert('books', wish.toMap());
      final saved = Book.fromMap((await db.query('books')).single);
      expect(saved.isRead, isFalse);
      expect(saved.toJson()['isWishlist'], isTrue);
      await expectLater(
        db.update('books', {'isRead': 1}),
        throwsA(isA<DatabaseException>()),
      );
      await db.update(
        'books',
        saved.copyWith(isWishlist: false, isRead: true).toMap(),
      );
      final promoted = Book.fromMap((await db.query('books')).single);
      expect(promoted.id, id);
      expect(promoted.isRead, isTrue);
      expect(promoted.isWishlist, isFalse);

      expect(
        (await db.rawQuery('PRAGMA table_info(books)'))
            .map((column) => column['name']),
        containsAll(['coverImagePath', 'isAudiobook']),
      );
      expect(
        await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='vocabulary'",
        ),
        hasLength(1),
      );
      await db.close();
    },
  );
}

Future<void> _createLegacyBooksTable(Database db, int version) async {
  final audiobookColumn = version >= 2 ? ', isAudiobook INTEGER' : '';
  await db.execute('''
    CREATE TABLE books (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      authors TEXT,
      isRead INTEGER NOT NULL DEFAULT 0,
      genre TEXT,
      rating INTEGER,
      notes TEXT,
      dateStarted INTEGER,
      dateFinished INTEGER,
      coverUrl TEXT,
      addedOnDate INTEGER NOT NULL
      $audiobookColumn
      ${version >= 4 ? ', coverImagePath TEXT' : ''}
    )
  ''');
}

Future<void> _createVocabularyTable(Database db) async {
  await db.execute('''
    CREATE TABLE vocabulary (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word TEXT NOT NULL,
      definition TEXT,
      bookId INTEGER
    )
  ''');
}

Future<void> _insertLegacyBook(Database db, int version) async {
  await db.insert('books', {
    'title': 'Legacy book',
    'authors': '["A. Reader"]',
    'isRead': 1,
    'genre': '["History"]',
    'notes': 'Keep this note',
    'addedOnDate': 1700000000000,
    if (version >= 2) 'isAudiobook': null,
  });
}
