import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/core/constants/ai_config.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_repository.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/add_expense_page.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';
import 'package:housekeeping_management_system/features/receipt_scanning/presentation/receipt_camera_view.dart';
import 'package:housekeeping_management_system/features/receipt_scanning/providers/receipt_scan_providers.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';
import 'package:housekeeping_management_system/services/receipt_ocr_service.dart';

// Minimal valid 1x1 PNG so Image.file() has a real image to decode.
const _testPngBytes = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

class FakeCameraPlatform extends CameraPlatform
    with MockPlatformInterfaceMixin {
  FakeCameraPlatform(this.fakeImagePath);

  final String fakeImagePath;

  // Keep broadcast controllers open so no listener gets a premature "done" event.
  final _initializedController =
      StreamController<CameraInitializedEvent>.broadcast();
  final _closingController = StreamController<CameraClosingEvent>.broadcast();
  final _errorController = StreamController<CameraErrorEvent>.broadcast();
  final _orientationController =
      StreamController<DeviceOrientationChangedEvent>.broadcast();

  static const int _cameraId = 1;
  int takePictureCallCount = 0;
  int disposeCallCount = 0;

  @override
  Future<List<CameraDescription>> availableCameras() async {
    return const [
      CameraDescription(
        name: 'back_camera',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
    ];
  }

  @override
  Future<int> createCamera(
    CameraDescription cameraDescription,
    ResolutionPreset? resolutionPreset, {
    bool enableAudio = false,
  }) async {
    return _cameraId;
  }

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    Future.microtask(() {
      if (!_initializedController.isClosed) {
        _initializedController.add(
          CameraInitializedEvent(
            cameraId,
            1280,
            720,
            ExposureMode.auto,
            true,
            FocusMode.auto,
            true,
          ),
        );
      }
    });
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) {
    return _initializedController.stream.where((e) => e.cameraId == cameraId);
  }

  @override
  Stream<CameraClosingEvent> onCameraClosing(int cameraId) {
    return _closingController.stream;
  }

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) {
    return _errorController.stream;
  }

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() {
    return _orientationController.stream;
  }

  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {}

  @override
  Widget buildPreview(int cameraId) {
    return const ColoredBox(
      key: Key('fake_camera_preview'),
      color: Colors.black,
    );
  }

  @override
  Future<XFile> takePicture(int cameraId) async {
    takePictureCallCount++;
    return XFile(fakeImagePath);
  }

  @override
  Future<void> dispose(int cameraId) async {
    disposeCallCount++;
  }
}

// Host widget simulating the handoff from ReceiptCameraView to an image preview.
class _CapturePreviewHost extends StatefulWidget {
  const _CapturePreviewHost({required this.onFileCaptured});

  final ValueChanged<File> onFileCaptured;

  @override
  State<_CapturePreviewHost> createState() => _CapturePreviewHostState();
}

class _CapturePreviewHostState extends State<_CapturePreviewHost> {
  File? _captured;

  @override
  Widget build(BuildContext context) {
    if (_captured != null) {
      return Scaffold(
        body: Center(
          child: Image.file(_captured!, key: const Key('captured_preview')),
        ),
      );
    }

    return Scaffold(
      body: ReceiptCameraView(
        onCaptured: (file) {
          widget.onFileCaptured(file);
          setState(() => _captured = file);
        },
      ),
    );
  }
}

