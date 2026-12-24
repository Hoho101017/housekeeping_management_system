import 'package:mocktail/mocktail.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking_repository.dart';

class FakeBookingRepository extends Fake implements BookingRepository {
  // ============================================================
  // TEST DATA
  // ============================================================

  final List<Booking> bookings = [];

  int _nextBookingId = 1;
  int _nextPaymentId = 100;

  bool failCreate = false;
  bool failUpdate = false;
  bool failNotes = false;
  bool failCancel = false;

  bool workersAvailable = true;

  // ============================================================
  // CALL COUNTERS
  // ============================================================

  int createPaymentCalls = 0;
  int createBookingAttempts = 0;
  int createBookingCalls = 0;
  int updateBookingCalls = 0;
  int cancelBookingCalls = 0;
  int updateNotesCalls = 0;

  String? lastSavedNotes;

  // ============================================================
  // CUSTOMER DATA
  // ============================================================

  final List<Map<String, dynamic>> customers = [
    {
      'Customer_ID': 1,
      'Customer_Name': 'Test Customer',
      'Customer_Phone': '0123456789',
      'Customer_Address': 'Kuching, Sarawak',
    },
  ];

  // ============================================================
  // WORKER DATA
  // ============================================================

  final List<Map<String, dynamic>> workers = [
    {
      'Worker_ID': 10,
      'Worker_Name': 'Test Maid',
      'Worker_Phone': '0123456789',
      'Worker_Type': 'Maid',
      'Is_Active': true,
    },
  ];

  // ============================================================
  // GET BOOKINGS
  // ============================================================

  @override
  Future<List<Booking>> getBookings() async {
    return List<Booking>.from(bookings);
  }

  // ============================================================
  // GET CUSTOMERS
  // ============================================================

  @override
  Future<List<Map<String, dynamic>>> getCustomers() async {
    return customers;
  }

  // ============================================================
  // GET WORKERS
  // ============================================================

  @override
  Future<List<Map<String, dynamic>>> getWorkers() async {
    return workers;
  }

  // ============================================================
  // GET REGULAR CUSTOMERS
  // ============================================================

  @override
  Future<List<Map<String, dynamic>>> getRegularCustomers() async {
    return [
      {
        'Customer_ID': 1,
        'Customer': {
          'Customer_Name': 'Test Customer',
        },
        'Service_Frequency': 'Weekly',
        'Preferred_Day': 'Monday',
        'Preferred_Time': '08:00-12:00',
        'Special_Request': 'Clean the kitchen',
        'Default_Price': 80.0,
      },
    ];
  }

  // ============================================================
  // CALCULATE ASSIGNMENT HOURS
  // ============================================================

  @override
  double calculateAssignmentHours(String serviceTime) {
    final parts = serviceTime.split('-');

    if (parts.length != 2) {
      throw FormatException('Invalid service time');
    }

    final start = parts[0].split(':');
    final end = parts[1].split(':');

    if (start.length != 2 || end.length != 2) {
      throw FormatException('Invalid service time');
    }

    final startMinutes =
        int.parse(start[0]) * 60 + int.parse(start[1]);

    final endMinutes =
        int.parse(end[0]) * 60 + int.parse(end[1]);

    if (endMinutes <= startMinutes) {
      throw FormatException('End time must be after start time');
    }

    return (endMinutes - startMinutes) / 60;
  }

  // ============================================================
  // CREATE PAYMENT
  // ============================================================

  @override
  Future<int> createPayment({
    DateTime? paymentDate,
    String? paymentMethod,
    required String paymentStatus,
  }) async {
    createPaymentCalls++;

    return _nextPaymentId++;
  }

  // ============================================================
  // CREATE BOOKING
  // ============================================================

  @override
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
    createBookingAttempts++;

    if (failCreate) {
      throw Exception('Booking creation failed');
    }

    createBookingCalls++;

    final id = _nextBookingId++;

    bookings.add(
      Booking(
        bookingId: id,
        customerId: customerId,
        paymentId: paymentId,
        paymentStatus: 'Unpaid',
        serviceDate: DateTime(
          serviceDate.year,
          serviceDate.month,
          serviceDate.day,
        ),
        serviceTime: serviceTime,
        servicePrice: servicePrice,
        serviceAddress: serviceAddress,
        additionalNotes: additionalNotes,
        customerName: 'Test Customer',
        customerPhone: '0123456789',
      ),
    );

