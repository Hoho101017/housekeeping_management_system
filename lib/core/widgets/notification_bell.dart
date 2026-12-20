import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';
import 'package:housekeeping_management_system/core/named_routes/app_routes.dart';

class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      notificationProvider.select((s) => s.unreadCount),
    );

    return IconButton(
      tooltip: unread == 0
          ? 'Notifications'
          : '$unread unread notifications',
      onPressed: () => Navigator.pushNamed(
        context,
        AppRoutes.notifications,
      ),
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: Colors.red,
        label: Text('$unread'),
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Color(0xFFFBC02D),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.notifications_outlined,
            color: AppColors.primaryIndigo,
            size: 22,
          ),
        ),
      ),
    );
  }
}
