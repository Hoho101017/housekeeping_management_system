import 'package:housekeeping_management_system/features/workers/data/worker.dart';

enum WorkloadPeriod {
  day('Day'),
  week('Week'),
  month('Month');

  const WorkloadPeriod(this.label);

  final String label;
}

enum WorkloadSortKey {
  completed('Completed'),
  scheduled('Scheduled');

  const WorkloadSortKey(this.label);

  final String label;
}

// Include both first and last day
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// The days covered by [period] around [date]
DateRange rangeFor(WorkloadPeriod period, DateTime date) {
  final d = dateOnly(date);
  switch (period) {
    case WorkloadPeriod.day:
      return DateRange(d, d);
    case WorkloadPeriod.week:
      final monday = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      return DateRange(
        monday,
        DateTime(monday.year, monday.month, monday.day + 6),
      );
    case WorkloadPeriod.month:
      return DateRange(
        DateTime(d.year, d.month, 1),
        DateTime(d.year, d.month + 1, 0),
      );
  }
}

// Moves [date] one [period] back (delta -1) or forward (delta +1)
DateTime shiftDate(WorkloadPeriod period, DateTime date, int delta) {
  final d = dateOnly(date);
  switch (period) {
    case WorkloadPeriod.day:
      return DateTime(d.year, d.month, d.day + delta);
    case WorkloadPeriod.week:
      return DateTime(d.year, d.month, d.day + 7 * delta);
    case WorkloadPeriod.month:
      return DateTime(d.year, d.month + delta, 1);
  }
}

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monthFullNames = [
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

String _dayText(DateTime d) =>
    '${_weekdayNames[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1]}';

/* The date: "Thu 17 Dec 2026" will return
   Week: "Mon 14 Dec – Sun 20 Dec 2026" and
   Month: "December 2026"*/
String formatRange(WorkloadPeriod period, DateRange range) {
  switch (period) {
    case WorkloadPeriod.day:
      return '${_dayText(range.start)} ${range.start.year}';
    case WorkloadPeriod.week:
      final startYear = range.start.year == range.end.year
          ? ''
          : ' ${range.start.year}';
      return '${_dayText(range.start)}$startYear – '
          '${_dayText(range.end)} ${range.end.year}';
    case WorkloadPeriod.month:
      return '${_monthFullNames[range.start.month - 1]} ${range.start.year}';
  }
}

// Weekly working hour limit
const weeklyHoursLimit = 45.0;

// when scheduled + completed hours > 45, return true
bool reachWeeklyLimit(double weeklyHours) => weeklyHours > weeklyHoursLimit;

// Add h to hour number
String formatHours(double hours) {
  if (hours == hours.roundToDouble()) return '${hours.toInt()} h';
  return '${hours.toStringAsFixed(1)} h';
}

// Working hour in the selected period (day, week or month)
class WorkerWorkload {
  const WorkerWorkload({
    required this.workerId,
    required this.name,
    required this.type,
    required this.completedHours,
    required this.scheduledHours,
  });

  final int workerId;
  final String name;
  final WorkerType type;

  // Hours of services that have ended
  final double completedHours;

  // Hours of services that have not yet end
  final double scheduledHours;

  // Total hours
  double get totalHours => completedHours + scheduledHours;

  double hoursFor(WorkloadSortKey key) =>
      key == WorkloadSortKey.completed ? completedHours : scheduledHours;
}

// Sorts by the chosen hours, workers with equal hours will arrange with A-Z.
List<WorkerWorkload> sortWorkloads(
  List<WorkerWorkload> rows,
  WorkloadSortKey key, {
  required bool ascending,
}) {
  final sorted = [...rows];
  sorted.sort((a, b) {
    final byHours = a.hoursFor(key).compareTo(b.hoursFor(key));
    if (byHours != 0) return ascending ? byHours : -byHours;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return sorted;
}
