import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/data/worker_repository.dart';

const _workerRows = [
  {
    'Worker_ID': 2,
    'Worker_Name': 'Zara',
    'Worker_Phone': '0123456789',
    'Worker_Type': 'Maid',
  },
  {
    'Worker_ID': 1,
    'Worker_Name': 'Adam',
    'Worker_Phone': '01123456789',
    'Worker_Type': 'Driver',
  },
];

http.Response _jsonResponse(
  Object body,
  http.Request request, {
  int statusCode = 200,
}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    request: request,
    headers: {'content-type': 'application/json'},
  );
}

void main() {
  group('WorkerRepository', () {
    test('list retrieves workers and sorts them alphabetically', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, contains('/rest/v1/Worker'));
          return _jsonResponse(_workerRows, request);
        }),
      );
      addTearDown(client.dispose);

      final repository = WorkerRepository(client);
      final workers = await repository.list();

      expect(workers, hasLength(2));
      expect(workers.map((worker) => worker.name).toList(), ['Adam', 'Zara']);
      expect(workers.first.id, 1);
      expect(workers.first.type, WorkerType.driver);
    });

    test('get retrieves one worker by ID', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.query, contains('Worker_ID'));
          return _jsonResponse(_workerRows[0], request);
        }),
      );
      addTearDown(client.dispose);

      final worker = await WorkerRepository(client).get(2);

      expect(worker.id, 2);
      expect(worker.name, 'Zara');
      expect(worker.phone, '0123456789');
      expect(worker.type, WorkerType.maid);
    });

    test('add inserts worker and returns database-generated ID', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.method, 'POST');
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['Worker_Name'], 'Alice');
          expect(payload['Worker_Phone'], '0123456789');
          expect(payload['Worker_Type'], 'Maid');
          expect(payload.containsKey('Worker_ID'), isFalse);
          return _jsonResponse({'Worker_ID': 25}, request);
        }),
      );
      addTearDown(client.dispose);

      const worker = Worker(
        id: 0,
        name: 'Alice',
        phone: '0123456789',
        type: WorkerType.maid,
      );

      final id = await WorkerRepository(client).add(worker);

      expect(id, 25);
    });

    test(
      'add maps duplicate database error to DuplicateWorkerPhoneException',
      () async {
        final client = SupabaseClient(
          'http://localhost:54321',
          'test-key',
          httpClient: MockClient((request) async {
            return _jsonResponse(
              {
                'code': '23505',
                'details': 'Key already exists',
                'hint': null,
                'message': 'duplicate key value violates unique constraint',
              },
              request,
              statusCode: 409,
            );
          }),
        );
        addTearDown(client.dispose);

        const worker = Worker(
          id: 0,
          name: 'Alice',
          phone: '0123456789',
          type: WorkerType.maid,
        );

        await expectLater(
          WorkerRepository(client).add(worker),
          throwsA(isA<DuplicateWorkerPhoneException>()),
        );
      },
    );

    test('add rethrows non-duplicate PostgREST errors', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          return _jsonResponse(
            {
              'code': '42501',
              'details': null,
              'hint': null,
              'message': 'row-level security policy violation',
            },
            request,
            statusCode: 403,
          );
        }),
      );
      addTearDown(client.dispose);

      const worker = Worker(
        id: 0,
        name: 'Alice',
        phone: '0123456789',
        type: WorkerType.maid,
      );

      await expectLater(
        WorkerRepository(client).add(worker),
        throwsA(
          isA<PostgrestException>().having(
            (error) => error.code,
            'code',
            '42501',
          ),
        ),
      );
    });

    test('save sends updated worker fields', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.query, contains('Worker_ID'));
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['Worker_Name'], 'Alice Updated');
          expect(payload['Worker_Phone'], '01123456789');
          expect(payload['Worker_Type'], 'Driver');
          return http.Response('', 204, request: request);
        }),
      );
      addTearDown(client.dispose);

      const worker = Worker(
        id: 7,
        name: 'Alice Updated',
        phone: '01123456789',
        type: WorkerType.driver,
      );

      await expectLater(WorkerRepository(client).save(worker), completes);
    });

    test(
      'save maps duplicate database error to DuplicateWorkerPhoneException',
      () async {
        final client = SupabaseClient(
          'http://localhost:54321',
          'test-key',
          httpClient: MockClient((request) async {
            return _jsonResponse(
              {
                'code': '23505',
                'details': null,
                'hint': null,
                'message': 'duplicate key value',
              },
              request,
              statusCode: 409,
            );
          }),
        );
        addTearDown(client.dispose);

        const worker = Worker(
          id: 7,
          name: 'Alice',
          phone: '0123456789',
          type: WorkerType.maid,
        );

        await expectLater(
          WorkerRepository(client).save(worker),
          throwsA(isA<DuplicateWorkerPhoneException>()),
        );
      },
    );

    test('save rethrows non-duplicate PostgREST errors', () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        httpClient: MockClient((request) async {
          return _jsonResponse(
            {
              'code': '42501',
              'details': null,
              'hint': null,
              'message': 'permission denied',
            },
            request,
            statusCode: 403,
          );
        }),
      );
      addTearDown(client.dispose);

      const worker = Worker(
        id: 7,
        name: 'Alice',
        phone: '0123456789',
        type: WorkerType.maid,
      );

      await expectLater(
        WorkerRepository(client).save(worker),
        throwsA(
          isA<PostgrestException>().having(
            (error) => error.code,
            'code',
            '42501',
          ),
        ),
      );
    });
  });
}
