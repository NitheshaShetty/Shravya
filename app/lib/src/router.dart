// Navigation (plan 4.4): 4 tabs, each with its own stack and scroll place.
import 'package:go_router/go_router.dart';

import 'package:material_ui/material_ui.dart';

import 'home/home_screen.dart';
import 'import/import_screen.dart';
import 'import/paste_screen.dart';
import 'library/library_screen.dart';
import 'player/player_screen.dart';
import 'preview/preview_screen.dart';
import 'privacy/policy_screen.dart';
import 'start_from/section_list_screen.dart';
import 'settings/settings_screen.dart';
import 'shell/app_shell.dart';
import 'voices/document_voice_view.dart';
import 'voices/voices_screen.dart';

abstract final class Routes {
  static const home = '/home';
  static const library = '/library';
  static const voices = '/voices';
  static const settings = '/settings';

  /// The privacy policy (ST-25), above the tabs.
  static const privacyPolicy = '/settings/privacy';

  /// On the Home tab's stack, so the bottom bar stays (ST-09 plan 4.5).
  static const import = '/home/import';
  static const paste = '/home/paste';

  /// The text found, after reading (ST-10).
  static const preview = '/home/preview';

  /// The full section list of the "Start from" card (ST-11).
  static const previewSections = '/home/preview/sections';

  /// The voice list for the open document (ST-12).
  static const previewVoice = '/home/preview/voice';

  /// The player (ST-14): above the tabs, with the preview kept under it.
  static const player = '/home/preview/player';
}

GoRouter buildRouter() {
  final root = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: root,
    initialLocation: Routes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'import',
                    builder: (_, _) => const ImportScreen(),
                  ),
                  GoRoute(
                    path: 'paste',
                    builder: (_, _) => const PasteScreen(),
                  ),
                  GoRoute(
                    path: 'preview',
                    builder: (_, _) => const PreviewScreen(),
                    routes: [
                      GoRoute(
                        path: 'sections',
                        builder: (_, _) => const SectionListScreen(),
                      ),
                      GoRoute(
                        path: 'voice',
                        builder: (_, _) => const DocumentVoiceScreen(),
                      ),
                      GoRoute(
                        path: 'player',
                        parentNavigatorKey: root,
                        pageBuilder: (context, state) =>
                            playerPage(state.pageKey),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.library,
                builder: (_, _) => const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.voices,
                builder: (_, _) => const VoicesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  // Above the tabs, as the player (ST-25 plan 3.3).
                  GoRoute(
                    path: 'privacy',
                    parentNavigatorKey: root,
                    builder: (_, _) => const PolicyScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
