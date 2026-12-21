import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/worker.dart';
import '../data/worker_repository.dart';

final workerRepositoryProvider = Provider<WorkerRepository>(
  (ref) => WorkerRepository(Supabase.instance.client),
);

final workerListProvider = FutureProvider<List<Worker>>(
  (ref) => ref.watch(workerRepositoryProvider).list(),
);

final workerDetailProvider = FutureProvider.family<Worker, int>((ref, id) {
  return ref.watch(workerRepositoryProvider).get(id);
});
