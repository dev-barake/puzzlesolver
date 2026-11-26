import 'package:get/get.dart';

import '../../features/history/screens/history_screen.dart';
import '../../features/image_scanner/screens/image_scanner_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../screens/app_shell.dart';
import 'app_routes.dart';

abstract class AppPages {
  static final pages = <GetPage<dynamic>>[
    GetPage<dynamic>(name: AppRoutes.home, page: () => const AppShell()),
    GetPage<dynamic>(
      name: AppRoutes.scanner,
      page: () => const ImageScannerScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.history,
      page: () => const HistoryScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.settings,
      page: () => const SettingsScreen(),
    ),
  ];
}
