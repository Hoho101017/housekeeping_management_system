import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/data/worker_repository.dart';
import 'package:housekeeping_management_system/features/workers/providers/worker_provider.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_add.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_detail.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_profile.dart';

class FakeWorkerRepository implements WorkerRepository {
  FakeWorkerRepository({
    List<Worker>? workers,
    Worker? detail,
    this.addError,
    this.saveError,
  }) : workers = workers ?? <Worker>[],
       detail =
           detail ??
           const Worker(
             id: 1,
             name: 'Alice',
             phone: '0123456789',
             type: WorkerType.maid,
           );

  List<Worker> workers;
  Worker detail;
  Object? addError;
  Object? saveError;
  Worker? addedWorker;
  Worker? savedWorker;

  @override
  Future<List<Worker>> list() async => workers;

  @override
  Future<Worker> get(int id) async => detail;

  @override
  Future<int> add(Worker worker) async {
    if (addError != null) throw addError!;
    addedWorker = worker;
    return 88;
  }

  @override
  Future<void> save(Worker worker) async {
    if (saveError != null) throw saveError!;
    savedWorker = worker;
    detail = worker;
  }
}

const _sampleWorkers = [
  Worker(id: 1, name: 'Alice', phone: '0123456789', type: WorkerType.maid),
  Worker(id: 2, name: 'Ben', phone: '01123456789', type: WorkerType.driver),
];

