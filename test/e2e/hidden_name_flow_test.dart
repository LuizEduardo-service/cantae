// End-to-end flow for a hidden name in rooms (PRF-24, 25, 26).
//
// Real pieces: Bruno's and Ana's phones on loopback TCP with the real
// handshake (`room_phones.dart`), each running `CantaeApp` in turn: Bruno
// creates the room through Criar sala, Ana asks through Entrar em sala.
// Both turned "Meu nome" off. Every byte each phone sends goes through a
// recording transport. Replaced: mDNS (one in-memory Wi‑Fi), the audio
// engines and the photo picker.
//
// What can go wrong: Bruno's real name goes out in the room announcement
// or on the wire; Ana's request carries "Ana Souza" or opens the name
// sheet; the Mestre sees her real name; something about Ana's photo (its
// file name, an image header, its bytes) leaves her phone.
//
// Artifact: every check prints a `[hidden-name-e2e] ...` line.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/session_transport.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/host_room_notifier.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/profile_fakes.dart';
import '../fixtures/room_fakes.dart';
import '../fixtures/room_phones.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[hidden-name-e2e] $line');
}

/// [TcpSessionTransport] that keeps a copy of every byte it sends.
class _RecordingTransport implements SessionTransport {
  _RecordingTransport(this.sent);

  final _inner = TcpSessionTransport();
  final BytesBuilder sent;

  @override
  Future<void> listen(int port) => _inner.listen(port);
  @override
  int get boundPort => _inner.boundPort;
  @override
  Future<ParticipantId> connect(String host, int port) =>
      _inner.connect(host, port);
  @override
  Stream<ParticipantId> get incomingConnections => _inner.incomingConnections;
  @override
  Stream<ParticipantId> get closedConnections => _inner.closedConnections;
  @override
  Stream<Uint8List> receive(ParticipantId id) => _inner.receive(id);
  @override
  Future<void> send(ParticipantId id, Uint8List bytes) {
    sent.add(bytes);
    return _inner.send(id, bytes);
  }

  @override
  Future<void> close(ParticipantId id) => _inner.close(id);
}

