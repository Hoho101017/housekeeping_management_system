import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:housekeeping_management_system/core/providers/navigation_provider.dart';
import 'package:housekeeping_management_system/features/finance/providers/cash_flow_providers.dart';
import 'package:housekeeping_management_system/core/named_routes/app_routes.dart';
import 'package:housekeeping_management_system/core/widgets/notification_bell.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_schedule_screen.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  // ------------------ COLOUR THEME ------------------

  static const Color primaryIndigo = AppColors.primaryIndigo;
  static const Color darkIndigo = AppColors.darkIndigo;
  static const Color lightIndigo = Color(0xFFE8EAF6);

  static const Color secondaryYellow = Color(0xFFFBC02D);
  static const Color lightYellow = Color(0xFFFFF8E1);

  static const Color backgroundColor = Color(0xFFF5F6FC);
  static const Color darkText = Color(0xFF263238);
  static const Color greyText = Color(0xFF757B91);

  // ------------------ DASHBOARD MODULES ------------------

  static const List<Map<String, dynamic>> modules = [
    {'title': 'Customer Profile', 'icon': Icons.people_alt_rounded},
    {'title': 'Booking Schedule', 'icon': Icons.calendar_month_rounded},
    {'title': 'Worker Workload', 'icon': Icons.work_history_rounded},
    {'title': 'Worker Profile', 'icon': Icons.badge_rounded},
    {'title': 'Payment Tracking', 'icon': Icons.account_balance_wallet_rounded},
    {'title': 'Worker Salary', 'icon': Icons.payments_rounded},
    {'title': 'Business Expenses', 'icon': Icons.receipt_long_rounded},
    {'title': 'Monthly Cash Flow', 'icon': Icons.bar_chart_rounded},
  ];

  // ------------------ MESSAGE ------------------

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: primaryIndigo,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ------------------ MODULE CARD ------------------

  Widget _buildModuleCard(BuildContext context, Map<String, dynamic> module) {
    return Card(
      elevation: 2,
      shadowColor: primaryIndigo.withValues(alpha: 0.08),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          switch (module['title']) {
            case 'Customer Profile':
              Navigator.pushNamed(context, AppRoutes.customerProfile);
              break;

            case 'Worker Profile':
              Navigator.pushNamed(context, AppRoutes.workerProfile);
              break;

            case 'Booking Schedule':
              Navigator.pushNamed(
                context,
                AppRoutes.bookingScheduleWeekly,
              );
              break;

            case 'Worker Workload':
              Navigator.pushNamed(context, AppRoutes.workerWorkload);
              break;

            case 'Payment Tracking':
              Navigator.pushNamed(context, AppRoutes.paymentTracking);
              break;

            case 'Business Expenses':
              Navigator.pushNamed(context, AppRoutes.businessExpenses);
              break;

            case 'Monthly Cash Flow':
              Navigator.pushNamed(context, AppRoutes.monthlyCashFlow);
              break;

            case 'Worker Salary':
              Navigator.pushNamed(context, AppRoutes.workerSalary);
              break;

            default:
              _showMessage(context, '${module['title']} selected');
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,

            children: [
              // Module icon
              Container(
                width: 41,
                height: 41,
                decoration: BoxDecoration(
                  color: lightYellow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  module['icon'] as IconData,
                  color: primaryIndigo,
                  size: 29,
                ),
              ),

              const SizedBox(height: 10),

              // Module title
              Text(
                module['title'] as String,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------ WELCOME BANNER ------------------

  Widget _buildWelcomeBanner(WidgetRef ref) {
    // This month's net profit = paid income - (business expenses + salaries)
    final netAsync = ref.watch(currentMonthNetProvider);
    final amountText = netAsync.when(
      data: (v) => NumberFormat('#,##0.00').format(v),
      loading: () => '...',
      error: (_, __) => '--',
    );

    return Container(
      width: double.infinity,
      height: 205,

      // Keep the banner shadow
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: darkIndigo.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),

      // Clip the image within the banner
      child: ClipRect(
        child: Stack(
          children: [
            // Display the banner image without adding any overlay
            Positioned.fill(
              child: Image.asset(
                'assets/images/homepage_card.png',
                fit: BoxFit.fill,
                alignment: Alignment.center,
              ),
            ),

            // Welcome banner content
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 18,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Administrator label
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: secondaryYellow,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'ADMINISTRATOR',
                        style: TextStyle(
                          color: darkIndigo,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),

                    const SizedBox(height: 1),

                    // Welcome heading
                    const Text(
                      'Welcome Back!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    // Welcome description
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 225),
                      child: Text.rich(
                        TextSpan(
                          text: 'Your monthly net profit : RM ',
                          children: [
                            TextSpan(
                              text: amountText,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: secondaryYellow,
                              ),
                            ),
                          ],
                        ),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------ MAIN BUILD ------------------


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Re-read the profit figure whenever the Home tab is opened.
    ref.listen<int>(navigationProvider, (prev, next) {
      if (next == 0 && prev != 0) ref.invalidate(currentMonthNetProvider);
    });

    return Scaffold(
      backgroundColor: backgroundColor,

      // AppBar
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Madam Housekeeping',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        actions: [
          NotificationBell(key: const Key('notification_bell')),
        ],
      ),

      // Dashboard content
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome banner
              _buildWelcomeBanner(ref),

              const SizedBox(height: 25),

              // Module cards
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 1),

                    // Eight module cards
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: modules.length,
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.3,
                      ),
                      itemBuilder: (context, index) {
                        return _buildModuleCard(context, modules[index]);
                      },
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),


    );
  }

}
