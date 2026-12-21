class Booking {
  final int bookingId;
  final int customerId;
  final int paymentId;
  final String paymentStatus;
  final DateTime serviceDate;
  final String serviceTime;
  final double servicePrice;
  final String serviceAddress;

  //optional additional notes
  final String? additionalNotes;

  final String customerName;
  final String customerPhone;

  /*worker's information will be nullable
  if admin has created a booking but does not want to assign worker first*/
  final List<int> workerIds; //multiple workers
  final List<String> workerNames;

  // Helper getter for displaying names in cards/details
  String get workerNamesDisplay =>
      workerNames.isEmpty ? 'Not assigned' : workerNames.join(', ');

  Booking({
    required this.bookingId,
    required this.customerId,
    required this.paymentId,
    required this.paymentStatus,
    required this.serviceDate,
    required this.serviceTime,
    required this.servicePrice,
    required this.serviceAddress,
    this.additionalNotes,
    required this.customerName,
    required this.customerPhone,
    this.workerIds = const [],
    this.workerNames = const [],
  });

  factory Booking.fromMap(Map<String, dynamic> map) {
    // Retrieve customer information
    final customer = map['Customer'] is Map
        ? Map<String, dynamic>.from(map['Customer'])
        : <String, dynamic>{};

    // Retrieve payment information
    final paymentData = map['Payment'] is Map
        ? Map<String, dynamic>.from(map['Payment'])
        : <String, dynamic>{};

    // Retrieve assignment information (supports Map or List)
    final assignmentData = map['Assignment'];
    final List<int> workerIds = [];
    final List<String> workerNames = [];

    void addAssignment(Map<String, dynamic> assignment) {
      final workerData = assignment['Worker'];

      // Display only workers whose type is Maid.
      if (workerData is Map &&
          workerData['Worker_Type']?.toString().trim().toLowerCase() ==
              'maid') {
        if (assignment['Worker_ID'] != null) {
          workerIds.add((assignment['Worker_ID'] as num).toInt());
        }

        if (workerData['Worker_Name'] != null) {
          workerNames.add(workerData['Worker_Name'].toString());
        }
      }
    }

    if (assignmentData is List) {
      for (final item in assignmentData) {
        if (item is Map) {
          addAssignment(Map<String, dynamic>.from(item));
        }
      }
    } else if (assignmentData is Map) {
      addAssignment(Map<String, dynamic>.from(assignmentData));
    }

    return Booking(
      bookingId: (map['Booking_ID'] as num).toInt(),
      customerId: (map['Customer_ID'] as num).toInt(),
      paymentId: (map['Payment_ID'] as num).toInt(),
      paymentStatus: paymentData['Payment_Status']?.toString() ?? '',
      serviceDate: DateTime.parse(map['Service_Date'].toString()),
      serviceTime: map['Service_Time'].toString(),
      servicePrice: (map['Service_Price'] as num).toDouble(),
      serviceAddress: map['Service_Address']?.toString() ?? '',
      additionalNotes: map['Additional_Notes']?.toString(),
      customerName: customer['Customer_Name']?.toString() ?? '',
      customerPhone: customer['Customer_Phone']?.toString() ?? '',
      workerIds: workerIds,
      workerNames: workerNames,
    );
  }
}
