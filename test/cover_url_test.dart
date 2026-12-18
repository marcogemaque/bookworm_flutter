import 'package:bookworm/cover_cache.dart';
import 'package:bookworm/cover_url.dart';
import 'package:bookworm/data_model/book.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const cover = 'https://covers.openlibrary.org/b/id/11481354-M.jpg';

  test('accepts Open Library HTTPS covers and discards other sources', () {
    expect(trustedCoverUrl(cover), cover);
    for (final value in [
      null,
      42,
      '',
      'not a URL',
      'http://covers.openlibrary.org/cover.jpg',
      'https://covers.openlibrary.org.example.com/cover.jpg',
      'https://name@covers.openlibrary.org/cover.jpg',
      'https://covers.openlibrary.org:8443/cover.jpg',
      'https://archive.org/cover.jpg',
      'file:///cover.jpg',
    ]) {
      expect(trustedCoverUrl(value), isNull, reason: '$value');
    }
  });

  test('an old untrusted cover does not hide the book or its local cover', () {
    final book = Book.fromMap({
      'title': 'Dune',
      'addedOnDate': 0,
      'coverUrl': 'https://example.org/cover.jpg',
      'coverImagePath': 'book_covers/local.jpg',
    });
    expect(book.coverUrl, isNull);
    expect(book.coverImagePath, 'book_covers/local.jpg');
    expect(book.title, 'Dune');
  });

  test(
    'follows verified Internet Archive redirects for Open Library',
    () async {
      final urls = [
        cover,
        'https://archive.org/download/m_covers_0011/cover.jpg',
        'https://ia600505.us.archive.org/view_archive.php?file=cover.jpg',
      ];
      var calls = 0;
      final service = CoverFileService(
        MockClient((request) async {
          expect(request.followRedirects, isFalse);
          expect(request.url.toString(), urls[calls++]);
          if (calls == urls.length) return http.Response('image', 200);
          return http.Response('', 302, headers: {'location': urls[calls]});
        }),
      );
      expect((await service.get(cover)).statusCode, 200);
      expect(calls, 3);
    },
  );

  test('never sends a request to an untrusted redirect target', () async {
    var calls = 0;
    final service = CoverFileService(
      MockClient((request) async {
        calls++;
        return http.Response(
          '',
          302,
          headers: {'location': '//example.org/cover.jpg'},
        );
      }),
    );
    await expectLater(service.get(cover), throwsFormatException);
    expect(calls, 1);
  });
}
