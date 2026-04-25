import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// ImageService menyimpan gambar secara lokal di app documents directory.
/// Tidak menggunakan Firebase Storage (berbayar).
/// Image path yang disimpan di Firestore adalah path lokal di device.
class ImageService {
  /// Copy image dari temp (image_picker) ke permanent app directory.
  /// Return: absolute path ke file yang disimpan.
  Future<String> saveImageLocally(File imageFile) async {
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${appDir.path}/post_images');

    // Create directory if not exists
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${imageFile.path.split('/').last}';
    final savedFile = await imageFile.copy('${imagesDir.path}/$fileName');

    return savedFile.path;
  }

  /// Delete local image file
  Future<void> deleteImage(String imagePath) async {
    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore if file doesn't exist or can't be deleted
    }
  }
}
