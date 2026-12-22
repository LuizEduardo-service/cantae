import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_session_state_machine.dart';

/// Tag-prefixed application-level message family carried inside the
/// already-authenticated `Envelope.payload` bytes (see design.md's "Approach
/// Exploration: how to carry the new protocol"). This is a separate wire
/// family from `SessionWireMessage` — its tag space is scoped to
/// this file only, never mixed with the session-level tags.
abstract class RoomApplicationMessage {
  const RoomApplicationMessage();

  Uint8List encode();

  static RoomApplicationMessage decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw ArgumentError('Empty RoomApplicationMessage bytes');
    }
    final tag = bytes[0];
    final body = Uint8List.sublistView(bytes, 1);
    switch (tag) {
      case 0x01:
        return TransferBeginMessage._decodeBody(body);
      case 0x02:
        return ChunkDataMessage._decodeBody(body);
      case 0x03:
        return ChunkAckMessage._decodeBody(body);
      case 0x04:
        return TransferCompleteMessage._decodeBody(body);
      default:
        return _decodeRoomMessage(tag, _Reader(body));
    }
  }

  /// [decode] for bytes from the network: truncated bytes, an unknown tag
  /// or an invalid field give `null` instead of an exception, so a bad
  /// payload in a valid envelope never reaches a handler.
  static RoomApplicationMessage? tryDecode(Uint8List bytes) {
    try {
      return decode(bytes);
    } on ArgumentError {
      // RangeError (truncated bytes) is an ArgumentError too.
      return null;
    } on FormatException {
      return null;
    }
  }
}

RoomApplicationMessage _decodeRoomMessage(int tag, _Reader r) {
  final message = switch (tag) {
    0x0C => SongManifestMessage._read(r),
    0x0D => TrackRequestMessage._read(r),
    0x0E => ReadyMessage._read(r),
    0x0F => LoadFailedMessage._read(r),
    0x10 => NaipeChoiceMessage._read(r),
    0x11 => RoomPlaybackStateMessage._read(r),
    0x12 => ClockProbeMessage._read(r),
    0x13 => ClockProbeReplyMessage._read(r),
    0x14 => RoomEndedMessage(reason: r.oneOf(RoomEndReason.values)),
    0x15 => const LeaveRoomMessage(),
    0x16 => HandoverOfferMessage(r.blob()),
    0x17 => const HandoverAcceptedMessage(),
    0x18 => const HandoverCancelledMessage(),
    0x19 => MasterChangedMessage._read(r),
    0x1A => RoomAccessMessage(
        role: r.oneOf(MemberRole.values),
        audio: r.oneOf(AudioAccessGrant.values),
      ),
    0x1B => const AudioRequestMessage(),
    0x1C => const AudioRequestCancelledMessage(),
    _ => throw ArgumentError('Unknown RoomApplicationMessage tag: $tag'),
  };
  r.end();
  return message;
}

(String, int) _readU16LenString(Uint8List body, int offset) {
  final len = body.buffer.asByteData(body.offsetInBytes + offset).getUint16(0);
  final value = utf8.decode(
    Uint8List.sublistView(body, offset + 2, offset + 2 + len),
  );
  return (value, offset + 2 + len);
}

Uint8List _u16LenStringBytes(String value) {
  final valueBytes = utf8.encode(value);
  final out = BytesBuilder();
  out.add((ByteData(2)..setUint16(0, valueBytes.length)).buffer.asUint8List());
  out.add(valueBytes);
  return out.toBytes();
}

Uint8List _u32LenBytesBytes(Uint8List value) {
  final out = BytesBuilder();
  out.add((ByteData(4)..setUint32(0, value.length)).buffer.asUint8List());
  out.add(value);
  return out.toBytes();
}

(Uint8List, int) _readU32LenBytes(Uint8List body, int offset) {
  final len = body.buffer.asByteData(body.offsetInBytes + offset).getUint32(0);
  final value = Uint8List.sublistView(body, offset + 4, offset + 4 + len);
  return (value, offset + 4 + len);
}

