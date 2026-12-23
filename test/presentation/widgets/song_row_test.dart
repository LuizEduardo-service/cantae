import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/song_row.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

/// `SongRow`'s subtitle is a `RichText` (title + status span), so
/// `find.text`/`find.textContaining` (which only match plain `Text` widgets)
/// can't see it. Reads every `RichText`'s flattened plain text instead.
bool _anyRichTextContains(WidgetTester tester, String substring) {
  final richTexts = tester.widgetList<RichText>(find.byType(RichText));
  return richTexts.any(
    (rt) => rt.text.toPlainText().contains(substring),
  );
}

SongTrack _track(Naipe naipe) => SongTrack(
    id: 't-${naipe.name}', filePath: '/tmp/${naipe.name}.wav', naipe: naipe);

final _completeSong = Song(
  id: 's1',
  name: 'Ave Maria',
  author: 'Marina Silva',
  tracks: [
    _track(Naipe.soprano),
    _track(Naipe.contralto),
    _track(Naipe.tenor),
    _track(Naipe.bass),
  ],
);

final _missingOneSong = Song(
  id: 's2',
  name: 'O Sacrum Convivium',
  author: 'José Pereira',
  tracks: [
    _track(Naipe.bass),
    _track(Naipe.mezzoSoprano),
    _track(Naipe.soprano)
  ],
);

// NAI-06: no naipe track (empty, or only playback) is "Incompleta".
const _noNaipeSong = Song(
  id: 's3',
  name: 'Panis Angelicus',
  author: 'Carla Souza',
);

