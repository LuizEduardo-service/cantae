import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rehearsal_room/rehearsal_member.dart';
import '../../data/session/room_application_message.dart';
import '../../domain/entities/lyric_line.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../../l10n/l10n.dart';
import '../formatting/rehearsal_format.dart';
import 'active_room_notifier.dart';
import 'library_providers.dart';
import 'rehearsal_providers.dart';
import 'room_exit_notice.dart';
import 'room_listening.dart';

/// The audio card of the Tela do Visitante (VIS-28..37, VIS-48).
enum VisitorCard {
  /// "Você está sem áudio" + "Pedir áudio".
  noAudio,

  /// "Pedido enviado" + "Cancelar pedido".
  requested,

  /// "Áudio liberado" (granted by the master or a song already here), with
  /// "Carregando a música…" while it loads, then "Silenciar".
  granted,

  /// "Não deu para carregar a música." + "Tentar de novo".
  failed,
}

/// The Tela do Visitante (UI_SPEC §6.11). The ticking position comes from
/// [VisitorRoomNotifier.position].
class VisitorRoomState {
  /// False when this device is not in a room (the screen goes back to the
  /// Biblioteca).
  final bool inRoom;

  /// What the Biblioteca says after the room ended on its own (VIS-27);
  /// `null` after "Sair".
  final String? exitNotice;
  final String masterName;
  final RehearsalMemberView? view;
  final RoomListeningState listening;

  const VisitorRoomState({
    required this.inRoom,
    this.exitNotice,
    this.masterName = '',
    this.view,
    this.listening = const RoomListeningState(),
  });

  VisitorRoomState copyWith({
    RehearsalMemberView? view,
    RoomListeningState? listening,
    String? masterName,
  }) =>
      VisitorRoomState(
        inRoom: inRoom,
        exitNotice: exitNotice,
        masterName: masterName ?? this.masterName,
        view: view ?? this.view,
        listening: listening ?? this.listening,
      );

  /// The room ending, as the Cantor hears it (VIS-27): `null` while the
  /// room goes on.
  static String? exitNoticeOf(RehearsalMemberView view) =>
      switch (view.connection) {
        MemberConnection.ended => view.endReason == RoomEndReason.inactivity
            ? roomIdleClosedNotice
            : l10nPtBr.roomEndedByMaster,
        MemberConnection.rejoinFailed => l10nPtBr.roomRejoinFailed,
        _ => null,
      };

  MemberLoad get load => view?.load ?? MemberLoad.waiting;
  MemberConnection get connection =>
      view?.connection ?? MemberConnection.synced;
  RoomPhase get phase => view?.state?.phase ?? RoomPhase.stopped;
  String? get songName => view?.manifest?.name;
  VisitorAudio get audio => view?.audio ?? VisitorAudio.none;

  /// The `StatusPill` (VIS-17/18).
  String get statusLabel => switch (connection) {
        MemberConnection.synced ||
        MemberConnection.ended =>
          l10nPtBr.roleVisitor,
        MemberConnection.weak => l10nPtBr.connectionWeakTitle,
        MemberConnection.offline ||
        MemberConnection.rejoinFailed =>
          l10nPtBr.statusOffline,
      };

  /// The song name, or "Sala de <Mestre>" with no song (VIS-19/20).
  String get title => songName ?? l10nPtBr.roomOf(masterName);

  /// "Sala de Marina · tocando 0:52" (VIS-20); with no song, "Aguardando o
  /// Mestre escolher a música" (VIS-19).
  String headerLine(int positionMs) {
    final t = l10nPtBr;
    if (songName == null) return t.waitingMasterSong;
    return switch (phase) {
      RoomPhase.playing =>
        t.roomPlayingAt(masterName, formatDuration(positionMs)),
      RoomPhase.paused =>
        t.roomPausedAt(masterName, formatDuration(positionMs)),
      RoomPhase.stopped => t.roomStopped(masterName),
    };
  }

