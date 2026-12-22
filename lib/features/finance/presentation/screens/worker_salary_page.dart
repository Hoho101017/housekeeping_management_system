import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/finance/providers/worker_salary_provider.dart';
import 'package:housekeeping_management_system/features/finance/data/worker_salary_repository.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class WorkerSalaryPage extends ConsumerStatefulWidget {
  const WorkerSalaryPage({super.key});

  @override
  ConsumerState<WorkerSalaryPage> createState() => _WorkerSalaryPageState();
}

class _WorkerSalaryPageState extends ConsumerState<WorkerSalaryPage> {
  final _formKey = GlobalKey<FormState>();
  final _dailyRateController = TextEditingController(text: '100');
  final _advanceExpensesController = TextEditingController();
  int? _workerId;
  int _month = DateTime.now().month;
  int _year = DateTime.now().year;

  @override
  void dispose() {
    _dailyRateController.dispose();
    _advanceExpensesController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(workerSalaryProvider.notifier).loadWorkers(),
    );
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    final worker = ref
        .read(workerSalaryProvider)
        .workers
        .firstWhere((w) => w.id == _workerId);
    ref
        .read(workerSalaryProvider.notifier)
        .calculate(
          worker,
          _month,
          _year,
          dailyRate: worker.type == WorkerType.driver
              ? double.parse(_dailyRateController.text.trim())
              : kDriverDailyRate,
          advanceExpenses: worker.type == WorkerType.maid
              ? double.tryParse(_advanceExpensesController.text.trim()) ?? 0
              : 0,
        );
  }

  Future<void> _loadSavedPayInputs() async {
    final workerId = _workerId;
    if (workerId == null) return;

    final month = _month;
    final year = _year;
    final worker = ref
        .read(workerSalaryProvider)
        .workers
        .firstWhere((w) => w.id == workerId);

    try {
      final inputs = await ref
          .read(workerSalaryRepositoryProvider)
          .getMonthlySalaryInputs(workerId, month, year);
      if (!mounted ||
          _workerId != workerId ||
          _month != month ||
          _year != year) {
        return;
      }

      setState(() {
        if (worker.type == WorkerType.driver) {
          _dailyRateController.text = (inputs?.dailyRate ?? kDriverDailyRate)
              .toStringAsFixed(2);
        } else {
          _advanceExpensesController.text =
              inputs?.advanceExpenses?.toStringAsFixed(2) ?? '';
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load saved salary inputs: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workerSalaryProvider);
    final years = List.generate(
      DateTime.now().year - 2022 + 1,
      (i) => 2022 + i,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Worker Salary',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Form(
            key: _formKey,
            child: Column(
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _workerId,
                  decoration: const InputDecoration(
                    labelText: 'Worker',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final w in state.workers)
                      DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          w.type == WorkerType.driver
                              ? '${w.name} (Driver)'
                              : w.name,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _workerId = v;
                      _dailyRateController.text = kDriverDailyRate
                          .toStringAsFixed(2);
                      _advanceExpensesController.clear();
                    });
                    _loadSavedPayInputs();
                  },
                  validator: (v) => v == null ? 'Please select a worker' : null,
                ),
                if (state.workers.any(
                  (worker) =>
                      worker.id == _workerId &&
                      worker.type == WorkerType.driver,
                )) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _dailyRateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Driver daily pay rate (RM)',
                      border: OutlineInputBorder(),
                      prefixText: 'RM ',
                    ),
                    validator: (value) {
                      final rate = double.tryParse(value?.trim() ?? '');
                      if (rate == null || !rate.isFinite || rate <= 0) {
                        return 'Enter a daily rate greater than RM0';
                      }
                      return null;
                    },
                  ),
                ],
                if (state.workers.any(
                  (worker) =>
                      worker.id == _workerId && worker.type == WorkerType.maid,
                )) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _advanceExpensesController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Advance expenses (RM)',
                      helperText:
                          'Leave blank or enter RM0 if there is no advance.',
                      border: OutlineInputBorder(),
                      prefixText: 'RM ',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final advance = double.tryParse(text);
                      if (advance == null || !advance.isFinite || advance < 0) {
                        return 'Enter an advance amount of RM0 or more';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _month,
                  decoration: const InputDecoration(
                    labelText: 'Month',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (var m = 1; m <= 12; m++)
                      DropdownMenuItem(value: m, child: Text(_months[m - 1])),
                  ],
                  onChanged: (v) {
                    setState(() => _month = v!);
                    _loadSavedPayInputs();
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _year,
                  decoration: const InputDecoration(
                    labelText: 'Year',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final y in years)
                      DropdownMenuItem(value: y, child: Text('$y')),
                  ],
                  onChanged: (v) {
                    setState(() => _year = v!);
                    _loadSavedPayInputs();
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: state.loading ? null : _confirm,
                    child: const Text('Calculate & Save'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildResult(state),
        ],
      ),
    );
  }

  Widget _buildResult(WorkerSalaryState state) {
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (state.message != null) return Text(state.message!);
    final r = state.result;
    if (r == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DataTable(
          columns: const [
            DataColumn(
              label: Text(
                ('Item'),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text(
                ('Value'),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              numeric: true,
            ),
          ],
          rows: [
            if (r.type == WorkerType.driver) ...[
              DataRow(
                cells: [
                  const DataCell(Text('Assigned days')),
                  DataCell(Text('${r.totalDays}')),
                ],
              ),
              DataRow(
                cells: [
                  const DataCell(Text('Daily rate (RM)')),
                  DataCell(Text(r.dailyRate!.toStringAsFixed(2))),
                ],
              ),
            ] else ...[
              DataRow(
                cells: [
                  const DataCell(Text('Total jobs')),
                  DataCell(Text('${r.totalJobs}')),
                ],
              ),
              DataRow(
                cells: [
                  const DataCell(Text('Total hours')),
                  DataCell(Text(r.totalHours.toStringAsFixed(1))),
                ],
              ),
              DataRow(
                cells: [
                  const DataCell(Text('Gross salary (RM)')),
                  DataCell(Text(r.grossSalary.toStringAsFixed(2))),
                ],
              ),
              DataRow(
                cells: [
                  const DataCell(Text('Hostel fee deduction (RM)')),
                  DataCell(Text(r.hostelFee.toStringAsFixed(2))),
                ],
              ),
              DataRow(
                cells: [
                  const DataCell(Text('Advance expenses deduction (RM)')),
                  DataCell(Text(r.advanceExpenses.toStringAsFixed(2))),
                ],
              ),
            ],
            DataRow(
              cells: [
                const DataCell(Text('Total salary (RM)')),
                DataCell(Text(r.totalSalary.toStringAsFixed(2))),
              ],
            ),
          ],
        ),
        if (r.jobsMissingHours > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${r.jobsMissingHours} job(s) have no hours recorded and '
                    'are counted as 0 hours.',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
