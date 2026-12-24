import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/finance/data/worker_salary_repository.dart';
import 'package:housekeeping_management_system/features/finance/providers/worker_salary_provider.dart';

class _FakeWorkerSalaryRepository implements WorkerSalaryRepository {
  _FakeWorkerSalaryRepository({
    this.workers = const [],
    this.jobsByWorker = const {},
  });

  List<WorkerOption> workers;
  final Map<int, List<JobRecord>> jobsByWorker;
  Map<String, Object?>? savedSalary;

  @override
  Future<MonthlySalaryInputs?> getMonthlySalaryInputs(
    int workerId,
    int month,
    int year,
  ) async => null;

  @override
  Future<void> saveMonthlySalary({
    required WorkerOption worker,
    required int month,
    required int year,
    required int? totalJobs,
    required double? grossSalary,
    required double? totalSalary,
    required double? hostelFee,
    required double? advanceExpenses,
    required double? hourlyRate,
    required double? dailyRate,
  }) async {
    savedSalary = {
      'worker': worker,
      'month': month,
      'year': year,
      'totalJobs': totalJobs,
      'grossSalary': grossSalary,
      'totalSalary': totalSalary,
      'hostelFee': hostelFee,
      'advanceExpenses': advanceExpenses,
      'hourlyRate': hourlyRate,
      'dailyRate': dailyRate,
    };
  }

  @override
  Future<List<WorkerOption>> getWorkers() async => workers;

  @override
  Future<List<JobRecord>> getSalaryRecords(
    int workerId,
    int month,
    int year,
  ) async => jobsByWorker[workerId] ?? [];
}

const _maid = WorkerOption(id: 1, name: 'Aina', type: WorkerType.maid);
const _driver = WorkerOption(id: 2, name: 'Bala', type: WorkerType.driver);

void main() {
  group('calculateSalary', () {
    test('calculates maid salary with deductions and missing job hours', () {
      final result = calculateSalary(
        [
          JobRecord(bookingId: 1, serviceDate: DateTime(2026, 12, 1), hours: 5),
          JobRecord(bookingId: 2, serviceDate: DateTime(2026, 12, 2)),
          JobRecord(bookingId: 3, serviceDate: DateTime(2026, 12, 3), hours: 7),
        ],
        type: WorkerType.maid,
        advanceExpenses: 5.25,
      );

      expect(result.totalJobs, 3);
      expect(result.totalHours, 12);
      expect(result.grossSalary, 105);
      expect(result.hostelFee, 80);
      expect(result.advanceExpenses, 5.25);
      expect(result.totalSalary, 19.75);
      expect(result.jobsMissingHours, 1);
    });

    test('calculates driver pay by distinct service dates', () {
      final result = calculateSalary(
        [
          JobRecord(bookingId: 1, serviceDate: DateTime(2026, 12, 1, 8)),
          JobRecord(bookingId: 2, serviceDate: DateTime(2026, 12, 1, 14)),
          JobRecord(bookingId: 3, serviceDate: DateTime(2026, 12, 2)),
        ],
        type: WorkerType.driver,
        dailyRate: 120.126,
        advanceExpenses: 50,
      );

      expect(result.totalJobs, 3);
      expect(result.totalDays, 2);
      expect(result.dailyRate, 120.13);
      expect(result.grossSalary, 240.26);
      expect(result.totalSalary, 240.26);
      expect(result.hostelFee, 0);
      expect(result.advanceExpenses, 0);
    });
  });

  group('WorkerSalaryNotifier', () {
    test('loads workers and saves a calculated maid salary', () async {
      final repository = _FakeWorkerSalaryRepository(
        workers: const [_maid],
        jobsByWorker: {
          _maid.id: [
            JobRecord(
              bookingId: 1,
              serviceDate: DateTime(2026, 12, 1),
              hours: 12,
            ),
          ],
        },
      );
      final container = ProviderContainer(
        overrides: [
          workerSalaryRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.listen(workerSalaryProvider, (_, _) {});

      final notifier = container.read(workerSalaryProvider.notifier);
      await notifier.loadWorkers();
      await notifier.calculate(_maid, 12, 2026, advanceExpenses: 5.25);

      final state = container.read(workerSalaryProvider);
      expect(state.workers, [_maid]);
      expect(state.result?.totalSalary, 19.75);
      expect(state.message, isNull);
      expect(repository.savedSalary?['totalJobs'], 1);
      expect(repository.savedSalary?['grossSalary'], 105.0);
      expect(repository.savedSalary?['advanceExpenses'], 5.25);
      expect(container.read(monthlySalaryRevisionProvider), 1);
    });

    test('saves driver rate when no assigned days exist', () async {
      final repository = _FakeWorkerSalaryRepository();
      final container = ProviderContainer(
        overrides: [
          workerSalaryRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.listen(workerSalaryProvider, (_, _) {});

      await container
          .read(workerSalaryProvider.notifier)
          .calculate(_driver, 12, 2026, dailyRate: 125);

      final state = container.read(workerSalaryProvider);
      expect(
        state.message,
        'Pay rate saved. No assigned days were recorded for this driver in that month.',
      );
      expect(repository.savedSalary?['dailyRate'], 125.0);
      expect(repository.savedSalary?['totalSalary'], isNull);
      expect(container.read(monthlySalaryRevisionProvider), 1);
    });
  });
}
