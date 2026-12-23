import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/local_profile.dart';
import '../providers/profile_notifier.dart';
import 'app_shell.dart';

import '../screens/studio/studio_screen.dart';
import '../screens/rehearse/rehearse_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/package_import/package_import_screen.dart';
import '../screens/privacy/your_data_screen.dart';
import '../screens/profile/profile_edit_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/room_create/room_create_screen.dart';
import '../screens/room_join/room_join_screen.dart';
import '../screens/room_master/master_room_screen.dart';
import '../screens/room_member/room_member_screen.dart';
import '../screens/history/rehearsal_history_screen.dart';
import '../screens/library/library_screen.dart';
import '../screens/lyrics_editor/lyrics_editor_screen.dart';
import '../screens/solo_player/solo_player_screen.dart';
import '../../domain/entities/naipe.dart';
import '../screens/song_detail/song_detail_screen.dart';
import '../screens/song_editor/song_editor_screen.dart';
import '../screens/track_align/track_align_screen.dart';

/// The app's single `GoRouter` instance (AD-012). Routes are always named
/// (`context.goNamed(...)`), never raw path strings.
final routerProvider = Provider<GoRouter>((ref) {
  // The router is built once; profile changes re-run the redirect.
  final profileChanged = ValueNotifier(0);
  ref.listen(profileProvider, (_, __) => profileChanged.value++);
  ref.onDispose(profileChanged.dispose);

  // Second-level screens sit on the root navigator and cover the bar
  // (NAV-05); their paths still nest under their tab.
  final root = GlobalKey<NavigatorState>();
  GoRoute top(String path, String name, GoRouterWidgetBuilder builder) =>
      GoRoute(
        path: path,
        name: name,
        parentNavigatorKey: root,
        builder: builder,
      );
  String id(GoRouterState state) => state.pathParameters['id']!;

  return GoRouter(
    navigatorKey: root,
    initialLocation: '/',
    refreshListenable: profileChanged,
    redirect: (context, state) =>
        redirectFor(ref.read(profileProvider), state.matchedLocation),
    routes: [
      GoRoute(
        path: _onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/room/host',
        name: 'room-host',
        builder: (context, state) => const MasterRoomScreen(),
      ),
      GoRoute(
        path: '/room/member',
        name: 'room-member',
        builder: (context, state) => const RoomMemberScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/',
              name: 'library',
              builder: (context, state) => const LibraryScreen(),
              routes: [
                GoRoute(
                  path: 'songs/:id',
                  name: 'song-detail',
                  parentNavigatorKey: root,
                  builder: (context, state) =>
                      SongDetailScreen(songId: id(state)),
                  routes: [
                    // "Enviar faixa": an existing song's tracks;
                    // `?naipe=tenor` opens the picker for that naipe.
                    top(
                      'tracks',
                      'track-upload',
                      (context, state) => SongEditorScreen(
                        songId: id(state),
                        initialNaipe: Naipe.values
                            .asNameMap()[state.uri.queryParameters['naipe']],
                      ),
                    ),
                    top(
                        'align',
                        'track-align',
                        (context, state) =>
                            TrackAlignScreen(songId: id(state))),
                    top(
                        'lyrics',
                        'lyrics-editor',
                        (context, state) =>
                            LyricsEditorScreen(songId: id(state))),
                    top('studio', 'studio',
                        (context, state) => StudioScreen(songId: id(state))),
                    top(
                        'history',
                        'song-history',
                        (context, state) =>
                            RehearsalHistoryScreen(songId: id(state))),
                    top(
                        'solo',
                        'solo-player',
                        (context, state) =>
                            SoloPlayerScreen(songId: id(state))),
                  ],
                ),
                top('new-song', 'song-create',
                    (context, state) => const SongEditorScreen()),
                top('import', 'package-import',
                    (context, state) => const PackageImportScreen()),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/rehearse',
              name: 'rehearse',
              builder: (context, state) => const RehearseScreen(),
              routes: [
                top(
                    'create',
                    'room-create',
                    (context, state) => RoomCreateScreen(
                        songId: state.uri.queryParameters['songId'])),
                top(
                    'join',
                    'room-join',
                    (context, state) => RoomJoinScreen(
                        initialRoom: state.uri.queryParameters['room'])),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/profile',
              name: 'profile',
              builder: (context, state) => const ProfileScreen(),
              routes: [
                top('edit', 'profile-edit',
                    (context, state) => const ProfileEditScreen()),
                top('data', 'your-data',
                    (context, state) => const YourDataScreen()),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
});

const _onboarding = '/onboarding';

/// Where [location] goes for this [profile] (PRF-01/02/33): without a name
/// every route opens the onboarding, and with one the onboarding opens the
/// Biblioteca. While the profile loads, or when it cannot be read, nothing
/// redirects: a read error must not look like a new device.
String? redirectFor(AsyncValue<LocalProfile> profile, String location) {
  final p = profile.valueOrNull;
  if (p == null) return null;
  final atOnboarding = location == _onboarding;
  if (!p.onboarded) return atOnboarding ? null : _onboarding;
  return atOnboarding ? '/' : null;
}
