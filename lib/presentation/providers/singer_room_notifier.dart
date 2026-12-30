import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rehearsal_room/rehearsal_member.dart';
import '../../data/session/room_application_message.dart';
import '../../domain/entities/lyric_line.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../../l10n/l10n.dart';
import '../formatting/rehearsal_format.dart';
import 'active_room_notifier.dart';
import 'library_providers.dart';
import 'rehearsal_providers.dart';
import 'room_exit_notice.dart';
import 'room_listening.dart';
import 'solo_player_notifier.dart' show metronomeFailedMessage;

/// The singer's room screen (UI_SPEC §6.10 / §6.10b). No ticking position
/// here: it comes from [SingerRoomNotifier.position].
class SingerRoomState {
  /// False when this device is not in a room as a singer (the screen goes
  /// back to the Biblioteca).
  final bool inRoom;

  /// The master ended the room ("O Mestre encerrou a sala.", REH-55).
  final bool ended;

  /// The room closed after 30 min without activity (CTL-29).
  final bool endedForInactivity;
  final String masterName;
  final RehearsalMemberView? view;
  final RoomListeningState listening;

  /// This phone became the master (CTL-36): the screen goes to the master
  /// room. Not a departure, so [inRoom] stays true.
  final bool goToMaster;

  const SingerRoomState({
    required this.inRoom,
    this.ended = false,
    this.endedForInactivity = false,
    this.masterName = '',
    this.view,
    this.listening = const RoomListeningState(),
    this.goToMaster = false,
  });

  SingerRoomState copyWith({
    RehearsalMemberView? view,
    RoomListeningState? listening,
    String? masterName,
    bool? goToMaster,
  }) =>
      SingerRoomState(
        inRoom: inRoom,
        ended: ended,
        endedForInactivity: endedForInactivity,
        masterName: masterName ?? this.masterName,
        view: view ?? this.view,
        listening: listening ?? this.listening,
        goToMaster: goToMaster ?? this.goToMaster,
      );

  MemberLoad get load => view?.load ?? MemberLoad.waiting;
  MemberConnection get connection =>
      view?.connection ?? MemberConnection.synced;
  RoomPhase get phase => view?.state?.phase ?? RoomPhase.stopped;
  int get durationMs => view?.durationMs ?? 0;
  String? get songName => view?.manifest?.name;

  /// Why the room ended, for the toast and the Biblioteca (REH-55, CTL-29).
  String get endedText =>
      endedForInactivity ? roomIdleClosedNotice : l10nPtBr.roomEndedByMaster;

  /// "Mestre: Marina".
  String get masterLine => l10nPtBr.singerRoomMasterLine(masterName);

  /// The room loop, for the `PlaybackProgress` region (CTL-08).
  int? get loopStartMs => view?.loopStartMs;
  int? get loopEndMs => view?.loopEndMs;

  /// "Repetindo trecho 0:41–1:12 · Mestre: Marina" (CTL-08).
  String? get loopCaption {
    final start = loopStartMs;
    final end = loopEndMs;
    if (start == null || end == null) return null;
    return l10nPtBr.singerRoomLoopCaption(
      l10nPtBr.loopRepeating(formatDuration(start), formatDuration(end)),
      masterLine,
    );
  }

  /// The room metronome is on: the "Metrônomo" row with this phone's
  /// click volume and sound button shows (CTL-18).
  bool get showClickRow => view?.metronomeOn ?? false;

  /// The "Metrônomo desligado" banner's text (CTL-19).
  String? get clickFailedText =>
      (view?.clickFailed ?? false) ? metronomeFailedMessage : null;

  /// REH-11.
  String? get waitingText =>
      load == MemberLoad.waiting ? l10nPtBr.waitingMasterSong : null;

  /// REH-09; "Tentar de novo" retries.
  String? get loadFailedText =>
      load == MemberLoad.failed ? l10nPtBr.songLoadFailed : null;

