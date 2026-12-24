import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/finance/data/worker_salary_repository.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/worker_salary_page.dart';
import 'package:housekeeping_management_system/features/finance/providers/worker_salary_provider.dart';

class _FakeWorkerSalaryRepository implements WorkerSalaryRepository {
  _FakeWorkerSalaryRepository({
    required this.workers,
    required this.jobsByWorker,
  });

  final List<WorkerOption> workers;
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

Future<void> _pumpPage(
  WidgetTester tester,
  _FakeWorkerSalaryRepository repository,
) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [workerSalaryRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(home: WorkerSalaryPage()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectWorker(WidgetTester tester, String name) async {
  await tester.tap(find.byType(DropdownButtonFormField<int>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

Future<void> _tapCalculate(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Calculate & Save');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('calculates and displays maid salary with an advance deduction', (
    tester,
  ) async {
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
    await _pumpPage(tester, repository);

    expect(find.text('Worker Salary'), findsOneWidget);
    await _selectWorker(tester, 'Aina');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Advance expenses (RM)'),
      '5.25',
    );
    await _tapCalculate(tester);

    expect(find.text('Total jobs'), findsOneWidget);
    expect(find.text('12.0'), findsOneWidget);
    expect(find.text('105.00'), findsOneWidget);
    expect(find.text('80.00'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(DataTable), matching: find.text('5.25')),
      findsOneWidget,
    );
    expect(find.text('19.75'), findsOneWidget);
    expect(repository.savedSalary?['advanceExpenses'], 5.25);
  });

  testWidgets('calculates driver pay by assigned service days', (tester) async {
    final repository = _FakeWorkerSalaryRepository(
      workers: const [_driver],
      jobsByWorker: {
        _driver.id: [
          JobRecord(bookingId: 1, serviceDate: DateTime(2026, 12, 1, 8)),
          JobRecord(bookingId: 2, serviceDate: DateTime(2026, 12, 1, 14)),
          JobRecord(bookingId: 3, serviceDate: DateTime(2026, 12, 2)),
        ],
      },
    );
    await _pumpPage(tester, repository);

    await _selectWorker(tester, 'Bala (Driver)');
    expect(find.text('Driver daily pay rate (RM)'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Driver daily pay rate (RM)'),
      '150',
    );
    await _tapCalculate(tester);

    expect(find.text('Assigned days'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.text('150.00'), findsOneWidget);
    expect(find.text('300.00'), findsOneWidget);
    expect(repository.savedSalary?['dailyRate'], 150.0);
  });

  testWidgets('requires a worker selection before calculating', (tester) async {
    final repository = _FakeWorkerSalaryRepository(
      workers: const [_maid],
      jobsByWorker: const {},
    );
    await _pumpPage(tester, repository);

    await _tapCalculate(tester);

    expect(find.text('Please select a worker'), findsOneWidget);
    expect(repository.savedSalary, isNull);
  });
}
