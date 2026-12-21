import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';

class BookingRepository {
  //Initialise a Supabase client
  //App can communicate with the Supabase backend
  final SupabaseClient _supabase = Supabase.instance.client;

  // Retrieve all bookings with customer and worker information from Supabase
  Future<List<Booking>> getBookings() async {
    final response = await _supabase
        .from('Booking')
        .select('''
          *,
          Customer (
            Customer_Name,
            Customer_Phone
          ),
          
          Payment (
            Payment_Status
            ),
            
          Assignment (
            Worker_ID,
            Assignment_Hours,
            Worker (
              Worker_Name,
              Worker_Type
            )
          )
        ''')
        .order('Service_Date');

    return (response as List).map((item) => Booking.fromMap(item)).toList();
  }

  // Retrieve customers for the booking form
  Future<List<Map<String, dynamic>>> getCustomers() async {
    final response = await _supabase
        .from('Customer')
        .select('Customer_ID, Customer_Name, Customer_Phone, Customer_Address')
        .order('Customer_Name');

    //Convert response into a list of maps
    return List<Map<String, dynamic>>.from(response);
  }

  // Retrieve regular customers for automatic scheduling
  Future<List<Map<String, dynamic>>> getRegularCustomers() async {
    final response = await _supabase
        .from('Regular_Customer')
        .select(
          'Customer_ID, Customer(Customer_Name), Service_Frequency, '
          'Preferred_Day, Preferred_Time, Special_Request, Default_Price',
        );

    return List<Map<String, dynamic>>.from(response);
  }

  // Retrieve active workers for assignment
  Future<List<Map<String, dynamic>>> getWorkers() async {
    final response = await _supabase
        .from('Worker')
        .select('Worker_ID, Worker_Name, Worker_Phone, Worker_Type, Is_Active')
        .eq('Is_Active', true)
        .order('Worker_Name');

    return List<Map<String, dynamic>>.from(response);
  }

  // Retrieve driver names assigned to bookings on a specific date
  Future<List<String>> getDriverNamesByDate(DateTime serviceDate) async {
    final dateString = serviceDate.toIso8601String().split('T').first;

    // Retrieve bookings on the selected date,
    // together with their assignments and assigned workers.
    final response = await _supabase
        .from('Booking')
        .select('''
        Booking_ID,
        Service_Date,
        Assignment (
          Worker (
            Worker_Name,
            Worker_Type
          )
        )
      ''')
        .eq('Service_Date', dateString);

    final driverNames = <String>{};

    for (final booking in response) {
      final assignments = booking['Assignment'] as List? ?? [];

      for (final assignment in assignments) {
        final worker = assignment['Worker'];

        if (worker == null) continue;

        if (worker['Worker_Type']?.toString() == 'Driver') {
          final driverName = worker['Worker_Name']?.toString();

          if (driverName != null && driverName.isNotEmpty) {
            driverNames.add(driverName);
          }
        }
      }
    }

    return driverNames.toList();
  }

  // Retrieve the dates on which a selected driver has assignments.
  Future<Set<DateTime>> getDriverAssignedDates(int workerId) async {
    // Retrieve all booking IDs assigned to this worker
    final assignmentResponse = await _supabase
        .from('Assignment')
        .select('Booking_ID')
        .eq('Worker_ID', workerId);

    final bookingIds = (assignmentResponse as List)
        .map((row) => (row['Booking_ID'] as num).toInt())
        .toSet()
        .toList();

    if (bookingIds.isEmpty) {
      return <DateTime>{};
    }

    // Retrieve the service dates for those bookings.
    final bookingResponse = await _supabase
        .from('Booking')
        .select('Service_Date')
        .inFilter('Booking_ID', bookingIds);

    final dates = <DateTime>{};

    for (final row in bookingResponse) {
      final value = row['Service_Date'];

      if (value == null) continue;

      final date = DateTime.parse(value.toString());

      dates.add(DateTime(date.year, date.month, date.day));
    }

    return dates;
  }

  // Remove only the selected driver's assignments on a specific date
  // The Booking records and other workers' assignments remain unchanged
  Future<void> removeDriverFromDate({
    required int workerId,
    required DateTime serviceDate,
  }) async {
    final dateString = serviceDate.toIso8601String().split('T').first;

    final bookingResponse = await _supabase
        .from('Booking')
        .select('Booking_ID')
        .eq('Service_Date', dateString);

    final bookingIds = (bookingResponse as List)
        .map((booking) => (booking['Booking_ID'] as num).toInt())
        .toList();

    if (bookingIds.isEmpty) return;

    await _supabase
        .from('Assignment')
        .delete()
        .eq('Worker_ID', workerId)
        .inFilter('Booking_ID', bookingIds);
  }

  // Create a payment after creating booking
  // Payment_ID is auto-generated
  Future<int> createPayment({
    DateTime? paymentDate,
    String? paymentMethod,
    required String paymentStatus,
  }) async {
    final response = await _supabase
        .from('Payment')
        .insert({
          'Payment_Date': paymentDate?.toIso8601String().split('T').first,
          'Payment_Method': paymentMethod,
          'Payment_Status': paymentStatus,
        })
        .select('Payment_ID')
        .single();

    return (response['Payment_ID'] as num).toInt();
  }

