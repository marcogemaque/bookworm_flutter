import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:image_cropper/image_cropper.dart';

/// Stores user-provided cover images outside SQLite and returns their local path.
class CoverImageStorage {
  CoverImageStorage._();

  /// Opens the crop UI and saves a 2:3 JPEG; returns null if the user cancels.
  static Future<String?> saveImageFile(String sourcePath) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: sourcePath,
      aspectRatio: const CropAspectRatio(ratioX: 2, ratioY: 3),
      compressFormat: ImageCompressFormat.jpg,
      // Book covers are displayed relatively small; cap the stored resolution
      // as well as JPEG quality so high-resolution camera photos stay compact.
      maxWidth: 800,
      maxHeight: 1200,
      compressQuality: 75,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop book cover',
          lockAspectRatio: true,
        ),
        IOSUiSettings(title: 'Crop book cover', aspectRatioLockEnabled: true),
      ],
    );
    if (cropped == null) return null;

    final source = File(cropped.path);
    final directory = await _coverDirectory();
    final destination = path.join(
      directory.path,
      'cover_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    return (await source.copy(destination)).path;
  }

  /// Deletes a stored cover only when it is inside this app's cover folder.
  static Future<void> deleteImageFile(String imagePath) async {
    final directory = await _coverDirectory();
    final file = File(imagePath);
    if (path.normalize(file.parent.path) != path.normalize(directory.path)) {
      return;
    }
    if (await file.exists()) await file.delete();
  }

  static Future<Directory> _coverDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(path.join(documents.path, 'book_covers'));
    if (!await directory.exists()) await directory.create(recursive: true);
    return directory;
  }
}
