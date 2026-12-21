import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_detail.dart';

import 'package:housekeeping_management_system/features/workload/providers/workload_provider.dart';
import 'package:housekeeping_management_system/features/workload/data/workload.dart';

// Theme colour used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _darkIndigo = AppColors.darkIndigo;
const Color _lightIndigo = Color(0xFFE8EAF6);
const Color _lightYellow = Color(0xFFFFF8E1);
const Color _background = Color(0xFFF5F6FC);
const Color _darkText = Color(0xFF263238);
const Color _greyText = Color(0xFF757B91);
const Color _alertText = Color(0xFFB3261E);
const Color _alertBackground = Color(0xFFFDECEA);


/* Worker Workload: how many hours each worker has completed and has 
   scheduled in the chosen day, week or month*/
class WorkerWorkloadPage extends ConsumerWidget {
  const WorkerWorkloadPage({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(workloadRowsForProvider);
    try {
      await ref.read(workloadRowsProvider.future);
    } catch (_) {
      // The error state is shown by the list itself.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(visibleWorkloadProvider);

    // FR-SUS-01: hours per worker in the whole week around the selected date
    final weekly = ref.watch(weeklyHoursProvider);
    final weekRange = ref.watch(workloadWeekRangeProvider);
    final weeklyHours = weekly.maybeWhen(
      data: (hours) => hours,
      orElse: () => const <int, double>{},
    );
    final overworkedCount = weeklyHours.values.where(reachWeeklyLimit).length;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        // Inherit the global AppBarTheme, just like Booking Schedule.
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Worker Workload',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: _primaryIndigo,
          onRefresh: () => _refresh(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const _PeriodCard(),
              const SizedBox(height: 12),
              const _SortFilterCard(),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Completed: services that have ended. '
                  'Scheduled: services not ended yet.',
                  style: TextStyle(fontSize: 12, color: _greyText),
                ),
              ),
              const SizedBox(height: 12),
              if (overworkedCount > 0) ...[
                _Notice(
                  alert: true,
                  message:
                      '$overworkedCount '
                      '${overworkedCount == 1 ? 'worker is' : 'workers are'} '
                      'at or above ${formatHours(weeklyHoursLimit)} in the '
                      'week ${formatRange(WorkloadPeriod.week, weekRange)}.',
                ),
                const SizedBox(height: 12),
              ] else if (weekly.hasError) ...[
                const _Notice(
                  alert: false,
                  message:
                      'Weekly hours could not be checked, so overwork '
                      'flags may be missing. Pull down to retry.',
                ),
                const SizedBox(height: 12),
              ],
              rows.when(
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: _primaryIndigo),
                  ),
                ),
                error: (_, _) => Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: WorkerLoadErrorView(
                    message: 'Could not load the workload.',
                    onRetry: () => _refresh(ref),
                  ),
                ),
                data: (items) => items.isEmpty
                    ? const _EmptyState()
                    : Column(
                        children: [
                          for (final row in items) ...[
                            _WorkloadCard(
                              row,
                              weeklyHours: weeklyHours[row.workerId],
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Period card
/// Day / Week / Month buttons, previous / next, calendar and Today
class _PeriodCard extends ConsumerWidget {
  const _PeriodCard();

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref,
    DateTime current,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme
              .copyWith(primary: _primaryIndigo),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      ref.read(workloadControlsProvider.notifier).setDate(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controls = ref.watch(workloadControlsProvider);
    final notifier = ref.read(workloadControlsProvider.notifier);
    final range = ref.watch(workloadRangeProvider);
    final showingToday = rangeFor(controls.period, DateTime.now()) == range;

    return _WhiteCard(
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<WorkloadPeriod>(
              style: _segmentedStyle(),
              showSelectedIcon: false,
              segments: [
                for (final p in WorkloadPeriod.values)
                  ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {controls.period},
              onSelectionChanged: (s) => notifier.setPeriod(s.first),
            ),
          ),
          const SizedBox(height: 8),
      // Date navigation row with Today button.
          // Date navigation row.
          Row(
            children: [
              // Previous button.
              IconButton(
                tooltip: 'Previous ${controls.period.label.toLowerCase()}',
                icon: const Icon(
                  Icons.chevron_left_rounded,
                  color: _primaryIndigo,
                ),
                onPressed: () => notifier.shift(-1),
              ),

              // Selected date.
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _pickDate(context, ref, controls.date),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          size: 18,
                          color: _primaryIndigo,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            formatRange(controls.period, range),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: _darkText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Next button.
              IconButton(
                tooltip: 'Next ${controls.period.label.toLowerCase()}',
                icon: const Icon(
                  Icons.chevron_right_rounded,
                  color: _primaryIndigo,
                ),
                onPressed: () => notifier.shift(1),
              ),
            ],
          ),

          const SizedBox(height: 4),

          // Today button: occupy the full width and align to the center.
          if (!showingToday)
            SizedBox(
              width: double.infinity,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: _primaryIndigo,
                    ),
                    onPressed: notifier.today,
                    icon: const Icon(Icons.today_rounded, size: 18),
                    label: const Text('Today'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );      // Close _WhiteCard

  }
}
// sort and filter card

class _SortFilterCard extends ConsumerWidget {
  const _SortFilterCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controls = ref.watch(workloadControlsProvider);
    final notifier = ref.read(workloadControlsProvider.notifier);

    return _WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Label('Sort by'),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<WorkloadSortKey>(
              style: _segmentedStyle(),
              showSelectedIcon: false,
              segments: [
                for (final key in WorkloadSortKey.values)
                  ButtonSegment(value: key, label: Text(key.label)),
              ],
              selected: {controls.sortKey},
              onSelectionChanged: (s) => notifier.setSortKey(s.first),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: _lightIndigo,
                foregroundColor: _primaryIndigo,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: notifier.toggleDirection,
              icon: Icon(
                controls.ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 18,
              ),
              label: Text(
                controls.ascending ? 'Order: Least first' : 'Order: Most first',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _Label('Worker type'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _OptionChip(
                label: 'All',
                selected: controls.typeFilter == null,
                onTap: () => notifier.setTypeFilter(null),
              ),
              for (final type in WorkerType.values)
                _OptionChip(
                  label: type.label,
                  icon: workerTypeIcon(type),
                  selected: controls.typeFilter == type,
                  onTap: () => notifier.setTypeFilter(type),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/* Button style of Day/ Week/ Month and Completed/Scheduled */
ButtonStyle _segmentedStyle() => SegmentedButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: _primaryIndigo,
  selectedBackgroundColor: _primaryIndigo,
  selectedForegroundColor: Colors.white,
);

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : _primaryIndigo;
    return ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 18, color: foreground),
      label: Text(label),
      labelStyle: TextStyle(color: foreground, fontWeight: FontWeight.w600),
      selected: selected,
      showCheckmark: false,
      selectedColor: _primaryIndigo,
      backgroundColor: _background,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (_) => onTap(),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.bold,
      color: _greyText,
    ),
  );
}

// worker card
// display worker name type and hours figure
class _WorkloadCard extends StatelessWidget {
  const _WorkloadCard(this.row, {this.weeklyHours});

  final WorkerWorkload row;

  // Hours in the whole week (completed + scheduled); null while unknown.
  final double? weeklyHours;

  bool get _overworked {
    final hours = weeklyHours;
    return hours != null && reachWeeklyLimit(hours);
  }

  String get _initial {
    final name = row.name.trim();
    if (name.isEmpty) return '?';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return _WhiteCard(
      highlight: _overworked,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      row.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _darkText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          workerTypeIcon(row.type),
                          size: 14,
                          color: _greyText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          row.type.label,
                          style: const TextStyle(
                            fontSize: 12,
                            color: _greyText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _HoursPill(
                    label: 'Completed',
                    hours: row.completedHours,
                    background: _lightIndigo,
                    foreground: _primaryIndigo,
                  ),
                  const SizedBox(height: 6),
                  _HoursPill(
                    label: 'Scheduled',
                    hours: row.scheduledHours,
                    background: _lightYellow,
                    foreground: _darkIndigo,
                  ),
                ],
              ),
            ],
          ),
          if (_overworked) ...[
            const SizedBox(height: 10),
            _OverworkTag(hours: weeklyHours!),
          ],
        ],
      ),
    );
  }
}

// Overwork risk: display work hours and the limit of working hour (45h)
class _OverworkTag extends StatelessWidget {
  const _OverworkTag({required this.hours});

  final double hours;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _alertBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: _alertText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Overwork risk: ${formatHours(hours)} this week '
              '(limit ${formatHours(weeklyHoursLimit)})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _alertText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Message box above the list: red for a real alert, yellow for information.
class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.alert});

  final String message;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final color = alert ? _alertText : _darkIndigo;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alert ? _alertBackground : _lightYellow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            alert ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: alert ? FontWeight.bold : FontWeight.normal,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoursPill extends StatelessWidget {
  const _HoursPill({
    required this.label,
    required this.hours,
    required this.background,
    required this.foreground,
  });

  final String label;
  final double hours;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label ${formatHours(hours)}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: foreground,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.work_history_rounded, size: 56, color: _lightIndigo),
          SizedBox(height: 12),
          Text(
            'No workers to show.',
            style: TextStyle(fontSize: 15, color: _greyText),
          ),
        ],
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child, this.highlight = false});

  final Widget child;

  // Red outline, used for a worker who reached the weekly limit
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: _primaryIndigo.withValues(alpha: 0.08),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: highlight
            ? const BorderSide(color: _alertText, width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}
