import 'package:flutter_test/flutter_test.dart';

import 'package:housekeeping_management_system/features/bookings/data/auto_scheduling.dart';

void main() {
  group('FR-07: Automatic Booking Scheduling', () {
    final scheduler = AutoSchedulingService();

    test('generates weekly bookings on the preferred day', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2026, 12, 21),
        preferredDay: 'Monday',
        frequency: 'Weekly',
      );

      expect(dates, isNotEmpty);

      for (final date in dates) {
        expect(date.weekday, DateTime.monday);
        expect(date.isAfter(DateTime(2027, 2, 21)), isFalse);
      }
    });

    test('generates bookings every two weeks', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2026, 12, 21),
        preferredDay: 'Monday',
        frequency: 'Every 2 Weeks',
      );

      expect(dates, isNotEmpty);

      for (int i = 1; i < dates.length; i++) {
        expect(dates[i].difference(dates[i - 1]).inDays, 14);
      }
    });

    test('generates bookings every two months on matching weekday ordinal', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2026, 12, 21),
        preferredDay: 'Monday',
        frequency: 'Every 2 Months',
      );

      expect(dates, [DateTime(2026, 12, 21), DateTime(2027, 2, 15)]);
      expect(dates.every((date) => date.weekday == DateTime.monday), isTrue);
    });

    test('uses the start date when it already matches the preferred day', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2026, 12, 21, 18),
        preferredDay: ' monday ',
        frequency: 'Weekly',
      );

      expect(dates.first, DateTime(2026, 12, 21));
    });

    test('handles month end by clamping the two month horizon', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2027, 1, 31),
        preferredDay: 'Monday',
        frequency: 'Weekly',
      );

      expect(dates, isNotEmpty);
      expect(dates.every((date) => date.weekday == DateTime.monday), isTrue);
      expect(dates.last.isAfter(DateTime(2027, 3, 31)), isFalse);
    });

    test('generates monthly bookings on the preferred weekday', () {
      final dates = scheduler.generateBookingDates(
        startDate: DateTime(2026, 12, 21),
        preferredDay: 'Monday',
        frequency: 'Monthly',
      );

      expect(dates, isNotEmpty);

      for (final date in dates) {
        expect(date.weekday, DateTime.monday);
      }
    });

    test('rejects an invalid preferred day', () {
      expect(
        () => scheduler.generateBookingDates(
          startDate: DateTime(2026, 12, 21),
          preferredDay: 'InvalidDay',
          frequency: 'Weekly',
        ),
        throwsException,
      );
    });

    test('rejects an unsupported service frequency', () {
      expect(
        () => scheduler.generateBookingDates(
          startDate: DateTime(2026, 12, 21),
          preferredDay: 'Monday',
          frequency: 'Daily',
        ),
        throwsException,
      );
    });
  });
}
