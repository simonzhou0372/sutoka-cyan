import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_page.dart';
import '../../features/downloads/presentation/downloads_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/home/presentation/search_page.dart';
import '../../features/home/presentation/history_page.dart';
import '../../features/home/presentation/explore_page.dart';
import '../../features/library/presentation/library_page.dart';
import '../../features/media/presentation/media_detail_page.dart';
import '../../features/media/presentation/manga_reader_page.dart';
import '../../features/media/presentation/fullscreen_player_page.dart';
import '../../features/media/state/media_player_controller.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../shared/models/source_runtime_models.dart';
import '../../shared/navigation/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>?;
                  return SearchPage(
                    initialTag: extra?['tag'] as String?,
                    initialCategory: extra?['category'] as String?,
                    initialSourceId: extra?['sourceId'] as String?,
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (context, state) => const HistoryPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExplorePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/downloads',
                builder: (context, state) => const DownloadsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/media',
                builder: (context, state) {
                  final payload = state.extra as SourceMediaRoutePayload?;
                  return MediaDetailPage(payload: payload);
                },
              ),
              GoRoute(
                path: '/reader',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>?;
                  return MangaReaderPage(
                    images: extra?['images'] as List<String>? ?? [],
                    sourceId: extra?['sourceId'] as String? ?? '',
                    title: extra?['title'] as String? ?? '',
                    initialPage: extra?['initialPage'] as int? ?? 0,
                    imageHeaders: extra?['imageHeaders'] as Map<String, String>?,
                  );
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/player/fullscreen',
        builder: (context, state) {
          final item = state.extra as MediaPlayerItem?;
          return FullScreenPlayerPage(item: item);
        },
      ),
    ],
  );
});
