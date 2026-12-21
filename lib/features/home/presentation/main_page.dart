
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/core/providers/navigation_provider.dart';
import 'package:housekeeping_management_system/core/widgets/bottom_navigation_bar.dart';
import 'package:housekeeping_management_system/core/named_routes/app_routes.dart';

import 'package:housekeeping_management_system/features/home/presentation/home_page.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_schedule_screen.dart';
import 'package:housekeeping_management_system/features/workload/presentation/screens/workload_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/expenses_page.dart';

// This key allows the BottomNavBar to control the nested Navigator.
final GlobalKey<NavigatorState> moduleNavigatorKey =
GlobalKey<NavigatorState>();

class MainPage extends ConsumerWidget {
  const MainPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      // All module pages will open inside this Navigator.
      body: Navigator(
        key: moduleNavigatorKey,
        initialRoute: '/main-tabs',
        // Avoid Flutter synthesizing a '/' route before '/main-tabs'. That
        // route is not part of this nested navigator and would show Page not
        // found when the back button pops the tab root.
        onGenerateInitialRoutes: (navigator, initialRoute) => [
          MaterialPageRoute(
            settings: const RouteSettings(name: '/main-tabs'),
            builder: (_) => const MainTabsPage(),
          ),
        ],

        onGenerateRoute: (settings) {
          // Display the four main navigation tabs.
          if (settings.name == '/main-tabs') {
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MainTabsPage(),
            );
          }

          // Open other modules inside the same Navigator.
          final builder = AppRoutes.routes[settings.name];

          if (builder != null && settings.name != AppRoutes.home) {
            return MaterialPageRoute(
              settings: settings,
              builder: builder,
            );
          }

          return MaterialPageRoute(
            builder: (_) => const Scaffold(
              body: Center(child: Text('Page not found')),
            ),
          );
        },
      ),

      // Keep BottomNavBar outside the nested Navigator.
      bottomNavigationBar: BottomNavBar(
        navigatorKey: moduleNavigatorKey,
      ),
    );
  }
}

// This widget displays the four main tabs.
class MainTabsPage extends ConsumerWidget {
  const MainTabsPage({super.key});

  static const List<Widget> _pages = [
    HomePage(),
    BookingTimetableScreen(),
    WorkerWorkloadPage(),
    ExpensesPage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(navigationProvider);

    return IndexedStack(
      index: currentIndex,
      children: _pages,
    );
  }
}
