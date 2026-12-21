import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/core/providers/navigation_provider.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';
class BottomNavBar extends ConsumerWidget {
  const BottomNavBar({
    super.key,
    required this.navigatorKey,
  });
  // Receive the Nested Navigator key from MainPage.
  final GlobalKey<NavigatorState> navigatorKey;

  static const Color primaryIndigo = AppColors.primaryIndigo;
  static const Color secondaryYellow = Color(0xFFFBC02D);
  // Return to the main tabs before changing navigation.
  void _selectTab(WidgetRef ref, int index) {
    // Remove the currently opened module pages.
    navigatorKey.currentState?.popUntil(
          (route) => route.settings.name == '/main-tabs',
    );

    // Change to the selected bottom navigation tab.
    ref.read(navigationProvider.notifier).changeTab(index);

    // Refresh notifications when Home is selected.
    if (index == 0) {
      ref.read(notificationProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(navigationProvider);

    final items = [
      (Icons.home_outlined, Icons.home, 'Home'),
      (Icons.calendar_month_outlined, Icons.calendar_month, 'Bookings'),
      (Icons.groups_outlined, Icons.groups, 'Workload'),
      (Icons.receipt_long_outlined, Icons.receipt_long, 'Expenses'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: primaryIndigo.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,

        child: Row(
          children: [
            // First two items: Home and Bookings
            ...List.generate(2, (index) {
              final isSelected = currentIndex == index;
              final item = items[index];

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    _selectTab(ref, index);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryIndigo
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? item.$2 : item.$1,
                          color: isSelected
                              ? secondaryYellow
                              : primaryIndigo,
                          size: 20,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$3,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isSelected
                                ? secondaryYellow
                                : primaryIndigo,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // Middle yellow Add Booking button
            SizedBox(
              width: 64,
              height: 64,
              child: Center(
                child: GestureDetector(
                  // Open Create Booking as a full-screen page.
                  // This hides the Bottom Navigation Bar.
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CreateBookingScreen(),
                      ),
                    );
                  },
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: secondaryYellow,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add,
                      color: primaryIndigo,
                      size: 34,
                    ),
                  ),
                ),
              ),
            ),

            // Last two items: Workload and Expenses
            ...List.generate(2, (index) {
              final actualIndex = index + 2;
              final isSelected = currentIndex == actualIndex;
              final item = items[actualIndex];

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    _selectTab(ref, actualIndex);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryIndigo
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? item.$2 : item.$1,
                          color: isSelected
                              ? secondaryYellow
                              : primaryIndigo,
                          size: 23,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$3,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isSelected
                                ? secondaryYellow
                                : primaryIndigo,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),

      ),
    );
  }
}
