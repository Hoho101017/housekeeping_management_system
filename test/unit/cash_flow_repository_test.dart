import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow_columns.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow_repository.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_columns.dart';

typedef _Handler = http.Response Function(
  http.BaseRequest request,
  String body,
);

class _RecordedRequest {
  const _RecordedRequest({
    required this.method,
    required this.uri,
    required this.body,
  });

  final String method;
  final Uri uri;
  final String body;
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._handler);

  final _Handler _handler;
  final List<_RecordedRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    final body = utf8.decode(bytes);
    requests.add(
      _RecordedRequest(method: request.method, uri: request.url, body: body),
    );
    final response = _handler(request, body);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
      reasonPhrase: response.reasonPhrase,
    );
  }
}

String? _headerIgnoreCase(Map<String, String> headers, String name) {
  final target = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == target) return entry.value;
  }
  return null;
}

int _parseOffset(http.BaseRequest request) {
  final qp = request.url.queryParameters['offset'];
  if (qp != null) return int.tryParse(qp) ?? 0;
  final rangeHeader = _headerIgnoreCase(request.headers, 'range');
  if (rangeHeader != null && rangeHeader.contains('-')) {
    return int.tryParse(rangeHeader.split('-').first) ?? 0;
  }
  return 0;
}

http.Response _jsonResponse(
  Object? body, {
  int statusCode = 200,
  String contentType = 'application/json; charset=utf-8',
}) {
  final encoded = body == null ? 'null' : jsonEncode(body);
  return http.Response.bytes(
    utf8.encode(encoded),
    statusCode,
    headers: {'content-type': contentType},
  );
}

http.Response _maybeSingleResponse(
  http.BaseRequest request,
  Map<String, dynamic>? row,
) {
  final wantsObject =
      _headerIgnoreCase(
        request.headers,
        'accept',
      )?.contains('application/vnd.pgrst.object+json') ??
      false;
  if (!wantsObject) {
    return _jsonResponse(row == null ? [] : [row]);
  }
  if (row == null) {
    return _jsonResponse({
      'code': 'PGRST116',
      'details': 'The result contains 0 rows',
      'hint': null,
      'message': 'JSON object requested, multiple (or no) rows returned',
    }, statusCode: 406);
  }
  return _jsonResponse(
    row,
    contentType: 'application/vnd.pgrst.object+json; charset=utf-8',
  );
}

SupabaseClient _buildClient(_FakeHttpClient fakeHttp) {
  return SupabaseClient(
    'https://example.supabase.co',
    'test-anon-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: fakeHttp,
  );
}

