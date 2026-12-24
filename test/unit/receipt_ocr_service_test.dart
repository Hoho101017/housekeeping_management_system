import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:housekeeping_management_system/services/receipt_extraction.dart';
import 'package:housekeeping_management_system/services/receipt_ocr_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('google_mlkit_text_recognizer');
  final service = ReceiptOcrService();
  final dummyImage = File('mock_receipt.png');

  late List<MethodCall> calls;

  void setOcrHandler({Object? Function()? onStart}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          if (call.method == 'vision#startTextRecognizer') {
            return onStart?.call();
          }
          return null;
        });
  }

  setUp(() {
    calls = [];
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'returns trimmed text and closes recognizer on readable OCR output',
    () async {
      setOcrHandler(
        onStart: () => <String, dynamic>{
          'text': '  PETRONAS TOTAL RM 120.50  ',
          'blocks': <dynamic>[],
        },
      );

      final text = await service.readText(dummyImage);

      expect(text, 'PETRONAS TOTAL RM 120.50');
      expect(calls.map((c) => c.method), [
        'vision#startTextRecognizer',
        'vision#closeTextRecognizer',
      ]);
      final args = calls.first.arguments as Map<dynamic, dynamic>;
      final imageData = args['imageData'] as Map<dynamic, dynamic>;
      expect(args['script'], TextRecognitionScript.latin.index);
      expect(imageData['path'], dummyImage.path);
    },
  );

  test(
    'throws UnreadableReceiptException when trimmed text is under 8 chars',
    () async {
      // Raw length is 8, trimmed length is 4 ('RM 5').
      setOcrHandler(
        onStart: () => <String, dynamic>{
          'text': '  RM 5  ',
          'blocks': <dynamic>[],
        },
      );

      await expectLater(
        service.readText(dummyImage),
        throwsA(isA<UnreadableReceiptException>()),
      );
      expect(calls.map((c) => c.method), [
        'vision#startTextRecognizer',
        'vision#closeTextRecognizer',
      ]);
    },
  );

  test(
    'wraps platform errors in UnreadableReceiptException and closes recognizer',
    () async {
      setOcrHandler(
        onStart: () => throw PlatformException(
          code: 'OCR_ERROR',
          message: 'Failed to process image',
        ),
      );

      await expectLater(
        service.readText(dummyImage),
        throwsA(isA<UnreadableReceiptException>()),
      );
      expect(calls.map((c) => c.method), [
        'vision#startTextRecognizer',
        'vision#closeTextRecognizer',
      ]);
    },
  );
}