Uint8List _optionalU16LenStringBytes(String? value) {
  final out = BytesBuilder();
  if (value == null) {
    out.addByte(0);
    return out.toBytes();
  }
  out.addByte(1);
  out.add(_u16LenStringBytes(value));
  return out.toBytes();
}

(String?, int) _readOptionalU16LenString(Uint8List body, int offset) {
  final present = body[offset] == 1;
  if (!present) {
    return (null, offset + 1);
  }
  final (value, next) = _readU16LenString(body, offset + 1);
  return (value, next);
}

class TransferBeginMessage extends RoomApplicationMessage {
  final String songId;
  final String trackId;
  final int totalSizeBytes;
  final String sha256Declared;
  final int chunkSize;

  const TransferBeginMessage({
    required this.songId,
    required this.trackId,
    required this.totalSizeBytes,
    required this.sha256Declared,
    required this.chunkSize,
  });

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x01);
    out.add(_u16LenStringBytes(songId));
    out.add(_u16LenStringBytes(trackId));
    out.add((ByteData(8)..setUint64(0, totalSizeBytes)).buffer.asUint8List());
    out.add(_u16LenStringBytes(sha256Declared));
    out.add((ByteData(4)..setUint32(0, chunkSize)).buffer.asUint8List());
    return out.toBytes();
  }

  static TransferBeginMessage _decodeBody(Uint8List body) {
    var offset = 0;
    final (songId, afterSong) = _readU16LenString(body, offset);
    offset = afterSong;
    final (trackId, afterTrack) = _readU16LenString(body, offset);
    offset = afterTrack;
    final totalSizeBytes =
        body.buffer.asByteData(body.offsetInBytes + offset).getUint64(0);
    offset += 8;
    final (sha256Declared, afterHash) = _readU16LenString(body, offset);
    offset = afterHash;
    final chunkSize =
        body.buffer.asByteData(body.offsetInBytes + offset).getUint32(0);
    return TransferBeginMessage(
      songId: songId,
      trackId: trackId,
      totalSizeBytes: totalSizeBytes,
      sha256Declared: sha256Declared,
      chunkSize: chunkSize,
    );
  }
}

class ChunkDataMessage extends RoomApplicationMessage {
  final String trackId;
  final int chunkIndex;
  final Uint8List bytes;

  const ChunkDataMessage({
    required this.trackId,
    required this.chunkIndex,
    required this.bytes,
  });

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x02);
    out.add(_u16LenStringBytes(trackId));
    out.add((ByteData(4)..setUint32(0, chunkIndex)).buffer.asUint8List());
    out.add(_u32LenBytesBytes(bytes));
    return out.toBytes();
  }

  static ChunkDataMessage _decodeBody(Uint8List body) {
    var offset = 0;
    final (trackId, afterTrack) = _readU16LenString(body, offset);
    offset = afterTrack;
    final chunkIndex =
        body.buffer.asByteData(body.offsetInBytes + offset).getUint32(0);
    offset += 4;
    final (chunkBytes, _) = _readU32LenBytes(body, offset);
    return ChunkDataMessage(
      trackId: trackId,
      chunkIndex: chunkIndex,
      bytes: chunkBytes,
    );
  }
}

class ChunkAckMessage extends RoomApplicationMessage {
  final String trackId;
  final int chunkIndex;

  const ChunkAckMessage({required this.trackId, required this.chunkIndex});

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x03);
    out.add(_u16LenStringBytes(trackId));
    out.add((ByteData(4)..setUint32(0, chunkIndex)).buffer.asUint8List());
    return out.toBytes();
  }

  static ChunkAckMessage _decodeBody(Uint8List body) {
    final (trackId, afterTrack) = _readU16LenString(body, 0);
    final chunkIndex =
        body.buffer.asByteData(body.offsetInBytes + afterTrack).getUint32(0);
    return ChunkAckMessage(trackId: trackId, chunkIndex: chunkIndex);
  }
}

class TransferCompleteMessage extends RoomApplicationMessage {
  final String trackId;
  final bool accepted;
  final String? failureCode;

