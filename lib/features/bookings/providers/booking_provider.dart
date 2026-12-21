import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking_repository.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository();
});

final bookingProvider = FutureProvider<List<Booking>>((ref) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getBookings();
});

final customerProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return ref.watch(bookingRepositoryProvider).getCustomers();
});

final regularCustomerProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return ref.watch(bookingRepositoryProvider).getRegularCustomers();
});

final workerProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(bookingRepositoryProvider).getWorkers();
});

// Retrieve assigned driver names for a specific service date
final driverNamesByDateProvider = FutureProvider.family<List<String>, DateTime>(
  (ref, serviceDate) async {
    final repository = ref.watch(bookingRepositoryProvider);

    return repository.getDriverNamesByDate(serviceDate);
  },
);

final driverAssignedDatesProvider = FutureProvider.family<Set<DateTime>, int>((
  ref,
  workerId,
) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getDriverAssignedDates(workerId);
});
