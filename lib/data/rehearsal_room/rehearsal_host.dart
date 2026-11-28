import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/library/track_file_importer.dart' show sha256OfFile;
import 'package:cantae/data/rehearsal_room/playback_applier.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_authority.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:path/path.dart' as p;

/// Where one person stands with the room's song, as the master sees it.
enum PersonStatus { loading, ready, failed, offline }

/// One person in the master's room (a `ParticipantRow`).
final class RehearsalPerson {
  final ParticipantId id;
  final String name;
  final PersonStatus status;

  /// The naipe the person chose for the current song, if any (REH-34).
  final NaipeKey? naipe;

  const RehearsalPerson({
    required this.id,
    required this.name,
    required this.status,
    this.naipe,
  });
}

/// What the master's room screen shows.
final class RehearsalHostView {
  /// The room's song, or none yet (REH-11).
  final Song? song;

  /// This device loaded the song (REH-16/17).
  final bool localReady;

  /// A track of the song does not open on this device (REH-70).
  final bool localLoadFailed;

  /// The room state in this device's clock.
  final RoomPlaybackState state;
  final List<RehearsalPerson> people;

  const RehearsalHostView({
    required this.song,
    required this.localReady,
    required this.localLoadFailed,
    required this.state,
    required this.people,
  });

  /// "N de M prontos": the master counts when its own device is ready.
  int get readyCount =>
      (localReady ? 1 : 0) +
      people.where((p) => p.status == PersonStatus.ready).length;

  /// People connected plus the master (REH-07).
  int get totalCount =>
      1 + people.where((p) => p.status != PersonStatus.offline).length;
}

class _Person {
  _Person(this.name);

  final String name;
  PersonStatus status = PersonStatus.loading;
  NaipeKey? naipe;

  /// Track sends for this person run one after the other.
  Future<void> sends = Future.value();
}

/// The master's side of the rehearsal room (design "RehearsalHost"): sends
/// the song to every person, answers their track requests, follows who is
/// ready and plays the room on this device.
class RehearsalHost {
  RehearsalHost({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileSender sender,
    int Function()? nowMs,
    Future<String> Function(String path) hashFile = sha256OfFile,
  })  : _controller = controller,
        _engine = engine,
        _sender = sender,
        _nowMs = nowMs ?? _systemNowMs,
        _hashFile = hashFile {
    _applier = PlaybackApplier(engine: engine, nowMs: _nowMs);
    _subscriptions
      ..add(controller.snapshots.listen(_onSnapshot))
      ..add(controller.applicationMessages.listen(_onMessage));
    final snapshot = controller.currentSnapshot;
    if (snapshot != null) _onSnapshot(snapshot);
  }

  static int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

  final RoomSessionController _controller;
  final AudioPlaybackEngine _engine;
  final ChunkedFileSender _sender;
  final int Function() _nowMs;
  final Future<String> Function(String path) _hashFile;
  late final PlaybackApplier _applier;
  final _authority = RoomPlaybackAuthority();
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _views = StreamController<RehearsalHostView>.broadcast();

  final _people = <ParticipantId, _Person>{};

  /// People with a connection open now; a person entering this set gets
  /// the song data (REH-01).
  final _connected = <ParticipantId>{};

  /// Hash per track file, so a song chosen again is not hashed again.
  final _hashes = <String, String>{};

  Song? _song;
  RoomSongManifest? _manifest;
  bool _localReady = false;
  bool _localLoadFailed = false;

  Stream<RehearsalHostView> get view => _views.stream;

  RehearsalHostView get current => RehearsalHostView(
        song: _song,
        localReady: _localReady,
        localLoadFailed: _localLoadFailed,
        state: _authority.state,
        people: [
          for (final entry in _people.entries)
            RehearsalPerson(
              id: entry.key,
              name: entry.value.name,
              status: entry.value.status,
              naipe: entry.value.naipe,
            ),
        ],
      );

  /// Picks the room's song (REH-11/14): only while stopped or paused.
  /// Everyone goes back to loading; the song is hashed and loaded here,
  /// then its data goes to every person connected. Fails with
  /// `room.local-load-failed` when a track does not open here (REH-70).
  Future<Result<Unit, RoomFailure>> setSong(Song? song) async {
    final changed = _authority.changeSong(song?.id);
    final refused = changed.when<RoomFailure?>(
      success: (_) => null,
      failure: (f) => f,
    );
    if (refused != null) return Result.failure(refused);
    final revision = _authority.state.songRevision;
    _song = song;
    _manifest = null;
    _localReady = false;
    _localLoadFailed = false;
    for (final person in _people.values) {
      person.naipe = null;
      if (person.status != PersonStatus.offline) {
        person.status = PersonStatus.loading;
      }
    }
    _emit();
    unawaited(_controller.updateAnnouncement(songName: song?.name));
    unawaited(_applier.apply(_authority.state));
    if (song == null) return const Result.success(Unit());

    final manifest = await _prepareHere(song, revision);
    if (revision != _authority.state.songRevision) {
      return const Result.success(Unit()); // another song was picked
    }
    if (manifest == null) {
      _localLoadFailed = true;
      _emit();
      return Result.failure(RoomFailure(code: 'room.local-load-failed'));
    }
    _manifest = manifest;
    _localReady = true;
    _emit();
    for (final id in _connected) {
      _sendManifestTo(id);
    }
    return const Result.success(Unit());
  }

