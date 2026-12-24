import 'package:housekeeping_management_system/features/bookings/data/auto_scheduling.dart';

class FakeAutoSchedulingService extends AutoSchedulingService {
  String? activeScheduleId;

  bool failActivation = false;
  bool failDeactivation = false;

  int activationCalls = 0;
  int deactivationCalls = 0;
  int statusCalls = 0;

  DateTime? lastStartDate;
  int? lastCustomerId;
  String? lastDeactivatedScheduleId;

  @override
  Future<String?> getActiveScheduleId(int customerId) async {
    statusCalls++;
    return activeScheduleId;
  }

  @override
  Future<AutoScheduleResult> activateSchedule({
    required int customerId,
    required DateTime startDate,
  }) async {
    activationCalls++;

    lastCustomerId = customerId;
    lastStartDate = startDate;

    if (failActivation) {
      throw Exception('Simulated activation failure');
    }

    activeScheduleId = 'AS1';

    return AutoScheduleResult(
      scheduleId: 'AS1',
      bookingCount: 3,
      bookingDates: [
        startDate,
        startDate.add(const Duration(days: 7)),
        startDate.add(const Duration(days: 14)),
      ],
    );
  }

  @override
  Future<int> deactivateSchedule(String scheduleId) async {
    deactivationCalls++;
    lastDeactivatedScheduleId = scheduleId;

    if (failDeactivation) {
      throw Exception('Simulated deactivation failure');
    }

    activeScheduleId = null;

    return 3;
  }
}
