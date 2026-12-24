import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/features/finance/data/worker_salary_repository.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/worker_salary_page.dart';
import 'package:housekeeping_management_system/features/finance/providers/worker_salary_provider.dart';
import 'package:housekeeping_management_system/features/workers/data/worker.dart'
    as worker_model;
import 'package:housekeeping_management_system/features/workers/data/worker_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_INTEGRATION_URL');
const _supabaseKey = String.fromEnvironment(
  'SUPABASE_INTEGRATION_SERVICE_ROLE_KEY',
);
final _supabaseHost = Uri.tryParse(_supabaseUrl)?.host;
final _localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
final _skipReason = _supabaseUrl.isEmpty || _supabaseKey.isEmpty
    ? 'Pass local Supabase credentials with --dart-define.'
    : !_localHosts.contains(_supabaseHost)
    ? 'Integration tests are restricted to local Supabase hosts.'
    : null;

SupabaseClient _createClient() {
  if (_supabaseUrl.isEmpty ||
      _supabaseKey.isEmpty ||
      !_localHosts.contains(_supabaseHost)) {
    throw StateError('A local Supabase integration environment is required.');
  }
  return SupabaseClient(
    _supabaseUrl,
    _supabaseKey,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

Future<WorkerOption> _insertMaid(SupabaseClient client) async {
  final unique = DateTime.now().microsecondsSinceEpoch;
  final suffix = (unique % 10000000).toString().padLeft(7, '0');
  final worker = worker_model.Worker(
    id: 0,
    name: 'Salary Integration $unique',
    phone: '019$suffix',
    type: worker_model.WorkerType.maid,
  );
  final id = await WorkerRepository(client).add(worker);
  return WorkerOption(id: id, name: worker.name, type: WorkerType.maid);
}

Future<void> _pumpSalaryPage(WidgetTester tester, SupabaseClient client) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        workerSalaryRepositoryProvider.overrideWithValue(
          WorkerSalaryRepository(client),
        ),
      ],
      child: const MaterialApp(home: WorkerSalaryPage()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectMaid(WidgetTester tester, String name) async {
  await tester.tap(find.byType(DropdownButtonFormField<int>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('worker salary page loads a worker created in Supabase', (
    tester,
  ) async {
    final client = _createClient();
    int? workerId;
    addTearDown(() async {
      final id = workerId;
      if (id != null) {
        await client.from('Worker').delete().eq('Worker_ID', id);
      }
      await client.dispose();
    });

    final worker = await _insertMaid(client);
    workerId = worker.id;
    await _pumpSalaryPage(tester, client);

    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();

    expect(find.text(worker.name), findsOneWidget);
  }, skip: _skipReason != null);

  testWidgets('worker salary page saves no-job pay inputs to Supabase', (
    tester,
  ) async {
    final client = _createClient();
    int? workerId;
    addTearDown(() async {
      final id = workerId;
      if (id != null) {
        await client.from('Monthly_Salary').delete().eq('Worker_ID', id);
        await client.from('Worker').delete().eq('Worker_ID', id);
      }
      await client.dispose();
    });

    final worker = await _insertMaid(client);
    workerId = worker.id;
    await _pumpSalaryPage(tester, client);
    await _selectMaid(tester, worker.name);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Advance expenses (RM)'),
      '12.50',
    );

    final calculateButton = find.widgetWithText(
      FilledButton,
      'Calculate & Save',
    );
    await tester.ensureVisible(calculateButton);
    await tester.tap(calculateButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Pay inputs saved. No completed jobs were recorded for this worker in that month.',
      ),
      findsOneWidget,
    );

    final now = DateTime.now();
    final row = await client
        .from('Monthly_Salary')
        .select(
          'Total_Job, Gross_Salary, Total_Salary, Hostel_Fee, '
          'Advance_Expenses, Hourly_Rate',
        )
        .eq('Worker_ID', worker.id)
        .eq('Salary_Month', '${now.month}')
        .eq('Salary_Year', now.year)
        .single();

    expect(row['Total_Job'], isNull);
    expect(row['Gross_Salary'], isNull);
    expect(row['Total_Salary'], isNull);
    expect((row['Hostel_Fee'] as num).toDouble(), 80);
    expect((row['Advance_Expenses'] as num).toDouble(), 12.5);
    expect((row['Hourly_Rate'] as num).toDouble(), 8.75);
  }, skip: _skipReason != null);
}