  // Update payment information
  Future<void> updatePayment({
    required int paymentId,
    required String paymentStatus,
    required DateTime paymentDate,
    required String paymentMethod,
  }) async {
    await _supabase
        .from('Payment')
        .update({
          'Payment_Status': paymentStatus,
          'Payment_Date': paymentDate.toIso8601String().split('T')[0],
          'Payment_Method': paymentMethod,
        })
        .eq('Payment_ID', paymentId);
  }

  // Create a booking
  // Booking_ID is auto-generated
  // Payment_ID links the booking to its payment record
  Future<int> createBooking({
    required int customerId,
    required int paymentId,
    required DateTime serviceDate,
    required String serviceTime,
    required double servicePrice,
    required String serviceAddress,
    String? additionalNotes,
    String? autoScheduleId,
  }) async {
    // Validate the service time before saving
    _getTimeInMinutes(serviceTime);

    final response = await _supabase
        .from('Booking')
        .insert({
          'Customer_ID': customerId,
          'Payment_ID': paymentId,
          'Service_Date': serviceDate.toIso8601String().split('T').first,
          'Service_Time': serviceTime,
          'Service_Price': servicePrice,
          'Service_Address': serviceAddress,
          'Additional_Notes': additionalNotes,
          'Auto_Schedule_ID': autoScheduleId,
        })
        .select('Booking_ID')
        .single();

    return (response['Booking_ID'] as num).toInt();
  }

  // Update booking information
  Future<void> updateBooking({
    required int bookingId,
    required int customerId,
    required DateTime serviceDate,
    required String serviceTime,
    required double servicePrice,
    required String serviceAddress,
    String? additionalNotes,
  }) async {
    // Validate the service time before updating
    _getTimeInMinutes(serviceTime);

    await _supabase
        .from('Booking')
        .update({
          'Customer_ID': customerId,
          'Service_Date': serviceDate.toIso8601String().split('T').first,
          'Service_Time': serviceTime,
          'Service_Price': servicePrice,
          'Service_Address': serviceAddress,
          'Additional_Notes': additionalNotes,
        })
        .eq('Booking_ID', bookingId);
  }

  // Update booking notes only
  Future<void> updateBookingNotes({
    required int bookingId,
    required String notes,
  }) async {
    await _supabase
        .from('Booking')
        .update({'Additional_Notes': notes})
        .eq('Booking_ID', bookingId);
  }

  // Cancel a booking by deleting its assignment and booking record
  Future<void> cancelBooking(int bookingId) async {
    await _supabase.from('Assignment').delete().eq('Booking_ID', bookingId);

    await _supabase.from('Booking').delete().eq('Booking_ID', bookingId);
  }

  // Check whether a worker(maid) is available during the requested time
  // Overlapping time ranges are not allowed
  Future<bool> isWorkerAvailable({
    required int workerId,
    required DateTime serviceDate,
    required String serviceTime,
    int? excludeBookingId,
  }) async {
    final workerResponse = await _supabase
        .from('Worker')
        .select('Worker_Type, Is_Active')
        .eq('Worker_ID', workerId)
        .maybeSingle();

    if (workerResponse == null ||
        workerResponse['Worker_Type']?.toString().trim().toLowerCase() !=
            'maid' ||
        workerResponse['Is_Active'] != true) {
      return false;
    }

    //datetime without including the time
    final dateString = serviceDate.toIso8601String().split('T').first;

    final newTimes = _getTimeInMinutes(serviceTime);
    final newStart = newTimes[0];
    final newEnd = newTimes[1];

    // Retrieve bookings on the selected date
    final bookingResponse = await _supabase
        .from('Booking')
        .select('Booking_ID, Service_Time')
        .eq('Service_Date', dateString);

    final bookings = List<Map<String, dynamic>>.from(bookingResponse);

    // Exclude the current booking when editing or reassigning
    final otherBookings = bookings.where((booking) {
      final bookingId = (booking['Booking_ID'] as num).toInt();
      return bookingId != excludeBookingId;
    }).toList();

    if (otherBookings.isEmpty) {
      return true;
    }

    final bookingIds = otherBookings.map((booking) {
      return (booking['Booking_ID'] as num).toInt();
    }).toList();

    // Retrieve assignments belonging to this worker
    final assignmentResponse = await _supabase
        .from('Assignment')
        .select('Booking_ID')
        .eq('Worker_ID', workerId)
        .inFilter('Booking_ID', bookingIds);

    final assignedBookings = List<Map<String, dynamic>>.from(
      assignmentResponse,
    );

    final assignedBookingIds = assignedBookings.map((assignment) {
      return (assignment['Booking_ID'] as num).toInt();
    }).toSet();

    // Check whether any existing assigned booking overlaps
    for (final booking in otherBookings) {
      final bookingId = (booking['Booking_ID'] as num).toInt();

      if (!assignedBookingIds.contains(bookingId)) {
        continue;
      }

      final existingTimes = _getTimeInMinutes(
        booking['Service_Time'].toString(),
      );

      final existingStart = existingTimes[0];
      final existingEnd = existingTimes[1];

      // Two time ranges overlap when:
      // Existing start < new end AND existing end > new start
      final overlaps = existingStart < newEnd && existingEnd > newStart;

      if (overlaps) {
        return false;
      }
    }

    return true;
  }

