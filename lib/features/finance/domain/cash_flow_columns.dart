/// Table / column names used by the Monthly Cash Flow feature.
/// Postgres is case-sensitive: these must match Supabase exactly.
class CashFlowColumns {
  // Income = Booking.Service_Price of bookings whose Payment is "Paid"
  static const paymentTable = 'Payment';
  static const paymentId = 'Payment_ID';
  static const paymentDate = 'Payment_Date';
  static const paymentStatus = 'Payment_Status';
  static const paidValue = 'Paid';

  static const bookingTable = 'Booking';
  static const bookingId = 'Booking_ID';
  static const bookingPaymentId = 'Payment_ID';
  static const serviceDate = 'Service_Date';
  static const servicePrice = 'Service_Price';

  // Salaries
  static const salaryTable = 'Monthly_Salary';
  static const salaryId = 'Monthly_Salary_ID';
  static const salaryWorker = 'Worker_ID';
  static const salaryJobs = 'Total_Job';
  static const salaryTotal = 'Total_Salary';
  static const salaryMonth = 'Salary_Month'; // enum "salaryMonth": '1'..'12'
  static const salaryYear = 'Salary_Year';
}
