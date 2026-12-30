import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rehearsal_room/rehearsal_host.dart';
import '../../domain/core/failures.dart';
import '../../domain/core/result.dart';
import '../../domain/core/unit.dart';
import '../../domain/entities/metronome_config.dart';
import '../../domain/entities/song.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../../domain/session/ids.dart';
import '../../domain/session/participant_session.dart';
import '../../domain/session/room_session_snapshot.dart';
import '../../l10n/l10n.dart';
import '../formatting/rehearsal_format.dart';
import 'active_room_notifier.dart';
import 'host_room_notifier.dart';
import 'master_loop_control.dart';
import 'rehearsal_providers.dart';
import 'room_listening.dart';
import 'solo_player_notifier.dart'
    show loopEndBeforeStartMessage, metronomeFailedMessage;

/// "Pessoas" / "Letra" in the master room body (REH-39).
enum MasterTab { people, lyrics }

/// What the primary action does now.
enum MasterAction { start, pause, resume }

/// The master room screen (UI_SPEC §6.9). No ticking position here: the
/// position comes from [MasterRoomNotifier.position].
class MasterRoomState {
  /// False when this device hosts no room (the screen goes back to the
  /// Biblioteca).
  final bool inRoom;
  final String? code;
  final String masterName;
  final RehearsalHostView? view;

  /// People asking to come in, and whether every seat is taken.
  final List<RoomPersonView> requests;
  final bool roomFull;
  final MasterTab tab;

  /// The master's own naipe, mix and silence (D4).
  final RoomListeningState listening;

  /// The end marked was at or before the start: "Trecho recusado" (CTL-03),
  /// until the next loop action.
  final bool loopRefused;

  /// Who can take the room now: connected, with the song ready (CTL-31).
  final List<RehearsalPerson> passMasterCandidates;

  const MasterRoomState({
    required this.inRoom,
    this.code,
    this.masterName = '',
    this.view,
    this.requests = const [],
    this.roomFull = false,
    this.tab = MasterTab.people,
    this.listening = const RoomListeningState(),
    this.loopRefused = false,
    this.passMasterCandidates = const [],
  });

  MasterRoomState copyWith({
    RehearsalHostView? view,
    List<RoomPersonView>? requests,
    bool? roomFull,
    MasterTab? tab,
    RoomListeningState? listening,
    bool? loopRefused,
    List<RehearsalPerson>? passMasterCandidates,
  }) =>
      MasterRoomState(
        inRoom: inRoom,
        code: code,
        masterName: masterName,
        view: view ?? this.view,
        requests: requests ?? this.requests,
        roomFull: roomFull ?? this.roomFull,
        tab: tab ?? this.tab,
        listening: listening ?? this.listening,
        loopRefused: loopRefused ?? this.loopRefused,
        passMasterCandidates: passMasterCandidates ?? this.passMasterCandidates,
      );

  Song? get song => view?.song;
  RoomPhase get phase => view?.state.phase ?? RoomPhase.stopped;
  int get durationMs => view?.durationMs ?? 0;
  bool get localLoadFailed => view?.localLoadFailed ?? false;

  /// The naipes the master may pick (REH-29).
  List<NaipeKey> get naipeOptions {
    final s = song;
    return s == null ? const [] : RoomMixPlan.options(s);
  }

  MasterAction get action => switch (phase) {
        RoomPhase.playing => MasterAction.pause,
        RoomPhase.paused => MasterAction.resume,
        RoomPhase.stopped => MasterAction.start,
      };

  String get actionLabel => switch (action) {
        MasterAction.start => l10nPtBr.masterRoomStartAll,
        MasterAction.pause => l10nPtBr.masterRoomPauseAll,
        MasterAction.resume => l10nPtBr.masterRoomResumeAll,
      };

  /// On once this device loaded the song, even with singers still loading
  /// (REH-16/17).
  bool get actionEnabled =>
      !handingOver &&
      (action == MasterAction.pause || (view?.localReady ?? false));

