import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workload/data/workload.dart';

class WorkloadRepository {
  WorkloadRepository(this._client);

  final SupabaseClient _client;

  // One row per worker (worker wil no schedule will return 0 hours).
  Future<List<WorkerWorkload>> workload(DateRange range) async {
    final result = await _client.rpc(
      'get_worker_workload',
      params: {'p_start': _sqlDate(range.start), 'p_end': _sqlDate(range.end)},
    );
    final rows = (result as List).cast<Map<String, dynamic>>();
    return rows.map(_fromRow).toList();
  }
}

// yyyy-mm-dd format
String _sqlDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

WorkerWorkload _fromRow(Map<String, dynamic> row) {
  return WorkerWorkload(
    workerId: (row['Worker_ID'] as num).toInt(),
    name: row['Worker_Name'] as String,
    type: WorkerType.fromLabel(row['Worker_Type'] as String),
    completedHours: (row['Completed_Hours'] as num?)?.toDouble() ?? 0,
    scheduledHours: (row['Scheduled_Hours'] as num?)?.toDouble() ?? 0,
  );
}