class _FakeExpenseRepository extends ExpenseRepository {
  _FakeExpenseRepository()
    : super(
        SupabaseClient(
          'https://example.supabase.co',
          'test-anon-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  int addCallCount = 0;
  ExpenseType? lastType;
  double? lastAmount;
  DateTime? lastDate;
  EntryMethod? lastMethod;
  String? lastReceiptNumber;
  File? lastReceipt;

  @override
  Future<void> add({
    required ExpenseType type,
    required double amount,
    required DateTime date,
    required EntryMethod method,
    String? receiptNumber,
    String? description,
    File? receipt,
  }) async {
    addCallCount++;
    lastType = type;
    lastAmount = amount;
    lastDate = date;
    lastMethod = method;
    lastReceiptNumber = receiptNumber;
    lastReceipt = receipt;
  }
}

class _FakeOcrService implements ReceiptOcrService {
  _FakeOcrService(this.text);

  final String text;
  int callCount = 0;

  @override
  Future<String> readText(File image) async {
    callCount++;
    return text;
  }
}

class _FakeAiService implements ReceiptAiService {
  _FakeAiService({this.result, this.error});

  final ReceiptExtraction? result;
  final Object? error;
  int callCount = 0;

  @override
  Future<ReceiptExtraction> extract(String ocrText) async {
    callCount++;
    if (error != null) throw error!;
    return result!;
  }
}

Widget _buildScanPage({
  required File receiptFile,
  required _FakeExpenseRepository repo,
  required _FakeOcrService ocr,
  required _FakeAiService ai,
}) {
  return ProviderScope(
    overrides: [
      expenseRepositoryProvider.overrideWithValue(repo),
      receiptOcrServiceProvider.overrideWithValue(ocr),
      receiptAiServiceProvider.overrideWithValue(ai),
    ],
    child: MaterialApp(
      home: AddExpensePage(
        method: EntryMethod.aiScan,
        initialReceipt: receiptFile,
      ),
    ),
  );
}

void main() {
  late CameraPlatform originalCameraPlatform;
  late Directory tempDir;
  late File fakeReceiptFile;

  setUp(() {
    originalCameraPlatform = CameraPlatform.instance;
    tempDir = Directory.systemTemp.createTempSync('hkms_camera_test_');
    fakeReceiptFile = File('${tempDir.path}/mock_receipt.png')
      ..writeAsBytesSync(_testPngBytes);
  });

  tearDown(() {
    CameraPlatform.instance = originalCameraPlatform;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  // ---------------------------------------------------------------------------
  // TC-AI-01 (FR-AI-01): Retained previous TC-23 camera receipt capture
  // ---------------------------------------------------------------------------
  testWidgets(
    'TC-AI-01 (prev. TC-23): Tapping Capture triggers camera workflow and displays preview',
    (WidgetTester tester) async {
      final fakeCamera = FakeCameraPlatform(fakeReceiptFile.path);
      CameraPlatform.instance = fakeCamera;

      File? capturedFile;

      await tester.pumpWidget(
        MaterialApp(
          home: _CapturePreviewHost(
            onFileCaptured: (file) => capturedFile = file,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fake_camera_preview')), findsOneWidget);
      final shutterButton = find.byIcon(Icons.photo_camera);
      expect(shutterButton, findsOneWidget);

      await tester.tap(shutterButton);
      await tester.pumpAndSettle();

      expect(fakeCamera.takePictureCallCount, 1);
      expect(capturedFile, isNotNull);
      expect(capturedFile!.path, fakeReceiptFile.path);

      final previewFinder = find.byKey(const Key('captured_preview'));
      expect(previewFinder, findsOneWidget);

      final imageWidget = tester.widget<Image>(previewFinder);
      expect(imageWidget.image, isA<FileImage>());
      expect((imageWidget.image as FileImage).file.path, fakeReceiptFile.path);

      debugPrint(
        'Actual Result: Capture triggered takePicture() and displayed preview',
      );
      debugPrint('takePicture calls: ${fakeCamera.takePictureCallCount}');
      debugPrint('Captured path: ${capturedFile!.path}');
      debugPrint('TC-AI-01 (prev. TC-23): PASSED');
    },
  );

  // ---------------------------------------------------------------------------
  // TC-AI-06 (FR-AI-01, NFR-AI-03, NFR-AI-04): Retry banner & consent dialog
  // ---------------------------------------------------------------------------
  testWidgets(
    'TC-AI-06 (FR-AI-01, NFR-AI-03, NFR-AI-04): Shows unavailable Retry banner and gates submission behind consent dialog',
    (WidgetTester tester) async {
      // 1) UI displays unavailable banner with Retry and saves nothing.
      SharedPreferences.setMockInitialValues({'receipt_ai_consent': true});
      final failRepo = _FakeExpenseRepository();
      final failOcr = _FakeOcrService('PETRONAS TOTAL RM 99.00');
      final failAi = _FakeAiService(
        error: const ReceiptAiUnavailableException('HTTP 429 rate limit'),
      );

      await tester.pumpWidget(
        _buildScanPage(
          receiptFile: fakeReceiptFile,
          repo: failRepo,
          ocr: failOcr,
          ai: failAi,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'The AI service is unavailable right now. '
          'You can retry, or enter the expense manually.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(failRepo.addCallCount, 0);

      // 2) Consent dialog flow (active only when Edge Function mode is on).
      if (AiConfig.useSupabaseEdgeFunction) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('receipt_ai_consent');

        final repo = _FakeExpenseRepository();
        final ocr = _FakeOcrService('PETRONAS TOTAL RM 50.00');
        final ai = _FakeAiService(
          result: ReceiptExtraction(
            type: ExpenseType.petrol,
            amount: 50.00,
            date: DateTime(2026, 12, 20),
            source: 'ai',
          ),
        );

        // Cancel blocks OCR/AI and does not persist preference.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _buildScanPage(
            receiptFile: fakeReceiptFile,
            repo: repo,
            ocr: ocr,
            ai: ai,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Send receipt text to AI?'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(ocr.callCount, 0);
        expect(ai.callCount, 0);
        expect(prefs.getBool('receipt_ai_consent'), isNull);

        // Continue runs OCR/AI once without persisting preference.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _buildScanPage(
            receiptFile: fakeReceiptFile,
            repo: repo,
            ocr: ocr,
            ai: ai,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Send receipt text to AI?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
        await tester.pumpAndSettle();
        expect(ocr.callCount, 1);
        expect(ai.callCount, 1);
        expect(prefs.getBool('receipt_ai_consent'), isNull);

        // Don't ask again + Cancel persists false and suppresses repeat dialog.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _buildScanPage(
            receiptFile: fakeReceiptFile,
            repo: repo,
            ocr: ocr,
            ai: ai,
          ),
        );
        await tester.pumpAndSettle();

        final checkbox = find.widgetWithText(
          CheckboxListTile,
          "Don't ask again",
        );
        await tester.tap(checkbox);
        await tester.pump();
        expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);

        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(prefs.getBool('receipt_ai_consent'), isFalse);
        expect(ocr.callCount, 1);
        expect(ai.callCount, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _buildScanPage(
            receiptFile: fakeReceiptFile,
            repo: repo,
            ocr: ocr,
            ai: ai,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Send receipt text to AI?'), findsNothing);
        expect(ocr.callCount, 1);
        expect(ai.callCount, 1);

        debugPrint('TC-AI-06 (Retry banner + Consent gate): PASSED');
      } else {
        debugPrint(
          'INFO: Consent dialog check skipped (AiConfig.useSupabaseEdgeFunction is false).',
        );
        debugPrint('TC-AI-06 (Retry banner): PASSED');
      }
    },
  );

  // ---------------------------------------------------------------------------
  // TC-AI-07 (FR-AI-01, NFR-AI-05): Admin review, edit & confirmation
  // ---------------------------------------------------------------------------
  testWidgets(
    'TC-AI-07 (FR-AI-01, NFR-AI-05): Auto-fills details, prevents auto-save, and saves edited values after confirmation',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'receipt_ai_consent': true});
      final repo = _FakeExpenseRepository();
      final ocr = _FakeOcrService(
        'PETRONAS\nDate: 20/12/2026\nInvoice No: INV-9001\nTOTAL RM 120.50',
      );
      final ai = _FakeAiService(
        result: ReceiptExtraction(
          type: ExpenseType.petrol,
          amount: 120.50,
          date: DateTime(2026, 12, 20),
          receiptNumber: 'INV-9001',
          source: 'ai',
        ),
      );
      // Expand the test viewport so Date, Amount, and Receipt No. are all built.
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        _buildScanPage(
          receiptFile: fakeReceiptFile,
          repo: repo,
          ocr: ocr,
          ai: ai,
        ),
      );
      await tester.pumpAndSettle();

      expect(ocr.callCount, 1);
      expect(ai.callCount, 1);
      expect(repo.addCallCount, 0);
      expect(
        find.textContaining('Please check the details below before saving.'),
        findsOneWidget,
      );
      final petrolChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Petrol'),
      );
      expect(petrolChip.selected, isTrue);
      expect(find.text('20 December 2026'), findsOneWidget);
      expect(find.text('120.50'), findsOneWidget);
      expect(find.text('INV-9001'), findsOneWidget);

      // Admin edits amount and receipt number before saving.
      await tester.enterText(find.byType(TextFormField).first, '135.75');
      await tester.enterText(find.byType(TextFormField).at(1), 'INV-9002');
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('SAVE EXPENSE'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('SAVE EXPENSE'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm expense'), findsOneWidget);
      expect(find.text('Type: Petrol'), findsOneWidget);
      expect(find.text('Date: 20 Dec 2026'), findsOneWidget);
      expect(find.text('Amount: RM 135.75'), findsOneWidget);
      expect(find.text('Receipt image: attached'), findsOneWidget);

      // Edit closes dialog without saving.
      await tester.tap(find.widgetWithText(TextButton, 'Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm expense'), findsNothing);
      expect(repo.addCallCount, 0);

      // Save commits edited values once.
      await tester.tap(find.text('SAVE EXPENSE'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(repo.addCallCount, 1);
      expect(repo.lastType, ExpenseType.petrol);
      expect(repo.lastAmount, 135.75);
      expect(repo.lastDate, DateTime(2026, 12, 20));
      expect(repo.lastMethod, EntryMethod.aiScan);
      expect(repo.lastReceiptNumber, 'INV-9002');
      expect(repo.lastReceipt?.path, fakeReceiptFile.path);
      expect(find.text('Expense saved successfully.'), findsOneWidget);

      debugPrint('TC-AI-07 (FR-AI-01, NFR-AI-05): PASSED');
    },
  );
}
