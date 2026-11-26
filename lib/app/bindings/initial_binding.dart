import 'package:get/get.dart';

import '../../core/services/local_file_store.dart';
import '../../features/history/services/history_repository.dart';
import '../controllers/app_controller.dart';
import '../services/preferences_repository.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    final store = LocalFileStore();
    Get.put<HistoryRepository>(HistoryRepository(store: store), permanent: true);
    Get.put<PreferencesRepository>(
      PreferencesRepository(store: store),
      permanent: true,
    );
    Get.put<AppController>(
      AppController(
        Get.find<PreferencesRepository>(),
        Get.find<HistoryRepository>(),
        store,
      ),
      permanent: true,
    );
  }
}
