import 'package:housekeeping_management_system/features/authentication/presentation/screens/auth_gate.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/home/presentation/main_page.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_profile.dart';
import 'package:housekeeping_management_system/features/workers/presentation/screens/worker_profile.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_schedule_screen.dart';
import 'package:housekeeping_management_system/features/workload/presentation/screens/workload_page.dart';
import 'package:housekeeping_management_system/features/payments/presentation/payment_tracking_page.dart';
import 'package:housekeeping_management_system/features/notifications/presentation/notifications_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/expense_records_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/monthly_cash_flow_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/worker_salary_page.dart';

class AppRoutes {
  static const home = '/';
  static const customerProfile = '/customer-profile';
  static const workerProfile = '/worker-profile';
  static const bookingSchedule =
      '/booking-schedule'; // Booking Schedule - Daily View
  static const workerWorkload = '/worker-workload';
  static const paymentTracking = '/payment-tracking';
  static const notifications = '/notifications';
  static const businessExpenses = '/expenses-records-page';
  static const bookingScheduleWeekly =
      '/booking-schedule-weekly'; // Booking Schedule - Weekly View
  static const monthlyCashFlow = '/monthly-cash-flow';
  static const workerSalary = '/worker-salary';

  static final Map<String, WidgetBuilder> routes = {
    home: (_) => AuthGate(signedInBuilder: (_) => const MainPage()),
    customerProfile: (_) => const CustomerProfilePage(),
    workerProfile: (_) => const WorkerProfilePage(),
    bookingSchedule: (_) => const BookingTimetableScreen(),
    workerWorkload: (_) => const WorkerWorkloadPage(),
    paymentTracking: (_) => const PaymentTrackingPage(),
    notifications: (_) => const NotificationsPage(),
    businessExpenses: (_) => const ExpenseRecordsPage(),
    bookingScheduleWeekly: (_) =>
        const BookingTimetableScreen(initialShowWeekly: true),
    monthlyCashFlow: (_) => const MonthlyCashFlowPage(),
    workerSalary: (_) => const WorkerSalaryPage(),
  };
}
