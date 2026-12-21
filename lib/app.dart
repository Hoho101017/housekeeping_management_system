import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:housekeeping_management_system/core/named_routes/app_routes.dart';



class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {

    return MaterialApp(
      title: 'Madam Housekeeping Service Management ',
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,

      initialRoute: AppRoutes.home,
      routes: AppRoutes.routes,

    );
  }
}
