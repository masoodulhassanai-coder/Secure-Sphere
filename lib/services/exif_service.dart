import 'dart:io';
import 'dart:typed_data';
import 'package:exif/exif.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:gal/gal.dart';

class ExifService {
  Future<Map<String, String>> readMetadata(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final tags = await readExifFromBytes(bytes);
      final Map<String, String> result = {};
      tags.forEach((key, value) {
        final val = value.printable;
        if (val.isNotEmpty && val != 'undefined') result[key] = val;
      });
      return result;
    } catch (e) {
      print("EXIF read error: $e");
      return {};
    }
  }

  Future<String?> stripMetadata(File imageFile) async {
    File? cleanFile; // 👈 Keep track of the file to delete on error
    try {
      final bytes = await imageFile.readAsBytes();
      final decoded = img.decodeImage(Uint8List.fromList(bytes));
      if (decoded == null) return null;

      try {
        // ignore: invalid_use_of_protected_member
        decoded.exif = img.ExifData();
      } catch (e) {
        print("Note: could not directly clear exif, re-encode will handle it");
      }

      try { decoded.textData?.clear(); } catch (_) {}

      final outputDir = await getTemporaryDirectory();
      final fileName = 'clean_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final newPath = p.join(outputDir.path, fileName);

      final cleanBytes = img.encodeJpg(decoded, quality: 92);
      cleanFile = File(newPath);
      await cleanFile.writeAsBytes(cleanBytes);

      final verifyBytes = await cleanFile.readAsBytes();
      final remainingTags = await readExifFromBytes(verifyBytes);

      if (remainingTags.isNotEmpty) {
        print("⚠️ Warning: ${remainingTags.length} tags still present");
        final secondDecoded = img.decodeImage(Uint8List.fromList(verifyBytes));
        if (secondDecoded != null) {
          final secondBytes = img.encodeJpg(secondDecoded, quality: 92);
          await cleanFile.writeAsBytes(secondBytes);
        }
      }

      return newPath;
    } catch (e) {
      print("Strip metadata error: $e");
      // 👈 FIX: Delete the file if processing crashes
      if (cleanFile != null && cleanFile.existsSync()) {
        try { cleanFile.deleteSync(); } catch (_) {}
      }
      return null;
    }
  }

  Future<bool> saveToGallery(
      String filePath, {
        String album = 'SecureSphere EXIF Remover',
      }) async {
    try {
      await Gal.putImage(filePath, album: album);
      return true;
    } catch (e) {
      print("Save to gallery error: $e");
      return false;
    } finally {
      final file = File(filePath);
      if (file.existsSync()) {
        try { file.deleteSync(); } catch (_) {}
      }
    }
  }

  Future<void> clearTempFiles() async {
    try {
      final dir = await getTemporaryDirectory();
      final files = dir.listSync();
      for (final file in files) {
        if (file is File && p.basename(file.path).startsWith('clean_')) {
          await file.delete();
        }
      }
    } catch (e) {
      print("Cleanup error: $e");
    }
  }
}