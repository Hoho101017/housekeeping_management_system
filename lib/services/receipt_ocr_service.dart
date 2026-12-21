import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:housekeeping_management_system/services/receipt_extraction.dart';

/// Step 3 of FR-AI-01: on-device OCR with Google ML Kit.
class ReceiptOcrService {
  Future<String> readText(File image) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(image.path),
      );
      final text = result.text.trim();
      if (text.length < 8) throw const UnreadableReceiptException();
      return text;
    } on UnreadableReceiptException {
      rethrow;
    } catch (_) {
      throw const UnreadableReceiptException();
    } finally {
      await recognizer.close();
    }
  }
}