  /// "Repetindo trecho 0:41–1:12" (VIS-21).
  String? get loopCaption {
    final start = view?.loopStartMs;
    final end = view?.loopEndMs;
    if (start == null || end == null) return null;
    return l10nPtBr.loopRepeating(formatDuration(start), formatDuration(end));
  }

  VisitorCard get card => switch (audio) {
        VisitorAudio.none => VisitorCard.noAudio,
        VisitorAudio.requested => VisitorCard.requested,
        VisitorAudio.granted ||
        VisitorAudio.ownSong =>
          load == MemberLoad.failed ? VisitorCard.failed : VisitorCard.granted,
      };

  String get cardTitle => switch (card) {
        VisitorCard.noAudio => l10nPtBr.visitorNoAudio,
        VisitorCard.requested => l10nPtBr.visitorRequestSent,
        VisitorCard.granted => l10nPtBr.visitorAudioGranted,
        VisitorCard.failed => l10nPtBr.songLoadFailed,
      };

  /// VIS-32: until the granted song loads.
  String? get loadingText =>
      card == VisitorCard.granted && load == MemberLoad.loading
          ? l10nPtBr.songLoading
          : null;

  /// VIS-48.
  String? get ownSongText =>
      audio == VisitorAudio.ownSong ? l10nPtBr.visitorOwnSong : null;

  /// The lines with a time, for the `LyricView` (VIS-22).
  List<LyricLine> get timedLyrics => [
        for (final line in view?.manifest?.lyrics ?? const <LyricLine>[])
          if (line.onsetMs != null) line,
      ];

  /// VIS-23.
  String? get noLyricsText =>
      songName != null && timedLyrics.isEmpty ? l10nPtBr.noSyncedLyrics : null;
}

/// The Visitante's room: the member rehearsal's view, the full choir with
/// "Silenciar" once audio is here (D2), and the Visitante's actions.
class VisitorRoomNotifier extends StateNotifier<VisitorRoomState> {
  VisitorRoomNotifier(
    this._ref, {
    Duration tick = const Duration(milliseconds: 250),
  })  : _tick = tick,
        super(const VisitorRoomState(inRoom: false)) {
    final room = _ref.read(activeRoomProvider);
    final member = room?.member;
    if (room == null || room.role != RoomRole.member || member == null) {
      return;
    }
    _room = room;
    _listening = room.listening;
    state = VisitorRoomState(
      inRoom: true,
      masterName: room.masterName,
      view: member.current,
    );
    _subscriptions
      // The latest view, not the queued one: an older view must not undo
      // the card an action just changed.
      ..add(member.view.listen((_) => _onView(member.current)))
      ..add(member.audioRefusals.listen((_) => _toast(
          _ref.read(l10nProvider).visitorAudioRefused(state.masterName))))
      ..add(member.masterChanges.listen((name) {
        _toast(_ref.read(l10nProvider).roleNoticeNewMaster(name));
        if (mounted) state = state.copyWith(masterName: name);
      }));
    final listening = _listening;
    if (listening != null) {
      _subscriptions.add(listening.toasts.listen(_toast));
    }
    _onView(member.current);
    _ref.listen<ActiveRoom?>(activeRoomProvider, (_, next) {
      if (_room != null && next?.controller != _room!.controller) {
        _left(notice: null);
      }
    });
  }

  final Ref _ref;
  final Duration _tick;
  RoomListening? _listening;
  ActiveRoom? _room;
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final _toasts =
      StreamController<String>.broadcast(onListen: _flushToasts);

  /// Toasts from before the screen listened (the lock screen bridge may
  /// build this notifier first): the screen shows them when it listens.
  final _pendingToasts = <String>[];
  final _position = ValueNotifier<int>(0);
  Timer? _ticker;
  (bool, String?, int)? _listeningKey;
  bool _toldApproved = false;

  /// The room position in this phone's clock; ticks only while playing.
  ValueListenable<int> get position => _position;

  /// One-shot toast messages (VIS-06, VIS-33, VIS-35).
  Stream<String> get toasts => _toasts.stream;

  RehearsalMember? get _member => _room?.member;

