// WIDGET TEST: workload_page.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_detail.dart';
import 'package:housekeeping_management_system/features/workload/data/workload.dart';
import 'package:housekeeping_management_system/features/workload/data/workload_repository.dart';
import 'package:housekeeping_management_system/features/workload/presentation/screens/workload_page.dart';
import 'package:housekeeping_management_system/features/workload/providers/workload_provider.dart';

class FakeRepository implements WorkloadRepository {
  FakeRepository(this.handler);

  Future<List<WorkerWorkload>> Function(DateRange range) handler;
  int calls = 0;

  @override
  Future<List<WorkerWorkload>> workload(DateRange range) {
    calls++;
    return handler(range);
  }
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

Future<void> openPage(WidgetTester tester, FakeRepository repository) async {
  // Tall screen so that every card is built.
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null, // show errors at once
      overrides: [workloadRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(home: WorkerWorkloadPage()),
    ),
  );
}

double top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows loading, then the empty state', (tester) async {
    final result = Completer<List<WorkerWorkload>>();
    await openPage(tester, FakeRepository((_) => result.future));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    result.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('No workers to show.'), findsOneWidget);
  });

  testWidgets('SUS-T01: shows worker cards and an overwork warning', (
    tester,
  ) async {
    await openPage(
      tester,
      FakeRepository(
        (_) async => [
          worker(1, 'aina', completed: 30, scheduled: 20),
          worker(2, '  ', completed: 2.5),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Completed 30 h'), findsOneWidget);
    expect(find.text('Scheduled 20 h'), findsOneWidget);
    expect(find.text('Completed 2.5 h'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('?'), findsOneWidget); // blank name
    expect(find.textContaining('1 worker is'), findsOneWidget);
    expect(
      find.text('Overwork risk: 50 h this week (limit 45 h)'),
      findsOneWidget,
    );
  });

  testWidgets('uses plural text for two overworked workers', (tester) async {
    await openPage(
      tester,
      FakeRepository(
        (_) async => [
          worker(1, 'Aina', completed: 46),
          worker(2, 'Bala', scheduled: 47),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('2 workers are'), findsOneWidget);
  });

  testWidgets('sorts and filters the list', (tester) async {
    final other = WorkerType.values.last;
    await openPage(
      tester,
      FakeRepository(
        (_) async => [
          worker(1, 'Aina', completed: 1, scheduled: 9),
          worker(2, 'Bala', type: other, completed: 5, scheduled: 2),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(top(tester, 'Aina'), lessThan(top(tester, 'Bala')));

    await tapAndSettle(tester, find.text('Scheduled'));
    expect(top(tester, 'Bala'), lessThan(top(tester, 'Aina')));

    await tapAndSettle(tester, find.text('Order: Least first'));
    expect(find.text('Order: Most first'), findsOneWidget);
    expect(top(tester, 'Aina'), lessThan(top(tester, 'Bala')));

    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, other.label));
    expect(find.text('Aina'), findsNothing);
    expect(find.text('Bala'), findsOneWidget);

    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'All'));
    expect(find.text('Aina'), findsOneWidget);
  });

  testWidgets('changes period and date', (tester) async {
    await openPage(tester, FakeRepository((_) async => []));
    await tester.pumpAndSettle();

    String label(WorkloadPeriod period, DateTime date) =>
        formatRange(period, rangeFor(period, date));
    final now = DateTime.now();

    for (final period in WorkloadPeriod.values) {
      await tapAndSettle(tester, find.text(period.label));
      expect(find.text(label(period, now)), findsOneWidget);
    }
    await tapAndSettle(tester, find.text('Week'));
    expect(find.text('Today'), findsNothing);

    await tapAndSettle(tester, find.byIcon(Icons.chevron_left_rounded));
    expect(
      find.text(
        label(WorkloadPeriod.week, shiftDate(WorkloadPeriod.week, now, -1)),
      ),
      findsOneWidget,
    );

    await tapAndSettle(tester, find.text('Today'));
    expect(find.text(label(WorkloadPeriod.week, now)), findsOneWidget);

    await tapAndSettle(tester, find.byIcon(Icons.chevron_right_rounded));
    expect(find.text('Today'), findsOneWidget);

    // Confirm the date picker without changing the date.
    await tapAndSettle(tester, find.byIcon(Icons.calendar_month_rounded));
    await tapAndSettle(tester, find.text('OK'));
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('shows an error and reloads on retry', (tester) async {
    final repository = FakeRepository((_) async => throw Exception('offline'));
    await openPage(tester, repository);
    await tester.pumpAndSettle();
    expect(find.byType(WorkerLoadErrorView), findsOneWidget);
    expect(find.textContaining('could not be checked'), findsOneWidget);

    void retry() => tester
        .widget<WorkerLoadErrorView>(find.byType(WorkerLoadErrorView))
        .onRetry();

    retry(); // still failing
    await tester.pumpAndSettle();
    expect(find.byType(WorkerLoadErrorView), findsOneWidget);

    repository.handler = (_) async => [worker(1, 'Aina')];
    retry();
    await tester.pumpAndSettle();
    expect(find.text('Aina'), findsOneWidget);
  });

  testWidgets('pull down reloads the data', (tester) async {
    final repository = FakeRepository((_) async => []);
    await openPage(tester, repository);
    await tester.pumpAndSettle();
    final before = repository.calls;

    await tester.fling(find.byType(ListView), const Offset(0, 600), 1000);
    await tester.pumpAndSettle();

    expect(repository.calls, greaterThan(before));
  });
}
