import 'dart:io';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/session_transport.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

/// The singer's TCP. Once [closedByMaster], every write fails the way a
/// socket the master already closed does (errno 10053 on Windows), while
/// what the master already sent still arrives.
class _ClosingTransport implements SessionTransport {
  final _tcp = TcpSessionTransport();
  bool closedByMaster = false;

  @override
  Future<void> listen(int port) => _tcp.listen(port);

  @override
  int get boundPort => _tcp.boundPort;

  @override
  Future<ParticipantId> connect(String host, int port) =>
      _tcp.connect(host, port);

  @override
  Stream<ParticipantId> get incomingConnections => _tcp.incomingConnections;

  @override
  Stream<ParticipantId> get closedConnections => _tcp.closedConnections;

  @override
  Stream<Uint8List> receive(ParticipantId id) => _tcp.receive(id);

  @override
  Future<void> send(ParticipantId id, Uint8List bytes) => closedByMaster
      ? Future.error(const SocketException(
          'An established connection was aborted by the software in your '
          'host machine',
          osError: OSError('connection aborted', 10053),
        ))
      : _tcp.send(id, bytes);

  @override
  Future<void> close(ParticipantId id) => _tcp.close(id);
}

// Regression (ponytail review, phase 6, finding 2): while the song
// downloads the singer asks the master for each track. When the room ends
// in the middle, that request is written to a socket the master already
// closed; the transport throws and nothing caught it, so it surfaced as an
// uncaught error. The singer must take a failed write as the connection
// being gone and still show the end of the room.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'a track request written after the master closed the room raises no '
      'error and the singer shows the room ended', () async {
    final tmp = await Directory.systemTemp.createTemp('member_closed_send_');
    final anaRoot = Directory('${tmp.path}/ana/library/tracks')
      ..createSync(recursive: true);
    final tenor = File('${tmp.path}/master/tenor.mp3')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(2000, (i) => i % 251));
    final ubiCaritas = Song(
      id: 'song-ubi-caritas',
      name: 'Ubi Caritas',
      author: 'Maurice Duruflé',
      tracks: [
        SongTrack(id: 'u-tenor', filePath: tenor.path, naipe: Naipe.tenor),
      ],
    );
    final bus = RoomBus();
    final master = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    final masterEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    await master.createRoom(masterName: 'Marina');
    final host = RehearsalHost(
      controller: master,
      engine: masterEngine,
      sender: ChunkedFileSender(controller: master),
      probeInterval: const Duration(hours: 1),
    );
    final transport = _ClosingTransport();
    final ana = RoomSessionController(
      transport: transport,
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('ana'),
    );
    final atAna = ReceivedMessages(ana);
    final db = AppDatabase(NativeDatabase.memory());
    final anaEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    final member = RehearsalMember(
      controller: ana,
      engine: anaEngine,
      receiver: ChunkedFileReceiver(
        controller: ana,
        storageRoot: anaRoot,
        maxWholeTrackRetries: 0,
      ),
      store: ReceivedSongStore(
        songs: DriftSongRepository(db),
        customNaipes: DriftCustomNaipeRepository(db),
      ),
      storageRoot: anaRoot,
    );
    final room = await bus.scan().firstWhere((r) => r.available);
    await ana.discoverRooms().firstWhere((r) => r.available);
    final joining = ana.requestJoin(room.id, master.roomCode!);
    await until(() =>
        master.currentSnapshot?.participants.any((p) =>
            p.id == const ParticipantId('ana') &&
            p.state == ParticipantState.pendingApproval) ??
        false);
    await master.approve(const ParticipantId('ana'));
    expect((await joining).isSuccess, isTrue);
    // The first clock probe is answered before the room goes away.
    await until(() => host.current.people.any((p) => p.latencyMs != null));

    // The master closes the room just as the song data reaches Ana: her
    // track request goes to a closed socket.
    transport.closedByMaster = true;
    await host.setSong(ubiCaritas);
    await until(() => member.current.load == MemberLoad.loading,
        reason: 'the song data never arrived');
    await host.end();

    await until(() => member.current.connection == MemberConnection.ended,
        reason: 'Ana never saw the room end');
    expect(atAna.of<RoomEndedMessage>().single.reason, RoomEndReason.master);

    member.dispose();
    host.dispose();
    await atAna.cancel();
    ana.dispose();
    master.dispose();
    await db.close();
    await masterEngine.close();
    await anaEngine.close();
    await bus.close();
    await tmp.delete(recursive: true);
  });
}