  /// The naipes of the loaded song, S/C/T/B then the custom ones (REH-29).
  List<NaipeKey> get naipeOptions {
    final song = view?.song;
    return song == null ? const [] : RoomMixPlan.options(song);
  }

  /// REH-30.
  String? get naipePrompt => load == MemberLoad.ready && listening.naipe == null
      ? l10nPtBr.singerRoomChooseNaipe
      : null;

  /// The lines with a time, for the `LyricView` (REH-37).
  List<LyricLine> get timedLyrics => [
        for (final line in view?.manifest?.lyrics ?? const <LyricLine>[])
          if (line.onsetMs != null) line,
      ];

  /// REH-38.
  String? get noLyricsText => load == MemberLoad.ready && timedLyrics.isEmpty
      ? l10nPtBr.noSyncedLyrics
      : null;

  /// The `StatusPill` (REH-40/41/45).
  String get statusLabel => switch (connection) {
        MemberConnection.synced ||
        MemberConnection.ended =>
          l10nPtBr.singerRoomSynced,
        MemberConnection.weak => l10nPtBr.connectionWeakTitle,
        MemberConnection.offline ||
        MemberConnection.rejoinFailed =>
          l10nPtBr.statusOffline,
      };

  /// The no-network card (§6.10b) is shown.
  bool get offline => connection == MemberConnection.offline;

  /// REH-45 / REH-68.
  String get offlineTitle => phase == RoomPhase.playing
      ? l10nPtBr.singerRoomAudioGoesOn
      : l10nPtBr.singerRoomAudioPaused;

  String get offlineBody => l10nPtBr.singerRoomOfflineBody;

  /// "Reconectando… tentativa N" (REH-46).
  String get attemptLine => l10nPtBr.singerRoomAttempt(view?.attempt ?? 0);

  /// The one primary action: "Reconectar agora" while offline (REH-46).
  String? get primaryLabel => offline ? l10nPtBr.singerRoomReconnect : null;

  /// REH-50: "Sair" and "Pedir para entrar de novo" are offered.
  bool get rejoinFailed => connection == MemberConnection.rejoinFailed;

  String get rejoinFailedText => l10nPtBr.roomRejoinFailed;
}

/// The singer's room: the member rehearsal's view, this phone's naipe, mix
/// and silence, and the singer's actions.
class SingerRoomNotifier extends StateNotifier<SingerRoomState> {
  SingerRoomNotifier(
    this._ref, {
    Duration tick = const Duration(milliseconds: 250),
  })  : _tick = tick,
        super(const SingerRoomState(inRoom: false)) {
    final room = _ref.read(activeRoomProvider);
    final member = room?.member;
    if (room == null || room.role != RoomRole.member || member == null) {
      return;
    }
    _room = room;
    _listenTo(room.listening);
    state = SingerRoomState(
      inRoom: true,
      masterName: room.masterName,
      view: member.current,
    );
    _onView(member.current);
    _subscriptions
      ..add(member.view.listen(_onView))
      ..add(member.masterChanges.listen((name) {
        _toast(_ref.read(l10nProvider).roleNoticeNewMaster(name));
        if (mounted) state = state.copyWith(masterName: name);
      }));
    _ref.listen<ActiveRoom?>(activeRoomProvider, (_, next) {
      final room = _room;
      if (room == null || next?.controller == room.controller) return;
      if (next != null &&
          next.roomId == room.roomId &&
          next.role == RoomRole.host) {
        _becameMaster();
      } else {
        _left(ended: false);
      }
    });
  }

  final Ref _ref;
  final Duration _tick;

  /// The room's listening (`ActiveRoom.listening`), shared with the other
  /// room screen (CTL-36).
  RoomListening? _listening;
  ActiveRoom? _room;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _toasts = StreamController<String>.broadcast();
  final _position = ValueNotifier<int>(0);
  Timer? _ticker;
  (bool, String?, int)? _listeningKey;

