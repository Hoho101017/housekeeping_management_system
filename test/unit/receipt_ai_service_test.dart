import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/core/constants/ai_config.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/services/local_receipt_parser.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';
import 'package:housekeeping_management_system/services/supabase_receipt_ai_service.dart';

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;
  final List<http.BaseRequest> capturedRequests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    capturedRequests.add(request);
    return _handler(request);
  }
}

http.StreamedResponse _jsonResponse(
    Object body, {
      int statusCode = 200,
      Map<String, String> headers = const {},
    }) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    statusCode,
    headers: {'content-type': 'application/json', ...headers},
  );
}

// Do NOT call client.dispose() in tearDown to avoid hangs under flutter_test.
SupabaseClient _createMockSupabase({required http.Client httpClient}) {
  return SupabaseClient(
    'https://example.supabase.co',
    'test-anon-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: httpClient,
  );
}

void main() {
  // ---------------------------------------------------------------------------
  // TC-AI-02 (NFR-AI-01, NFR-AI-04): Static security check
  // ---------------------------------------------------------------------------
  test(
    'TC-AI-02 (NFR-AI-01, NFR-AI-04): No Groq API key, direct Groq URL, or .env asset in client',
        () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue, reason: 'Run from project root.');

      final keyPattern = RegExp(r'gsk_[A-Za-z0-9]{10,}');
      final hardcodedEnvPattern = RegExp(
        r'''GROQ_API_KEY\s*[:=]\s*['"][^'"]{8,}['"]''',
      );
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();

        if (keyPattern.hasMatch(content)) {
          violations.add('${entity.path}: possible Groq API key (gsk_...)');
        }
        if (hardcodedEnvPattern.hasMatch(content)) {
          violations.add('${entity.path}: hardcoded GROQ_API_KEY assignment');
        }
        if (content.contains('api.groq.com')) {
          violations.add('${entity.path}: direct call to api.groq.com');
        }
      }

      final pubspec = File('pubspec.yaml');
      if (pubspec.existsSync()) {
        for (final line in pubspec.readAsLinesSync()) {
          final trimmed = line.trim();
          if (trimmed.startsWith('- ') && trimmed.contains('.env')) {
            violations.add('pubspec.yaml bundles .env asset: $trimmed');
          }
        }
      }

      final edgeFn = File('supabase/functions/scan-receipt/index.ts');
      if (edgeFn.existsSync()) {
        final fnCode = edgeFn.readAsStringSync();
        if (keyPattern.hasMatch(fnCode)) {
          violations.add('${edgeFn.path}: hardcoded Groq API key found');
        }
        expect(
          fnCode.contains('Deno.env.get('),
          isTrue,
          reason: 'Edge Function should read secrets via Deno.env.get(...).',
        );
        debugPrint('Edge Function inspected: Deno.env.get() confirmed.');
      } else {
        debugPrint(
          'INFO: ${edgeFn.path} not found locally; verify secret with `npx supabase secrets list`.',
        );
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
      debugPrint('TC-AI-02 (NFR-AI-01, NFR-AI-04): PASSED');
    },
  );

  // ---------------------------------------------------------------------------
  // TC-AI-03 (FR-AI-01, NFR-AI-02): 20-second timeout boundary
  // ---------------------------------------------------------------------------
  test(
    'TC-AI-03 (FR-AI-01, NFR-AI-02): Throws ReceiptAiUnavailableException after 20s timeout',
        () {
      fakeAsync((async) {
        final hangingCompleter = Completer<http.StreamedResponse>();
        final fakeHttp = _FakeHttpClient((_) => hangingCompleter.future);
        final service = SupabaseReceiptAiService(
          _createMockSupabase(httpClient: fakeHttp),
        );

        Object? caughtError;
        service.extract('PETRONAS\nTOTAL RM 50.00').then<void>(
              (_) {},
          onError: (Object e) {
            caughtError = e;
          },
        );

        async.elapse(const Duration(seconds: 19));
        expect(caughtError, isNull);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();

        if (!hangingCompleter.isCompleted) {
          hangingCompleter.complete(_jsonResponse({}));
        }

        expect(caughtError, isA<ReceiptAiUnavailableException>());
        expect(caughtError.toString(), contains('TimeoutException'));
      });

      debugPrint('TC-AI-03 (FR-AI-01, NFR-AI-02 20s timeout): PASSED');
    },
  );

  // ---------------------------------------------------------------------------
  // TC-AI-04 (FR-AI-01, NFR-AI-03, NFR-AI-04): Offline, 429, parse & payload
  // ---------------------------------------------------------------------------
  test(
    'TC-AI-04 (FR-AI-01, NFR-AI-03, NFR-AI-04): Handles offline/429 errors, parses 200 JSON fast, and sends text only',
        () async {
      // 1) Offline SocketException.
      final offlineService = SupabaseReceiptAiService(
        _createMockSupabase(
          httpClient: _FakeHttpClient(
                (_) async => throw const SocketException('No internet connection'),
          ),
        ),
      );
      await expectLater(
        offlineService.extract('PETRONAS TOTAL RM 60.00'),
        throwsA(isA<ReceiptAiUnavailableException>()),
      );

      // 2) HTTP 429 free-tier rate limit.
      final rateLimitedService = SupabaseReceiptAiService(
        _createMockSupabase(
          httpClient: _FakeHttpClient(
                (_) async => _jsonResponse(
              {'error': 'Rate limit exceeded'},
              statusCode: 429,
              headers: {
                'x-ratelimit-remaining-requests': '0',
                'retry-after': '2',
              },
            ),
          ),
        ),
      );
      await expectLater(
        rateLimitedService.extract('PETRONAS TOTAL RM 60.00'),
        throwsA(
          isA<ReceiptAiUnavailableException>().having(
                (e) => e.toString(),
            'message',
            contains('429'),
          ),
        ),
      );

      // 3) Valid 200 JSON parses quickly + sends ONLY {"text": ocrText}.
      const sampleOcr = 'PETRONAS\nDate: 20/12/2026\nTOTAL RM 85.50';
      final okClient = _FakeHttpClient(
            (_) async => _jsonResponse({
          'expense_type': 'petrol',
          'amount': 85.5,
          'date': '2026-12-20',
          'receipt_num': 'INV-1001',
        }),
      );
      final okService = SupabaseReceiptAiService(
        _createMockSupabase(httpClient: okClient),
      );

      final sw = Stopwatch()..start();
      final parsed = await okService.extract(sampleOcr);
      sw.stop();

      expect(parsed.source, 'ai');
      // Adjust 'petrol' above if ExpenseType.fromDb expects a different DB string.
      expect(parsed.type, ExpenseType.petrol);
      expect(parsed.amount, 85.50);
      expect(parsed.date, DateTime(2026, 12, 20));
      expect(parsed.receiptNumber, 'INV-1001');
      expect(sw.elapsedMilliseconds, lessThan(2000));

      expect(okClient.capturedRequests, hasLength(1));
      final req = okClient.capturedRequests.single;
      expect(req.method, 'POST');
      expect(
        req.url.path,
        endsWith('/functions/v1/${AiConfig.edgeFunctionName}'),
      );

      final rawBody = req is http.Request
          ? req.body
          : utf8.decode(await req.finalize().toBytes());
      final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
      expect(decoded.keys.toList(), ['text']);
      expect(decoded['text'], sampleOcr);
      expect(rawBody, isNot(contains('data:image/')));

      debugPrint(
        'TC-AI-04 (Offline, 429, ${sw.elapsedMilliseconds}ms parse, text-only payload): PASSED',
      );
    },
  );

  // ---------------------------------------------------------------------------
  // TC-AI-05 (FR-AI-01, NFR-AI-05): LocalReceiptParser sample accuracy
  // ---------------------------------------------------------------------------
  test(
    'TC-AI-05 (FR-AI-01, NFR-AI-05): LocalReceiptParser extracts core fields across 3 sample receipts',
        () async {
      final parser = LocalReceiptParser();
      final samples = <({
      String name,
      String ocr,
      ExpenseType type,
      double amount,
      DateTime date,
      String receiptNo,
      })>[
        (
        name: 'Petrol',
        ocr:
        'PETRONAS STATION\nDate: 20/12/2026\nInvoice No: INV-1001\nRON95 Fuel\nTOTAL RM 85.50',
        type: ExpenseType.petrol,
        amount: 85.50,
        date: DateTime(2026, 12, 20),
        receiptNo: 'INV-1001',
        ),
        (
        name: 'Utilities',
        ocr:
        'SARAWAK ENERGY BERHAD\nBill No: SEB-2026-88\nDate: 2026-12-15\nElectricity bill\nAmount Due 240.00',
        type: ExpenseType.utilities,
        amount: 240.00,
        date: DateTime(2026, 12, 15),
        receiptNo: 'SEB-2026-88',
        ),
        (
        name: 'Transportation',
        ocr:
        'PLUS TOLL PLAZA\nReceipt No: TNG-5512\nDate: 14 Dec 2026\nToll charge\nTotal 18.40',
        type: ExpenseType.transportation,
        amount: 18.40,
        date: DateTime(2026, 12, 14),
        receiptNo: 'TNG-5512',
        ),
      ];

      var correctFields = 0;
      for (final s in samples) {
        final r = await parser.extract(s.ocr);
        if (r.type == s.type) correctFields++;
        if (r.amount == s.amount) correctFields++;
        if (r.date == s.date) correctFields++;
        if (r.receiptNumber == s.receiptNo) correctFields++;

        expect(r.type, s.type, reason: '${s.name} type mismatch');
        expect(r.amount, s.amount, reason: '${s.name} amount mismatch');
        expect(r.date, s.date, reason: '${s.name} date mismatch');
        expect(r.receiptNumber, s.receiptNo, reason: '${s.name} receiptNo');
      }

      final pct = (correctFields / (samples.length * 4) * 100)
          .toStringAsFixed(1);
      debugPrint('TC-AI-05 Local parser accuracy: $correctFields/12 ($pct%)');
      debugPrint('TC-AI-05 (FR-AI-01, NFR-AI-05): PASSED');
    },
  );
}