/// Where [needle] first shows up in [haystack], -1 if never.
int _indexOf(List<int> haystack, List<int> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    var j = 0;
    while (j < needle.length && haystack[i + j] == needle[j]) {
      j++;
    }
    if (j == needle.length) return i;
  }
  return -1;
}

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Bruno and Ana hide their names: the room is "Sala de Mestre sem '
      'nome", Bruno sees "Cantor sem nome" and no photo leaves Ana\'s phone',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('hidden_name_e2e_');

    // Ana's photo, as the profile folder keeps it.
    final photoBytes = [
      ..._pngSignature,
      ...List<int>.generate(4096, (i) => (i * 31 + 7) % 256),
    ];
    File('${tmp.path}/ana-profile/photo-1.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(photoBytes);

    final brunoSent = BytesBuilder();
    final anaSent = BytesBuilder();
    late RoomPhone bruno;
    late RoomPhone ana;
    Future<RoomPhone> phone(
      String id,
      LocalProfile profile,
      BytesBuilder sent,
    ) =>
        RoomPhone.start(bus, id, tmp, overrides: [
          localProfileRepositoryProvider.overrideWithValue(
            InMemoryLocalProfiles(id, displayName: profile.displayName)
              ..photoFile = profile.photoFile
              ..showNameInRooms = false,
          ),
          initialProfileProvider.overrideWithValue(profile),
          profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
          storageUsageReaderProvider
              .overrideWithValue(FakeStorageUsageReader()),
          sessionTransportFactoryProvider
              .overrideWithValue(() => _RecordingTransport(sent)),
        ]);
    await tester.runAsync(() async {
      bruno = await phone(
        'bruno',
        const LocalProfile(
          deviceId: 'bruno',
          displayName: 'Bruno Lima',
          showNameInRooms: false,
        ),
        brunoSent,
      );
      ana = await phone(
        'ana',
        const LocalProfile(
          deviceId: 'ana',
          displayName: 'Ana Souza',
          photoFile: 'photo-1.png',
          showNameInRooms: false,
        ),
        anaSent,
      );
      // A song, so Bruno's Biblioteca offers "Criar sala".
      await DriftSongRepository(bruno.container.read(appDatabaseProvider))
          .save(aveVerumIn(tmp));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await ana.dispose();
        await bruno.dispose();
        await bus.close();
        await deleteSoon(tmp);
      });
    });
    // Bruno's room outlives his screen while Ana's phone is on show.
    bruno.container.listen(hostRoomProvider, (_, __) {});
    HostRoomState host() => bruno.container.read(hostRoomProvider);

    // Bruno: Ensaiar → Criar sala, with "Meu nome" off (PRF-25).
    await _show(tester, bruno);
    await _tap(tester, find.text('Ensaiar'));
    await _tap(tester, find.text('Criar sala'));
    await _until(tester, () => host().code != null);
    final announced =
        (bruno.container.read(roomDiscoveryProvider) as InMemoryRoomDiscovery)
            .announcements
            .map((a) => a.masterName)
            .toSet();
    expect(announced, {'Mestre sem nome'});
    _step('Bruno created room ${host().code} through Criar sala; announced '
        'master names $announced');

    // Ana: Ensaiar → Entrar com código, with "Meu nome" off (PRF-24).
    await _show(tester, ana);
    await _tap(tester, find.text('Ensaiar'));
    await _tap(tester, find.text('Entrar com código'));
    await _settle(tester, () => find.text('Sala de Mestre sem nome'));
    expect(find.textContaining('Bruno'), findsNothing);
    _step('Ana sees "Sala de Mestre sem nome", no "Bruno" on screen');
    await _tap(tester, find.text('Sala de Mestre sem nome'));
    await tester.enterText(find.byType(TextField), host().code!);
    await tester.pump();
    await _tap(tester, find.text('Entrar'));
    await _settle(
        tester, () => find.text('Aguardando Mestre sem nome aprovar'));
    expect(find.text('Como você quer aparecer na sala?'), findsNothing,
        reason: 'the saved choice is used, no name sheet');
    await _until(tester, () => host().people.pending.isNotEmpty);
    expect(host().people.pending.single.name, 'Cantor sem nome');
    _step('Ana asked without the name sheet; Bruno\'s Criar sala lists '
        'pending ${host().people.pending.map((p) => p.name)}');

    // Bruno's room started from his screen, so it runs in the test's
    // zone: the frames pumped below drive it.
    unawaited(bruno.container
        .read(hostRoomProvider.notifier)
        .approve(host().people.pending.single.id));
    await _settle(tester, () => find.text('Mestre: Mestre sem nome'));
    await _until(tester, () => host().people.members.isNotEmpty);
    expect(host().people.members.single.name, 'Cantor sem nome');
    _step('Bruno approved → Ana\'s Tela do Cantor says "Mestre: Mestre sem '
        'nome"; Bruno\'s members ${host().people.members.map((p) => p.name)}');

    // What went over the wire (PRF-24, 25, 26).
    final fromAna = anaSent.toBytes();
    final fromBruno = brunoSent.toBytes();
    List<int> utf(String s) => utf8.encode(s);
    expect(fromAna, isNotEmpty);
    expect(_indexOf(fromAna, utf('Cantor sem nome')), isNot(-1),
        reason: 'the request names Ana as "Cantor sem nome", in the clear');
    expect(_indexOf(fromAna, utf('Ana Souza')), -1);
    expect(_indexOf(fromAna, utf('Souza')), -1);
    expect(_indexOf(fromBruno, utf('Bruno')), -1);
    expect(_indexOf(fromAna, utf('photo')), -1);
    expect(_indexOf(fromAna, _pngSignature), -1);
    expect(_indexOf(fromAna, photoBytes.sublist(8, 72)), -1);
    _step('wire: Ana sent ${fromAna.length} B with "Cantor sem nome", no '
        '"Ana Souza", no "photo", no PNG header, no photo bytes; Bruno sent '
        '${fromBruno.length} B with no "Bruno"');

    unawaited(bruno.container.read(hostRoomProvider.notifier).end());
    await _settle(tester, () => find.text('O Mestre encerrou a sala.'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}

/// Puts [phone]'s app on screen at its Biblioteca.
Future<void> _show(WidgetTester tester, RoomPhone phone) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(UncontrolledProviderScope(
    container: phone.container,
    child: const CantaeApp(),
  ));
  await _settle(tester, () => find.byType(LibraryScreen));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pump();
  await tester.tap(finder.last);
  await tester.pump();
}

/// Lets real sockets run, pumping frames until [finder] shows something.
Future<void> _settle(WidgetTester tester, Finder Function() finder) async {
  for (var i = 0; i < 300 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _until(WidgetTester tester, bool Function() test) async {
  for (var i = 0; i < 300 && !test(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(test(), isTrue);
}
