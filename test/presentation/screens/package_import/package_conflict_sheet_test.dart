import 'dart:ui' show CheckedState;

import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/presentation/screens/package_import/package_conflict_sheet.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

// Failure modes (PKG-20..24, PKG-38): a tile comes pre-chosen, so a tap on
// confirm replaces the person's song; confirm is live with no choice; the
// confirm text does not say what will happen, or "Substituir" looks like a
// safe action; the loss warning is missing on replace, or shows for the
// other choices; the comparison or the integrity badge is missing; the
// tiles do not read as radios; a target is under 44 dp; a large font
// overflows at 360 dp; the dark theme breaks it.

const _hash =
    '0000000000000000000000000000000000000000000000000000000000000000';

const _yours = Song(
  id: 's1',
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  version: '1',
  tracks: [
    SongTrack(id: 't1', filePath: '/l/a.mp3', naipe: Naipe.soprano),
    SongTrack(id: 't2', filePath: '/l/b.mp3', naipe: Naipe.tenor),
  ],
  lyrics: [LyricLine(text: 'Ave, ave verum', onsetMs: 0)],
);

ManifestTrack _track(String id) => ManifestTrack(
      trackId: id,
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256: _hash,
      sizeBytes: 10,
      extension: 'mp3',
    );

final _incoming = RoomSongManifest(
  songId: 's1',
  songRevision: 0,
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  version: '2',
  tracks: [_track('a'), _track('b'), _track('c')],
  lyrics: const [
    LyricLine(text: 'Ave, ave verum', onsetMs: 0),
    LyricLine(text: 'Corpus natum', onsetMs: 900),
  ],
);

class _Calls {
  final chosen = <PackageChoice>[];
  int confirms = 0;
  int cancels = 0;
}

Future<_Calls> _pump(
  WidgetTester tester, {
  PackageChoice? choice,
  Song yours = _yours,
  ThemeData? theme,
  double textScale = 1,
  Size size = const Size(400, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: PackageConflictSheet(
            fileName: 'Ave Verum.cantae',
            yours: yours,
            incoming: _incoming,
            choice: choice,
            onChoose: calls.chosen.add,
            onConfirm: () => calls.confirms++,
            onCancel: () => calls.cancels++,
          ),
        ),
      ),
    ),
  ));
  return calls;
}