  // Assign multiple workers to a booking
  Future<void> assignWorkers({
    required int bookingId,
    required List<int> workerIds,
    required DateTime serviceDate,
    required String serviceTime,
    required double assignmentHours,
  }) async {
    if (assignmentHours <= 0) {
      throw ArgumentError('Assignment hours must be greater than zero.');
    }

    // Remove duplicate worker IDs just in case
    final uniqueWorkerIds = workerIds.toSet().toList();

    // Check availability for every selected worker before modifying the database
    for (final workerId in uniqueWorkerIds) {
      final available = await isWorkerAvailable(
        workerId: workerId,
        serviceDate: serviceDate,
        serviceTime: serviceTime,
        excludeBookingId: bookingId,
      );

      if (!available) {
        throw Exception(
          'Worker ID $workerId already has another booking during this time.',
        );
      }
    }

    // Remove existing assignments for this booking
    await _supabase.from('Assignment').delete().eq('Booking_ID', bookingId);

    // Insert all newly selected workers in one call
    if (uniqueWorkerIds.isNotEmpty) {
      final rows = uniqueWorkerIds
          .map(
            (workerId) => {
              'Booking_ID': bookingId,
              'Worker_ID': workerId,
              'Assignment_Hours': assignmentHours,
            },
          )
          .toList();

      await _supabase.from('Assignment').insert(rows);
    }
  }

  // Add one worker to a booking without removing existing assignments
  Future<void> addWorkerToBooking({
    required int bookingId,
    required int workerId,
    required DateTime serviceDate,
    required String serviceTime,
  }) async {
    // Retrieve worker type and active status
    final workerResponse = await _supabase
        .from('Worker')
        .select('Worker_Type, Is_Active')
        .eq('Worker_ID', workerId)
        .maybeSingle();

    if (workerResponse == null || workerResponse['Is_Active'] != true) {
      throw Exception('Worker does not exist or is inactive.');
    }

    final workerType = workerResponse['Worker_Type']
        ?.toString()
        .trim()
        .toLowerCase();

    // Maids must pass the overlapping booking validation
    if (workerType == 'maid') {
      final available = await isWorkerAvailable(
        workerId: workerId,
        serviceDate: serviceDate,
        serviceTime: serviceTime,
        excludeBookingId: bookingId,
      );

      if (!available) {
        throw Exception('Maid already has an overlapping booking.');
      }
    }
    // Drivers are assigned at day level, so overlapping
    // booking times are allowed for driver assignments
    else if (workerType != 'driver') {
      throw Exception('Invalid worker type.');
    }

    // Insert assignment without removing other workers.
    await _supabase
        .from('Assignment')
        .upsert(
          {
            'Booking_ID': bookingId,
            'Worker_ID': workerId,
            'Assignment_Hours': calculateAssignmentHours(serviceTime),
          },
          onConflict: 'Booking_ID,Worker_ID',
          ignoreDuplicates: true,
        );
  }

  // Calculate assignment hours from the service time
  // Example: 08:00-12:30 = 4.5 hours
  double calculateAssignmentHours(String serviceTime) {
    final times = _getTimeInMinutes(serviceTime);

    final startMinutes = times[0];
    final endMinutes = times[1];

    return (endMinutes - startMinutes) / 60.0;
  }

  // Convert HH:mm-HH:mm into minutes
  // Example: 08:00-12:30 becomes [480, 750]
  List<int> _getTimeInMinutes(String serviceTime) {
    final times = serviceTime.split('-');

    if (times.length != 2) {
      throw FormatException('Invalid service time format. Use HH:mm-HH:mm.');
    }

    int convertToMinutes(String time) {
      final parts = time.trim().split(':');

      if (parts.length != 2) {
        throw FormatException('Invalid time: $time. Use HH:mm format.');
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

    return [start, end];
  }

  // Generate auto schedule ID for service booked through auto scheduling function
  Future<String> generateAutoScheduleId() async {
    final response = await _supabase
        .from('Booking')
        .select('Auto_Schedule_ID')
        .not('Auto_Schedule_ID', 'is', null);

    int highestNumber = 0;

    for (final row in response) {
      final id = row['Auto_Schedule_ID']?.toString();

      // All auto schedule ID starts with 'AS'
      if (id != null && id.startsWith('AS')) {
        final number = int.tryParse(id.substring(2));

        if (number != null && number > highestNumber) {
          highestNumber = number;
        }
      }
    }

    return 'AS${highestNumber + 1}';
  }
}
