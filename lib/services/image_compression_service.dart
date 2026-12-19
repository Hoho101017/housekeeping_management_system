
import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

// Handles receipt image compression before uploading to Supabase.
class ImageCompressionService {

  // Compress the original receipt image into JPEG format.
  static Future<File> compressReceipt(File original) async {

    // Get the temporary directory on the device.
    final directory = await getTemporaryDirectory();

    // Generate a unique filename for the compressed image.
    final targetPath =
        '${directory.path}/receipt_${DateTime.now().millisecondsSinceEpoch}.jpg';

    // Resize and compress the image.
    final result = await FlutterImageCompress.compressAndGetFile(
      original.absolute.path,
      targetPath,

      // Limit the image dimensions to reduce file size.
      minWidth: 1600,
      minHeight: 1600,

      // JPEG compression quality (0-100).
      quality: 80,

      // Convert the image to JPEG.
      format: CompressFormat.jpeg,
    );

    // Return the compressed image.
    // If compression fails, keep the original image.
    return result == null ? original : File(result.path);
  }
}