void main() {
  group('SongRow', () {
    testWidgets('a complete song shows no status text', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _completeSong, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Ave Maria'), findsOneWidget);
      expect(_anyRichTextContains(tester, 'Falta'), isFalse);
    });

    testWidgets('a song with some naipes shows no status text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _missingOneSong, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      expect(_anyRichTextContains(tester, 'Incompleta'), isFalse);
      expect(_anyRichTextContains(tester, 'Falta'), isFalse);
    });

    testWidgets('a song with no naipe track shows "Incompleta"', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _noNaipeSong, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      expect(_anyRichTextContains(tester, 'Incompleta'), isTrue);
      expect(find.byType(VoicePartBadge), findsNothing);
    });

    testWidgets('highlighted renders the surface background treatment', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _completeSong, highlighted: true, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      final container = tester.widget<Container>(
        find
            .ancestor(
                of: find.text('Ave Maria'), matching: find.byType(Container))
            .first,
      );
      expect(container.color, const Color(0xFFFFFFFF));
    });

    testWidgets('not highlighted has no surface background', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _completeSong, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      final container = tester.widget<Container>(
        find
            .ancestor(
                of: find.text('Ave Maria'), matching: find.byType(Container))
            .first,
      );
      expect(container.color, isNull);
    });

    testWidgets('tapping the row fires onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _completeSong, onTap: () => tapped = true),
          theme: AppTheme.light,
        ),
      );

      await tester.tap(find.byType(SongRow));
      expect(tapped, isTrue);
    });

    testWidgets('badges show only the naipes with a track, in order', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _missingOneSong, onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      expect(find.byType(VoicePartBadge), findsNWidgets(3));
      expect(find.text('C'), findsNothing);
      expect(find.text('T'), findsNothing);
      final xs = [
        for (final l in ['S', 'Mz', 'B']) tester.getTopLeft(find.text(l)).dx,
      ];
      expect(xs, orderedEquals([...xs]..sort()));
    });

    // Regression: six badges sat beside the title in a fixed Row; at 320 dp
    // and 200 % the title got 0 dp and the row overflowed.
    testWidgets('six naipes fit every size and font scale', (tester) async {
      final song = Song(
        id: 's6',
        name: 'Jesus, alegria dos homens',
        author: 'Marina Silva',
        tracks: [for (final n in standardNaipes) _track(n)],
      );
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(body: SongRow(song: song, onTap: () {})),
        verify: (_) {
          expectTextNotCut(tester, find.text('Jesus, alegria dos homens'));
          expect(find.byType(VoicePartBadge), findsNWidgets(6));
        },
      );
    });

    // Regression: the subtitle was a bare RichText, which ignores the
    // system font scale, so "Incompleta" stayed small at 200 %.
    testWidgets('the subtitle follows the system font scale', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: SongRow(song: _noNaipeSong, onTap: () {}),
            ),
          ),
        ),
      );

      final subtitle =
          tester.widgetList<RichText>(find.byType(RichText)).firstWhere(
                (rt) => rt.text.toPlainText().contains('Incompleta'),
              );
      expect(subtitle.textScaler, const TextScaler.linear(2));
    });

    // DIV-11: divisions in the naipe's place, 1 before 2.
    testWidgets('division badges come in place of the naipe, 1 before 2',
        (tester) async {
      const song = Song(
        id: 'd',
        name: 'Ave Maria',
        author: 'Arcadelt',
        tracks: [
          SongTrack(id: 't', filePath: '/t', naipe: Naipe.tenor),
          SongTrack(
              id: 's2', filePath: '/s2', naipe: Naipe.soprano, division: 2),
          SongTrack(
              id: 's1', filePath: '/s1', naipe: Naipe.soprano, division: 1),
        ],
      );
      await tester.pumpWidget(
          _wrap(SongRow(song: song, onTap: () {}), theme: AppTheme.light));

      final xs = [
        for (final l in ['S1', 'S2', 'T']) tester.getTopLeft(find.text(l)).dx,
      ];
      expect(xs[0], lessThan(xs[1]));
      expect(xs[1], lessThan(xs[2]));
    });

    // DIV-25: twelve division badges fit like six.
    testWidgets('six naipes all divided fit every size and font scale',
        (tester) async {
      final song = Song(
        id: 'd12',
        name: 'Jesus, alegria dos homens',
        author: 'Marina Silva',
        tracks: [
          for (final n in standardNaipes)
            for (final d in [1, 2])
              SongTrack(
                  id: '${n.name}$d', filePath: '/$d', naipe: n, division: d),
        ],
      );
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(body: SongRow(song: song, onTap: () {})),
        verify: (_) {
          expectTextNotCut(tester, find.text('Jesus, alegria dos homens'));
          expect(find.byType(VoicePartBadge), findsNWidgets(12));
          expectTextNotCut(tester, find.text('Mz2'));
        },
      );
    });

    // ABA-14: a long title at 200 % wraps to 2 lines at most, badges below.
    testWidgets(
        'a long title at 320 dp and 200 % takes 2 lines at most, '
        'badges below it (ABA-14)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      const name = 'Jesus, alegria dos homens, coral da cantata Herz und '
          'Mund und Tat und Leben';
      final song = Song(
        id: 'long',
        name: name,
        author: 'J. S. Bach',
        tracks: _completeSong.tracks,
      );
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(body: SongRow(song: song, onTap: () {})),
        ),
      ));

      final title = find.text(name);
      final paragraph = tester.renderObject<RenderParagraph>(title);
      final oneLine = TextPainter(
        text: paragraph.text,
        textScaler: paragraph.textScaler,
        textDirection: TextDirection.ltr,
      )..layout();
      expect(
          paragraph.size.height, lessThanOrEqualTo(2 * oneLine.height + 0.5));
      expect(paragraph.size.height, greaterThan(oneLine.height));
      oneLine.dispose();
      for (final badge in tester.widgetList(find.byType(VoicePartBadge))) {
        expect(tester.getTopLeft(find.byWidget(badge)).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(title).dy));
      }
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SongRow(song: _missingOneSong, onTap: () {}),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('O Sacrum Convivium'), findsOneWidget);
    });
  });
}
