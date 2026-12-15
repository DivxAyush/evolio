import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../constants/app_constants.dart';
import '../errors/app_exception.dart';

class ImageUtils {
  ImageUtils._();

  static const Set<String> _supportedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };

  static Future<File> validateAndCompressImage(File sourceFile) async {
    if (!await sourceFile.exists()) {
      throw const AppException(message: 'Selected image file does not exist.');
    }

    final ext = p.extension(sourceFile.path).toLowerCase();
    if (!_supportedExtensions.contains(ext)) {
      throw const ValidationAppException(
        message: 'Only JPEG, PNG, and WebP images are supported.',
      );
    }

    final tempDir = await getTemporaryDirectory();
    final targetPath = p.join(
      tempDir.path,
      'evolio_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    final compressed = await FlutterImageCompress.compressAndGetFile(
      sourceFile.absolute.path,
      targetPath,
      minWidth: AppConstants.maxImageDimension,
      minHeight: AppConstants.maxImageDimension,
      quality: 84,
      format: CompressFormat.jpeg,
    );

    if (compressed == null) {
      throw const AppException(
        message: 'Could not process the selected image. Please try another file.',
      );
    }

    final resultFile = File(compressed.path);
    final size = await resultFile.length();
    if (size <= 0) {
      throw const AppException(message: 'Processed image file is empty.');
    }
    if (size > AppConstants.maxImageSizeBytes) {
      throw const ValidationAppException(
        message: 'Image exceeds the 5 MB size limit even after compression.',
      );
    }

    return resultFile;
  }
}