void main() {
  group('CashFlowRepository - missing maid advances', () {
    test('returns empty list immediately when no maids exist', () async {
      final fakeHttp = _FakeHttpClient((request, _) {
        expect(request.url.pathSegments.last, 'Worker');
        return _jsonResponse([]);
      });
      final client = _buildClient(fakeHttp);
      addTearDown(client.dispose);

      final warnings = await CashFlowRepository(client)
          .getMissingMaidAdvanceWarnings(2026, 5);

      expect(warnings, isEmpty);
      expect(fakeHttp.requests.length, 1);
    });

    test('flags null-advance and worked-without-salary maids across booking batches', () async {
      var assignmentCalls = 0;
      final fakeHttp = _FakeHttpClient((request, _) {
        final table = request.url.pathSegments.last;
        if (table == 'Worker') {
          return _jsonResponse([
            {'Worker_ID': 1, 'Worker_Name': 'Aina'},
            {'Worker_ID': 2, 'Worker_Name': null},
            {'Worker_ID': 3, 'Worker_Name': 'Nina'},
          ]);
        }
        if (table == CashFlowColumns.salaryTable) {
          return _jsonResponse([
            {
              CashFlowColumns.salaryId: 's-1',
              CashFlowColumns.salaryWorker: 1,
              'Advance_Expenses': null,
            },
            {
              CashFlowColumns.salaryId: 's-3',
              CashFlowColumns.salaryWorker: 3,
              'Advance_Expenses': 50,
            },
          ]);
        }
        if (table == CashFlowColumns.bookingTable) {
          return _jsonResponse([
            for (var i = 1; i <= 151; i++) {CashFlowColumns.bookingId: i},
          ]);
        }
        if (table == 'Assignment') {
          assignmentCalls++;
          return _jsonResponse([
            {'Worker_ID': assignmentCalls == 1 ? 3 : 2},
          ]);
        }
        return _jsonResponse([]);
      });
      final client = _buildClient(fakeHttp);
      addTearDown(client.dispose);

      final warnings = await CashFlowRepository(client)
          .getMissingMaidAdvanceWarnings(2026, 5);

      expect(assignmentCalls, 2);
      expect(warnings, ['Aina (2026-05)', 'Maid (2026-05)']);
    });

    test(
      'skips Assignment query when there are no completed bookings',
      () async {
        var queriedAssignment = false;
        final fakeHttp = _FakeHttpClient((request, _) {
          final table = request.url.pathSegments.last;
          if (table == 'Worker') {
            return _jsonResponse([
              {'Worker_ID': 1, 'Worker_Name': 'Aina'},
            ]);
          }
          if (table == CashFlowColumns.salaryTable) {
            return _jsonResponse([
              {
                CashFlowColumns.salaryId: 's-1',
                CashFlowColumns.salaryWorker: 1,
                'Advance_Expenses': 20,
              },
            ]);
          }
          if (table == CashFlowColumns.bookingTable) {
            return _jsonResponse([]);
          }
          if (table == 'Assignment') {
            queriedAssignment = true;
          }
          return _jsonResponse([]);
        });
        final client = _buildClient(fakeHttp);
        addTearDown(client.dispose);

        final warnings = await CashFlowRepository(client)
            .getMissingMaidAdvanceWarnings(2026, 5);

        expect(warnings, isEmpty);
        expect(queriedAssignment, isFalse);
      },
    );

    test(
      'throws StateError when duplicate salary rows exist for a maid',
      () async {
        final fakeHttp = _FakeHttpClient((request, _) {
          final table = request.url.pathSegments.last;
          if (table == 'Worker') {
            return _jsonResponse([
              {'Worker_ID': 7, 'Worker_Name': 'Lina'},
            ]);
          }
          if (table == CashFlowColumns.salaryTable) {
            return _jsonResponse([
              {
                CashFlowColumns.salaryId: 's-7a',
                CashFlowColumns.salaryWorker: 7,
                'Advance_Expenses': 10,
              },
              {
                CashFlowColumns.salaryId: 's-7b',
                CashFlowColumns.salaryWorker: 7,
                'Advance_Expenses': 20,
              },
            ]);
          }
          return _jsonResponse([]);
        });
        final client = _buildClient(fakeHttp);
        addTearDown(client.dispose);

        await expectLater(
          CashFlowRepository(client).getMissingMaidAdvanceWarnings(2026, 5),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('Multiple monthly salary rows exist for worker 7'),
            ),
          ),
        );
      },
    );
  });

  group('CashFlowRepository - generateMonthlySalaries', () {
    test('inserts missing rows, updates null advances, invokes RPC, and restores nulls', () async {
      final fakeHttp = _FakeHttpClient((request, _) {
        if (request.url.path.endsWith('/rpc/generate_monthly_salaries')) {
          return _jsonResponse(null);
        }
        final table = request.url.pathSegments.last;
        if (table == 'Worker') {
          return _jsonResponse([
            {'Worker_ID': 1, 'Worker_Name': 'Aina'},
            {'Worker_ID': 2, 'Worker_Name': null},
          ]);
        }
        if (table == CashFlowColumns.bookingTable) {
          return _jsonResponse([
            {CashFlowColumns.bookingId: 101},
          ]);
        }
        if (table == 'Assignment') {
          return _jsonResponse([
            {'Worker_ID': 2},
          ]);
        }
        if (table == CashFlowColumns.salaryTable) {
          if (request.method == 'POST') return http.Response('', 201);
          if (request.method == 'PATCH') return http.Response('', 204);
          final workerEq =
              request.url.queryParameters[CashFlowColumns.salaryWorker];
          if (workerEq == 'eq.1') {
            return _maybeSingleResponse(request, {
              CashFlowColumns.salaryId: 's-10',
            });
          }
          if (workerEq == 'eq.2') {
            return _maybeSingleResponse(request, null);
          }
          return _jsonResponse([
            {
              CashFlowColumns.salaryId: 's-10',
              CashFlowColumns.salaryWorker: 1,
              'Advance_Expenses': null,
            },
          ]);
        }
        return _jsonResponse([]);
      });
      final client = _buildClient(fakeHttp);
      addTearDown(client.dispose);

      final warnings = await CashFlowRepository(client)
          .generateMonthlySalaries(2026, 5);

      expect(warnings, ['Aina (2026-05)', 'Maid (2026-05)']);

      final insertReq = fakeHttp.requests.singleWhere(
        (r) =>
            r.method == 'POST' &&
            r.uri.pathSegments.last == CashFlowColumns.salaryTable,
      );
      final inserted = jsonDecode(insertReq.body) as Map<String, dynamic>;
      expect(inserted[CashFlowColumns.salaryId], 'worker-2-2026-05');
      expect(inserted[CashFlowColumns.salaryWorker], 2);
      expect(inserted[CashFlowColumns.salaryMonth], '5');
      expect(inserted[CashFlowColumns.salaryYear], 2026);
      expect(inserted['Hostel_Fee'], 80);
      expect(inserted['Advance_Expenses'], 0);
      expect(inserted['Hourly_Rate'], 8.75);

      final rpcReq = fakeHttp.requests.singleWhere(
        (r) => r.uri.path.endsWith('/rpc/generate_monthly_salaries'),
      );
      expect(jsonDecode(rpcReq.body), {'p_year': 2026, 'p_month': 5});

      final patches = fakeHttp.requests
          .where((r) => r.method == 'PATCH')
          .toList();
      expect(patches.length, 3);
      expect(jsonDecode(patches.first.body), {'Advance_Expenses': 0});
      expect(
        patches.first.uri.queryParameters[CashFlowColumns.salaryId],
        'eq.s-10',
      );

      final restores = patches.sublist(1);
      for (final req in restores) {
        expect(jsonDecode(req.body), {'Advance_Expenses': null});
        expect(req.uri.queryParameters['Advance_Expenses'], 'eq.0');
      }
      expect(
        restores
            .map((r) => r.uri.queryParameters[CashFlowColumns.salaryId])
            .toSet(),
        {'eq.s-10', 'eq.worker-2-2026-05'},
      );
    });

    test('still restores Advance_Expenses to null if RPC throws', () async {
      final fakeHttp = _FakeHttpClient((request, _) {
        if (request.url.path.endsWith('/rpc/generate_monthly_salaries')) {
          return _jsonResponse({
            'code': 'XX000',
            'message': 'RPC failed',
            'details': null,
            'hint': null,
          }, statusCode: 500);
        }
        final table = request.url.pathSegments.last;
        if (table == 'Worker') {
          return _jsonResponse([
            {'Worker_ID': 1, 'Worker_Name': 'Aina'},
          ]);
        }
        if (table == CashFlowColumns.bookingTable) return _jsonResponse([]);
        if (table == CashFlowColumns.salaryTable) {
          if (request.method == 'PATCH') return http.Response('', 204);
          if (request.url.queryParameters[CashFlowColumns.salaryWorker] ==
              'eq.1') {
            return _maybeSingleResponse(request, {
              CashFlowColumns.salaryId: 's-10',
            });
          }
          return _jsonResponse([
            {
              CashFlowColumns.salaryId: 's-10',
              CashFlowColumns.salaryWorker: 1,
              'Advance_Expenses': null,
            },
          ]);
        }
        return _jsonResponse([]);
      });
      final client = _buildClient(fakeHttp);
      addTearDown(client.dispose);

      await expectLater(
        CashFlowRepository(client).generateMonthlySalaries(2026, 5),
        throwsA(isA<PostgrestException>()),
      );

      final restore = fakeHttp.requests.last;
      expect(restore.method, 'PATCH');
      expect(jsonDecode(restore.body), {'Advance_Expenses': null});
      expect(restore.uri.queryParameters['Advance_Expenses'], 'eq.0');
    });
  });

  group('CashFlowRepository - fetchYear', () {
    test(
      'returns empty YearData when year has no payments, expenses, or salaries',
      () async {
        final fakeHttp = _FakeHttpClient((request, _) => _jsonResponse([]));
        final client = _buildClient(fakeHttp);
        addTearDown(client.dispose);

        final data = await CashFlowRepository(client).fetchYear(2026);

        expect(data.year, 2026);
        expect(data.income, isEmpty);
        expect(data.expenses, isEmpty);
        expect(data.salaries, isEmpty);
        expect(data.months.length, 12);
        expect(data.months.every((m) => !m.hasRecords), isTrue);
      },
    );

    test(
      'aggregates batched income, expenses, and paginated salaries accurately',
      () async {
        var bookingCalls = 0;
        final fakeHttp = _FakeHttpClient((request, _) {
          final table = request.url.pathSegments.last;

          if (table == CashFlowColumns.paymentTable) {
            return _jsonResponse([
              for (var i = 1; i <= 151; i++)
                {
                  CashFlowColumns.paymentId: i,
                  CashFlowColumns.paymentDate: '2026-03-10',
                },
            ]);
          }

          if (table == CashFlowColumns.bookingTable) {
            bookingCalls++;
            if (bookingCalls == 1) {
              return _jsonResponse([
                {
                  CashFlowColumns.bookingPaymentId: 1,
                  CashFlowColumns.servicePrice: 100.5,
                  'Customer': {'Customer_Name': 'Ali'},
                },
                {
                  CashFlowColumns.bookingPaymentId: 2,
                  CashFlowColumns.servicePrice: 50,
                  'Customer': {'Customer_Name': null},
                },
                {
                  CashFlowColumns.bookingPaymentId: 3,
                  CashFlowColumns.servicePrice: 75,
                  'Customer': [
                    {'Customer_Name': 'Siti'},
                  ],
                },
                {
                  CashFlowColumns.bookingPaymentId: 4,
                  CashFlowColumns.servicePrice: null,
                  'Customer': null,
                },
                {
                  CashFlowColumns.bookingPaymentId: 999,
                  CashFlowColumns.servicePrice: 999,
                  'Customer': {'Customer_Name': 'Unmatched'},
                },
              ]);
            }
            return _jsonResponse([
              {
                CashFlowColumns.bookingPaymentId: 151,
                CashFlowColumns.servicePrice: 24.5,
                'Customer': {'Customer_Name': 'Bala'},
              },
            ]);
          }

          if (table == ExpenseColumns.table) {
            return _jsonResponse([
              {
                ExpenseColumns.id: 10,
                ExpenseColumns.date: '2026-03-12',
                ExpenseColumns.type: 'UnknownCustom',
                ExpenseColumns.amount: 40.0,
                ExpenseColumns.receiptNum: 'R-100',
                ExpenseColumns.entryMethod: 'Manual',
                ExpenseColumns.description: 'Detergent',
                ExpenseColumns.receiptImage: 'receipt.png',
              },
              {
                ExpenseColumns.id: 11,
                ExpenseColumns.date: '2026-03-15',
                ExpenseColumns.type: null,
                ExpenseColumns.amount: 20.0,
                ExpenseColumns.receiptNum: null,
                ExpenseColumns.entryMethod: null,
                ExpenseColumns.description: null,
                ExpenseColumns.receiptImage: null,
              },
            ]);
          }

          if (table == CashFlowColumns.salaryTable) {
            final offset = _parseOffset(request);
            if (offset == 0) {
              return _jsonResponse([
                {
                  CashFlowColumns.salaryId: 's-0',
                  CashFlowColumns.salaryWorker: 1,
                  CashFlowColumns.salaryJobs: 5,
                  CashFlowColumns.salaryTotal: 300.0,
                  CashFlowColumns.salaryMonth: '3',
                },
                {
                  CashFlowColumns.salaryId: 's-1',
                  CashFlowColumns.salaryWorker: 2,
                  CashFlowColumns.salaryJobs: null,
                  CashFlowColumns.salaryTotal: null,
                  CashFlowColumns.salaryMonth: '3',
                },
                {
                  CashFlowColumns.salaryId: 's-2',
                  CashFlowColumns.salaryWorker: 3,
                  CashFlowColumns.salaryJobs: 2,
                  CashFlowColumns.salaryTotal: 99.0,
                  CashFlowColumns.salaryMonth: '13',
                },
                {
                  CashFlowColumns.salaryId: 's-3',
                  CashFlowColumns.salaryWorker: 4,
                  CashFlowColumns.salaryJobs: 2,
                  CashFlowColumns.salaryTotal: 88.0,
                  CashFlowColumns.salaryMonth: 'bad',
                },
                for (var i = 4; i < 1000; i++)
                  {
                    CashFlowColumns.salaryId: 's-$i',
                    CashFlowColumns.salaryWorker: i,
                    CashFlowColumns.salaryJobs: 1,
                    CashFlowColumns.salaryTotal: 1.0,
                    CashFlowColumns.salaryMonth: '4',
                  },
              ]);
            }
            return _jsonResponse([
              {
                CashFlowColumns.salaryId: 's-1000',
                CashFlowColumns.salaryWorker: 1000,
                CashFlowColumns.salaryJobs: 1,
                CashFlowColumns.salaryTotal: 4.0,
                CashFlowColumns.salaryMonth: '4',
              },
            ]);
          }

          return _jsonResponse([]);
        });
        final client = _buildClient(fakeHttp);
        addTearDown(client.dispose);

        final data = await CashFlowRepository(client).fetchYear(2026);

        expect(bookingCalls, 2);
        expect(data.income.length, 5);
        expect(data.income.map((r) => r.customerName).toList(), [
          'Ali',
          'Customer',
          'Siti',
          'Customer',
          'Bala',
        ]);
        expect(data.months[2].income, 250.0);

        expect(data.expenses.length, 2);
        expect(data.expenses[0].typeLabel, 'UnknownCustom');
        expect(data.expenses[0].receiptNumber, 'R-100');
        expect(data.expenses[1].typeLabel, 'Others');
        expect(data.months[2].businessExpenses, 60.0);

        expect(data.salaries.length, 1001);
        expect(data.months[2].salary, 300.0);
        expect(data.months[3].salary, 1000.0);
        expect(data.months[2].hasRecords, isTrue);
        expect(data.months[3].hasRecords, isTrue);
        expect(data.months[0].hasRecords, isFalse);
      },
    );
  });
}