    return id;
  }

  // ============================================================
  // UPDATE BOOKING
  // ============================================================

  @override
  Future<void> updateBooking({
    required int bookingId,
    required int customerId,
    required DateTime serviceDate,
    required String serviceTime,
    required double servicePrice,
    required String serviceAddress,
    String? additionalNotes,
  }) async {
    if (failUpdate) {
      throw Exception('Booking update failed');
    }

    final index = bookings.indexWhere(
          (booking) => booking.bookingId == bookingId,
    );

    if (index == -1) {
      throw Exception('Booking not found');
    }

    final old = bookings[index];

    bookings[index] = Booking(
      bookingId: old.bookingId,
      customerId: customerId,
      paymentId: old.paymentId,
      paymentStatus: old.paymentStatus,
      serviceDate: DateTime(
        serviceDate.year,
        serviceDate.month,
        serviceDate.day,
      ),
      serviceTime: serviceTime,
      servicePrice: servicePrice,
      serviceAddress: serviceAddress,
      additionalNotes: additionalNotes,
      customerName: old.customerName,
      customerPhone: old.customerPhone,
      workerIds: old.workerIds,
      workerNames: old.workerNames,
    );

    updateBookingCalls++;
  }

  // ============================================================
  // UPDATE BOOKING NOTES
  // ============================================================

  @override
  Future<void> updateBookingNotes({
    required int bookingId,
    required String notes,
  }) async {
    if (failNotes) {
      throw Exception('Notes update failed');
    }

    final index = bookings.indexWhere(
          (booking) => booking.bookingId == bookingId,
    );

    if (index == -1) {
      throw Exception('Booking not found');
    }

    final old = bookings[index];

    bookings[index] = Booking(
      bookingId: old.bookingId,
      customerId: old.customerId,
      paymentId: old.paymentId,
      paymentStatus: old.paymentStatus,
      serviceDate: old.serviceDate,
      serviceTime: old.serviceTime,
      servicePrice: old.servicePrice,
      serviceAddress: old.serviceAddress,
      additionalNotes: notes,
      customerName: old.customerName,
      customerPhone: old.customerPhone,
      workerIds: old.workerIds,
      workerNames: old.workerNames,
    );

    lastSavedNotes = notes;
    updateNotesCalls++;
  }

  // ============================================================
  // CANCEL BOOKING
  // ============================================================

  @override
  Future<void> cancelBooking(int bookingId) async {
    if (failCancel) {
      throw Exception('Booking cancellation failed');
    }

    final index = bookings.indexWhere(
          (booking) => booking.bookingId == bookingId,
    );

    if (index == -1) {
      throw Exception('Booking not found');
    }

    bookings.removeAt(index);
    cancelBookingCalls++;
  }

  // ============================================================
  // CHECK WORKER AVAILABILITY
  // ============================================================

  @override
  Future<bool> isWorkerAvailable({
    required int workerId,
    required DateTime serviceDate,
    required String serviceTime,
    int? excludeBookingId,
  }) async {
    return workersAvailable;
  }

  // ============================================================
  // ASSIGN WORKERS
  // ============================================================

  @override
  Future<void> assignWorkers({
    required int bookingId,
    required List<int> workerIds,
    required DateTime serviceDate,
    required String serviceTime,
    required double assignmentHours,
  }) async {
    final index = bookings.indexWhere(
          (booking) => booking.bookingId == bookingId,
    );

    if (index == -1) {
      throw Exception('Booking not found');
    }

    final old = bookings[index];

    bookings[index] = Booking(
      bookingId: old.bookingId,
      customerId: old.customerId,
      paymentId: old.paymentId,
      paymentStatus: old.paymentStatus,
      serviceDate: old.serviceDate,
      serviceTime: old.serviceTime,
      servicePrice: old.servicePrice,
      serviceAddress: old.serviceAddress,
      additionalNotes: old.additionalNotes,
      customerName: old.customerName,
      customerPhone: old.customerPhone,
      workerIds: workerIds,
      workerNames: workerIds.map((id) => 'Test Maid').toList(),
    );
  }

  // ============================================================
  // GET DRIVER NAMES BY DATE
  // ============================================================

  @override
  Future<List<String>> getDriverNamesByDate(
      DateTime serviceDate,
      ) async {
    return [];
  }

  // ============================================================
  // GET DRIVER ASSIGNED DATES
  // ============================================================

  @override
  Future<Set<DateTime>> getDriverAssignedDates(
      int workerId,
      ) async {
    return {};
  }
}
