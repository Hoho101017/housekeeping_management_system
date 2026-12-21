import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workload/data/workload.dart';
import 'package:housekeeping_management_system/features/workload/data/workload_repository.dart';

final workloadRepositoryProvider = Provider<WorkloadRepository>(
  (ref) => WorkloadRepository(Supabase.instance.client),
);

// Everything the admin can change on the workload screen
// Select period, date, sortkey, ...
class WorkloadControls {
  const WorkloadControls({
    required this.period,
    required this.date,
    required this.sortKey,
    required this.ascending,
    required this.typeFilter,
  });

  final WorkloadPeriod period;
  final DateTime date;
  final WorkloadSortKey sortKey;

  // true = least hours first, false = most hours
  final bool ascending;

  // null = show every worker type
  final WorkerType? typeFilter;

  WorkloadControls copyWith({
    WorkloadPeriod? period,
    DateTime? date,
    WorkloadSortKey? sortKey,
    bool? ascending,
  }) {
    return WorkloadControls(
      period: period ?? this.period,
      date: date ?? this.date,
      sortKey: sortKey ?? this.sortKey,
      ascending: ascending ?? this.ascending,
      typeFilter: typeFilter,
    );
  }

  WorkloadControls withTypeFilter(WorkerType? type) => WorkloadControls(
    period: period,
    date: date,
    sortKey: sortKey,
    ascending: ascending,
    typeFilter: type,
  );
}

class WorkloadControlsNotifier extends Notifier<WorkloadControls> {
  @override
  WorkloadControls build() => WorkloadControls(
    period: WorkloadPeriod.week,
    date: dateOnly(DateTime.now()),
    sortKey: WorkloadSortKey.completed,
    ascending: true,
    typeFilter: null,
  );

  void setPeriod(WorkloadPeriod period) =>
      state = state.copyWith(period: period);

  void setDate(DateTime date) => state = state.copyWith(date: dateOnly(date));

  // -1 = previous day/week/month, +1 = next.
  void shift(int delta) =>
      state = state.copyWith(date: shiftDate(state.period, state.date, delta));

  void today() => setDate(DateTime.now());

  void setSortKey(WorkloadSortKey key) => state = state.copyWith(sortKey: key);

  void toggleDirection() => state = state.copyWith(ascending: !state.ascending);

  void setTypeFilter(WorkerType? type) => state = state.withTypeFilter(type);
}

final workloadControlsProvider =
    NotifierProvider<WorkloadControlsNotifier, WorkloadControls>(
      WorkloadControlsNotifier.new,
    );

// Display current day, no new database will be call when period change
final workloadRangeProvider = Provider<DateRange>((ref) {
  final controls = ref.watch(workloadControlsProvider);
  return rangeFor(controls.period, controls.date);
});

final workloadRowsForProvider = FutureProvider.autoDispose
    .family<List<WorkerWorkload>, DateRange>((ref, range) {
      return ref.watch(workloadRepositoryProvider).workload(range);
    });

// Rows from the database for the current range (unsorted).
final workloadRowsProvider = FutureProvider.autoDispose<List<WorkerWorkload>>(
  (ref) => ref.watch(
    workloadRowsForProvider(ref.watch(workloadRangeProvider)).future,
  ),
);

// View period (Day/Week/Month)
final workloadWeekRangeProvider = Provider.autoDispose<DateRange>((ref) {
  final date = ref.watch(workloadControlsProvider.select((c) => c.date));
  return rangeFor(WorkloadPeriod.week, date);
});

/* hours per worker (completed + scheduled) for that whole week,
   keyed by worker id. The screen flags workers who reach the weekly limit*/
final weeklyHoursProvider = FutureProvider.autoDispose<Map<int, double>>((
  ref,
) async {
  final week = ref.watch(workloadWeekRangeProvider);
  final rows = await ref.watch(workloadRowsForProvider(week).future);
  return {for (final row in rows) row.workerId: row.totalHours};
});

final visibleWorkloadProvider =
    Provider.autoDispose<AsyncValue<List<WorkerWorkload>>>((ref) {
      final controls = ref.watch(workloadControlsProvider);
      return ref.watch(workloadRowsProvider).whenData((rows) {
        final filtered = controls.typeFilter == null
            ? rows
            : rows.where((r) => r.type == controls.typeFilter).toList();
        return sortWorkloads(
          filtered,
          controls.sortKey,
          ascending: controls.ascending,
        );
      });
    });
