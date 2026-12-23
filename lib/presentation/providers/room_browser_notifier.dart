import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/core/failures.dart';
import '../../domain/session/ids.dart';
import '../../domain/session/room_discovery.dart';
import 'active_room_notifier.dart';
import 'join_room_notifier.dart';

/// The rooms on this Wi‑Fi for the Ensaiar tab (NAV-08, NAV-12): the same
/// phases and tiles as Entrar em sala, without joining.
class RoomBrowserState {
  const RoomBrowserState({
    this.phase = JoinPhase.searching,
    this.rooms = const [],
  });

  /// [JoinPhase.searching], [JoinPhase.noneFound] or
  /// [JoinPhase.permissionDenied].
  final JoinPhase phase;
  final List<RoomTileView> rooms;
}

/// Looks for rooms while the Ensaiar tab shows ([start] / [stop], NAV-13).
class RoomBrowserNotifier extends StateNotifier<RoomBrowserState> {
  RoomBrowserNotifier(Ref ref)
      : _rooms = ref.read(activeRoomProvider.notifier),
        _searchTimeout = ref.read(joinSearchTimeoutProvider),
        super(const RoomBrowserState());

  final ActiveRoomNotifier _rooms;
  final Duration _searchTimeout;
  final Map<RoomId, DiscoveredRoom> _found = {};
  StreamSubscription<DiscoveredRoom>? _search;
  Timer? _noneTimer;

  /// Searches from scratch; also "Procurar de novo". Never while a room is
  /// open: [ActiveRoomNotifier.search] leaves the active room first.
  Future<void> start() async {
    stop();
    if (_rooms.state != null) return;
    _found.clear();
    state = const RoomBrowserState();
    final search = await _rooms.search();
    if (!mounted) return;
    search.when(
      success: (rooms) {
        _search = rooms.listen(_onRoom, onError: _onError);
        _noneTimer = Timer(_searchTimeout, () {
          if (mounted && _found.isEmpty) {
            state = const RoomBrowserState(phase: JoinPhase.noneFound);
          }
        });
      },
      failure: (_) =>
          state = const RoomBrowserState(phase: JoinPhase.noneFound),
    );
  }

  /// Stops listening. The discovery itself is left to the next search, which
  /// closes it: closing here could end the one Entrar em sala just started.
  void stop() {
    _noneTimer?.cancel();
    _noneTimer = null;
    _search?.cancel();
    _search = null;
  }

  void _onRoom(DiscoveredRoom room) {
    if (!mounted) return;
    if (room.available) {
      _found[room.id] = room;
    } else {
      _found.remove(room.id);
    }
    state = RoomBrowserState(
      phase: _found.isEmpty && state.phase == JoinPhase.noneFound
          ? JoinPhase.noneFound
          : JoinPhase.searching,
      rooms: [
        for (final r in _found.values)
          RoomTileView(
              id: r.id, masterName: r.masterName, songName: r.songName),
      ],
    );
  }

  void _onError(Object error) {
    if (!mounted) return;
    final denied =
        error is Failure && error.code == 'discovery.permission-denied';
    state = RoomBrowserState(
      phase: denied ? JoinPhase.permissionDenied : JoinPhase.noneFound,
      rooms: state.rooms,
    );
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

final roomBrowserProvider =
    StateNotifierProvider.autoDispose<RoomBrowserNotifier, RoomBrowserState>(
  RoomBrowserNotifier.new,
);
