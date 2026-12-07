import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/local_profile.dart';
import '../providers/profile_notifier.dart';

import '../screens/coming_soon/coming_soon_screen.dart';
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
/// (`context.goNamed(...)`), never raw path strings. `studio` still renders
/// the shared [ComingSoonScreen] placeholder.
final routerProvider = Provider<GoRouter>((ref) {
  // The router is built once; profile changes re-run the redirect.
  final profileChanged = ValueNotifier(0);
  ref.listen(profileProvider, (_, __) => profileChanged.value++);
  ref.onDispose(profileChanged.dispose);

  return GoRouter(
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
        path: '/',
        name: 'library',
        builder: (context, state) => const LibraryScreen(),
      ),
      GoRoute(
        path: '/songs/:id',
        name: 'song-detail',
        builder: (context, state) =>
            SongDetailScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/room/create',
        name: 'room-create',
        builder: (context, state) =>
            RoomCreateScreen(songId: state.uri.queryParameters['songId']),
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
      GoRoute(
        path: '/room/join',
        name: 'room-join',
        builder: (context, state) => const RoomJoinScreen(),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/profile/edit',
        name: 'profile-edit',
        builder: (context, state) => const ProfileEditScreen(),
      ),
      GoRoute(
        path: '/profile/data',
        name: 'your-data',
        builder: (context, state) => const YourDataScreen(),
      ),
      GoRoute(
        path: '/import',
        name: 'package-import',
        builder: (context, state) => const PackageImportScreen(),
      ),
      GoRoute(
        path: '/solo-player/:id',
        name: 'solo-player',
        builder: (context, state) =>
            SoloPlayerScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/studio',
        name: 'studio',
        builder: (context, state) =>
            const ComingSoonScreen(title: 'Studio — corte de áudio'),
      ),
      GoRoute(
        path: '/track-align/:id',
        name: 'track-align',
        builder: (context, state) =>
            TrackAlignScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/lyrics-editor/:id',
        name: 'lyrics-editor',
        builder: (context, state) =>
            LyricsEditorScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/song-history/:id',
        name: 'song-history',
        builder: (context, state) =>
            RehearsalHistoryScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/song-editor',
        name: 'song-create',
        builder: (context, state) => const SongEditorScreen(),
      ),
      // "Enviar faixa": an existing song's tracks; `?naipe=tenor` opens the
      // picker for that naipe.
      GoRoute(
        path: '/song-editor/:id',
        name: 'track-upload',
        builder: (context, state) => SongEditorScreen(
          songId: state.pathParameters['id'],
          initialNaipe:
              Naipe.values.asNameMap()[state.uri.queryParameters['naipe']],
        ),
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
