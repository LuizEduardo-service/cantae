import 'dart:async';

import 'package:cantae/data/package/song_package_importer.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/presentation/providers/package_import_notifier.dart';
import 'package:cantae/presentation/screens/package_import/package_conflict_sheet.dart';
import 'package:cantae/presentation/screens/package_import/package_import_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

// Failure modes (PKG-09..14, PKG-25..29, PKG-38..40): the chooser never
// opens; a cancelled chooser shows a toast or stays here; "Verificando
// pacote…" is missing or silent for the screen reader; a corrupt and a
// newer pack read the same, or the error has no way to pick another pack;
// an ending opens the wrong screen or says the wrong toast; the sheet does
// not show on a conflict, or closing it keeps the staging; the dark theme
// or a large font at 360 dp breaks a state.

const _corrupt = 'Este pacote está corrompido ou foi alterado.';
const _newer = 'Este pacote é de uma versão mais nova do Cantaê.';

const _manifest = RoomSongManifest(
  songId: 'song-ave',
  songRevision: 0,
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  version: '2',
  tracks: [
    ManifestTrack(
      trackId: 't1',
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256:
          'aa11bb22cc33dd44ee55ff6600112233445566778899aabbccddeeff00112233',
      sizeBytes: 4000,
      extension: 'mp3',
    ),
  ],
  lyrics: [],
);

const _mine = Song(
  id: 'song-ave',
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  version: '1',
  tracks: [SongTrack(id: 'm1', filePath: '/l/a.mp3', naipe: Naipe.soprano)],
);

StagedImport _staged(PackageArrival arrival) => StagedImport(
      manifest: _manifest,
      staged: const {},
      existing: arrival == PackageArrival.isNew ? null : _mine,
      arrival: arrival,
    );

class _FakePicker implements SongPackagePicker {
  Result<PickedPackage?, PackageFailure> next = const Result.success(
      PickedPackage(path: '/cache/ave.cantae', name: 'Ave Verum.cantae'));
  var picks = 0;

  @override
  Future<Result<PickedPackage?, PackageFailure>> pick() async {
    picks++;
    return next;
  }

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _FakeImporter implements SongPackageImporter {
  Future<Result<StagedImport, PackageFailure>> Function() onOpen =
      () async => Result.success(_staged(PackageArrival.isNew));
  Result<String, PackageFailure> nextCommit = const Result.success('song-ave');
  final commits = <PackageChoice?>[];
  var cancels = 0;

  @override
  Future<Result<StagedImport, PackageFailure>> open(String path) => onOpen();

  @override
  Future<Result<String, PackageFailure>> commit(
    StagedImport staged,
    PackageChoice? choice,
  ) async {
    commits.add(choice);
    return nextCommit;
  }

  @override
  Future<void> cancel(StagedImport staged) async => cancels++;
}

Future<void> _pump(
  WidgetTester tester,
  _FakePicker picker,
  _FakeImporter importer, {
  ThemeData? theme,
  double textScale = 1,
}) async {
  final router = GoRouter(
    initialLocation: '/import',
    routes: [
      GoRoute(
        path: '/',
        name: 'library',
        builder: (context, state) => const Text('route:library'),
      ),
      GoRoute(
        path: '/songs/:id',
        name: 'song-detail',
        builder: (context, state) =>
            Text('route:song-detail:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/import',
        name: 'package-import',
        builder: (context, state) => const PackageImportScreen(),
      ),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      songPackagePickerProvider.overrideWithValue(picker),
      songPackageImporterProvider.overrideWithValue(importer),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  ));
}

/// Lets the post-frame start and the fakes' futures run.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

/// Lets a toast go away, so no timer is left pending.
Future<void> _toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 3));