  const TransferCompleteMessage({
    required this.trackId,
    required this.accepted,
    this.failureCode,
  });

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x04);
    out.add(_u16LenStringBytes(trackId));
    out.addByte(accepted ? 1 : 0);
    out.add(_optionalU16LenStringBytes(failureCode));
    return out.toBytes();
  }

  static TransferCompleteMessage _decodeBody(Uint8List body) {
    var offset = 0;
    final (trackId, afterTrack) = _readU16LenString(body, offset);
    offset = afterTrack;
    final accepted = body[offset] == 1;
    offset += 1;
    final (failureCode, _) = _readOptionalU16LenString(body, offset);
    return TransferCompleteMessage(
      trackId: trackId,
      accepted: accepted,
      failureCode: failureCode,
    );
  }
}

// ---------------------------------------------------------------------------
// Rehearsal room messages (0x0C-0x1C, AD-016, AD-018, AD-020).

/// Largest whole number every device reads exactly (2^53).
const int _maxWireNumber = 9007199254740992;

class _Writer {
  final _out = BytesBuilder();

  void u8(int v) => _out.addByte(v);

  void u16(int v) =>
      _out.add((ByteData(2)..setUint16(0, v)).buffer.asUint8List());

  void number(int v) =>
      _out.add((ByteData(8)..setInt64(0, v)).buffer.asUint8List());

  void flag(bool v) => u8(v ? 1 : 0);

  void str(String v) {
    final bytes = utf8.encode(v);
    u16(bytes.length);
    _out.add(bytes);
  }

  void optStr(String? v) {
    flag(v != null);
    if (v != null) str(v);
  }

  void optNumber(int? v) {
    flag(v != null);
    if (v != null) number(v);
  }

  void blob(Uint8List v) {
    _out.add((ByteData(4)..setUint32(0, v.length)).buffer.asUint8List());
    _out.add(v);
  }

  Uint8List bytes(int tag) => Uint8List.fromList([tag, ..._out.toBytes()]);
}

/// Reads a message body; any short read or invalid value throws a
/// [FormatException], which [RoomApplicationMessage.tryDecode] turns into
/// `null`.
class _Reader {
  _Reader(this._body);

  final Uint8List _body;
  var _at = 0;

  Uint8List _take(int n) {
    if (_at + n > _body.length) throw const FormatException('truncated');
    final view = Uint8List.sublistView(_body, _at, _at + n);
    _at += n;
    return view;
  }

  int u8() => _take(1)[0];

  int u16() => ByteData.sublistView(_take(2)).getUint16(0);

  /// A position, epoch, revision, id or size: `0 ≤ v ≤ 2^53`.
  int number() {
    final v = ByteData.sublistView(_take(8)).getInt64(0);
    if (v < 0 || v > _maxWireNumber) {
      throw const FormatException('number out of range');
    }
    return v;
  }

  bool flag() => switch (u8()) {
        0 => false,
        1 => true,
        _ => throw const FormatException('bad flag'),
      };

  String str() => utf8.decode(_take(u16()));

  String? optStr() => flag() ? str() : null;

  int? optNumber() => flag() ? number() : null;

  Uint8List blob() => _take(ByteData.sublistView(_take(4)).getUint32(0));

  /// A [blob] that must be exactly [length] bytes long (a key, a nonce).
  Uint8List blobOf(int length) {
    final v = blob();
    if (v.length != length) throw const FormatException('bad length');
    return Uint8List.fromList(v);
  }

  T oneOf<T>(List<T> values) {
    final i = u8();
    if (i >= values.length) throw const FormatException('bad enum index');
    return values[i];
  }

  void end() {
    if (_at != _body.length) throw const FormatException('trailing bytes');
  }
}

const int _noNaipe = 0xFF;

/// A division travels as one byte: 0 for none, else 1 or 2 (protocol v6).
/// Only a standard naipe may carry one (DIV-22).
int? _readDivision(_Reader r, Naipe naipe) {
  final value = r.u8();
  if (value == 0) return null;
  if (value > 2 || naipe == Naipe.custom) {
    throw const FormatException('bad division');
  }
  return value;
}

