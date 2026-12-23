import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/workers/data/worker.dart';

void main() {
  group('WorkerType', () {
    test('contains Maid and Driver labels', () {
      expect(WorkerType.maid.label, 'Maid');
      expect(WorkerType.driver.label, 'Driver');
    });

    test('fromLabel returns the matching worker type', () {
      expect(WorkerType.fromLabel('Maid'), WorkerType.maid);
      expect(WorkerType.fromLabel('Driver'), WorkerType.driver);
    });

    test('fromLabel throws for an unknown label', () {
      expect(() => WorkerType.fromLabel('Cleaner'), throwsA(isA<StateError>()));
    });
  });

  group('Worker', () {
    test('stores worker details', () {
      const worker = Worker(
        id: 12,
        name: 'Alice',
        phone: '0123456789',
        type: WorkerType.maid,
      );

      expect(worker.id, 12);
      expect(worker.name, 'Alice');
      expect(worker.phone, '0123456789');
      expect(worker.type, WorkerType.maid);
    });
  });

  group('formatPhone', () {
    test('formats a Malaysian mobile number without a hyphen', () {
      expect(formatPhone('0123456789'), '012-3456789');
    });

    test('formats a number containing punctuation', () {
      expect(formatPhone('012-3456789'), '012-3456789');
      expect(formatPhone('(012) 345-6789'), '012-3456789');
    });

    test(
      'returns the original value when it is not a supported mobile format',
      () {
        expect(formatPhone('0312345678'), '0312345678');
        expect(formatPhone('012345678'), '012345678');
      },
    );
  });

  group('validatePhone', () {
    test('rejects null and empty values', () {
      expect(validatePhone(null), 'Phone is required');
      expect(validatePhone(''), 'Phone is required');
      expect(validatePhone('   '), 'Phone is required');
    });

    test('accepts phone numbers containing 9 to 11 digits', () {
      expect(validatePhone('123456789'), isNull);
      expect(validatePhone('012-3456789'), isNull);
      expect(validatePhone('01234567890'), isNull);
    });

    test('rejects values outside the allowed digit length', () {
      expect(
        validatePhone('12345678'),
        'Use 9-11 digits. For example, 012-3456789',
      );
      expect(
        validatePhone('012345678901'),
        'Use 9-11 digits. For example, 012-3456789',
      );
    });

    test('rejects alphabetic characters', () {
      expect(
        validatePhone('012abc6789'),
        'Use 9-11 digits. For example, 012-3456789',
      );
    });
  });

  test('DuplicateWorkerPhoneException can be created', () {
    const exception = DuplicateWorkerPhoneException();
    expect(exception, isA<Exception>());
  });
}