  /// Why the primary action is off.
  String? get actionBlockedReason {
    if (actionEnabled) return null;
    if (handingOver) return handingOverText;
    if (song == null) return l10nPtBr.masterRoomChooseSongTitle;
    if (localLoadFailed) return l10nPtBr.masterRoomTrackFailed;
    return l10nPtBr.masterRoomLoadingHere;
  }

  /// The loop button (CTL-01..04, CTL-07, CTL-08).
  MasterLoopControl get loop => MasterLoopControl.of(view);

  /// The room is being passed on: every control is off (CTL-38).
  bool get handingOver => view?.handingOverTo != null;

  /// "Passando o mestre para Pedro…" (CTL-38).
  String? get handingOverText {
    final to = view?.handingOverTo;
    return to == null ? null : l10nPtBr.masterRoomHandingOver(to);
  }

  /// The warning banner at 25 min without activity (CTL-27).
  String? get closingSoonText =>
      (view?.closingSoon ?? false) ? l10nPtBr.masterRoomClosingSoon : null;

  /// "Passar mestre" (CTL-31, CTL-38).
  bool get canPassMaster => !handingOver;

  /// The "Passar mestre" sheet with nobody to offer (CTL-32).
  String? get passMasterEmptyText =>
      passMasterCandidates.isEmpty ? l10nPtBr.masterRoomNobodyToPass : null;

  /// The "Trecho recusado" banner's text (CTL-03).
  String? get loopRefusedText => loopRefused ? loopEndBeforeStartMessage : null;

  MetronomeConfig? get _tempo => song?.metronomeConfig;

  /// "Metrônomo ♩ 72", or "Metrônomo" for a song with no tempo (CTL-14).
  String get metronomeLabel {
    final tempo = _tempo;
    return tempo == null
        ? l10nPtBr.metronome
        : l10nPtBr.metronomeBpm(tempo.bpm);
  }

  /// The room metronome is on: the button shows positive (CTL-14).
  bool get metronomeOn => view?.state.metronomeOn ?? false;

  bool get metronomeEnabled => !handingOver && _tempo != null;

  /// CTL-17.
  String? get metronomeBlockedReason =>
      song != null && _tempo == null ? l10nPtBr.masterRoomNoTempo : null;

  /// The "Metrônomo" row with this phone's click volume and sound button (CTL-18).
  bool get showClickRow => metronomeOn;

  /// The click could not be prepared here (CTL-19).
  bool get clickFailed => view?.clickFailed ?? false;

  /// The "Metrônomo desligado" banner's text (CTL-19).
  String? get clickFailedText => clickFailed ? metronomeFailedMessage : null;

  /// "Trocar música" only while stopped or paused (REH-12/13).
  bool get canChangeSong => !handingOver && phase != RoomPhase.playing;

  /// The first person with a weak connection (REH-43).
  String? get weakBanner {
    final weak = view?.people
        .where((p) => p.weak && p.status != PersonStatus.offline)
        .firstOrNull;
    if (weak == null) return null;
    return l10nPtBr.masterRoomWeak(weak.name);
  }

  /// The header line (REH-07/21/23): "Tocando · 0:52 de 2:58" while
  /// playing, "Pausado · …" while paused, otherwise who is ready.
  String summaryAt(int positionMs) {
    final v = view;
    if (v == null || v.song == null) return '';
    final l10n = l10nPtBr;
    final time = l10n.masterRoomTimeOf(
      formatDuration(positionMs),
      formatDuration(v.durationMs),
    );
    switch (v.state.phase) {
      case RoomPhase.playing:
        return l10n.masterRoomPlaying(time);
      case RoomPhase.paused:
        return l10n.masterRoomPaused(time);
      case RoomPhase.stopped:
        final ready = l10n.masterRoomReadyCount(v.readyCount, v.totalCount);
        // A Visitante is not counted, so it is never "ainda carregando"
        // (VIS-14).
        final loading = [
          for (final p in v.people)
            if (p.status == PersonStatus.loading &&
                p.role != MemberRole.visitor)
              p.name,
        ];
        if (loading.isEmpty) return ready;
        // SPEC_DEVIATION: the spec names one person; with more loading the
        // line says how many others ("Pedro e mais 2").
        // Reason: naming everyone does not fit a header line.
        final who = loading.length == 1
            ? loading.single
            : l10n.masterRoomAndMore(loading.first, loading.length - 1);
        return l10n.masterRoomStillLoading(ready, who);
    }
  }
}

