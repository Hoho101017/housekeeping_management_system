import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';

void main() {
  group('calculateServiceHours', () {
    test('calculates whole and fractional hour ranges', () {
      expect(calculateServiceHours('08:00-12:00'), 4);
      expect(calculateServiceHours('08:15-12:45'), 4.5);
    });

    test('trims surrounding whitespace before parsing', () {
      expect(calculateServiceHours(' 09:30-11:00 '), 1.5);
    });

    test('returns null for malformed, out of range, or reversed times', () {
      expect(calculateServiceHours('8:00-12:00'), isNull);
      expect(calculateServiceHours('24:00-25:00'), isNull);
      expect(calculateServiceHours('12:00-08:00'), isNull);
      expect(calculateServiceHours('08:00'), isNull);
    });
  });
}
