enum WorkerType {
  maid('Maid'),
  driver('Driver');

  const WorkerType(this.label);
  final String label;

  static WorkerType fromLabel(String label) {
    for (final type in values) {
      if (type.label == label) return type;
    }
    throw StateError('Unknown worker type "$label"');
  }
}

class Worker {
  const Worker({
    required this.id,
    required this.name,
    required this.phone,
    required this.type,
  });
  final int id;
  final String name;
  final String phone;
  final WorkerType type;
}

// Phone number 0123456789 / 012-3456789 will all return in form 012-3456789
String formatPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('01') && digits.length >= 10) {
    return '${digits.substring(0, 3)}-${digits.substring(3)}';
  }
  return raw;
}

String? validatePhone(String? value) {
  final digits = (value ?? '').replaceAll('-', '').trim();
  if (digits.isEmpty) return 'Phone is required';
  if (!RegExp(r'^\d{9,11}$').hasMatch(digits)) {
    return 'Use 9-11 digits. For example, 012-3456789';
  }
  return null;
}

//Exception handler for duplicate phone number
class DuplicateWorkerPhoneException implements Exception {
  const DuplicateWorkerPhoneException();
}