void _writeTrack(_Writer w, ManifestTrack t) {
  w
    ..str(t.trackId)
    ..u8(t.naipe.index)
    ..optStr(t.customNaipeName)
    ..u8(t.division ?? 0)
    ..number(t.startDelayMs)
    ..flag(t.isPlayback)
    ..str(t.sha256)
    ..number(t.sizeBytes)
    ..str(t.extension);
}

ManifestTrack _readTrack(_Reader r) {
  final trackId = r.str();
  final naipe = r.oneOf(Naipe.values);
  return ManifestTrack(
    trackId: trackId,
    naipe: naipe,
    customNaipeName: r.optStr(),
    division: _readDivision(r, naipe),
    startDelayMs: r.number(),
    isPlayback: r.flag(),
    sha256: r.str(),
    sizeBytes: r.number(),
    extension: r.str(),
  );
}

void _writeLyric(_Writer w, LyricLine l) {
  w
    ..str(l.text)
    ..optNumber(l.onsetMs)
    ..u8(l.naipe?.index ?? _noNaipe)
    ..optStr(l.dynamics);
}

/// Checks what [LyricLine]'s asserts check, before building it.
LyricLine _readLyric(_Reader r) {
  final text = r.str();
  if (text.isEmpty) throw const FormatException('empty lyric line');
  final onset = r.optNumber(); // never negative: number() refuses it
  final naipeIndex = r.u8();
  if (naipeIndex != _noNaipe && naipeIndex >= Naipe.values.length) {
    throw const FormatException('bad naipe index');
  }
  return LyricLine(
    text: text,
    onsetMs: onset,
    naipe: naipeIndex == _noNaipe ? null : Naipe.values[naipeIndex],
    dynamics: r.optStr(),
  );
}

List<T> _readList<T>(_Reader r, T Function(_Reader) read) =>
    List.generate(r.u16(), (_) => read(r), growable: false);

/// The tempo bounds are checked by [RoomSongManifest.validate].
ManifestTempo _readTempo(_Reader r) => ManifestTempo(
      bpm: r.u16(),
      beatsPerMeasure: r.u8(),
      downbeatAccent: r.flag(),
    );

/// 0x0C, master → singer: the room's song (REH-01).
class SongManifestMessage extends RoomApplicationMessage {
  final RoomSongManifest manifest;

  const SongManifestMessage(this.manifest);

  @override
  Uint8List encode() {
    final m = manifest;
    final w = _Writer()
      ..str(m.songId)
      ..number(m.songRevision)
      ..str(m.name)
      ..str(m.author)
      ..str(m.version)
      ..u16(m.tracks.length);
    for (final t in m.tracks) {
      _writeTrack(w, t);
    }
    w.u16(m.lyrics.length);
    for (final l in m.lyrics) {
      _writeLyric(w, l);
    }
    final tempo = m.tempo;
    w.flag(tempo != null);
    if (tempo != null) {
      w
        ..u16(tempo.bpm)
        ..u8(tempo.beatsPerMeasure)
        ..flag(tempo.downbeatAccent);
    }
    return w.bytes(0x0C);
  }

  static SongManifestMessage _read(_Reader r) =>
      SongManifestMessage(RoomSongManifest(
        songId: r.str(),
        songRevision: r.number(),
        name: r.str(),
        author: r.str(),
        version: r.str(),
        tracks: _readList(r, _readTrack),
        lyrics: _readList(r, _readLyric),
        tempo: r.flag() ? _readTempo(r) : null,
      ));
}

/// 0x0D, singer → master: the tracks still missing (empty = none; REH-02).
class TrackRequestMessage extends RoomApplicationMessage {
  final String songId;
  final int songRevision;
  final List<String> trackIds;

  const TrackRequestMessage({
    required this.songId,
    required this.songRevision,
    required this.trackIds,
  });

  @override
  Uint8List encode() {
    final w = _Writer()
      ..str(songId)
      ..number(songRevision)
      ..u16(trackIds.length);
    trackIds.forEach(w.str);
    return w.bytes(0x0D);
  }

  static TrackRequestMessage _read(_Reader r) => TrackRequestMessage(
        songId: r.str(),
        songRevision: r.number(),
        trackIds: _readList(r, (r) => r.str()),
      );
}