  /// "Pedir áudio" (VIS-29): the card changes at once.
  Future<void> requestAudio() => _act((member) => member.requestAudio());

  /// "Cancelar pedido" (VIS-30): the card changes at once.
  Future<void> cancelAudioRequest() =>
      _act((member) => member.cancelAudioRequest());

  Future<void> _act(Future<void> Function(RehearsalMember) action) async {
    final member = _member;
    if (member == null) return;
    final sent = action(member);
    _onView(member.current);
    await sent;
  }

  /// "Silenciar" / "Voltar o áudio" on this phone only (VIS-35).
  Future<void> toggleSilence() =>
      setSilenced(!(_listening?.state.silenced ?? false));

  /// Also the lock screen's Pausar / Tocar (VIS-39).
  Future<void> setSilenced(bool silenced) async {
    await _listening?.setSilenced(silenced);
    if (mounted) state = state.copyWith(listening: _listening?.state);
  }

  /// "Tentar de novo" (VIS-37).
  Future<void> retryLoad() async => _member?.retryLoad();

  /// "Sair", after the confirmation (VIS-26).
  Future<void> leave() async {
    await _ref.read(activeRoomProvider.notifier).close();
    _left(notice: null);
  }

  void _onView(RehearsalMemberView view) {
    if (!mounted || !state.inRoom) return;
    final notice = VisitorRoomState.exitNoticeOf(view);
    if (notice != null) {
      _left(notice: notice);
      _toast(notice);
      unawaited(_ref.read(activeRoomProvider.notifier).close());
      return;
    }
    if (view.approvedAsVisitorFromSinger && !_toldApproved) {
      _toldApproved = true;
      _toast(_ref
          .read(l10nProvider)
          .visitorApproved(view.masterName ?? state.masterName));
    }
    final ready = view.load == MemberLoad.ready;
    final revision = view.manifest?.songRevision ?? 0;
    final key = (ready, view.manifest?.songId, revision);
    if (key != _listeningKey) {
      _listeningKey = key;
      // A song received with audio is now in the library (VIS-46).
      if (ready) _ref.invalidate(songsProvider);
      unawaited(_listening
          ?.useSong(ready ? view.song : null, revision: revision)
          .then((_) {
        if (mounted) state = state.copyWith(listening: _listening?.state);
      }));
    }
    unawaited(_listening?.setRoomMetronome(view.metronomeOn));
    state = state.copyWith(
      view: view,
      listening: _listening?.state,
      masterName: view.masterName,
    );
    _followPosition(view);
  }

  void _followPosition(RehearsalMemberView view) {
    _ticker?.cancel();
    _ticker = null;
    _position.value = _positionOf(view);
    if (view.state?.phase == RoomPhase.playing) {
      _ticker = Timer.periodic(_tick, (_) {
        final current = state.view;
        if (current != null) _position.value = _positionOf(current);
      });
    }
  }

  /// Without a loaded song the length is unknown (0): the position runs
  /// unbounded, and the song's end arrives as a new state from the master.
  int _positionOf(RehearsalMemberView view) =>
      view.state?.positionAt(
        _ref.read(clockProvider)().millisecondsSinceEpoch,
        view.load == MemberLoad.ready ? view.durationMs : 1 << 31,
      ) ??
      0;

  void _toast(String message) {
    if (_toasts.isClosed) return;
    if (_toasts.hasListener) {
      _toasts.add(message);
    } else {
      _pendingToasts.add(message);
    }
  }

  void _flushToasts() {
    _pendingToasts
      ..forEach(_toasts.add)
      ..clear();
  }

  void _left({required String? notice}) {
    _room = null;
    _ticker?.cancel();
    _ticker = null;
    if (mounted) {
      state = VisitorRoomState(
        inRoom: false,
        exitNotice: notice,
        masterName: state.masterName,
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    unawaited(_toasts.close());
    _position.dispose();
    super.dispose();
  }
}

final visitorRoomProvider =
    StateNotifierProvider.autoDispose<VisitorRoomNotifier, VisitorRoomState>(
  VisitorRoomNotifier.new,
);
