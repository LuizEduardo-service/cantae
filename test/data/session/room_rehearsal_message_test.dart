import 'dart:typed_data';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/participant_session.dart';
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
  // NAI-17: the new naipes travel in tracks, lyrics and the naipe choice, and
  // the old naipes keep their index on the wire.
  group('protocol v5 naipes', () {
    test('Mezzo-soprano and Barítono survive a song manifest', () {
      const m = RoomSongManifest(
        songId: 's',
        songRevision: 1,
        name: 'Ave',
        author: 'A',
        version: '',
        tracks: [
          ManifestTrack(
            trackId: 'mz',
            naipe: Naipe.mezzoSoprano,
            startDelayMs: 0,
            isPlayback: false,
            sha256: sha,
            sizeBytes: 1,
            extension: 'mp3',
          ),
          ManifestTrack(
            trackId: 'br',
            naipe: Naipe.baritone,
            startDelayMs: 0,
            isPlayback: false,
            sha256: sha,
            sizeBytes: 1,
            extension: 'mp3',
          ),
        ],
        lyrics: [
          LyricLine(text: 'Ave', onsetMs: 0, naipe: Naipe.baritone),
          LyricLine(text: 'Maria', onsetMs: 900, naipe: Naipe.mezzoSoprano),
        ],
      );
      final d =
          roundTrip<SongManifestMessage>(const SongManifestMessage(m)).manifest;
      expect(
          d.tracks.map((t) => t.naipe), [Naipe.mezzoSoprano, Naipe.baritone]);
      expect(
          d.lyrics.map((l) => l.naipe), [Naipe.baritone, Naipe.mezzoSoprano]);
    });

    test('Mezzo-soprano and Barítono survive a naipe choice', () {
      for (final naipe in [Naipe.mezzoSoprano, Naipe.baritone]) {
        final d = roundTrip<NaipeChoiceMessage>(
            NaipeChoiceMessage(songId: 's', naipe: naipe));
        expect(d.naipe, naipe);
      }
    });

    test('the old naipes keep their wire index', () {
      // tag, u16 len, 's', naipe index
      for (final (naipe, index) in [
        (Naipe.soprano, 0),
        (Naipe.contralto, 1),
        (Naipe.tenor, 2),
        (Naipe.bass, 3),
        (Naipe.custom, 4),
      ]) {
        expect(
            NaipeChoiceMessage(songId: 's', naipe: naipe).encode()[4], index);
      }
    });
  });

  // DIV-14, DIV-19, DIV-22: the division travels; a bad one is refused.
  group('protocol v6 divisions', () {
    ManifestTrack track(String id, int? division) => ManifestTrack(
          trackId: id,
          naipe: Naipe.soprano,
          division: division,
          startDelayMs: 0,
          isPlayback: false,
          sha256: sha,
          sizeBytes: 1,
          extension: 'mp3',
        );

    test('a song manifest keeps division 1, 2 and none', () {
      final m = RoomSongManifest(
        songId: 's',
        songRevision: 1,
        name: 'Ave',
        author: 'A',
        version: '',
        tracks: [track('s1', 1), track('s2', 2), track('pb', null)],
        lyrics: const [],
      );
      final d = roundTrip<SongManifestMessage>(SongManifestMessage(m)).manifest;
      expect(d.tracks.map((t) => t.division), [1, 2, null]);
    });

    test('a naipe choice keeps its division, or none', () {
      final two = roundTrip<NaipeChoiceMessage>(const NaipeChoiceMessage(
          songId: 's', naipe: Naipe.soprano, division: 2));
      expect(two.naipe, Naipe.soprano);
      expect(two.division, 2);
      final whole = roundTrip<NaipeChoiceMessage>(
          const NaipeChoiceMessage(songId: 's', naipe: Naipe.tenor));
      expect(whole.division, isNull);
    });

    test('a division 3 in a naipe choice or a track is refused', () {
      final choice = const NaipeChoiceMessage(
              songId: 's', naipe: Naipe.soprano, division: 2)
          .encode();
      choice[choice.length - 1] = 3;
      expect(RoomApplicationMessage.tryDecode(choice), isNull);

      final m = RoomSongManifest(
        songId: 's',
        songRevision: 1,
        name: 'Ave',
        author: 'A',
        version: '',
        tracks: [track('s9', 3)],
        lyrics: const [],
      );
      expect(RoomApplicationMessage.tryDecode(SongManifestMessage(m).encode()),
          isNull);
    });

    test('a division on a custom naipe choice is refused', () {
      final bytes = const NaipeChoiceMessage(
        songId: 's',
        naipe: Naipe.custom,
        customNaipeName: 'Solista',
        division: 1,
      ).encode();
      expect(RoomApplicationMessage.tryDecode(bytes), isNull);
    });
  });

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
  // Failure modes (handover, T8: CTL-34, CTL-35, CTL-42; design "Data
  // Models" 0x16–0x19):
  // - a field of the offer body (generation, room id, code, new master
  //   name, state with loop and metronome, a person's naipe or key, the
  //   former master) is lost or changed on the wire;
  // - a person without a naipe comes back with one, or a custom naipe
  //   loses its name;
  // - a key that is not 32 bytes or a nonce that is not 16 bytes is
  //   accepted (a short key weakens the return proof);
  // - more than 8 people are accepted (the room holds 8);
  // - truncated bytes, trailing bytes or an invalid state inside the offer
  //   throw instead of giving null.
  group('handover messages', () {
    Uint8List bytesOf(int length, int seed) =>
        Uint8List.fromList(List.generate(length, (i) => (seed + i) % 256));

    HandoverPerson person(
      String id,
      String name, {
      NaipeKey? naipe,
      int keyLength = 32,
    }) =>
        HandoverPerson(
          deviceId: id,
          name: name,
          naipe: naipe,
          key: bytesOf(keyLength, id.length),
        );

    HandoverOffer offer({
      List<HandoverPerson>? people,
      HandoverPerson? formerMaster,
      RoomPlaybackState? state,
    }) =>
        HandoverOffer(
          generation: 2,
          roomId: 'room-7f3a',
          code: '4821',
          newMasterName: 'Pedro',
          state: state ??
              const RoomPlaybackState(
                songId: 'song-ave-verum',
                songRevision: 3,
                phase: RoomPhase.playing,
                anchorPositionMs: 15000,
                anchorEpochMs: 1764358000000,
                stateRevision: 21,
                loopStartMs: 10000,
                loopEndMs: 20000,
                metronomeOn: true,
              ),
          people: people ??
              [
                person('dev-ana', 'Ana', naipe: const NaipeKey(Naipe.soprano)),
                person('dev-joao', 'João',
                    naipe: const NaipeKey(Naipe.tenor, division: 2)),
                person('dev-lia', 'Lia',
                    naipe: const NaipeKey(Naipe.custom, customName: 'Mezzo')),
              ],
          formerMaster: formerMaster ??
              person('dev-marina', 'Marina',
                  naipe: const NaipeKey(Naipe.contralto)),
        );

    test('the offer body keeps every field', () {
      final source = offer();
      final d = HandoverOffer.tryDecode(source.encode())!;
      expect(d.generation, 2);
      expect(d.roomId, 'room-7f3a');
      expect(d.code, '4821');
      expect(d.newMasterName, 'Pedro');
      expect(d.state.songId, 'song-ave-verum');
      expect(d.state.songRevision, 3);
      expect(d.state.phase, RoomPhase.playing);
      expect(d.state.anchorPositionMs, 15000);
      expect(d.state.anchorEpochMs, 1764358000000);
      expect(d.state.stateRevision, 21);
      expect(d.state.loopStartMs, 10000);
      expect(d.state.loopEndMs, 20000);
      expect(d.state.metronomeOn, isTrue);
      expect(
          d.people.map((p) => p.deviceId), ['dev-ana', 'dev-joao', 'dev-lia']);
      expect(d.people.map((p) => p.name), ['Ana', 'João', 'Lia']);
      expect(d.people[0].naipe, const NaipeKey(Naipe.soprano));
      // DIV-16: the person's division survives the handover.
      expect(d.people[1].naipe, const NaipeKey(Naipe.tenor, division: 2));
      expect(d.people[2].naipe!.naipe, Naipe.custom);
      expect(d.people[2].naipe!.customName, 'Mezzo');
      for (var i = 0; i < 3; i++) {
        expect(d.people[i].key, source.people[i].key);
      }
      expect(d.formerMaster.deviceId, 'dev-marina');
      expect(d.formerMaster.name, 'Marina');
      expect(d.formerMaster.naipe, const NaipeKey(Naipe.contralto));
      expect(d.formerMaster.key, source.formerMaster.key);
    });

    test('an offer with nobody else and a stopped room without song', () {
      final d = HandoverOffer.tryDecode(
          offer(people: [], state: const RoomPlaybackState()).encode())!;
      expect(d.people, isEmpty);
      expect(d.state.songId, isNull);
      expect(d.state.phase, RoomPhase.stopped);
      expect(d.state.hasLoop, isFalse);
    });

    test('8 people are accepted, 9 are refused', () {
      List<HandoverPerson> many(int n) =>
          [for (var i = 0; i < n; i++) person('dev-$i', 'Pessoa $i')];
      expect(HandoverOffer.tryDecode(offer(people: many(8)).encode())!.people,
          hasLength(8));
      expect(HandoverOffer.tryDecode(offer(people: many(9)).encode()), isNull);
    });

    test('a key that is not 32 bytes is refused', () {
      for (final length in [0, 16, 31, 33]) {
        expect(
            HandoverOffer.tryDecode(offer(people: [
              person('dev-ana', 'Ana', keyLength: length),
            ]).encode()),
            isNull,
            reason: 'person key of $length bytes');
        expect(
            HandoverOffer.tryDecode(offer(
                    formerMaster:
                        person('dev-marina', 'Marina', keyLength: length))
                .encode()),
            isNull,
            reason: 'former master key of $length bytes');
      }
    });

    test('an offer state with a one-ended loop is refused', () {
      expect(
          HandoverOffer.tryDecode(offer(
                  state: const RoomPlaybackState(
                      phase: RoomPhase.playing, loopStartMs: 10000))
              .encode()),
          isNull);
    });

    test('every truncation of the offer body, and garbage, give null', () {
      final bytes = offer().encode();
      for (var cut = 0; cut < bytes.length; cut++) {
        expect(HandoverOffer.tryDecode(Uint8List.sublistView(bytes, 0, cut)),
            isNull,
            reason: 'cut at $cut');
      }
      expect(
          HandoverOffer.tryDecode(Uint8List.fromList([...bytes, 0])), isNull);
      expect(HandoverOffer.tryDecode(bytesOf(64, 200)), isNull);
    });

    // Failure modes (VIS-51): a Visitante's role or grant is lost in the
    // offer, so the new master treats it as a Cantor or drops its audio; a
    // person cut after the key, or with a bad role byte, is accepted.
    test('each person keeps the room role and the audio grant (VIS-51)', () {
      HandoverPerson withRole(String id, MemberRole role, bool granted) =>
          HandoverPerson(
            deviceId: id,
            name: id,
            key: bytesOf(32, id.length),
            memberRole: role,
            audioGranted: granted,
          );
      final d = HandoverOffer.tryDecode(offer(people: [
        withRole('dev-ana', MemberRole.singer, false),
        withRole('dev-bia', MemberRole.visitor, true),
        withRole('dev-caio', MemberRole.visitor, false),
      ], formerMaster: person('dev-marina', 'Marina'))
          .encode())!;

      expect(d.people.map((p) => p.memberRole),
          [MemberRole.singer, MemberRole.visitor, MemberRole.visitor]);
      expect(d.people.map((p) => p.audioGranted), [false, true, false]);
      expect(d.formerMaster.memberRole, MemberRole.singer);
      expect(d.formerMaster.audioGranted, isFalse);
    });

    test('a person without role and grant, or with a bad role, is refused', () {
      final bytes =
          offer(people: [], formerMaster: person('dev-m', 'M')).encode();
      // The former master is last: drop its role and grant bytes.
      expect(
          HandoverOffer.tryDecode(
              Uint8List.sublistView(bytes, 0, bytes.length - 2)),
          isNull);
      final badRole = Uint8List.fromList(bytes)..[bytes.length - 2] = 2;
      expect(HandoverOffer.tryDecode(badRole), isNull);
    });

    test('the four messages round-trip with tags 0x16–0x19', () {
      final sealed = bytesOf(120, 9);
      final o = roundTrip<HandoverOfferMessage>(HandoverOfferMessage(sealed));
      expect(o.sealed, sealed);
      expect(roundTrip<RoomApplicationMessage>(const HandoverAcceptedMessage()),
          isA<HandoverAcceptedMessage>());
      expect(
          roundTrip<RoomApplicationMessage>(const HandoverCancelledMessage()),
          isA<HandoverCancelledMessage>());
      final nonce = bytesOf(16, 3);
      final c = roundTrip<MasterChangedMessage>(MasterChangedMessage(
        newMasterDeviceId: 'dev-pedro',
        newMasterName: 'Pedro',
        generation: 2,
        nonce: nonce,
      ));
      expect(c.newMasterDeviceId, 'dev-pedro');
      expect(c.newMasterName, 'Pedro');
      expect(c.generation, 2);
      expect(c.nonce, nonce);

      expect(
          [
            HandoverOfferMessage(sealed),
            const HandoverAcceptedMessage(),
            const HandoverCancelledMessage(),
            MasterChangedMessage(
              newMasterDeviceId: 'dev-pedro',
              newMasterName: 'Pedro',
              generation: 2,
              nonce: nonce,
            ),
          ].map((m) => m.encode()[0]),
          [0x16, 0x17, 0x18, 0x19]);
    });

    test('a nonce that is not 16 bytes is refused', () {
      for (final length in [0, 15, 17, 32]) {
        expect(
            RoomApplicationMessage.tryDecode(MasterChangedMessage(
              newMasterDeviceId: 'dev-pedro',
              newMasterName: 'Pedro',
              generation: 2,
              nonce: bytesOf(length, 1),
            ).encode()),
            isNull,
            reason: 'nonce of $length bytes');
      }
    });

    test('every truncation of the handover messages gives null', () {
      final messages = <RoomApplicationMessage>[
        HandoverOfferMessage(bytesOf(40, 1)),
        MasterChangedMessage(
          newMasterDeviceId: 'dev-pedro',
          newMasterName: 'Pedro',
          generation: 2,
          nonce: bytesOf(16, 3),
        ),
      ];
      for (final m in messages) {
        final bytes = m.encode();
        for (var cut = 0; cut < bytes.length; cut++) {
          expect(
              RoomApplicationMessage.tryDecode(
                  Uint8List.sublistView(bytes, 0, cut)),
              isNull,
              reason: '${m.runtimeType} cut at $cut');
        }
      }
      for (final m in [
        ...messages,
        const HandoverAcceptedMessage(),
        const HandoverCancelledMessage(),
      ]) {
        expect(
            RoomApplicationMessage.tryDecode(
                Uint8List.fromList([...m.encode(), 0])),
            isNull,
            reason: '${m.runtimeType} with a trailing byte');
      }
    });
  });
  // Failure modes (VIS-29, VIS-30, VIS-32, VIS-33, AD-020):
  // - the role or the audio answer is lost or changed on the wire (a
  //   refusal arrives as a grant, a Visitante as a Cantor);
  // - an out-of-range role or audio byte is read as some valid value;
  // - truncated or trailing bytes throw out of tryDecode instead of null;
  // - the request and its cancel share a tag and are read as each other.
  group('room access messages (protocol v4)', () {
    test('RoomAccessMessage keeps every role and audio answer', () {
      for (final role in MemberRole.values) {
        for (final audio in AudioAccessGrant.values) {
          final d = roundTrip<RoomAccessMessage>(
              RoomAccessMessage(role: role, audio: audio));
          expect(d.role, role);
          expect(d.audio, audio);
        }
      }
    });

    test('the request and the cancel round-trip as themselves', () {
      expect(roundTrip<RoomApplicationMessage>(const AudioRequestMessage()),
          isA<AudioRequestMessage>());
      expect(
          roundTrip<RoomApplicationMessage>(
              const AudioRequestCancelledMessage()),
          isA<AudioRequestCancelledMessage>());
    });

    test('the tags are 0x1A–0x1C', () {
      expect(
          [
            const RoomAccessMessage(
                role: MemberRole.visitor, audio: AudioAccessGrant.granted),
            const AudioRequestMessage(),
            const AudioRequestCancelledMessage(),
          ].map((m) => m.encode()[0]),
          [0x1A, 0x1B, 0x1C]);
    });

    test('an out-of-range role or audio byte gives null', () {
      expect(RoomApplicationMessage.tryDecode(Uint8List.fromList([0x1A, 2, 0])),
          isNull);
      expect(RoomApplicationMessage.tryDecode(Uint8List.fromList([0x1A, 0, 3])),
          isNull);
    });

    test('truncated and trailing bytes give null', () {
      final access = const RoomAccessMessage(
              role: MemberRole.visitor, audio: AudioAccessGrant.refused)
          .encode();
      for (var cut = 0; cut < access.length; cut++) {
        expect(
            RoomApplicationMessage.tryDecode(
                Uint8List.sublistView(access, 0, cut)),
            isNull,
            reason: 'cut at $cut');
      }
      for (final m in const <RoomApplicationMessage>[
        RoomAccessMessage(
            role: MemberRole.singer, audio: AudioAccessGrant.none),
        AudioRequestMessage(),
        AudioRequestCancelledMessage(),
      ]) {
        expect(
            RoomApplicationMessage.tryDecode(
                Uint8List.fromList([...m.encode(), 0])),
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