/// 0x0E, singer → master: the song is loaded (REH-03).
class ReadyMessage extends RoomApplicationMessage {
  final String songId;
  final int songRevision;

  const ReadyMessage({required this.songId, required this.songRevision});

  @override
  Uint8List encode() => (_Writer()
        ..str(songId)
        ..number(songRevision))
      .bytes(0x0E);

  static ReadyMessage _read(_Reader r) =>
      ReadyMessage(songId: r.str(), songRevision: r.number());
}

/// 0x0F, singer → master: the song could not be loaded (REH-09).
class LoadFailedMessage extends RoomApplicationMessage {
  final String songId;
  final int songRevision;
  final String reasonCode;

  const LoadFailedMessage({
    required this.songId,
    required this.songRevision,
    required this.reasonCode,
  });

  @override
  Uint8List encode() => (_Writer()
        ..str(songId)
        ..number(songRevision)
        ..str(reasonCode))
      .bytes(0x0F);

  static LoadFailedMessage _read(_Reader r) => LoadFailedMessage(
        songId: r.str(),
        songRevision: r.number(),
        reasonCode: r.str(),
      );
}

/// 0x10, singer → master: the naipe the singer chose (REH-34).
class NaipeChoiceMessage extends RoomApplicationMessage {
  final String songId;
  final Naipe naipe;
  final String? customNaipeName;

  /// 1 or 2 for a division of a standard naipe (DIV-14).
  final int? division;

  const NaipeChoiceMessage({
    required this.songId,
    required this.naipe,
    this.customNaipeName,
    this.division,
  });

  @override
  Uint8List encode() => (_Writer()
        ..str(songId)
        ..u8(naipe.index)
        ..optStr(customNaipeName)
        ..u8(division ?? 0))
      .bytes(0x10);

  static NaipeChoiceMessage _read(_Reader r) {
    final songId = r.str();
    final naipe = r.oneOf(Naipe.values);
    return NaipeChoiceMessage(
      songId: songId,
      naipe: naipe,
      customNaipeName: r.optStr(),
      division: _readDivision(r, naipe),
    );
  }
}

/// 0x11, master → singer: the room state, already in the singer's clock.
class RoomPlaybackStateMessage extends RoomApplicationMessage {
  final RoomPlaybackState state;

  const RoomPlaybackStateMessage(this.state);

  @override
  Uint8List encode() => (_Writer().._state(state)).bytes(0x11);

  static RoomPlaybackStateMessage _read(_Reader r) =>
      RoomPlaybackStateMessage(r._state());
}

extension on _Writer {
  void _state(RoomPlaybackState state) => this
    ..optStr(state.songId)
    ..number(state.songRevision)
    ..u8(state.phase.index)
    ..number(state.anchorPositionMs)
    ..number(state.anchorEpochMs)
    ..number(state.stateRevision)
    ..optNumber(state.loopStartMs)
    ..optNumber(state.loopEndMs)
    ..flag(state.metronomeOn);
}

extension on _Reader {
  /// Refuses a loop with one end, or an end at or before its start (its
  /// cycle could be 0). The end past the song duration is the receiver's
  /// check (CTL-12).
  RoomPlaybackState _state() {
    final songId = optStr();
    final songRevision = number();
    final phase = oneOf(RoomPhase.values);
    final anchorPositionMs = number();
    final anchorEpochMs = number();
    final stateRevision = number();
    final loopStartMs = optNumber();
    final loopEndMs = optNumber();
    if ((loopStartMs == null) != (loopEndMs == null)) {
      throw const FormatException('loop with one end');
    }
    if (loopStartMs != null && loopEndMs! <= loopStartMs) {
      throw const FormatException('loop end at or before its start');
    }
    return RoomPlaybackState(
      songId: songId,
      songRevision: songRevision,
      phase: phase,
      anchorPositionMs: anchorPositionMs,
      anchorEpochMs: anchorEpochMs,
      stateRevision: stateRevision,
      loopStartMs: loopStartMs,
      loopEndMs: loopEndMs,
      metronomeOn: flag(),
    );
  }
}

