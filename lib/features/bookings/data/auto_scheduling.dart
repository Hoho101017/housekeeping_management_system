import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AutoSchedulingService {
  // Access Supabase only when database operations are required.
  SupabaseClient get _supabase => Supabase.instance.client;

  // Create BookingRepository only when worker operations are required.
  BookingRepository? _bookingRepositoryInstance;

  BookingRepository get _bookingRepository =>
      _bookingRepositoryInstance ??= BookingRepository();

  // Get the selected regular customer's details
  // customer ID obtained from previous page
  Future<Map<String, dynamic>> getRegularCustomerDetails(int customerId) async {
    final response = await _supabase
        .from('Regular_Customer')
        .select('''
          Customer_ID,
          Service_Frequency,
          Preferred_Day,
          Preferred_Time,
          Special_Request,
          Default_Price,
          Customer (
            Customer_Name,
            Customer_Address
          )
        ''')
        .eq('Customer_ID', customerId)
        .maybeSingle(); //return at most one matching record from database

    if (response == null) {
      throw Exception('Regular customer information not found.');
    }

    return Map<String, dynamic>.from(response);
  }

  // Check active status of auto schedule function
  Future<String?> getActiveScheduleId(int customerId) async {
    final today = _formatDate(DateTime.now());

    final response = await _supabase
        .from('Booking')
        .select('Auto_Schedule_ID')
        .eq('Customer_ID', customerId)
        //Auto schedule is active if its id is not null
        .not('Auto_Schedule_ID', 'is', null)
        .gte('Service_Date', today)
        .order('Service_Date', ascending: true)
        .limit(1);

    if (response.isEmpty) {
      return null;
    }

    return response.first['Auto_Schedule_ID']?.toString();
  }

  // Activate Auto Scheduling
  Future<AutoScheduleResult> activateSchedule({
    required int customerId,
    required DateTime startDate,
  }) async {
    // Retrieve customer information directly from Supabase
    final regularCustomer = await getRegularCustomerDetails(customerId);
    final customer = _getCustomerData(regularCustomer);

    final frequency = (regularCustomer['Service_Frequency'] ?? '')
        .toString()
        .trim();

    final preferredDay = (regularCustomer['Preferred_Day'] ?? '')
        .toString()
        .trim();

    final preferredTime = (regularCustomer['Preferred_Time'] ?? '')
        .toString()
        .trim();

    //special price given to the regular customer
    final price = _toDouble(regularCustomer['Default_Price']);

    final serviceAddress = (customer['Customer_Address'] ?? '').toString();

    if (preferredDay.isEmpty) {
      throw Exception('Customer preferred day is missing.');
    }

    if (!_isValidServiceTime(preferredTime)) {
      throw Exception(
        'Invalid preferred time: $preferredTime. '
        'Expected format such as 14:00-17:00.',
      );
    }

    if (price == null) {
      throw Exception('Customer default price is invalid.');
    }

    if (serviceAddress.isEmpty) {
      throw Exception('Customer address is missing.');
    }

    // Generate booking dates within the 3 months
    final bookingDates = generateBookingDates(
      startDate: startDate,
      preferredDay: preferredDay,
      frequency: frequency,
    );

    if (bookingDates.isEmpty) {
      throw Exception('No booking dates could be generated.');
    }

    // Check all conflicts before creating any records
    // Check whether the customer already has overlapping bookings
    final conflicts = await _findConflicts(
      customerId: customerId,
      bookingDates: bookingDates,
      preferredTime: preferredTime,
    );

    if (conflicts.isNotEmpty) {
      throw AutoScheduleConflictException(conflicts);
    }

    // Check whether at least one active worker is available
    // for every generated booking date
    final unavailableDates = await _findWorkerAvailabilityConflicts(
      bookingDates: bookingDates,
      preferredTime: preferredTime,
    );

    if (unavailableDates.isNotEmpty) {
      throw AutoScheduleWorkerAvailabilityException(
        unavailableDates,
        preferredTime,
      );
    }

    // Generate one ID for this activation.
    final scheduleId = await _generateAutoScheduleId();

    final createdPaymentIds = <dynamic>[];
    final createdBookingIds = <dynamic>[];

    try {
      for (final date in bookingDates) {
        // Create payment record
        final paymentResponse = await _supabase
            .from('Payment')
            .insert({
              //default status for auto scheduling is unpaid
              'Payment_Status': 'Unpaid',
              'Payment_Date': null,
              'Payment_Method': null,
            })
            .select('Payment_ID')
            .single();

        final paymentId = paymentResponse['Payment_ID'];

        createdPaymentIds.add(paymentId);

        // Create booking record
        final bookingResponse = await _supabase
            .from('Booking')
            .insert({
              'Customer_ID': customerId,
              'Auto_Schedule_ID': scheduleId,
              'Payment_ID': paymentId,
              'Service_Date': _formatDate(date),
              'Service_Time': preferredTime,
              'Service_Price': price,
              'Service_Address': serviceAddress,
              'Additional_Notes': regularCustomer['Special_Request'],
            })
            .select('Booking_ID')
            .single();

        createdBookingIds.add(bookingResponse['Booking_ID']);
      }

      return AutoScheduleResult(
        scheduleId: scheduleId,
        bookingCount: bookingDates.length,
        bookingDates: bookingDates,
      );
    } catch (e) {
      // Rollback if insertion fails
      try {
        if (createdBookingIds.isNotEmpty) {
          await _supabase
              .from('Booking')
              .delete()
              .inFilter('Booking_ID', createdBookingIds);
        }

        if (createdPaymentIds.isNotEmpty) {
          await _supabase
              .from('Payment')
              .delete()
              .inFilter('Payment_ID', createdPaymentIds);
        }
      } catch (_) {
        // Keep the original error
      }

      throw Exception('Failed to activate auto scheduling: $e');
    }
  }

  // Generate booking dates based on regular customer's preferred day
  List<DateTime> generateBookingDates({
    required DateTime startDate,
    required String preferredDay,
    required String frequency,
  }) {
    final weekday = _getWeekdayNumber(preferredDay);

    if (weekday == null) {
      throw Exception('Invalid preferred day: $preferredDay');
    }

    final firstDate = _nextPreferredDay(startDate, weekday);

    // End date is two calendar months after start date
    final endDate = _addMonthsClamped(startDate, 2);

    final dates = <DateTime>[];

    switch (frequency) {
      // After 7 days
      case 'Weekly':
        var date = firstDate;

        while (!date.isAfter(endDate)) {
          dates.add(date);
          date = date.add(const Duration(days: 7));
        }
        break;

      // After 14 days
      case 'Every 2 Weeks':
        var date = firstDate;

        while (!date.isAfter(endDate)) {
          dates.add(date);
          date = date.add(const Duration(days: 14));
        }
        break;

      // once every month
      case 'Monthly':
        dates.addAll(
          _generateMonthlyDates(
            firstDate: firstDate,
            endDate: endDate,
            weekday: weekday,
            monthInterval: 1,
          ),
        );
        break;

      // After 2 months
      case 'Every 2 Months':
        dates.addAll(
          _generateMonthlyDates(
            firstDate: firstDate,
            endDate: endDate,
            weekday: weekday,
            monthInterval: 2,
          ),
        );
        break;

      default:
        throw Exception('Unsupported service frequency: $frequency');
    }

    return dates;
  }

  // Generate monthly booking dates
  List<DateTime> _generateMonthlyDates({
    required DateTime firstDate,
    required DateTime endDate,
    required int weekday,
    required int monthInterval,
  }) {
    final dates = <DateTime>[];

    // Preserve the weekday occurrence
    // Example: third Monday in this month and also remains third Monday next month
    final ordinal = ((firstDate.day - 1) ~/ 7) + 1;

    var monthDate = DateTime(firstDate.year, firstDate.month, 1);

    while (!monthDate.isAfter(endDate)) {
      final bookingDate = _getNthWeekday(
        monthDate.year,
        monthDate.month,
        weekday,
        ordinal,
      );

      if (bookingDate != null &&
          !bookingDate.isBefore(firstDate) &&
          !bookingDate.isAfter(endDate)) {
        dates.add(bookingDate);
      }

      monthDate = DateTime(monthDate.year, monthDate.month + monthInterval, 1);
    }

    return dates;
  }

  //Get the nth weekday of a month
  DateTime? _getNthWeekday(
    int year,
    int month,
    int weekday, //preferred day of the customer
    int ordinal,
  ) {
    final firstDay = DateTime(year, month, 1); //1 is first day of the month

    /*This calculates how many days we need to move forward from the first day
    of the month to reach the first occurrence of the required weekday.*/
    final offset = (weekday - firstDay.weekday + 7) % 7;

    // Calculate the service date
    final day = 1 + offset + ((ordinal - 1) * 7);

    final result = DateTime(year, month, day);

    if (result.month != month) {
      return null;
    }

    return result;
  }

  // Find booking conflict
  Future<List<AutoScheduleConflict>> _findConflicts({
    required int customerId,
    required List<DateTime> bookingDates,
    required String preferredTime,
  }) async {
    final conflicts = <AutoScheduleConflict>[];

    final startDate = _formatDate(bookingDates.first);
    final endDate = _formatDate(bookingDates.last);

    // Retrieve existing booking within the date range
    final response = await _supabase
        .from('Booking')
        .select('Booking_ID, Service_Date, Service_Time')
        .eq('Customer_ID', customerId)
        .gte('Service_Date', startDate) //greater or equal to
        .lte('Service_Date', endDate); //less than or equal to

    final existingBookings = response
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    final newRange = _parseServiceTime(preferredTime);

    for (final date in bookingDates) {
      final dateString = _formatDate(date);

      for (final booking in existingBookings) {
        if (booking['Service_Date'].toString() != dateString) {
          continue;
        }

        final existingTime = booking['Service_Time']?.toString() ?? '';

        if (!_isValidServiceTime(existingTime)) {
          continue;
        }

        final existingRange = _parseServiceTime(existingTime);

        // Check against the booking time to prevent overlapping booking
        final overlaps =
            newRange.start < existingRange.end &&
            newRange.end > existingRange.start;

        if (overlaps) {
          conflicts.add(
            AutoScheduleConflict(
              date: date,
              existingBookingId: booking['Booking_ID'],
              existingServiceTime: existingTime,
              requestedServiceTime: preferredTime,
            ),
          );
        }
      }
    }

    return conflicts;
  }

  // Check whether at least one active worker is available
  // for every generated booking date
  Future<List<DateTime>> _findWorkerAvailabilityConflicts({
    required List<DateTime> bookingDates,
    required String preferredTime,
  }) async {
    final unavailableDates = <DateTime>[];

    // Retrieve workers for assignment
    final allWorkers = await _bookingRepository.getWorkers();

    // Only active workers can be assigned to bookings
    final activeWorkers = allWorkers.where((worker) {
      return worker['Is_Active'] == true;
    }).toList();

    // No active workers means no worker is available
    if (activeWorkers.isEmpty) {
      return List<DateTime>.from(bookingDates);
    }

    // Check worker availability for every generated booking date
    for (final date in bookingDates) {
      var hasAvailableWorker = false;

      for (final worker in activeWorkers) {
        final workerId = (worker['Worker_ID'] as num).toInt();

        final available = await _bookingRepository.isWorkerAvailable(
          workerId: workerId,
          serviceDate: date,
          serviceTime: preferredTime,
        );

        if (available) {
          hasAvailableWorker = true;
          break;
        }
      }

      // Record the date if no active worker is available
      if (!hasAvailableWorker) {
        unavailableDates.add(date);
      }
    }

    return unavailableDates;
  }

  // Deactivate auto scheduling
  Future<int> deactivateSchedule(String scheduleId) async {
    final today = _formatDate(DateTime.now());

    // Get future bookings for this schedule
    final response = await _supabase
        .from('Booking')
        .select('Booking_ID, Payment_ID')
        .eq('Auto_Schedule_ID', scheduleId)
        .gte('Service_Date', today);

    if (response.isEmpty) {
      return 0;
    }

    final bookingIds = <dynamic>[];
    final paymentIds = <dynamic>[];

    for (final item in response) {
      final bookingId = item['Booking_ID'];
      final paymentId = item['Payment_ID'];

      if (bookingId != null) {
        bookingIds.add(bookingId);
      }

      if (paymentId != null) {
        paymentIds.add(paymentId);
      }
    }

    // Delete assignments before deleting bookings
    if (bookingIds.isNotEmpty) {
      await _supabase
          .from('Assignment')
          .delete()
          .inFilter('Booking_ID', bookingIds);
    }

    // Retrieve unpaid payment IDs only
    final unpaidPaymentIds = <dynamic>[];

    if (paymentIds.isNotEmpty) {
      final paymentResponse = await _supabase
          .from('Payment')
          .select('Payment_ID')
          .inFilter('Payment_ID', paymentIds)
          .eq('Payment_Status', 'Unpaid');

      for (final payment in paymentResponse) {
        unpaidPaymentIds.add(payment['Payment_ID']);
      }
    }

    // Delete future bookings
    if (bookingIds.isNotEmpty) {
      await _supabase
          .from('Booking')
          .delete()
          .inFilter('Booking_ID', bookingIds);
    }

    // Delete unpaid payments only
    // Paid payment records remain in the database
    if (unpaidPaymentIds.isNotEmpty) {
      await _supabase
          .from('Payment')
          .delete()
          .inFilter('Payment_ID', unpaidPaymentIds);
    }

    return bookingIds.length;
  }

  // Generate auto schedule ID
  Future<String> _generateAutoScheduleId() async {
    final response = await _supabase
        .from('Booking')
        .select('Auto_Schedule_ID')
        .not('Auto_Schedule_ID', 'is', null);

    var highestNumber = 0;

    for (final item in response) {
      final id = item['Auto_Schedule_ID']?.toString() ?? '';

      //Generate ID with AS
      final match = RegExp(r'^AS(\d+)$').firstMatch(id);

      if (match != null) {
        final number = int.tryParse(match.group(1)!) ?? 0;

        if (number > highestNumber) {
          highestNumber = number;
        }
      }
    }

    // Apply auto increment for the ID
    return 'AS${highestNumber + 1}';
  }

  // Helper Methods
  /* Retrieve and extract the customer's information from
  the Customer relationship inside a regularCustomer record.*/
  Map<String, dynamic> _getCustomerData(Map<String, dynamic> regularCustomer) {
    final customer = regularCustomer['Customer'];

    if (customer is Map) {
      return Map<String, dynamic>.from(customer);
    }

    if (customer is List && customer.isNotEmpty) {
      if (customer.first is Map) {
        return Map<String, dynamic>.from(customer.first);
      }
    }

    return {};
  }

  int? _getWeekdayNumber(String day) {
    switch (day.trim().toLowerCase()) {
      case 'monday':
        return DateTime.monday;
      case 'tuesday':
        return DateTime.tuesday;
      case 'wednesday':
        return DateTime.wednesday;
      case 'thursday':
        return DateTime.thursday;
      case 'friday':
        return DateTime.friday;
      case 'saturday':
        return DateTime.saturday;
      case 'sunday':
        return DateTime.sunday;
      default:
        return null;
    }
  }

  DateTime _nextPreferredDay(DateTime date, int preferredWeekday) {
    final currentDate = DateTime(date.year, date.month, date.day);

    final difference = (preferredWeekday - currentDate.weekday + 7) % 7;

    return currentDate.add(Duration(days: difference));
  }

  DateTime _addMonthsClamped(DateTime date, int months) {
    final targetMonth = DateTime(date.year, date.month + months, 1);

    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;

    return DateTime(
      targetMonth.year,
      targetMonth.month,
      date.day > lastDay ? lastDay : date.day,
    );
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(
      4,
      '0',
    ); //ensure year has 4 digits

    final month = date.month.toString().padLeft(
      2,
      '0',
    ); //ensure month has 2 digits

    final day = date.day.toString().padLeft(2, '0'); //ensure day has 2 digits

    return '$year-$month-$day';
  }

  // Check time format (correct format is 14:00-17:00)
  bool _isValidServiceTime(String value) {
    try {
      _parseServiceTime(value);
      return true;
    } catch (_) {
      return false;
    }
  }

  // Convert service time into start and end minutes.
  ({int start, int end}) _parseServiceTime(String value) {
    final times = value.split('-');

    if (times.length != 2) {
      throw FormatException('Invalid service time format. Use HH:mm-HH:mm.');
    }

    int convertToMinutes(String time) {
      final parts = time.trim().split(':');

      if (parts.length != 2) {
        throw FormatException('Invalid time format: $time');
      }

      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);

      if (hour == null ||
          minute == null ||
          hour < 0 ||
          hour > 23 ||
          minute < 0 ||
          minute > 59) {
        throw FormatException('Invalid time: $time');
      }

      return hour * 60 + minute;
    }

    final start = convertToMinutes(times[0]);
    final end = convertToMinutes(times[1]);

    if (end <= start) {
      throw ArgumentError('End time must be later than start time.');
    }

    return (start: start, end: end);
  }

  double? _toDouble(dynamic value) {
    if (value == null) return null;

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }
}