Widget _app({required FakeWorkerRepository repository, required Widget home}) {
  return ProviderScope(
    overrides: [workerRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(
      title: 'Madam Housekeeping Service Management',
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      home: home,
    ),
  );
}

void main() {
  group('AddWorkerPage', () {
    testWidgets('shows form fields and default worker type', (tester) async {
      final repository = FakeWorkerRepository();

      await tester.pumpWidget(
        _app(repository: repository, home: const AddWorkerPage()),
      );

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Add Worker'),
        ),
        findsOneWidget,
      );
      expect(find.text('Worker Information'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Maid'), findsWidgets);
    });

    testWidgets('validates required name and phone fields', (tester) async {
      final repository = FakeWorkerRepository();

      await tester.pumpWidget(
        _app(repository: repository, home: const AddWorkerPage()),
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Worker'));
      await tester.pump();

      expect(find.text('Please enter worker name'), findsOneWidget);
      expect(find.text('Phone is required'), findsOneWidget);
      expect(repository.addedWorker, isNull);
    });

    testWidgets('adds a worker and sends normalized phone number', (
      tester,
    ) async {
      final repository = FakeWorkerRepository();

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AddWorkerPage(),
                    ),
                  ),
                  child: const Text('Open Add Worker'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Add Worker'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Alice Tan');
      await tester.enterText(find.byType(TextFormField).at(1), '012-3456789');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Worker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repository.addedWorker, isNotNull);
      expect(repository.addedWorker!.name, 'Alice Tan');
      expect(repository.addedWorker!.phone, '0123456789');
      expect(repository.addedWorker!.type, WorkerType.maid);
    });

    testWidgets('shows duplicate phone message', (tester) async {
      final repository = FakeWorkerRepository(
        addError: const DuplicateWorkerPhoneException(),
      );

      await tester.pumpWidget(
        _app(repository: repository, home: const AddWorkerPage()),
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'Alice');
      await tester.enterText(find.byType(TextFormField).at(1), '0123456789');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Worker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('This phone number is already registered.'),
        findsOneWidget,
      );
    });

    testWidgets('shows a general error when adding fails', (tester) async {
      final repository = FakeWorkerRepository(
        addError: Exception('Network unavailable'),
      );

      await tester.pumpWidget(
        _app(repository: repository, home: const AddWorkerPage()),
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'Alice');
      await tester.enterText(find.byType(TextFormField).at(1), '0123456789');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Worker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Failed to add worker:'), findsOneWidget);
    });
  });

  group('WorkerProfilePage', () {
    testWidgets('shows workers returned by provider', (tester) async {
      final repository = FakeWorkerRepository(workers: _sampleWorkers);

      await tester.pumpWidget(
        _app(repository: repository, home: const WorkerProfilePage()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Worker Profile'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Ben'), findsOneWidget);
      expect(find.text('Maid · 012-3456789'), findsOneWidget);
      expect(find.text('Driver · 011-23456789'), findsOneWidget);
    });

    testWidgets('shows load error and retry control when list fails', (
      tester,
    ) async {
      final repository = _FailingListRepository();

      await tester.pumpWidget(
        _app(repository: repository, home: const WorkerProfilePage()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load workers.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('shows empty state when there are no workers', (tester) async {
      final repository = FakeWorkerRepository();

      await tester.pumpWidget(
        _app(repository: repository, home: const WorkerProfilePage()),
      );
      await tester.pumpAndSettle();

      expect(find.text('No workers yet.'), findsOneWidget);
    });

    testWidgets('opens worker details when a worker card is tapped', (
      tester,
    ) async {
      final repository = FakeWorkerRepository(
        workers: _sampleWorkers,
        detail: _sampleWorkers.first,
      );

      await tester.pumpWidget(
        _app(repository: repository, home: const WorkerProfilePage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alice'));
      await tester.pumpAndSettle();

      expect(find.text('Worker Details'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('opens Add Worker page from app bar action', (tester) async {
      final repository = FakeWorkerRepository();

      await tester.pumpWidget(
        _app(repository: repository, home: const WorkerProfilePage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Add Worker'));
      await tester.pumpAndSettle();

      expect(find.text('Worker Information'), findsOneWidget);
    });
  });

  group('WorkerProfileDetailsPage', () {
    testWidgets('shows worker information', (tester) async {
      final repository = FakeWorkerRepository(detail: _sampleWorkers.first);

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Worker Details'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('012-3456789'), findsOneWidget);
      expect(find.text('Maid'), findsWidgets);
    });

    testWidgets('enters edit mode and cancels changes', (tester) async {
      final repository = FakeWorkerRepository(detail: _sampleWorkers.first);

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Worker'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Worker Details'), findsOneWidget);
      expect(repository.savedWorker, isNull);
    });

    testWidgets('disables Save when edited name or phone is invalid', (
      tester,
    ) async {
      final repository = FakeWorkerRepository(detail: _sampleWorkers.first);

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), '   ');
      await tester.pump();

      final saveButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      expect(saveButton.onPressed, isNull);
      expect(find.text('Name is required'), findsOneWidget);
    });

    testWidgets('saves edited worker details', (tester) async {
      final repository = FakeWorkerRepository(detail: _sampleWorkers.first);

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Alice Updated');
      await tester.enterText(find.byType(TextFormField).at(1), '01123456789');
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repository.savedWorker, isNotNull);
      expect(repository.savedWorker!.name, 'Alice Updated');
      expect(repository.savedWorker!.phone, '01123456789');
      expect(find.text('Worker Details'), findsOneWidget);
      expect(find.text('Worker saved'), findsOneWidget);
    });

    testWidgets('shows duplicate phone message when saving', (tester) async {
      final repository = FakeWorkerRepository(
        detail: _sampleWorkers.first,
        saveError: const DuplicateWorkerPhoneException(),
      );

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('That phone number already belongs to another worker.'),
        findsOneWidget,
      );
      expect(find.text('Edit Worker'), findsOneWidget);
    });

    testWidgets('shows general error message when saving fails', (
      tester,
    ) async {
      final repository = FakeWorkerRepository(
        detail: _sampleWorkers.first,
        saveError: Exception('Unexpected failure'),
      );

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Could not save. Please try again.'), findsOneWidget);
    });

    testWidgets('shows load error view when worker cannot be loaded', (
      tester,
    ) async {
      final repository = _FailingGetRepository();

      await tester.pumpWidget(
        _app(
          repository: repository,
          home: const WorkerProfileDetailsPage(workerId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load this worker.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}

class _FailingGetRepository extends FakeWorkerRepository {
  @override
  Future<Worker> get(int id) async {
    throw Exception('Could not load worker');
  }
}

class _FailingListRepository extends FakeWorkerRepository {
  @override
  Future<List<Worker>> list() async {
    throw Exception('Could not load workers');
  }
}
