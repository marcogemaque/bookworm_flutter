import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookworm/database_helper.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  for (final oldVersion in [1, 2, 3]) {
    test(
      'upgrades database v$oldVersion to v4 and preserves book data',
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

        await DatabaseHelper.upgradeDatabaseForTesting(db, oldVersion, 4);

        final columns = (await db.rawQuery('PRAGMA table_info(books)'))
            .map((column) => column['name'])
            .toSet();
        expect(columns, containsAll(['isAudiobook', 'coverImagePath']));

        final books = await db.query('books');
        expect(books, hasLength(1));
        expect(books.single['title'], 'Legacy book');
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

  test('fresh v4 database has the current schema', () async {
    final db = await openDatabase(
      inMemoryDatabasePath,
      version: 4,
      onCreate: (db, version) async {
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
            coverImagePath TEXT,
            addedOnDate INTEGER NOT NULL,
            isAudiobook INTEGER
          )
        ''');
        await _createVocabularyTable(db);
      },
    );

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
  });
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