/// 0x12, master → singer: clock probe sent at the master's [t0].
class ClockProbeMessage extends RoomApplicationMessage {
  final int probeId;
  final int t0;

  const ClockProbeMessage({required this.probeId, required this.t0});

  @override
  Uint8List encode() => (_Writer()
        ..number(probeId)
        ..number(t0))
      .bytes(0x12);

  static ClockProbeMessage _read(_Reader r) =>
      ClockProbeMessage(probeId: r.number(), t0: r.number());
}

/// 0x13, singer → master: the singer's clock [t1] when the probe arrived.
class ClockProbeReplyMessage extends RoomApplicationMessage {
  final int probeId;
  final int t1;

  const ClockProbeReplyMessage({required this.probeId, required this.t1});

  @override
  Uint8List encode() => (_Writer()
        ..number(probeId)
        ..number(t1))
      .bytes(0x13);

  static ClockProbeReplyMessage _read(_Reader r) =>
      ClockProbeReplyMessage(probeId: r.number(), t1: r.number());
}

/// Why the room ended: the master tapped "Encerrar", or the room was
/// inactive for 30 min (CTL-29).
enum RoomEndReason { master, inactivity }

/// 0x14, master → singer: the room ended (REH-54/55, CTL-29).
class RoomEndedMessage extends RoomApplicationMessage {
  final RoomEndReason reason;

  const RoomEndedMessage({this.reason = RoomEndReason.master});

  @override
  Uint8List encode() => Uint8List.fromList([0x14, reason.index]);
}

/// 0x15, singer → master: the singer left on purpose (REH-56/57).
class LeaveRoomMessage extends RoomApplicationMessage {
  const LeaveRoomMessage();

  @override
  Uint8List encode() => Uint8List.fromList([0x15]);
}

/// One person the new master seeds as returning (AD-018).
final class HandoverPerson {
  final String deviceId;
  final String name;

  /// The naipe the person chose for the current song, if any.
  final NaipeKey? naipe;

  /// The person's one-time return key, 32 bytes.
  final Uint8List key;

  /// Room role and Visitante audio grant, kept across the handover
  /// (VIS-51). A pending request is not carried (VIS-52).
  final MemberRole memberRole;
  final bool audioGranted;

  const HandoverPerson({
    required this.deviceId,
    required this.name,
    this.naipe,
    required this.key,
    this.memberRole = MemberRole.singer,
    this.audioGranted = false,
  });
}

void _writePerson(_Writer w, HandoverPerson p) {
  w
    ..str(p.deviceId)
    ..str(p.name)
    ..flag(p.naipe != null);
  final naipe = p.naipe;
  if (naipe != null) {
    w
      ..u8(naipe.naipe.index)
      ..optStr(naipe.customName)
      ..u8(naipe.division ?? 0);
  }
  w
    ..blob(p.key)
    ..u8(p.memberRole.index)
    ..flag(p.audioGranted);
}

HandoverPerson _readPerson(_Reader r) => HandoverPerson(
      deviceId: r.str(),
      name: r.str(),
      naipe: r.flag() ? _readNaipeKey(r) : null,
      key: r.blobOf(HandoverSecrets.oneTimeKeyLength),
      memberRole: r.oneOf(MemberRole.values),
      audioGranted: r.flag(),
    );

NaipeKey _readNaipeKey(_Reader r) {
  final naipe = r.oneOf(Naipe.values);
  final customName = r.optStr();
  return NaipeKey(naipe,
      customName: customName, division: _readDivision(r, naipe));
}

/// The body of a [HandoverOfferMessage] before it is sealed (CTL-34): what
/// the new master needs to host the same room. [state] is in the new
/// master's clock.
final class HandoverOffer {
  final int generation;
  final String roomId;
  final String code;
  final String newMasterName;
  final RoomPlaybackState state;

  /// Everyone else in the room (at most 8), with their one-time keys.
  final List<HandoverPerson> people;
  final HandoverPerson formerMaster;

  const HandoverOffer({
    required this.generation,
    required this.roomId,
    required this.code,
    required this.newMasterName,
    required this.state,
    required this.people,
    required this.formerMaster,
  });