class AutoScheduleResult {
  final String scheduleId;
  final int bookingCount;
  final List<DateTime> bookingDates;

  AutoScheduleResult({
    required this.scheduleId,
    required this.bookingCount,
    required this.bookingDates,
  });
}

class AutoScheduleConflict {
  final DateTime date;
  final dynamic existingBookingId;
  final String existingServiceTime;
  final String requestedServiceTime;

  AutoScheduleConflict({
    required this.date,
    required this.existingBookingId,
    required this.existingServiceTime,
    required this.requestedServiceTime,
  });
}

class AutoScheduleConflictException implements Exception {
  final List<AutoScheduleConflict> conflicts;

  AutoScheduleConflictException(this.conflicts);

  @override
  String toString() {
    return 'Auto scheduling has ${conflicts.length} booking conflict(s).';
  }
}

class AutoScheduleWorkerAvailabilityException implements Exception {
  final List<DateTime> unavailableDates;
  final String requestedServiceTime;

  AutoScheduleWorkerAvailabilityException(
    this.unavailableDates,
    this.requestedServiceTime,
  );

  @override
  String toString() {
    final dates = unavailableDates
        .map(
          (date) =>
              '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/'
              '${date.year}',
        )
        .join(', ');

    return 'No available workers for the requested service time '
        '($requestedServiceTime) on: $dates.';
  }
}

final autoSchedulingServiceProvider = Provider<AutoSchedulingService>(
  (ref) => AutoSchedulingService(),
);