void main() {
  // L10N-10: the singular comes from the ARB plural, not a hand-made "1 …s".
  testWidgets('one track reads "1 faixa"', (tester) async {
    await _pump(
      tester,
      yours: const Song(
        id: 's1',
        name: 'Ave Verum',
        author: 'W. A. Mozart',
        version: '1',
        tracks: [
          SongTrack(id: 't1', filePath: '/l/a.mp3', naipe: Naipe.soprano),
        ],
      ),
    );
    expect(find.text('1 faixa', findRichText: true), findsOneWidget);
    expect(find.text('0 linhas', findRichText: true), findsOneWidget);
  });

  testWidgets(
      'shows the file, the badge, the title and the comparison '
      '(PKG-20)', (tester) async {
    await _pump(tester);

    final file = tester.widget<Text>(find.text('Ave Verum.cantae'));
    expect(file.style!.fontFamily, CantaeTypography.mono.fontFamily);
    expect(find.text('✓ Pacote íntegro'), findsOneWidget);
    expect(find.text('Você já tem esta música'), findsOneWidget);
    expect(find.text('Sua versão'), findsOneWidget);
    expect(find.text('Do pacote'), findsOneWidget);
    for (final line in [
      'Versão 1',
      '2 faixas',
      '1 linha',
      'Versão 2',
      '3 faixas',
      '2 linhas',
    ]) {
      expect(find.text(line, findRichText: true), findsOneWidget, reason: line);
    }
  });

  testWidgets(
      'offers the three choices, none chosen, confirm disabled '
      '(PKG-21, PKG-22)', (tester) async {
    final calls = await _pump(tester);

    for (final label in [
      'Manter as duas',
      'Ignorar o pacote',
      'Substituir a minha',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    final confirm = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
    expect(confirm.label, 'Escolha uma opção');
    expect(confirm.onPressed, isNull);
    expect(find.byType(DestructiveButton), findsNothing);
    expect(
      find.text('Suas faixas, alinhamento e letra desta música serão '
          'trocados pelos do pacote.'),
      findsNothing,
    );

    await tester.tap(find.text('Escolha uma opção'));
    expect(calls.confirms, 0);
  });

  testWidgets('tapping a tile reports that choice', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.text('Substituir a minha'));
    await tester.tap(find.text('Manter as duas'));

    expect(calls.chosen, [PackageChoice.replace, PackageChoice.keepBoth]);
  });

  testWidgets(
      '"Manter as duas" confirms with "Importar como cópia" '
      '(PKG-23)', (tester) async {
    final calls = await _pump(tester, choice: PackageChoice.keepBoth);

    expect(find.byType(DestructiveButton), findsNothing);
    await tester.tap(find.text('Importar como cópia'));
    expect(calls.confirms, 1);
    expect(
      find.text('Suas faixas, alinhamento e letra desta música serão '
          'trocados pelos do pacote.'),
      findsNothing,
    );
  });

  testWidgets('"Ignorar o pacote" confirms with "Ignorar pacote" (PKG-23)',
      (tester) async {
    final calls = await _pump(tester, choice: PackageChoice.ignore);

    expect(find.byType(DestructiveButton), findsNothing);
    await tester.tap(find.text('Ignorar pacote'));
    expect(calls.confirms, 1);
  });

  testWidgets(
      '"Substituir a minha" confirms with a destructive "Substituir '
      'minha música" and warns (PKG-23, PKG-24)', (tester) async {
    final calls = await _pump(tester, choice: PackageChoice.replace);

    expect(find.byType(PrimaryButton), findsNothing);
    final button =
        tester.widget<DestructiveButton>(find.byType(DestructiveButton));
    expect(button.label, 'Substituir minha música');
    expect(button.variant, DestructiveButtonVariant.solid);
    // "Substituir a minha" is the red tile; the other two are not.
    bool red(String label) => tester
        .widget<ChoiceTile>(find.widgetWithText(ChoiceTile, label))
        .destructive;
    expect(red('Substituir a minha'), isTrue);
    expect(red('Manter as duas'), isFalse);
    expect(red('Ignorar o pacote'), isFalse);
    expect(
      find.text('Suas faixas, alinhamento e letra desta música serão '
          'trocados pelos do pacote.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Substituir minha música'));
    expect(calls.confirms, 1);
  });

  testWidgets('"Cancelar" reports the cancel (PKG-28)', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.text('Cancelar'));

    expect(calls.cancels, 1);
    expect(calls.confirms, 0);
  });

  testWidgets('the tiles read as radios, none checked at start (PKG-38)',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    for (final label in [
      'Manter as duas',
      'Ignorar o pacote',
      'Substituir a minha',
    ]) {
      final data = tester.getSemantics(find.bySemanticsLabel(label));
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue,
          reason: label);
      expect(data.flagsCollection.isChecked, CheckedState.isFalse,
          reason: label);
    }
    handle.dispose();
  });

  testWidgets('the chosen tile reads as checked', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, choice: PackageChoice.ignore);

    final data = tester.getSemantics(find.bySemanticsLabel('Ignorar o pacote'));
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    handle.dispose();
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        'fits 360 dp at 130 % in the $name theme with targets of '
        '44 dp or more (PKG-38)', (tester) async {
      await _pump(
        tester,
        choice: PackageChoice.replace,
        theme: theme,
        textScale: 1.3,
        size: const Size(360, 2000),
      );

      expect(tester.takeException(), isNull);
      for (final finder in [
        find.text('Manter as duas'),
        find.text('Ignorar o pacote'),
        find.text('Substituir a minha'),
      ]) {
        final tile = find.ancestor(
          of: finder,
          matching: find.byWidgetPredicate((w) => w is GestureDetector),
        );
        expect(tester.getSize(tile.first).height,
            greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      }
      expect(tester.getSize(find.byType(DestructiveButton)).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(tester.getSize(find.byType(SecondaryButton)).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    });
  }

  testWidgets('scrolls instead of overflowing on a short screen',
      (tester) async {
    await _pump(
      tester,
      choice: PackageChoice.replace,
      textScale: 1.3,
      size: const Size(360, 640),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsOneWidget);
  });

  // LMX-13, LMX-20: 4 sizes x 3 font scales x 2 themes, "Substituir a
  // minha" chosen so the loss warning shows.
  group('layout matrix', () {
    setUpAll(loadGeistFonts);

    testWidgets('the sheet with "Substituir a minha" chosen fits (LMX-13)',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: PackageConflictSheet(
              fileName: 'Ave Verum.cantae',
              yours: _yours,
              incoming: _incoming,
              choice: PackageChoice.replace,
              onChoose: (_) {},
              onConfirm: () {},
              onCancel: () {},
            ),
          ),
        ),
        verify: (_) {
          for (final label in [
            'Você já tem esta música',
            'Manter as duas',
            'Ignorar o pacote',
            'Substituir a minha',
            'Suas faixas, alinhamento e letra desta música serão '
                'trocados pelos do pacote.',
            'Substituir minha música',
            'Cancelar',
          ]) {
            expectTextNotCut(tester, find.text(label));
          }
        },
      );
    });
  });
}
