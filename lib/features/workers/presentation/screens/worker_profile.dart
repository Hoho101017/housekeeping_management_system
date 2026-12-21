/* The worker layout design is similar with customer layout.
   Each worker name is stored in a card and list as a list.
   Admin can view worker profile details by tap on the name card 
   and navigate to the details layout. */

import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/providers/worker_provider.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_detail.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_add.dart';

// Theme colour used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _lightIndigo = Color(0xFFE8EAF6);
const Color _lightYellow = Color(0xFFFFF8E1);
const Color _background = Color(0xFFF5F6FC);
const Color _darkText = Color(0xFF263238);
const Color _greyText = Color(0xFF757B91);

class WorkerProfilePage extends ConsumerWidget {
  const WorkerProfilePage({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(workerListProvider);
    try {
      await ref.read(workerListProvider.future);
    } catch (_) {
      // The error state is shown by the list itself.
    }
  }

  void _openDetails(BuildContext context, Worker worker) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkerProfileDetailsPage(workerId: worker.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workerListProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Worker Profile',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Worker',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const AddWorkerPage()),
              );

              if (result == true) {
                await _refresh(ref);
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: workers.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: _primaryIndigo),
          ),
          error: (_, _) => WorkerLoadErrorView(
            message: 'Could not load workers.',
            onRetry: () => _refresh(ref),
          ),
          data: (items) => RefreshIndicator(
            color: _primaryIndigo,
            onRefresh: () => _refresh(ref),
            child: items.isEmpty
                ? const _EmptyList()
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => WorkerCard(
                      worker: items[index],
                      onTap: () => _openDetails(context, items[index]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// One card per worker: avatar initial, name and phone.
class WorkerCard extends StatelessWidget {
  const WorkerCard({super.key, required this.worker, required this.onTap});

  final Worker worker;
  final VoidCallback onTap;

  String get _initial {
    final name = worker.name.trim();
    if (name.isEmpty) return '?';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: _primaryIndigo.withValues(alpha: 0.08),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _lightIndigo,
                child: Text(
                  _initial,
                  style: const TextStyle(
                    color: _primaryIndigo,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _darkText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${worker.type.label} · ${formatPhone(worker.phone)}',
                      style: const TextStyle(fontSize: 13, color: _greyText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _lightYellow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  workerTypeIcon(worker.type),
                  size: 18,
                  color: _primaryIndigo,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: _greyText),
            ],
          ),
        ),
      ),
    );
  }
}

// Scrollable even the list is empty, so it can enable refresh action
class _EmptyList extends StatelessWidget {
  const _EmptyList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 96),
        Icon(Icons.badge_rounded, size: 56, color: _lightIndigo),
        SizedBox(height: 12),
        Center(
          child: Text(
            'No workers yet.',
            style: TextStyle(fontSize: 15, color: _greyText),
          ),
        ),
      ],
    );
  }
}