void main() {
  late _FakePicker picker;
  late _FakeImporter importer;

  setUp(() {
    picker = _FakePicker();
    importer = _FakeImporter();
  });

  testWidgets('opens the chooser on arrival (PKG-09)', (tester) async {
    picker.next = const Result.success(null);
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(picker.picks, 1);
  });

  testWidgets(
      'a cancelled chooser goes back to the Biblioteca with no toast '
      '(PKG-10)', (tester) async {
    picker.next = const Result.success(null);
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text('route:library'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('a chooser that does not open says so and goes back (PKG-39)',
      (tester) async {
    picker.next = Result.failure(PackageFailure(code: 'package.pick-failed'));
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text('route:library'), findsOneWidget);
    expect(
        find.text('Não deu para abrir o seletor de arquivos.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets('shows "Verificando pacote…" as a live region (PKG-11)',
      (tester) async {
    final handle = tester.ensureSemantics();
    final opening = Completer<Result<StagedImport, PackageFailure>>();
    importer.onOpen = () => opening.future;
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text('Verificando pacote…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final region = find.ancestor(
      of: find.text('Verificando pacote…'),
      matching: find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false)),
    );
    expect(
      tester
          .getSemantics(region)
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    handle.dispose();
  });

  testWidgets(
      'a corrupt pack shows the error and "Escolher outro pacote" '
      'opens the chooser again (PKG-12)', (tester) async {
    importer.onOpen =
        () async => Result.failure(PackageFailure(code: 'package.corrupt'));
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text(_corrupt), findsOneWidget);
    expect(find.text(_newer), findsNothing);
    expect(find.text('route:library'), findsNothing);

    picker.next = const Result.success(null);
    await tester.tap(find.text('Escolher outro pacote'));
    await _settle(tester);

    expect(picker.picks, 2);
    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('a newer pack says so (PKG-13)', (tester) async {
    importer.onOpen = () async =>
        Result.failure(PackageFailure(code: 'package.newer-version'));
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text(_newer), findsOneWidget);
    expect(find.text(_corrupt), findsNothing);
  });

  testWidgets('"Voltar à Biblioteca" from the error leaves with no toast',
      (tester) async {
    importer.onOpen =
        () async => Result.failure(PackageFailure(code: 'package.corrupt'));
    await _pump(tester, picker, importer);
    await _settle(tester);

    await tester.tap(find.text('Voltar à Biblioteca'));
    await _settle(tester);

    expect(find.text('route:library'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets(
      'a new song opens its Detalhe with "Música importada." '
      '(PKG-14)', (tester) async {
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(importer.commits, [null]);
    expect(find.text('route:song-detail:song-ave'), findsOneWidget);
    expect(find.text('Música importada.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets(
      'an identical pack goes back with "Você já tem esta música." '
      '(PKG-29)', (tester) async {
    importer.onOpen =
        () async => Result.success(_staged(PackageArrival.identical));
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(importer.commits, isEmpty);
    expect(find.byType(PackageConflictSheet), findsNothing);
    expect(find.text('route:library'), findsOneWidget);
    expect(find.text('Você já tem esta música.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets('a failed save goes back with its toast (PKG-40)',
      (tester) async {
    importer.nextCommit =
        Result.failure(PackageFailure(code: 'package.save-failed'));
    await _pump(tester, picker, importer);
    await _settle(tester);

    expect(find.text('route:library'), findsOneWidget);
    expect(find.text('Não deu para importar a música. Tente de novo.'),
        findsOneWidget);
    await _toastGone(tester);
  });

  group('conflict', () {
    setUp(() {
      importer.onOpen =
          () async => Result.success(_staged(PackageArrival.conflict));
    });

    testWidgets('opens the sheet with the picked file name (PKG-20)',
        (tester) async {
      await _pump(tester, picker, importer);
      await _settle(tester);

      expect(find.byType(PackageConflictSheet), findsOneWidget);
      expect(find.text('Ave Verum.cantae'), findsOneWidget);
      expect(find.text('Você já tem esta música'), findsOneWidget);
    });

    testWidgets(
        '"Manter as duas" opens the copy with "Música importada." '
        '(PKG-25)', (tester) async {
      importer.nextCommit = const Result.success('song-copy');
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tap(find.text('Manter as duas'));
      await tester.pump();
      await tester.tap(find.text('Importar como cópia'));
      await _settle(tester);

      expect(importer.commits, [PackageChoice.keepBoth]);
      expect(find.text('route:song-detail:song-copy'), findsOneWidget);
      expect(find.text('Música importada.'), findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets(
        '"Ignorar o pacote" goes back with "Pacote ignorado." '
        '(PKG-26)', (tester) async {
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tap(find.text('Ignorar o pacote'));
      await tester.pump();
      await tester.tap(find.text('Ignorar pacote'));
      await _settle(tester);

      expect(importer.commits, [PackageChoice.ignore]);
      expect(find.text('route:library'), findsOneWidget);
      expect(find.text('Pacote ignorado.'), findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets(
        '"Substituir a minha" opens the Detalhe with "Música '
        'substituída." (PKG-27)', (tester) async {
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tap(find.text('Substituir a minha'));
      await tester.pump();
      expect(
        find.text('Suas faixas, alinhamento e letra desta música serão '
            'trocados pelos do pacote.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Substituir minha música'));
      await _settle(tester);

      expect(importer.commits, [PackageChoice.replace]);
      expect(find.text('route:song-detail:song-ave'), findsOneWidget);
      expect(find.text('Música substituída.'), findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets('confirm with no choice saves nothing (PKG-22)',
        (tester) async {
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tap(find.text('Escolha uma opção'));
      await _settle(tester);

      expect(importer.commits, isEmpty);
      expect(find.byType(PackageConflictSheet), findsOneWidget);
    });

    testWidgets(
        '"Cancelar" drops the staging and leaves with no toast '
        '(PKG-28)', (tester) async {
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tap(find.text('Cancelar'));
      await _settle(tester);

      expect(importer.cancels, 1);
      expect(importer.commits, isEmpty);
      expect(find.text('route:library'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('closing the sheet on the scrim cancels too (PKG-28)',
        (tester) async {
      // Tall enough for the scrim to show above the sheet.
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, picker, importer);
      await _settle(tester);

      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);

      expect(importer.cancels, 1);
      expect(find.text('route:library'), findsOneWidget);
    });
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        'the error and the sheet fit 360 dp at 130 % in the $name '
        'theme (PKG-38)', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      importer.onOpen =
          () async => Result.failure(PackageFailure(code: 'package.corrupt'));
      await _pump(tester, picker, importer, theme: theme, textScale: 1.3);
      await _settle(tester);
      expect(find.text(_corrupt), findsOneWidget);
      expect(tester.takeException(), isNull);

      importer.onOpen =
          () async => Result.success(_staged(PackageArrival.conflict));
      await tester.tap(find.text('Escolher outro pacote'));
      await _settle(tester);
      expect(find.byType(PackageConflictSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // LMX-12, LMX-20, LMX-24: 4 sizes x 3 font scales x 2 themes.
  group('layout matrix', () {
    setUpAll(loadGeistFonts);

    testWidgets('an invalid package fits (LMX-12)', (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: [
            songPackagePickerProvider.overrideWithValue(_FakePicker()),
            songPackageImporterProvider.overrideWithValue(_FakeImporter()
              ..onOpen = () async =>
                  Result.failure(PackageFailure(code: 'package.corrupt'))),
          ],
          child: const PackageImportScreen(),
        ),
        settle: true,
        verify: (_) {
          for (final label in [
            'Não deu para importar',
            _corrupt,
            'Escolher outro pacote',
            'Voltar à Biblioteca',
          ]) {
            expectTextNotCut(tester, find.text(label));
          }
        },
      );
    });
  });
}