  /// The room position in this phone's clock; ticks only while playing.
  ValueListenable<int> get position => _position;

  /// One-shot toast messages (REH-31/36/55).
  Stream<String> get toasts => _toasts.stream;

  RehearsalMember? get _member => _room?.member;

  /// Also tells the master (REH-34).
  Future<void> chooseNaipe(NaipeKey key) async {
    await _listening?.chooseNaipe(key);
    _syncListening();
    if (_listening?.state.naipe == key) await _member?.chooseNaipe(key);
  }

  Future<void> setMix(double mix) async {
    await _listening?.setMix(mix);
    _syncListening();
  }

  Future<void> toggleSilence() =>
      setSilenced(!(_listening?.state.silenced ?? false));

  Future<void> setSilenced(bool silenced) async {
    await _listening?.setSilenced(silenced);
    _syncListening();
  }

  /// The click's volume on this phone only (CTL-18).
  Future<void> setClickVolume(double volume) async {
    await _listening?.setClickVolume(volume);
    _syncListening();
  }

  /// The click's sound button on this phone only (CTL-18).
  Future<void> toggleClickMuted() async {
    final listening = _listening;
    await listening?.setClickMuted(!listening.state.clickMuted);
    _syncListening();
  }

  /// "Tentar de novo" (REH-10).
  Future<void> retryLoad() async => _member?.retryLoad();

  /// "Reconectar agora" (REH-46).
  Future<void> reconnectNow() async => _member?.reconnectNow();

  /// "Sair", after the confirmation (REH-56).
  Future<void> leave() async {
    await _ref.read(activeRoomProvider.notifier).close();
    _left(ended: false);
  }

  void _listenTo(RoomListening? listening) {
    _listening = listening;
    if (listening != null) _subscriptions.add(listening.toasts.listen(_toast));
  }

  void _syncListening() {
    if (mounted) state = state.copyWith(listening: _listening?.state);
  }

  void _onView(RehearsalMemberView view) {
    if (!mounted || !state.inRoom) return;
    if (view.connection == MemberConnection.ended) {
      final idle = view.endReason == RoomEndReason.inactivity;
      _left(ended: true, idle: idle);
      _toast(state.endedText);
      unawaited(_ref.read(activeRoomProvider.notifier).close());
      return;
    }
    final ready = view.load == MemberLoad.ready;
    final revision = view.manifest?.songRevision ?? 0;
    final key = (ready, view.manifest?.songId, revision);
    if (key != _listeningKey) {
      _listeningKey = key;
      // The received song is now in the library (REH-04): the Biblioteca
      // reads it again instead of keeping its cached list.
      if (ready) _ref.invalidate(songsProvider);
      unawaited(_listening
          ?.useSong(ready ? view.song : null, revision: revision)
          .then((_) => _syncListening()));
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

  int _positionOf(RehearsalMemberView view) =>
      view.state?.positionAt(
        _ref.read(clockProvider)().millisecondsSinceEpoch,
        view.durationMs,
      ) ??
      0;

  void _toast(String message) {
    if (!_toasts.isClosed) _toasts.add(message);
  }

  /// This phone took the room (CTL-36): the room goes on, so this is not
  /// a departure; the screen opens the master room.
  void _becameMaster() {
    _room = null;
    _ticker?.cancel();
    _ticker = null;
    if (mounted) state = state.copyWith(goToMaster: true);
  }

  void _left({required bool ended, bool idle = false}) {
    _room = null;
    _ticker?.cancel();
    _ticker = null;
    if (mounted) {
      state = SingerRoomState(
        inRoom: false,
        ended: ended,
        endedForInactivity: idle,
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

final singerRoomProvider =
    StateNotifierProvider.autoDispose<SingerRoomNotifier, SingerRoomState>(
  SingerRoomNotifier.new,
);