/// The master room (UI_SPEC §6.9): the host rehearsal's view, the join
/// requests, the master's own listening, the primary action and the end.
class MasterRoomNotifier extends StateNotifier<MasterRoomState> {
  MasterRoomNotifier(
    this._ref, {
    Duration tick = const Duration(milliseconds: 250),
  })  : _tick = tick,
        super(const MasterRoomState(inRoom: false)) {
    final room = _ref.read(activeRoomProvider);
    final host = room?.host;
    if (room == null || room.role != RoomRole.host || host == null) return;
    _room = room;
    _listenTo(room.listening);
    final snapshot = room.controller.currentSnapshot;
    state = MasterRoomState(
      inRoom: true,
      code: room.code,
      masterName: room.masterName,
      view: host.current,
    );
    if (snapshot != null) _onSnapshot(snapshot);
    _onView(host.current);
    _subscriptions
      ..add(host.view.listen(_onView))
      ..add(host.departures
          .listen((name) => _toast(_l10n.masterRoomPersonLeft(name))))
      ..add(host.audioRequests
          .listen((name) => _toast(_l10n.masterRoomAskedAudio(name))))
      ..add(room.controller.snapshots.listen(_onSnapshot));
    _ref.listen<ActiveRoom?>(activeRoomProvider, (_, next) {
      if (_room != null && next?.controller != _room?.controller) _left();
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

  /// The room position in this device's clock; ticks only while playing.
  ValueListenable<int> get position => _position;

  /// One-shot toast messages (REH-31/36/57).
  Stream<String> get toasts => _toasts.stream;

  RehearsalHost? get _host => _room?.host;

  AppLocalizations get _l10n => _ref.read(l10nProvider);

  /// The primary action (REH-18/22/24).
  Future<void> primary() async {
    if (state.action == MasterAction.pause) {
      pause();
    } else {
      start();
    }
  }

  /// "Iniciar/Continuar para todos".
  Result<Unit, Failure> start() =>
      _host?.start() ?? Result.failure(ValidationFailure(code: 'room.none'));

  /// "Pausar para todos".
  Result<Unit, Failure> pause() =>
      _host?.pause() ?? Result.failure(ValidationFailure(code: 'room.none'));

  /// The loop button (CTL-01, CTL-02, CTL-03, CTL-07): marks the start,
  /// marks the end or clears the loop. An end at or before the start
  /// shows "Trecho recusado".
  Result<Unit, Failure> loopAction() {
    final host = _host;
    if (host == null) {
      return Result.failure(ValidationFailure(code: 'room.none'));
    }
    final view = host.current;
    final Result<Unit, Failure> result;
    if (view.state.hasLoop) {
      result = host.clearLoop();
    } else if (view.pendingLoopStartMs != null) {
      result = host.markLoopEnd();
    } else {
      result = host.markLoopStart();
    }
    final refused = result.when(
      success: (_) => false,
      failure: (f) => f.code == 'room.loop-invalid',
    );
    if (mounted) state = state.copyWith(loopRefused: refused);
    return result;
  }

  /// The metronome button: on or off for everyone, with a toast (CTL-15).
  Result<Unit, Failure> toggleMetronome() {
    final host = _host;
    if (host == null) {
      return Result.failure(ValidationFailure(code: 'room.none'));
    }
    final result = host.toggleMetronome();
    if (result.isSuccess) {
      _toast(host.current.state.metronomeOn
          ? _l10n.masterRoomMetronomeOnAll
          : _l10n.masterRoomMetronomeOffAll);
    }
    return result;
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

  /// "Trocar música" / "Escolher música" (REH-12/14); refused while playing.
  Future<Result<Unit, Failure>> chooseSong(Song? song) =>
      _ref.read(activeRoomProvider.notifier).chooseSong(song);

  /// "Encerrar", after the confirmation (REH-54).
  Future<void> end() async {
    await _ref.read(activeRoomProvider.notifier).close();
    _left();
  }

  /// Approving or refusing someone keeps the room open (CTL-25).
  /// [asVisitor]: "Aprovar como visitante" (VIS-11).
  Future<void> approve(ParticipantId id, {bool asVisitor = false}) async {
    if (state.roomFull) return;
    _host?.noteActivity();
    await _room?.controller.approve(id, asVisitor: asVisitor);
  }

  /// "Liberar áudio" for a Visitante (VIS-32); counts as activity.
  Result<Unit, Failure> grantAudio(ParticipantId id) =>
      _host?.grantAudio(id) ??
      Result.failure(ValidationFailure(code: 'room.none'));

  /// "Recusar" an audio request (VIS-33); counts as activity.
  Result<Unit, Failure> refuseAudio(ParticipantId id) =>
      _host?.refuseAudio(id) ??
      Result.failure(ValidationFailure(code: 'room.none'));

  void reject(ParticipantId id) {
    _host?.noteActivity();
    _room?.controller.reject(id);
  }

  /// "Manter aberta" (CTL-28).
  void keepOpen() => _host?.noteActivity();

  /// "Passar mestre" to [id] after the confirmation (CTL-34). A handover
  /// that does not go through says "Não deu para passar o mestre."
  /// (CTL-39).
  Future<Result<Unit, Failure>> passMasterTo(ParticipantId id) async {
    final passed = await _ref.read(activeRoomProvider.notifier).handOver(id);
    if (passed.isFailure) _toast(_l10n.masterRoomPassFailed);
    return passed;
  }

  void selectTab(MasterTab tab) => state = state.copyWith(tab: tab);

  Future<void> chooseNaipe(NaipeKey key) async {
    await _listening?.chooseNaipe(key);
    _syncListening();
  }

  Future<void> setMix(double mix) async {
    await _listening?.setMix(mix);
    _syncListening();
  }

  Future<void> toggleSilence() async {
    await _listening?.toggleSilence();
    _syncListening();
  }

  void _listenTo(RoomListening? listening) {
    _listening = listening;
    if (listening != null) _subscriptions.add(listening.toasts.listen(_toast));
  }

  void _syncListening() {
    if (mounted) state = state.copyWith(listening: _listening?.state);
  }

  void _onView(RehearsalHostView view) {
    if (!mounted || !state.inRoom) return;
    final key = (view.localReady, view.song?.id, view.state.songRevision);
    if (key != _listeningKey) {
      _listeningKey = key;
      unawaited(_listening
          ?.useSong(view.localReady ? view.song : null,
              revision: view.state.songRevision)
          .then((_) => _syncListening()));
    }
    unawaited(_listening?.setRoomMetronome(view.state.metronomeOn));
    final host = _host;
    state = state.copyWith(
      view: view,
      listening: _listening?.state,
      passMasterCandidates: [
        for (final p in view.people)
          if (host?.canReceiveMaster(p.id) ?? false) p,
      ],
    );
    _followPosition(view);
  }

  void _followPosition(RehearsalHostView view) {
    _ticker?.cancel();
    _ticker = null;
    _position.value = _positionOf(view);
    if (view.state.phase == RoomPhase.playing) {
      _ticker = Timer.periodic(_tick, (_) {
        final current = state.view;
        if (current != null) _position.value = _positionOf(current);
      });
    }
  }

  int _positionOf(RehearsalHostView view) => view.state.positionAt(
        _ref.read(clockProvider)().millisecondsSinceEpoch,
        view.durationMs,
      );

  void _onSnapshot(RoomSessionSnapshot snapshot) {
    if (!mounted || !state.inRoom) return;
    final people = hostPeopleOf(snapshot);
    state = state.copyWith(requests: people.pending, roomFull: people.isFull);
  }

  void _toast(String message) {
    if (!_toasts.isClosed) _toasts.add(message);
  }

  void _left() {
    _room = null;
    _ticker?.cancel();
    _ticker = null;
    if (mounted) state = const MasterRoomState(inRoom: false);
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

final masterRoomProvider =
    StateNotifierProvider.autoDispose<MasterRoomNotifier, MasterRoomState>(
  MasterRoomNotifier.new,
);
