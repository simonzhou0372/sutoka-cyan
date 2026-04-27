import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/downloads/state/download_queue_controller.dart';
import '../../features/library/state/library_controller.dart';
import '../../features/library/state/local_favorites_controller.dart';
import '../../features/settings/state/app_settings_controller.dart';
import '../../features/source/services/js_render/js_render_engine.dart';
import '../../features/source/services/js_render/inappwebview_js_render_engine.dart';
import '../../features/source/services/source_import_service.dart';
import '../../features/source/services/source_oauth_service.dart';
import '../../features/source/services/source_runtime_service.dart';
import '../../features/source/state/source_cookie_controller.dart';
import '../../features/source/state/source_oauth_controller.dart';
import '../../features/source/state/source_registry_controller.dart';
import '../../features/home/presentation/history_page.dart';
import '../data/mock_data.dart';
import '../models/download_task.dart';
import '../models/media_item.dart';
import '../models/source_config.dart';
import '../models/user_profile.dart';

final userProfileProvider = Provider<UserProfile>((ref) => mockProfile);

final featuredMediaProvider = Provider<List<MediaItem>>((ref) => mockMedia);

final historyProvider = StateNotifierProvider<HistoryController, List<HistoryItem>>(
  (ref) => HistoryController(),
);

final sourceImportServiceProvider = Provider((ref) => SourceImportService());

final jsRenderEngineFactoryProvider = Provider<JsRenderEngineFactory>((ref) {
  return InAppWebViewJsRenderEngineFactory();
});

final sourceRuntimeServiceProvider = Provider((ref) {
  final jsRenderFactory = ref.watch(jsRenderEngineFactoryProvider);
  return SourceRuntimeService(jsRenderEngineFactory: jsRenderFactory);
});

final sourceRegistryProvider =
    StateNotifierProvider<SourceRegistryController, SourceRegistryState>(
  (ref) => SourceRegistryController(ref.watch(sourceImportServiceProvider)),
);

final sourceCookiesProvider =
    StateNotifierProvider<SourceCookieController, Map<String, String>>(
  (ref) => SourceCookieController(),
);

final sourceJwtTokensProvider =
    StateNotifierProvider<SourceJwtTokenController, Map<String, String>>(
  (ref) => SourceJwtTokenController(),
);

final sourceOAuthProvider =
    StateNotifierProvider<SourceOAuthController, Map<String, dynamic>>(
  (ref) => SourceOAuthController(),
);

final sourceOAuthServiceProvider = Provider((ref) => SourceOAuthService());

final appSettingsProvider =
    StateNotifierProvider<AppSettingsController, AppSettingsState>(
  (ref) => AppSettingsController(),
);

final sourceConfigsProvider = Provider<List<SourceConfig>>((ref) {
  return ref.watch(sourceRegistryProvider).sources;
});

final downloadQueueProvider =
    StateNotifierProvider<DownloadQueueController, List<DownloadTask>>(
  (ref) => DownloadQueueController(mockDownloads),
);

final libraryProvider =
    StateNotifierProvider<LibraryController, LibraryState>(
  (ref) => LibraryController(ref),
);

final localFavoritesProvider =
    StateNotifierProvider<LocalFavoritesController, LocalFavoritesState>(
  (ref) => LocalFavoritesController(),
);