  /// Hashes the tracks for the song data and loads the song on this
  /// device. `null` when a track cannot be read.
  Future<RoomSongManifest?> _prepareHere(Song song, int revision) async {
    try {
      final tracks = <ManifestTrack>[];
      for (final track in _tracksOf(song)) {
        tracks.add(await _manifestTrack(track));
      }
      if (revision != _authority.state.songRevision) return null;
      await _engine.loadSong(song);
      await _applier.songLoaded();
      return RoomSongManifest(
        songId: song.id,
        songRevision: revision,
        name: song.name,
        author: song.author,
        version: song.version,
        tracks: tracks,
        lyrics: song.lyrics,
      );
    } on Object {
      // An unreadable or missing file (infrastructure) is a local failure.
      return null;
    }
  }

  Future<ManifestTrack> _manifestTrack(SongTrack track) async {
    final size = await File(track.filePath).length();
    final hash = _hashes[track.filePath] ??= await _hashFile(track.filePath);
    return ManifestTrack(
      trackId: track.id,
      naipe: track.naipe,
      customNaipeName: track.customNaipe?.name,
      startDelayMs: track.startDelayMs,
      isPlayback: track.isPlayback,
      sha256: hash,
      sizeBytes: size,
      extension:
          p.extension(track.filePath).replaceFirst('.', '').toLowerCase(),
    );
  }

  static List<SongTrack> _tracksOf(Song song) => [
        ...song.tracks,
        if (song.playbackTrack != null) song.playbackTrack!,
      ];

  // --- People -------------------------------------------------------------

  void _onSnapshot(RoomSessionSnapshot snapshot) {
    var changed = false;
    final seen = <ParticipantId>{};
    for (final session in snapshot.participants) {
      if (session.role != ParticipantRole.visitor) continue;
      seen.add(session.id);
      changed = _onParticipant(session) || changed;
    }
    for (final id in _people.keys.toList()) {
      if (!seen.contains(id)) changed = _forget(id) || changed;
    }
    if (changed) _emit();
  }

  /// Returns whether the view changed.
  bool _onParticipant(ParticipantSession session) {
    final id = session.id;
    switch (session.state) {
      case ParticipantState.connected:
        if (_connected.contains(id)) return false;
        final person = _people.putIfAbsent(
          id,
          () => _Person(session.displayName),
        );
        _connected.add(id);
        person.status = PersonStatus.loading;
        _sendManifestTo(id);
        return true;
      case ParticipantState.away || ParticipantState.approved:
        final person = _people[id];
        _connected.remove(id);
        if (person == null || person.status == PersonStatus.offline) {
          return false;
        }
        person.status = PersonStatus.offline;
        return true;
      case ParticipantState.pendingApproval:
        return false;
      case ParticipantState.rejected ||
            ParticipantState.disconnected ||
            ParticipantState.expired:
        return _forget(id);
    }
  }

  bool _forget(ParticipantId id) {
    _connected.remove(id);
    return _people.remove(id) != null;
  }

  void _sendManifestTo(ParticipantId id) {
    final manifest = _manifest;
    if (manifest == null) return;
    _send(id, SongManifestMessage(manifest));
  }

  void _send(ParticipantId id, RoomApplicationMessage message) =>
      unawaited(_controller.sendEnvelopeTo(id, message.encode()));

  // --- Messages from the people -------------------------------------------

  /// Only what a singer may send is handled; master-only messages from a
  /// singer (song data, room state, probe, ended) are ignored (REH-15).
  void _onMessage((ParticipantId, Uint8List) event) {
    final (sender, payload) = event;
    final person = _people[sender];
    if (person == null) return;
    final message = RoomApplicationMessage.tryDecode(payload);
    switch (message) {
      case final TrackRequestMessage m:
        _onTrackRequest(sender, person, m);
      case final ReadyMessage m:
        if (!_isCurrent(m.songId, m.songRevision)) return;
        person.status = PersonStatus.ready;
        _emit();
      case final LoadFailedMessage m:
        if (!_isCurrent(m.songId, m.songRevision)) return;
        person.status = PersonStatus.failed;
        _emit();
      case final NaipeChoiceMessage m:
        _onNaipeChoice(person, m);
      default:
        return;
    }
  }

  bool _isCurrent(String songId, int songRevision) {
    final manifest = _manifest;
    return manifest != null &&
        manifest.songId == songId &&
        manifest.songRevision == songRevision;
  }

  /// Sends the requested tracks one by one; a request for a replaced song
  /// is ignored, and a song change stops the sends still queued (REH-66/67).
  void _onTrackRequest(
    ParticipantId id,
    _Person person,
    TrackRequestMessage m,
  ) {
    final song = _song;
    if (song == null || !_isCurrent(m.songId, m.songRevision)) return;
    final byId = {for (final t in _tracksOf(song)) t.id: t};
    final tracks = [
      for (final trackId in m.trackIds)
        if (byId[trackId] != null) byId[trackId]!,
    ];
    if (tracks.isEmpty) return;
    person.sends = person.sends.then((_) async {
      for (final track in tracks) {
        if (!_isCurrent(m.songId, m.songRevision)) return;
        try {
          await _sender.sendTrack(songId: m.songId, track: track, to: id);
        } on Object {
          // The file went away mid-send; the singer reports the failure.
        }
      }
    });
  }

  void _onNaipeChoice(_Person person, NaipeChoiceMessage m) {
    final song = _song;
    if (song == null || song.id != m.songId) return;
    final key = NaipeKey(m.naipe, customName: m.customNaipeName);
    if (!RoomMixPlan.options(song).contains(key)) return;
    person.naipe = key;
    _emit();
  }

  void _emit() {
    if (!_views.isClosed) _views.add(current);
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _applier.dispose();
    unawaited(_views.close());
  }
}
