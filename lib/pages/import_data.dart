import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../cover_url.dart';
import '../database_helper.dart';
import 'navigation_bar.dart';

class ImportDataScreen extends StatefulWidget {
  const ImportDataScreen({super.key});

  @override
  State<ImportDataScreen> createState() => _ImportDataScreenState();
}

class _ImportDataScreenState extends State<ImportDataScreen> {
  static const _maxImportBytes = 10000000; // 10 MB
  bool _isImporting = false;

  Future<void> _chooseFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result.isEmpty || !mounted) return;
      setState(() => _isImporting = true);

      final file = result.single;
      const tooLarge = FormatException(
        'The JSON file must be 10 MB or smaller.',
      );
      if ((file.lengthSync() ?? 0) > _maxImportBytes) throw tooLarge;

      // The picker may omit the size, so enforce the limit while reading too.
      final bytes = BytesBuilder();
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > _maxImportBytes) throw tooLarge;
        bytes.add(chunk);
      }
      final decoded = jsonDecode(utf8.decode(bytes.takeBytes()));
      if (decoded is! Map<String, dynamic> ||
          decoded['app_name'] != 'bookworm' ||
          decoded['books'] is! List ||
          decoded['vocabulary'] is! List) {
        throw const FormatException('This is not a valid Bookworm export.');
      }

      final books = (decoded['books'] as List)
          .map((item) => _parseBook(Map<String, dynamic>.from(item as Map)))
          .toList();
      final vocabulary = (decoded['vocabulary'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      final db = await DatabaseHelper.instance.database;
      var bookCount = 0;
      var vocabularyCount = 0;
      await db.transaction((txn) async {
        final idMap = <int, int>{};
        for (var i = 0; i < books.length; i++) {
          final oldId = books[i]['id'] as int?;
          final newId = await txn.insert('books', books[i]..remove('id'));
          if (oldId != null) idMap[oldId] = newId;
          bookCount++;
        }
        for (final entry in vocabulary) {
          final oldBookId = entry['bookId'] as int?;
          await txn.insert('vocabulary', {
            'word': entry['word'],
            'definition': entry['definition'],
            'bookId': oldBookId == null ? null : idMap[oldBookId],
          });
          vocabularyCount++;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $bookCount books and $vocabularyCount vocabulary entries.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? 'Unable to import file: ${error.message}'
                  : 'Unable to import file: $error',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Map<String, dynamic> _parseBook(Map<String, dynamic> source) {
    final title = source['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('A book is missing its title.');
    }
    DateTime? date(dynamic value) =>
        value == null ? null : DateTime.parse(value as String);
    return {
      'id': source['id'] as int?,
      'title': title,
      'authors': jsonEncode(source['authors']),
      'isRead': source['isRead'] == true ? 1 : 0,
      'isWishlist': source['isWishlist'] == true ? 1 : 0,
      'genre': jsonEncode(source['genre'] ?? const []),
      'notes': source['notes'],
      'rating': source['rating'],
      'dateStarted': date(source['dateStarted'])?.millisecondsSinceEpoch,
      'dateFinished': date(source['dateFinished'])?.millisecondsSinceEpoch,
      'coverUrl': trustedCoverUrl(source['coverUrl']),
      'coverImagePath': null,
      'addedOnDate': DateTime.parse(source['addedOnDate'] as String)
          .millisecondsSinceEpoch,
      'isAudiobook': source['isAudiobook'] == null
          ? null
          : (source['isAudiobook'] == true ? 1 : 0),
    };
  }

  @override
  Widget build(BuildContext context) => AppScaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          InkWell(
            onTap: _isImporting ? null : _chooseFile,
            borderRadius: BorderRadius.circular(50),
            child: CircleAvatar(
              radius: 50,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: _isImporting
                  ? const CircularProgressIndicator()
                  : const Icon(
                      Icons.upload_file,
                      size: 50,
                      color: Colors.orange,
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Bookworm',
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text('Import JSON', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          Text(
            'Choose a Bookworm JSON export (up to 10 MB) to add its books and vocabulary to your library. Existing data will not be replaced.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(fontSize: 16, height: 1.5),
          ),
        ],
      ),
    ),
  );
}
