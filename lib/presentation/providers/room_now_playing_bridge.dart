import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rehearsal_room/rehearsal_member.dart';
import '../../domain/audio/playback_remote.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import 'active_room_notifier.dart';
import 'background_audio_providers.dart';
import 'master_room_notifier.dart';
import 'singer_room_notifier.dart';

/// The room on the lock screen and in the notification (REH-59..63).
///
/// Lives only while a room screen watches it. The Modo solo never opens
/// while a room is active (REH-71), so the two never listen to
/// [PlaybackRemote] at the same time. Follows the role: after "Passar
/// mestre" it shows the new master's room, and Tocar / Pausar act for
/// everyone only on the new master (CTL-43).
class RoomNowPlayingBridge {
  RoomNowPlayingBridge(this._ref)
      : _remote = _ref.read(playbackRemoteProvider) {
    _ref.listen<ActiveRoom?>(activeRoomProvider, (_, next) {
      if (next?.role != _role) _follow(next?.role);
    });
    _follow(_ref.read(activeRoomProvider)?.role);
  }

  final Ref _ref;
  final PlaybackRemote _remote;
  RoomRole? _role;
  ProviderSubscription<Object?>? _screen;
  StreamSubscription<RemoteCommand>? _commands;
  Object? _published;
  bool _shown = false;

  void _follow(RoomRole? role) {
    _role = role;
    _screen?.close();
    _screen = null;
    unawaited(_commands?.cancel());
    _commands = null;
    switch (role) {
      case RoomRole.host:
        _followMaster();
      case RoomRole.member:
        _followSinger();
      case null:
        _clear();
    }
  }

  void _followMaster() {
    final notifier = _ref.read(masterRoomProvider.notifier);
    void show(MasterRoomState s) {
      final view = s.view;
      if (!s.inRoom || view == null || !view.localReady || view.song == null) {
        return _clear();
      }
      _show(
        NowPlaying(
          title: view.song!.name,
          subtitle: 'Sala de ${s.masterName}',
          durationMs: view.durationMs,
          playing: view.state.phase == RoomPhase.playing,
          positionMs: notifier.position.value,
        ),
        key: view.state.stateRevision,
      );
    }

    _screen =
        _ref.listen<MasterRoomState>(masterRoomProvider, (_, s) => show(s));
    show(_ref.read(masterRoomProvider));
    // "Pausar / Tocar" act for everyone (REH-60); a seek is ignored (REH-62).
    _commands = _remote.commands.listen((command) {
      final playing =
          _ref.read(masterRoomProvider).action == MasterAction.pause;
      switch (command) {
        case RemotePlay():
          if (!playing) notifier.start();
        case RemotePause():
          if (playing) notifier.pause();
        case RemoteSeek() || RemoteStop():
          return;
      }
    });
  }

  void _followSinger() {
    final notifier = _ref.read(singerRoomProvider.notifier);
    void show(SingerRoomState s) {
      final view = s.view;
      final name = view?.manifest?.name;
      if (!s.inRoom ||
          view == null ||
          view.load != MemberLoad.ready ||
          name == null) {
        return _clear();
      }
      _show(
        NowPlaying(
          title: name,
          subtitle: 'Sala de ${s.masterName}',
          durationMs: view.durationMs,
          playing: s.phase == RoomPhase.playing && !s.listening.silenced,
          positionMs: notifier.position.value,
        ),
        key: view.state?.stateRevision,
      );
    }

    _screen =
        _ref.listen<SingerRoomState>(singerRoomProvider, (_, s) => show(s));
    show(_ref.read(singerRoomProvider));
    // The singer does not control the room: "Pausar / Tocar" silence this
    // phone only (REH-61); a seek is ignored (REH-62).
    _commands = _remote.commands.listen((command) {
      switch (command) {
        case RemotePlay():
          unawaited(notifier.setSilenced(false));
        case RemotePause():
          unawaited(notifier.setSilenced(true));
        case RemoteSeek() || RemoteStop():
          return;
      }
    });
  }

  /// Published on discrete changes only; the OS runs the position on.
  void _show(NowPlaying info, {required Object? key}) {
    final identity =
        (info.title, info.subtitle, info.durationMs, info.playing, key);
    if (identity == _published) return;
    _published = identity;
    _shown = true;
    _remote.publish(info);
  }

  void _clear() {
    _published = null;
    if (!_shown) return;
    _shown = false;
    _remote.clear();
  }

  void dispose() {
    _screen?.close();
    unawaited(_commands?.cancel());
    _clear();
  }
}

/// Watched by the master and singer room screens.
final roomNowPlayingBridgeProvider =
    Provider.autoDispose<RoomNowPlayingBridge>((ref) {
  final bridge = RoomNowPlayingBridge(ref);
  ref.onDispose(bridge.dispose);
  return bridge;
});
