import 'dart:typed_data';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (REH-01, REH-03, REH-09, REH-15, REH-34; design "Mensagens
// de aplicação"; reviews "Carried to T16"):
// - a field of a room message is lost or changed on the wire (song id,
//   revision, the custom naipe name, the Playback flag, a lyric onset);
// - an optional field (custom naipe name, lyric naipe, dynamics, a null
//   song id) comes back as a value, or a value comes back as null;
// - truncated bytes, an unknown tag or garbage throw out of tryDecode and
//   kill the listener instead of being dropped;
// - a negative position/epoch, or one above 2^53, is accepted;
// - an invalid enum index (naipe, phase) or a bool other than 0/1 is
//   accepted;
// - a lyric line with empty text or a negative onset reaches the
//   LyricLine constructor (it asserts): the message must be refused.
void main() {
  const sha =
      'aa11bb22cc33dd44ee55ff6600112233445566778899aabbccddeeff00112233';
  const maxSafe = 9007199254740992; // 2^53

  const manifest = RoomSongManifest(
    songId: 'song-ave-verum',
    songRevision: 3,
    name: 'Ave Verum Corpus',
    author: 'W. A. Mozart',
    version: 'Coro misto',
    tracks: [
      ManifestTrack(
        trackId: 't-soprano',
        naipe: Naipe.soprano,
        startDelayMs: 0,
        isPlayback: false,
        sha256: sha,
        sizeBytes: 4200000,
        extension: 'mp3',
      ),
      ManifestTrack(
        trackId: 't-mezzo',
        naipe: Naipe.custom,
        customNaipeName: 'Mezzo',
        startDelayMs: 120,
        isPlayback: false,
        sha256: sha,
        sizeBytes: 3900000,
        extension: 'm4a',
      ),
      ManifestTrack(
        trackId: 't-playback',
        naipe: Naipe.bass,
        startDelayMs: 40,
        isPlayback: true,
        sha256: sha,
        sizeBytes: 104857600,
        extension: 'wav',
      ),
    ],
    lyrics: [
      LyricLine(text: 'Ave, ave verum corpus', onsetMs: 1500),
      LyricLine(
          text: 'natum de Maria Virgine',
          onsetMs: null,
          naipe: Naipe.tenor,
          dynamics: 'p'),
    ],
  );

  T roundTrip<T extends RoomApplicationMessage>(RoomApplicationMessage m) =>
      RoomApplicationMessage.tryDecode(m.encode())! as T;

  group('round-trip', () {
    test('SongManifestMessage with lyrics, a custom naipe and Playback', () {
      final decoded =
          roundTrip<SongManifestMessage>(const SongManifestMessage(manifest))
              .manifest;

      expect(decoded.songId, 'song-ave-verum');
      expect(decoded.songRevision, 3);
      expect(decoded.name, 'Ave Verum Corpus');
      expect(decoded.author, 'W. A. Mozart');
      expect(decoded.version, 'Coro misto');
      expect(decoded.tracks, hasLength(3));
      for (var i = 0; i < 3; i++) {
        final a = manifest.tracks[i];
        final b = decoded.tracks[i];
        expect(b.trackId, a.trackId);
        expect(b.naipe, a.naipe);
        expect(b.customNaipeName, a.customNaipeName);
        expect(b.startDelayMs, a.startDelayMs);
        expect(b.isPlayback, a.isPlayback);
        expect(b.sha256, a.sha256);
        expect(b.sizeBytes, a.sizeBytes);
        expect(b.extension, a.extension);
      }
      expect(decoded.tracks[1].customNaipeName, 'Mezzo');
      expect(decoded.tracks[0].customNaipeName, isNull);
      expect(decoded.tracks[2].isPlayback, isTrue);
      expect(decoded.lyrics, hasLength(2));
      expect(decoded.lyrics[0].text, 'Ave, ave verum corpus');
      expect(decoded.lyrics[0].onsetMs, 1500);
      expect(decoded.lyrics[0].naipe, isNull);
      expect(decoded.lyrics[0].dynamics, isNull);
      expect(decoded.lyrics[1].onsetMs, isNull);
      expect(decoded.lyrics[1].naipe, Naipe.tenor);
      expect(decoded.lyrics[1].dynamics, 'p');
    });

    test('TrackRequestMessage', () {
      final d = roundTrip<TrackRequestMessage>(const TrackRequestMessage(
        songId: 'song-ave-verum',
        songRevision: 3,
        trackIds: ['t-soprano', 't-mezzo'],
      ));
      expect(d.songId, 'song-ave-verum');
      expect(d.songRevision, 3);
      expect(d.trackIds, ['t-soprano', 't-mezzo']);
    });

    test('TrackRequestMessage with nothing to download', () {
      final d = roundTrip<TrackRequestMessage>(const TrackRequestMessage(
          songId: 's', songRevision: 1, trackIds: []));
      expect(d.trackIds, isEmpty);
    });

    test('ReadyMessage', () {
      final d = roundTrip<ReadyMessage>(
          const ReadyMessage(songId: 'song-ave-verum', songRevision: 4));
      expect(d.songId, 'song-ave-verum');
      expect(d.songRevision, 4);
    });

    test('LoadFailedMessage', () {
      final d = roundTrip<LoadFailedMessage>(const LoadFailedMessage(
        songId: 'song-ave-verum',
        songRevision: 4,
        reasonCode: 'room.manifest-invalid',
      ));
      expect(d.songId, 'song-ave-verum');
      expect(d.songRevision, 4);
      expect(d.reasonCode, 'room.manifest-invalid');
    });

    test('NaipeChoiceMessage, standard and custom', () {
      final a = roundTrip<NaipeChoiceMessage>(const NaipeChoiceMessage(
          songId: 'song-ave-verum', naipe: Naipe.contralto));
      expect(a.songId, 'song-ave-verum');
      expect(a.naipe, Naipe.contralto);
      expect(a.customNaipeName, isNull);

      final b = roundTrip<NaipeChoiceMessage>(const NaipeChoiceMessage(
          songId: 'song-ave-verum',
          naipe: Naipe.custom,
          customNaipeName: 'Mezzo'));
      expect(b.naipe, Naipe.custom);
      expect(b.customNaipeName, 'Mezzo');
    });

    test('RoomPlaybackStateMessage', () {
      final d = roundTrip<RoomPlaybackStateMessage>(
          const RoomPlaybackStateMessage(RoomPlaybackState(
        songId: 'song-ave-verum',
        songRevision: 3,
        phase: RoomPhase.playing,
        anchorPositionMs: 61250,
        anchorEpochMs: 1764358000000,
        stateRevision: 12,
      ))).state;
      expect(d.songId, 'song-ave-verum');
      expect(d.songRevision, 3);
      expect(d.phase, RoomPhase.playing);
      expect(d.anchorPositionMs, 61250);
      expect(d.anchorEpochMs, 1764358000000);
      expect(d.stateRevision, 12);
    });

    test('RoomPlaybackStateMessage with no song, paused and stopped', () {
      for (final phase in [RoomPhase.stopped, RoomPhase.paused]) {
        final d = roundTrip<RoomPlaybackStateMessage>(
                RoomPlaybackStateMessage(RoomPlaybackState(phase: phase)))
            .state;
        expect(d.songId, isNull);
        expect(d.phase, phase);
      }
    });

    test('ClockProbeMessage and ClockProbeReplyMessage', () {
      final p = roundTrip<ClockProbeMessage>(
          const ClockProbeMessage(probeId: 7, t0: 1764358000123));
      expect(p.probeId, 7);
      expect(p.t0, 1764358000123);
      final r = roundTrip<ClockProbeReplyMessage>(
          const ClockProbeReplyMessage(probeId: 7, t1: 1764358000456));
      expect(r.probeId, 7);
      expect(r.t1, 1764358000456);
    });

    test('RoomEndedMessage and LeaveRoomMessage', () {
      expect(roundTrip<RoomApplicationMessage>(const RoomEndedMessage()),
          isA<RoomEndedMessage>());
      expect(roundTrip<RoomApplicationMessage>(const LeaveRoomMessage()),
          isA<LeaveRoomMessage>());
    });

    test('the room message tags are 0x0C-0x15', () {
      final tags = [
        const SongManifestMessage(manifest),
        const TrackRequestMessage(songId: 's', songRevision: 1, trackIds: []),
        const ReadyMessage(songId: 's', songRevision: 1),
        const LoadFailedMessage(songId: 's', songRevision: 1, reasonCode: 'x'),
        const NaipeChoiceMessage(songId: 's', naipe: Naipe.bass),
        const RoomPlaybackStateMessage(RoomPlaybackState()),
        const ClockProbeMessage(probeId: 1, t0: 1),
        const ClockProbeReplyMessage(probeId: 1, t1: 1),
        const RoomEndedMessage(),
        const LeaveRoomMessage(),
      ].map((m) => m.encode()[0]).toList();
      expect(tags, List.generate(10, (i) => 0x0C + i));
    });
  });

  group('tryDecode drops bad bytes without an exception', () {
    final all = <RoomApplicationMessage>[
      const SongManifestMessage(manifest),
      const TrackRequestMessage(
          songId: 's', songRevision: 1, trackIds: ['a', 'b']),
      const ReadyMessage(songId: 's', songRevision: 1),
      const LoadFailedMessage(songId: 's', songRevision: 1, reasonCode: 'x'),
      const NaipeChoiceMessage(
          songId: 's', naipe: Naipe.custom, customNaipeName: 'Mezzo'),
      const RoomPlaybackStateMessage(RoomPlaybackState(
          songId: 's', phase: RoomPhase.playing, anchorEpochMs: 5)),
      const ClockProbeMessage(probeId: 1, t0: 2),
      const ClockProbeReplyMessage(probeId: 1, t1: 2),
    ];

    test('every truncation of every room message gives null', () {
      for (final m in all) {
        final bytes = m.encode();
        for (var cut = 0; cut < bytes.length; cut++) {
          expect(
              RoomApplicationMessage.tryDecode(
                  Uint8List.sublistView(bytes, 0, cut)),
              isNull,
              reason: '${m.runtimeType} cut at $cut');
        }
      }
    });

    test('trailing bytes after a room message give null', () {
      for (final m in [...all, const RoomEndedMessage()]) {
        final bytes = Uint8List.fromList([...m.encode(), 0]);
        expect(RoomApplicationMessage.tryDecode(bytes), isNull,
            reason: '${m.runtimeType}');
      }
    });

    test('an unknown tag, a retired tag and empty bytes give null', () {
      expect(RoomApplicationMessage.tryDecode(Uint8List(0)), isNull);
      expect(
          RoomApplicationMessage.tryDecode(Uint8List.fromList([0xFF])), isNull);
      for (var tag = 0x05; tag <= 0x0B; tag++) {
        expect(
            RoomApplicationMessage.tryDecode(
                Uint8List.fromList([tag, 0, 0, 0, 0, 0, 0, 0, 0])),
            isNull,
            reason: 'retired tag $tag');
      }
    });

    test('positions and epochs below 0 or above 2^53 are refused', () {
      RoomApplicationMessage? state(int position, int epoch) =>
          RoomApplicationMessage.tryDecode(RoomPlaybackStateMessage(
                  RoomPlaybackState(
                      anchorPositionMs: position, anchorEpochMs: epoch))
              .encode());

      expect(state(-1, 0), isNull);
      expect(state(0, -1), isNull);
      expect(state(maxSafe + 1, 0), isNull);
      expect(state(0, maxSafe + 1), isNull);
      expect(state(maxSafe, maxSafe), isNotNull);
      expect(
          RoomApplicationMessage.tryDecode(
              const ClockProbeMessage(probeId: 1, t0: -5).encode()),
          isNull);
      expect(
          RoomApplicationMessage.tryDecode(
              const ClockProbeReplyMessage(probeId: 1, t1: maxSafe + 1)
                  .encode()),
          isNull);
    });

    test('a negative revision or start delay is refused', () {
      expect(
          RoomApplicationMessage.tryDecode(
              const ReadyMessage(songId: 's', songRevision: -1).encode()),
          isNull);
      expect(
          RoomApplicationMessage.tryDecode(const RoomPlaybackStateMessage(
                  RoomPlaybackState(stateRevision: -1))
              .encode()),
          isNull);
    });

    test('an invalid naipe or phase index, or a bool not 0/1, is refused', () {
      final naipe =
          const NaipeChoiceMessage(songId: 's', naipe: Naipe.bass).encode();
      // tag, u16 len, 's', naipe index, optional-name flag
      naipe[4] = Naipe.values.length;
      expect(RoomApplicationMessage.tryDecode(naipe), isNull);

      final state =
          const RoomPlaybackStateMessage(RoomPlaybackState()).encode();
      // tag, songId-present flag (0), songRevision (8), phase index
      state[10] = RoomPhase.values.length;
      expect(RoomApplicationMessage.tryDecode(state), isNull);

      final flag = const RoomPlaybackStateMessage(RoomPlaybackState()).encode();
      flag[1] = 2;
      expect(RoomApplicationMessage.tryDecode(flag), isNull);
    });

    test('a lyric line with empty text or a negative onset is refused', () {
      SongManifestMessage withLyric(String text, int? onset) =>
          SongManifestMessage(RoomSongManifest(
            songId: 's',
            songRevision: 1,
            name: 'n',
            author: '',
            version: '',
            tracks: const [],
            lyrics: [_UncheckedLyric(text, onset)],
          ));

      expect(
          RoomApplicationMessage.tryDecode(withLyric('', 10).encode()), isNull);
      expect(RoomApplicationMessage.tryDecode(withLyric('Ave', -1).encode()),
          isNull);
      expect(RoomApplicationMessage.tryDecode(withLyric('Ave', 0).encode()),
          isNotNull);
    });
  });

  // Failure modes (protocol v3, T7: CTL-12, CTL-13, CTL-29, CTL-47; reviews
  // "Handoff to T7"):
  // - the loop start/end, the metronome flag, the tempo or the end reason is
  //   lost or changed on the wire;
  // - a state without a loop comes back with one, or a song without tempo
  //   comes back with one;
  // - a loop with only one end, or an end at or before the start, is
  //   accepted (end = start − 500 makes the loop cycle 0 and positionAt
  //   divides by zero);
  // - a v2 message (no loop/metronome/tempo/reason bytes) or an unknown end
  //   reason throws instead of giving null.
  group('protocol v3 fields', () {
    RoomPlaybackState looped({int? start, int? end, bool metronome = false}) =>
        RoomPlaybackState(
          songId: 'song-ave-verum',
          songRevision: 3,
          phase: RoomPhase.playing,
          anchorPositionMs: 20000,
          anchorEpochMs: 1764358000000,
          stateRevision: 13,
          loopStartMs: start,
          loopEndMs: end,
          metronomeOn: metronome,
        );

    test('the state keeps the loop, the metronome and the revision', () {
      final d = roundTrip<RoomPlaybackStateMessage>(RoomPlaybackStateMessage(
              looped(start: 10000, end: 20000, metronome: true)))
          .state;
      expect(d.loopStartMs, 10000);
      expect(d.loopEndMs, 20000);
      expect(d.metronomeOn, isTrue);
      expect(d.stateRevision, 13);
      expect(d.anchorPositionMs, 20000);
      expect(d.phase, RoomPhase.playing);
    });

    test('a state without a loop and with the metronome off stays so', () {
      final d = roundTrip<RoomPlaybackStateMessage>(
              RoomPlaybackStateMessage(looped()))
          .state;
      expect(d.loopStartMs, isNull);
      expect(d.loopEndMs, isNull);
      expect(d.hasLoop, isFalse);
      expect(d.metronomeOn, isFalse);
    });

    test('a loop starting at 0 is accepted', () {
      final d = roundTrip<RoomPlaybackStateMessage>(
              RoomPlaybackStateMessage(looped(start: 0, end: 1)))
          .state;
      expect(d.loopStartMs, 0);
      expect(d.loopEndMs, 1);
    });

    test('a loop with only one end is refused', () {
      for (final state in [looped(start: 10000), looped(end: 20000)]) {
        expect(
            RoomApplicationMessage.tryDecode(
                RoomPlaybackStateMessage(state).encode()),
            isNull,
            reason: 'start ${state.loopStartMs}, end ${state.loopEndMs}');
      }
    });

    test('a loop ending at or before its start is refused', () {
      for (final end in [10000, 9999, 9500, 0]) {
        expect(
            RoomApplicationMessage.tryDecode(
                RoomPlaybackStateMessage(looped(start: 10000, end: end))
                    .encode()),
            isNull,
            reason: 'end $end');
      }
    });

    test('a negative loop start is refused', () {
      expect(
          RoomApplicationMessage.tryDecode(
              RoomPlaybackStateMessage(looped(start: -1, end: 500)).encode()),
          isNull);
    });

    test('the manifest keeps the tempo', () {
      const withTempo = RoomSongManifest(
        songId: 'song-ave-verum',
        songRevision: 3,
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        version: 'Coro misto',
        tracks: [],
        lyrics: [],
        tempo: ManifestTempo(bpm: 72, beatsPerMeasure: 4, downbeatAccent: true),
      );
      final d =
          roundTrip<SongManifestMessage>(const SongManifestMessage(withTempo))
              .manifest;
      expect(d.tempo, isNotNull);
      expect(d.tempo!.bpm, 72);
      expect(d.tempo!.beatsPerMeasure, 4);
      expect(d.tempo!.downbeatAccent, isTrue);
      expect(d.songId, 'song-ave-verum');

      const noAccent = RoomSongManifest(
        songId: 's',
        songRevision: 1,
        name: 'n',
        author: '',
        version: '',
        tracks: [],
        lyrics: [],
        tempo:
            ManifestTempo(bpm: 300, beatsPerMeasure: 16, downbeatAccent: false),
      );
      final e =
          roundTrip<SongManifestMessage>(const SongManifestMessage(noAccent))
              .manifest
              .tempo!;
      expect(e.bpm, 300);
      expect(e.beatsPerMeasure, 16);
      expect(e.downbeatAccent, isFalse);
    });

    test('a manifest without tempo comes back without tempo', () {
      final d =
          roundTrip<SongManifestMessage>(const SongManifestMessage(manifest))
              .manifest;
      expect(d.tempo, isNull);
    });

    test('the room end keeps its reason; the default is the master', () {
      expect(const RoomEndedMessage().reason, RoomEndReason.master);
      for (final reason in RoomEndReason.values) {
        final d = roundTrip<RoomEndedMessage>(RoomEndedMessage(reason: reason));
        expect(d.reason, reason);
      }
      expect(const RoomEndedMessage().encode(), [0x14, 0]);
      expect(const RoomEndedMessage(reason: RoomEndReason.inactivity).encode(),
          [0x14, 1]);
    });

    test('an unknown end reason is refused', () {
      expect(RoomApplicationMessage.tryDecode(Uint8List.fromList([0x14, 2])),
          isNull);
    });

    test('v2 bytes (without the v3 fields) give null', () {
      // v2 0x11: tag, no-song flag, songRevision, phase, position, epoch,
      // stateRevision.
      final v2State = Uint8List.fromList(
          [0x11, 0, ...List.filled(8, 0), 0, ...List.filled(24, 0)]);
      expect(RoomApplicationMessage.tryDecode(v2State), isNull);
      // v2 0x14 had no body.
      expect(
          RoomApplicationMessage.tryDecode(Uint8List.fromList([0x14])), isNull);
      // v2 0x0C ended after the lyrics.
      final v3Manifest = const SongManifestMessage(manifest).encode();
      expect(
          RoomApplicationMessage.tryDecode(
              Uint8List.sublistView(v3Manifest, 0, v3Manifest.length - 1)),
          isNull);
    });

    test('every truncation of the v3 messages gives null', () {
      final v3 = <RoomApplicationMessage>[
        RoomPlaybackStateMessage(looped(start: 1, end: 2, metronome: true)),
        const SongManifestMessage(RoomSongManifest(
          songId: 's',
          songRevision: 1,
          name: 'n',
          author: '',
          version: '',
          tracks: [],
          lyrics: [],
          tempo:
              ManifestTempo(bpm: 72, beatsPerMeasure: 3, downbeatAccent: true),
        )),
        const RoomEndedMessage(reason: RoomEndReason.inactivity),
      ];
      for (final m in v3) {
        final bytes = m.encode();
        for (var cut = 0; cut < bytes.length; cut++) {
          expect(
              RoomApplicationMessage.tryDecode(
                  Uint8List.sublistView(bytes, 0, cut)),
              isNull,
              reason: '${m.runtimeType} cut at $cut');
        }
        expect(
            RoomApplicationMessage.tryDecode(Uint8List.fromList([...bytes, 0])),
            isNull,
            reason: '${m.runtimeType} with a trailing byte');
      }
    });
  });
}

/// Encodes like a [LyricLine] but skips its asserts, to build the bytes a
/// hostile or buggy peer could send.
class _UncheckedLyric implements LyricLine {
  _UncheckedLyric(this.text, this.onsetMs);

  @override
  final String text;
  @override
  final int? onsetMs;
  @override
  Naipe? get naipe => null;
  @override
  String? get dynamics => null;
}
