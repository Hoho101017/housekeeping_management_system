import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';

Map<String, dynamic> _row({Object? assignment}) => {
  'Booking_ID': 7,
  'Customer_ID': 3,
  'Payment_ID': 9,
  'Service_Date': '2026-12-21',
  'Service_Time': '08:00-12:00',
  'Service_Price': 80,
  'Service_Address': 'Taman A',
  'Additional_Notes': null,
  'Customer': {'Customer_Name': 'Winnie', 'Customer_Phone': '012'},
  'Payment': {'Payment_Status': 'Paid'},
  'Assignment': assignment,
};

Map<String, dynamic> _assign(int id, String name, String type) => {
  'Worker_ID': id,
  'Worker': {'Worker_Name': name, 'Worker_Type': type},
};

void main() {

  test('creates a booking object with complete information', () {
    final booking = Booking(
      bookingId: 10,
      customerId: 5,
      paymentId: 12,
      paymentStatus: 'Unpaid',
      serviceDate: DateTime(2026, 12, 25),
      serviceTime: '08:00-12:00',
      servicePrice: 100.0,
      serviceAddress: 'Taman Desa',
      additionalNotes: 'Bring cleaning equipment',
      customerName: 'Winnie',
      customerPhone: '0123456789',
    );

    expect(booking.bookingId, 10);
    expect(booking.customerId, 5);
    expect(booking.servicePrice, 100.0);
    expect(booking.serviceTime, '08:00-12:00');
    expect(booking.additionalNotes, 'Bring cleaning equipment');
  });

  group('Booking.fromMap', () {
    test('reads the core fields and the joined customer and payment', () {
      final booking = Booking.fromMap(_row());

      expect(booking.bookingId, 7);
      expect(booking.servicePrice, 80.0);
      expect(booking.serviceDate, DateTime(2026, 12, 21));
      expect(booking.customerName, 'Winnie');
      expect(booking.paymentStatus, 'Paid');
      expect(booking.additionalNotes, isNull);
    });

    test('keeps only Maid workers', () {
      final booking = Booking.fromMap(
        _row(
          assignment: [
            _assign(1, 'Olly', 'Maid'),
            _assign(2, 'Brody', 'Driver'),
          ],
        ),
      );

      expect(booking.workerIds, [1]);
      expect(booking.workerNames, ['Olly']);
    });

    test('accepts a single assignment map and ignores case and spaces', () {
      final booking = Booking.fromMap(
        _row(assignment: _assign(4, 'Tina', ' maid ')),
      );

      expect(booking.workerIds, [4]);
      expect(booking.workerNames, ['Tina']);
    });

    test('falls back to empty values when joins are missing', () {
      final row = _row()
        ..remove('Customer')
        ..remove('Payment');
      final booking = Booking.fromMap(row);

      expect(booking.workerIds, isEmpty);
      expect(booking.customerName, '');
      expect(booking.paymentStatus, '');
    });
  });

  group('Booking.workerNamesDisplay', () {
    test('shows "Not assigned" when there are no workers', () {
      final booking = Booking.fromMap(_row());

      expect(booking.workerNamesDisplay, 'Not assigned');
    });

    test('joins several worker names with commas', () {
      final booking = Booking.fromMap(
        _row(
          assignment: [_assign(1, 'Olly', 'Maid'), _assign(2, 'Tina', 'Maid')],
        ),
      );

      expect(booking.workerNamesDisplay, 'Olly, Tina');
    });
  });
}
