//Customer related data collection

enum CustomerType {
  normal('N'),
  regular('R');

  const CustomerType(this.code);
  final String code;

  static CustomerType fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    throw StateError('Unknown customer type "$code"');
  }
}

const serviceFrequencies = [
  'Weekly',
  'Every 2 Weeks',
  'Monthly',
  'Every 2 Months',
];

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

// Phone number 0123456789 / 012-3456789 will all return in form 012-3456789
String formatPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('01') && digits.length >= 10) {
    return '${digits.substring(0, 3)}-${digits.substring(3)}';
  }
  return raw;
}

// Customer card content that will be use in customer profile
class CustomerSummary {
  const CustomerSummary({
    required this.id,
    required this.name,
    required this.phone,
    required this.type,
  });

  final int id;
  final String name;
  final String phone;
  final CustomerType type;

  // Search rule: Allows to match part of the name or part of the phone number
  // Dashes will be ignored for phone number
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (name.toLowerCase().contains(q)) return true;
    final queryDigits = q.replaceAll(RegExp(r'[^0-9]'), '');
    if (queryDigits.isEmpty) return false;
    return phone.replaceAll(RegExp(r'[^0-9]'), '').contains(queryDigits);
  }
}

// Return full customer record in cutomer details
// Normal customers use [referralSource]
// While, regular customers use the service-plan fields
class CustomerDetail {
  const CustomerDetail({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    required this.type,
    this.referralSource,
    this.serviceFrequency,
    this.preferredDay,
    this.preferredTime,
    this.specialRequest,
    this.defaultPrice,
  });

  final int id;
  final String name;
  final String phone;
  final String address;
  final CustomerType type;

  // Normal customer
  final String? referralSource;

  // Regular customer (column can be nullable)
  final String? serviceFrequency;
  final String? preferredDay;

  /// 'HH:mm' as returned by the database `time` column.
  final String? preferredTime;
  final String? specialRequest;
  final double? defaultPrice;

  bool get isRegular => type == CustomerType.regular;
}

// Exception handler when the phone number already belongs to another customer
class DuplicatePhoneException implements Exception {
  const DuplicatePhoneException();
}
