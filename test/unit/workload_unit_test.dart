// UNIT TEST: workload.dart, workload_repository.dart, workload_provider.dart
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workload/data/workload.dart';
import 'package:housekeeping_management_system/features/workload/data/workload_repository.dart';
import 'package:housekeeping_management_system/features/workload/providers/workload_provider.dart';

class FakeRepository implements WorkloadRepository {
  FakeRepository(this.rows);

  final List<WorkerWorkload> rows;

  @override
  Future<List<WorkerWorkload>> workload(DateRange range) async => rows;
}

WorkerWorkload worker(
  int id,
  String name, {
  WorkerType? type,
  double completed = 0,
  double scheduled = 0,
}) => WorkerWorkload(
  workerId: id,
  name: name,
  type: type ?? WorkerType.values.first,
  completedHours: completed,
  scheduledHours: scheduled,
);

void main() {
  group('date helpers', () {
    final date = DateTime(2026, 12, 17, 15, 30); // Thursday

    test('dateOnly removes the time', () {
      expect(dateOnly(date), DateTime(2026, 12, 17));
    });

    test('rangeFor day, week and month', () {
      expect(
        rangeFor(WorkloadPeriod.day, date),
        DateRange(DateTime(2026, 12, 17), DateTime(2026, 12, 17)),
      );
      expect(
        rangeFor(WorkloadPeriod.week, date),
        DateRange(DateTime(2026, 12, 14), DateTime(2026, 12, 20)),
      );
      expect(
        rangeFor(WorkloadPeriod.month, DateTime(2028, 2, 10)),
        DateRange(DateTime(2028, 2, 1), DateTime(2028, 2, 29)),
      );
    });

    test('equal ranges have equal hash codes', () {
      final a = DateRange(DateTime(2026), DateTime(2027));
      final b = DateRange(DateTime(2026), DateTime(2027));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('shiftDate moves by one period', () {
      expect(shiftDate(WorkloadPeriod.day, date, 1), DateTime(2026, 12, 18));
      expect(shiftDate(WorkloadPeriod.week, date, -1), DateTime(2026, 12, 10));
      expect(
        shiftDate(WorkloadPeriod.month, DateTime(2027, 1, 31), 1),
        DateTime(2027, 2, 1),
      );
    });

    test('formatRange for each period', () {
      String text(WorkloadPeriod p, DateTime d) =>
          formatRange(p, rangeFor(p, d));

      expect(text(WorkloadPeriod.day, date), 'Thu 17 Dec 2026');
      expect(text(WorkloadPeriod.week, date), 'Mon 14 Dec – Sun 20 Dec 2026');
      expect(
        text(WorkloadPeriod.week, DateTime(2026, 12, 30)),
        'Mon 28 Dec 2026 – Sun 3 Jan 2027',
      );
      expect(text(WorkloadPeriod.month, date), 'December 2026');
    });
  });

  group('hours', () {
    test('formatHours shows decimals only when needed', () {
      expect(formatHours(8), '8 h');
      expect(formatHours(7.25), '7.3 h');
    });

    test('limit is reached only above 45 hours', () {
      expect(reachWeeklyLimit(44.9), isFalse);
      expect(reachWeeklyLimit(45), isFalse);
      expect(reachWeeklyLimit(45.1), isTrue);
    });

    test('totalHours and hoursFor', () {
      final row = worker(1, 'Aina', completed: 3, scheduled: 4);
      expect(row.totalHours, 7);
      expect(row.hoursFor(WorkloadSortKey.completed), 3);
      expect(row.hoursFor(WorkloadSortKey.scheduled), 4);
    });

    test('sortWorkloads sorts by hours, then name A-Z', () {
      final rows = [
        worker(1, 'chong', completed: 5),
        worker(2, 'Aina', completed: 5),
        worker(3, 'Bala', completed: 1),
      ];
      List<String> names(bool ascending) => sortWorkloads(
        rows,
        WorkloadSortKey.completed,
        ascending: ascending,
      ).map((r) => r.name).toList();

      expect(names(true), ['Bala', 'Aina', 'chong']);
      expect(names(false), ['Aina', 'chong', 'Bala']);
      expect(rows.first.name, 'chong'); // original list unchanged
    });
  });

  group('WorkloadRepository', () {
    test('sends the dates and converts the rows', () async {
      late http.Request sent;
      final type = WorkerType.values.first;
      final client = SupabaseClient(
        'http://localhost',
        'test-key',
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode([
              {
                'Worker_ID': 1,
                'Worker_Name': 'Aina',
                'Worker_Type': type.label,
                'Completed_Hours': 2.5,
                'Scheduled_Hours': 3,
              },
              {
                'Worker_ID': 2,
                'Worker_Name': 'Bala',
                'Worker_Type': type.label,
                'Completed_Hours': null,
                'Scheduled_Hours': null,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);

      final rows = await WorkloadRepository(client)
          .workload(DateRange(DateTime(2026, 1, 5), DateTime(2026, 1, 11)));

      expect(sent.url.path, endsWith('/rpc/get_worker_workload'));
      expect(jsonDecode(sent.body), {
        'p_start': '2026-01-05',
        'p_end': '2026-01-11',
      });
      expect(rows.first.type, type);
      expect(rows.first.totalHours, 5.5);
      expect(rows.last.totalHours, 0);
    });
  });

  group('providers', () {
    ProviderContainer setUpContainer([List<WorkerWorkload> rows = const []]) =>
        ProviderContainer.test(
          overrides: [
            workloadRepositoryProvider.overrideWithValue(FakeRepository(rows)),
          ],
        );

    test('controls start with week, least first, all types', () {
      final controls = setUpContainer().read(workloadControlsProvider);
      expect(controls.period, WorkloadPeriod.week);
      expect(controls.sortKey, WorkloadSortKey.completed);
      expect(controls.ascending, isTrue);
      expect(controls.typeFilter, isNull);
    });

    test('notifier updates the controls and range', () {
      final container = setUpContainer();
      final notifier = container.read(workloadControlsProvider.notifier);
      WorkloadControls state() => container.read(workloadControlsProvider);

      notifier.setPeriod(WorkloadPeriod.day);
      notifier.setDate(DateTime(2026, 12, 17, 9));
      notifier.shift(1);
      expect(state().date, DateTime(2026, 12, 18));
      expect(
        container.read(workloadRangeProvider),
        DateRange(DateTime(2026, 12, 18), DateTime(2026, 12, 18)),
      );

      notifier.today();
      expect(state().date, dateOnly(DateTime.now()));

      notifier.setSortKey(WorkloadSortKey.scheduled);
      notifier.toggleDirection();
      notifier.setTypeFilter(WorkerType.values.last);
      expect(state().sortKey, WorkloadSortKey.scheduled);
      expect(state().ascending, isFalse);
      expect(state().typeFilter, WorkerType.values.last);
    });

    test('rows are filtered, sorted and totalled for the week', () async {
      final container = setUpContainer([
        worker(1, 'Aina', completed: 6, scheduled: 1),
        worker(2, 'Bala', completed: 2),
        worker(3, 'Chong', type: WorkerType.values.last, completed: 9),
      ]);
      container.listen(visibleWorkloadProvider, (_, _) {});
      container.listen(weeklyHoursProvider, (_, _) {});

      await container.read(workloadRowsProvider.future);
      List<int> ids() => container
          .read(visibleWorkloadProvider)
          .requireValue
          .map((r) => r.workerId)
          .toList();
      expect(ids(), [2, 1, 3]);

      container
          .read(workloadControlsProvider.notifier)
          .setTypeFilter(WorkerType.values.last);
      expect(ids(), [3]);

      expect(await container.read(weeklyHoursProvider.future), {
        1: 7,
        2: 2,
        3: 9,
      });
    });
  });
}