  Uint8List encode() {
    final w = _Writer()
      ..number(generation)
      ..str(roomId)
      ..str(code)
      ..str(newMasterName)
      .._state(state)
      ..u16(people.length);
    for (final p in people) {
      _writePerson(w, p);
    }
    _writePerson(w, formerMaster);
    return w._out.toBytes();
  }

  /// `null` for truncated or trailing bytes, a key that is not 32 bytes,
  /// more than 8 people or an invalid state.
  static HandoverOffer? tryDecode(Uint8List bytes) {
    try {
      final r = _Reader(bytes);
      final generation = r.number();
      final roomId = r.str();
      final code = r.str();
      final newMasterName = r.str();
      final state = r._state();
      final count = r.u16();
      if (count > RoomSessionStateMachine.maxApprovedParticipants) {
        return null;
      }
      final people = List.generate(count, (_) => _readPerson(r));
      final offer = HandoverOffer(
        generation: generation,
        roomId: roomId,
        code: code,
        newMasterName: newMasterName,
        state: state,
        people: people,
        formerMaster: _readPerson(r),
      );
      r.end();
      return offer;
    } on FormatException {
      return null;
    }
  }
}

/// 0x16, master → chosen person: the [HandoverOffer] body, sealed with
/// their session key (`HandoverSecrets.seal`).
class HandoverOfferMessage extends RoomApplicationMessage {
  final Uint8List sealed;

  const HandoverOfferMessage(this.sealed);

  @override
  Uint8List encode() => (_Writer()..blob(sealed)).bytes(0x16);
}

/// 0x17, chosen person → master: the new host is open.
class HandoverAcceptedMessage extends RoomApplicationMessage {
  const HandoverAcceptedMessage();

  @override
  Uint8List encode() => Uint8List.fromList([0x17]);
}

/// 0x18, either way: the handover is off (CTL-39).
class HandoverCancelledMessage extends RoomApplicationMessage {
  const HandoverCancelledMessage();

  @override
  Uint8List encode() => Uint8List.fromList([0x18]);
}

/// 0x19, master → each person: return to the new master (CTL-35). Each
/// person derives its one-time key from [nonce]; the key never travels.
class MasterChangedMessage extends RoomApplicationMessage {
  final String newMasterDeviceId;
  final String newMasterName;
  final int generation;

  /// 16 bytes.
  final Uint8List nonce;

  const MasterChangedMessage({
    required this.newMasterDeviceId,
    required this.newMasterName,
    required this.generation,
    required this.nonce,
  });

  @override
  Uint8List encode() => (_Writer()
        ..str(newMasterDeviceId)
        ..str(newMasterName)
        ..number(generation)
        ..blob(nonce))
      .bytes(0x19);

  static MasterChangedMessage _read(_Reader r) => MasterChangedMessage(
        newMasterDeviceId: r.str(),
        newMasterName: r.str(),
        generation: r.number(),
        nonce: r.blobOf(HandoverSecrets.handoverNonceLength),
      );
}

/// A person's audio as the master tells it: `refused` is `none` plus the
/// "não liberou" toast (VIS-33).
enum AudioAccessGrant { none, granted, refused }

/// 0x1A, master → person: the approved room role and the audio access, on
/// connect and on every change (AD-020).
class RoomAccessMessage extends RoomApplicationMessage {
  final MemberRole role;
  final AudioAccessGrant audio;

  const RoomAccessMessage({required this.role, required this.audio});

  @override
  Uint8List encode() => Uint8List.fromList([0x1A, role.index, audio.index]);
}

/// 0x1B, Visitante → master: asks for audio (VIS-29).
class AudioRequestMessage extends RoomApplicationMessage {
  const AudioRequestMessage();

  @override
  Uint8List encode() => Uint8List.fromList([0x1B]);
}

/// 0x1C, Visitante → master: withdraws the audio request (VIS-30).
class AudioRequestCancelledMessage extends RoomApplicationMessage {
  const AudioRequestCancelledMessage();

  @override
  Uint8List encode() => Uint8List.fromList([0x1C]);
}
