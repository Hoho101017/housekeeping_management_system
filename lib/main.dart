import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/app.dart';

//main entrance of the system
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://mzkfytiwsdoaikmoiyzw.supabase.co',
    publishableKey: 'sb_publishable_lcYgnongEJYCRNkYUwPXYA_6hDS7BHV',
  );

  runApp(const ProviderScope(child: MyApp()));
}
