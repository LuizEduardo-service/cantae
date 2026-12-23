import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';
import '../../../fixtures/room_fakes.dart';

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository(List<Song> songs) : _results = [Result.success(songs)];

  _FakeSongRepository.sequence(this._results);

  final List<Result<List<Song>, StorageFailure>> _results;
  int _callCount = 0;

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async {
    final result = _results[_callCount.clamp(0, _results.length - 1)];
    _callCount++;
    return result;
  }

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) =>
      throw UnimplementedError();

  @override
  Future<Result<Song, Failure>> getById(String id) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

class _PendingSongRepository implements SongRepository {
  final Completer<Result<List<Song>, StorageFailure>> completer = Completer();

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() => completer.future;

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) =>
      throw UnimplementedError();

  @override
  Future<Result<Song, Failure>> getById(String id) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

Song _song({
  required String id,
  required String name,
  required String author,
  SongOrigin origin = SongOrigin.created,
}) {
  return Song(id: id, name: name, author: author, origin: origin);
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        name: 'library',
        builder: (context, state) => const LibraryScreen(),
      ),
      GoRoute(
        path: '/songs/:id',
        name: 'song-detail',
        builder: (context, state) =>
            Text('route:song-detail:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/room/create',
        name: 'room-create',
        builder: (context, state) => const Text('route:room-create'),
      ),
      GoRoute(
        path: '/room/join',
        name: 'room-join',
        builder: (context, state) => const Text('route:room-join'),
      ),
      GoRoute(
        path: '/rehearse',
        name: 'rehearse',
        builder: (context, state) => const Text('route:rehearse'),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const Text('route:profile'),
      ),
      GoRoute(
        path: '/song-editor',
        name: 'song-create',
        builder: (context, state) => const Text('route:song-create'),
      ),
      GoRoute(
        path: '/import',
        name: 'package-import',
        builder: (context, state) => const Text('route:package-import'),
      ),
    ],
  );
}

/// [profiles] defaults to a device with no saved name, as before the
/// profile feature: the avatar then shows the person glyph.
Widget _wrap(
  SongRepository repository, {
  ThemeData? theme,
  String? roomNotice,
  InMemoryLocalProfiles? profiles,
}) {
  return ProviderScope(
    overrides: [
      songRepositoryProvider.overrideWithValue(repository),
      localProfileRepositoryProvider
          .overrideWithValue(profiles ?? InMemoryLocalProfiles('ana')),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      if (roomNotice != null)
        roomExitNoticeProvider.overrideWith((ref) => roomNotice),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: _buildRouter(),
    ),
  );
}

/// Songs with the four naipe tracks, so each row carries its badges.
List<Song> _choir(int n) => [
      for (var i = 0; i < n; i++)
        Song(
          id: 'c$i',
          name: 'Jesus, alegria dos homens $i',
          author: 'J. S. Bach',
          tracks: [
            for (final naipe in [
              Naipe.soprano,
              Naipe.contralto,
              Naipe.tenor,
              Naipe.bass,
            ])
              SongTrack(
                  id: 't$i${naipe.name}', filePath: '/x.wav', naipe: naipe),
          ],
        ),
    ];

void main() {
  setUpAll(loadGeistFonts);

  group('LibraryScreen', () {
    testWidgets(
        'at 320 dp and 200 % font "Biblioteca" is one line and the top '
        'actions are whole (LAY-07, LAY-08)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final title = find.text('Biblioteca');
      final paragraph = tester.renderObject<RenderParagraph>(title);
      final oneLine = TextPainter(
        text: paragraph.text,
        textScaler: paragraph.textScaler,
        textDirection: TextDirection.ltr,
      )..layout();
      expect(tester.getSize(title).height, oneLine.height);
      oneLine.dispose();

      for (final finder in [
        find.text('Nova música'),
        find.text('Importar'),
      ]) {
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$finder');
        expect(rect.right, lessThanOrEqualTo(320), reason: '$finder');
      }
    });

    // ABA-04: search, filters, count, sort and list are one scroll area.
    testWidgets('the search field scrolls away with the list (ABA-04)',
        (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository(_choir(12))));
      await tester.pumpAndSettle();

      final searchTop = tester.getTopLeft(find.byType(TextField)).dy;
      final filterTop = tester.getTopLeft(find.text('Todas')).dy;
      final rowTop = tester.getTopLeft(find.text(_choir(1).first.name)).dy;
      await tester.drag(find.text(_choir(1).first.name), const Offset(0, -150));
      await tester.pumpAndSettle();

      final moved = searchTop - tester.getTopLeft(find.byType(TextField)).dy;
      expect(moved, greaterThan(100));
      expect(filterTop - tester.getTopLeft(find.text('Todas')).dy, moved);
      expect(rowTop - tester.getTopLeft(find.text(_choir(1).first.name)).dy,
          moved);
    });

    // ABA-05: at 320 dp and 200 %, nothing overflows and the first row is
    // reached by scrolling.
    testWidgets('320 dp at 200 %: no overflow, first row reached (ABA-05)',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_wrap(_FakeSongRepository(_choir(3))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectTextNotCut(tester, find.text('Nome (A-Z)'));
      expectTextNotCut(tester, find.text('Recebidas'));

      final first = find.text(_choir(1).first.name);
      await tester.scrollUntilVisible(first, 100,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final rect = tester.getRect(first);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));
    });

    // ABA-05 (decision: the sort keeps its own line below the count when
    // the two do not fit side by side; beside it when they do).
    for (final (size, scale, below) in [
      (const Size(320, 640), 2.0, true),
      (const Size(390, 844), 1.0, false),
    ]) {
      testWidgets(
          '${size.width.toInt()} dp at ${(scale * 100).toInt()} %: the sort '
          'is ${below ? 'below' : 'beside'} the count (ABA-05)',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(_wrap(_FakeSongRepository(_choir(3))));
        await tester.pumpAndSettle();

        final count = tester.getRect(find.text('3 músicas'));
        final sort = tester.getRect(find.text('Nome (A-Z)'));
        if (below) {
          expect(sort.top, greaterThanOrEqualTo(count.bottom));
        } else {
          expect(sort.top, lessThan(count.bottom));
          expect(sort.bottom, greaterThan(count.top));
          expect(sort.left, greaterThan(count.right));
        }
      });
    }

    // ABA-13: the filtered-empty state lives in the same scroll area.
    testWidgets(
        'filtered-empty: "Nada encontrado" and "Limpar busca" scroll with '
        'the search field (ABA-13)', (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ])));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();

      Scrollable scrollOf(Finder f) => tester.widget<Scrollable>(
          find.ancestor(of: f, matching: find.byType(Scrollable)).first);
      expect(scrollOf(find.text('Limpar busca')),
          same(scrollOf(find.byType(TextField))));
      expect(scrollOf(find.text('Nada encontrado para "zzzz"')),
          same(scrollOf(find.byType(TextField))));
    });

    testWidgets('loading: renders a 5-row skeleton with SearchField disabled', (
      tester,
    ) async {
      final repo = _PendingSongRepository();
      await tester.pumpWidget(_wrap(repo));

      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

      // Resolve so the pending future doesn't leak past the test.
      repo.completer.complete(const Result.success(<Song>[]));
      await tester.pumpAndSettle();
    });

    testWidgets('populated: renders search, filter, sort, count and rows', (
      tester,
    ) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
        _song(id: '2', name: 'Panis Angelicus', author: 'José Pereira'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Ave Maria'), findsOneWidget);
      expect(find.text('Panis Angelicus'), findsOneWidget);
      expect(find.text('2 músicas'), findsOneWidget);
      expect(find.text('Todas'), findsOneWidget);
      expect(find.text('Criadas'), findsOneWidget);
      expect(find.text('Recebidas'), findsOneWidget);
      expect(find.text('Nome (A-Z)'), findsOneWidget);
      expect(find.text('Último ensaio'), findsOneWidget);
    });

    testWidgets('populated: typing a matching search narrows the list', (
      tester,
    ) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
        _song(id: '2', name: 'Panis Angelicus', author: 'José Pereira'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ave');
      await tester.pumpAndSettle();

      expect(find.text('Ave Maria'), findsOneWidget);
      expect(find.text('Panis Angelicus'), findsNothing);
      expect(find.text('1 música'), findsOneWidget);
    });

    // ABA-03: the count is a localized plural, its number in Geist Mono.
    testWidgets('the count reads "3 músicas", number in Geist Mono (ABA-03)',
        (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
        _song(id: '2', name: 'Cantate Domino', author: 'x'),
        _song(id: '3', name: 'Panis Angelicus', author: 'x'),
      ])));
      await tester.pumpAndSettle();

      final count = find.text('3 músicas');
      expect(count, findsOneWidget);
      final span = tester.widget<Text>(count).textSpan!;
      final spans = <TextSpan>[];
      span.visitChildren((child) {
        spans.add(child as TextSpan);
        return true;
      });
      final number = spans.firstWhere((s) => s.text == '3');
      expect(number.style!.fontFamily, 'Geist Mono');
      final words = spans.firstWhere((s) => s.text == ' músicas');
      expect(words.style!.fontFamily, isNot('Geist Mono'));
    });

    // ABA-03, ABA-13: the count and "Nada encontrado" change as the person
    // types, so screen readers hear them (live regions).
    testWidgets('the count and "Nada encontrado" are live regions',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ])));
      await tester.pumpAndSettle();

      bool live(Finder f) => tester
          .getSemantics(f)
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion;
      expect(live(find.text('1 música')), isTrue);

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(live(find.text('0 músicas')), isTrue);
      expect(live(find.text('Nada encontrado para "zzzz"')), isTrue);
      semantics.dispose();
    });

    testWidgets('a search that finds nothing counts "0 músicas" (ABA-03)',
        (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ])));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();

      expect(find.text('0 músicas'), findsOneWidget);
    });

    testWidgets('empty: renders EmptyState instead of search/filter/list UI', (
      tester,
    ) async {
      final repo = _FakeSongRepository(const []);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Nenhuma música ainda'), findsOneWidget);
      expect(find.text('Cadastrar primeira música'), findsOneWidget);
      expect(find.text('Abrir pacote .cantae'), findsOneWidget);
      expect(find.text('Tem ensaio rolando por perto?'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('empty: "Cadastrar primeira música" opens Nova música (UPL-01)',
        (tester) async {
      final repo = _FakeSongRepository(const []);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cadastrar primeira música'));
      await tester.pumpAndSettle();

      expect(find.text('route:song-create'), findsOneWidget);
    });

    testWidgets(
      'filtered-empty: a non-matching search shows "Nada encontrado para" and Limpar busca',
      (tester) async {
        final repo = _FakeSongRepository([
          _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
        ]);
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'zzzznotfound');
        await tester.pumpAndSettle();

        expect(
            find.text('Nada encontrado para "zzzznotfound"'), findsOneWidget);
        expect(find.text('Limpar busca'), findsOneWidget);

        await tester.tap(find.text('Limpar busca'));
        await tester.pumpAndSettle();

        expect(find.text('Ave Maria'), findsOneWidget);
      },
    );

    testWidgets(
      'filtered-empty: Limpar busca also empties the search field (issue #11)',
      (tester) async {
        // Bug #11: the provider was cleared but the typed text stayed.
        final repo = _FakeSongRepository([
          _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
        ]);
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'zzzznotfound');
        await tester.pumpAndSettle();

        final clear = find.ancestor(
          of: find.text('Limpar busca'),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(clear);
        expect(size.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
        expect(size.width, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));

        await tester.tap(clear);
        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller?.text ?? '', isEmpty);
        expect(find.text('zzzznotfound'), findsNothing);
        expect(find.text('Ave Maria'), findsOneWidget);
      },
    );

    testWidgets(
      'filtered-empty: switching to Recebidas with no received songs shows the empty-filter state',
      (tester) async {
        final repo = _FakeSongRepository([
          _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
        ]);
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Recebidas'));
        await tester.pumpAndSettle();

        expect(find.text('Ave Maria'), findsNothing);
        expect(find.text('Limpar busca'), findsOneWidget);
      },
    );

    testWidgets(
      'error: renders the error banner with Tentar de novo, which retries',
      (tester) async {
        final repo = _FakeSongRepository.sequence([
          Result.failure(StorageFailure(code: 'db_unreachable')),
          Result.success([_song(id: '1', name: 'Ave Maria', author: 'x')]),
        ]);
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível carregar sua biblioteca'),
          findsOneWidget,
        );
        expect(find.text('Tentar de novo'), findsOneWidget);

        await tester.tap(find.text('Tentar de novo'));
        await tester.pumpAndSettle();

        expect(find.text('Ave Maria'), findsOneWidget);
      },
    );

    testWidgets(
        'renders the populated state under the dark theme without throwing', (
      tester,
    ) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'Marina Silva'),
      ]);
      await tester.pumpWidget(_wrap(repo, theme: AppTheme.dark));
      await tester.pumpAndSettle();

      expect(find.text('Ave Maria'), findsOneWidget);
    });

    testWidgets('tapping a SongRow navigates to song-detail with that id', (
      tester,
    ) async {
      final repo = _FakeSongRepository([
        _song(id: 'song-42', name: 'Ave Maria', author: 'Marina Silva'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ave Maria'));
      await tester.pumpAndSettle();

      expect(find.text('route:song-detail:song-42'), findsOneWidget);
    });

    // ABA-01: with songs, "Nova música" and "Importar" on the top line.
    testWidgets(
        'with songs: "Nova música" and "Importar" above the title; '
        '"Nova música" opens Nova música (ABA-01)', (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ])));
      await tester.pumpAndSettle();

      final title = tester.getTopLeft(find.text('Biblioteca')).dy;
      expect(tester.getBottomLeft(find.text('Nova música')).dy,
          lessThanOrEqualTo(title));
      expect(tester.getBottomLeft(find.text('Importar')).dy,
          lessThanOrEqualTo(title));

      await tester.tap(find.text('Nova música'));
      await tester.pumpAndSettle();

      expect(find.text('route:song-create'), findsOneWidget);
    });

    // ABA-02: empty library, only "Importar" on top; the empty state keeps
    // its two actions.
    testWidgets(
        'empty: only "Importar" on top; "Cadastrar primeira música" and '
        '"Abrir pacote .cantae" stay (ABA-02)', (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository(const [])));
      await tester.pumpAndSettle();

      expect(find.text('Nova música'), findsNothing);
      expect(find.text('Importar'), findsOneWidget);
      expect(find.text('Cadastrar primeira música'), findsOneWidget);
      expect(find.text('Abrir pacote .cantae'), findsOneWidget);
    });

    testWidgets('tapping Importar navigates to package-import', (tester) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Importar'));
      await tester.pumpAndSettle();

      expect(find.text('route:package-import'), findsOneWidget);
    });

    testWidgets(
        'no avatar and no Entrar em sala / Criar sala; Importar stays at the '
        'top (NAV-14)', (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ])));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileAvatar), findsNothing);
      expect(find.text('Entrar em sala'), findsNothing);
      expect(find.text('Criar sala'), findsNothing);
      expect(tester.getTopLeft(find.text('Importar')).dy,
          lessThan(tester.getTopLeft(find.text('Ave Maria')).dy));
    });

    testWidgets(
        'the empty card\'s Entrar em sala opens the Ensaiar tab '
        '(NAV-15)', (tester) async {
      await tester.pumpWidget(_wrap(_FakeSongRepository([])));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Entrar em sala'));
      await tester.tap(find.text('Entrar em sala'));
      await tester.pumpAndSettle();

      expect(find.text('route:rehearse'), findsOneWidget);
    });

    // Failure modes (REH-50, REH-55): the message of a room that closed on
    // its own is lost with the closing screen; it shows on every later
    // visit; it shows with no room message.
    testWidgets(
        'a room that closed on its own: the Biblioteca shows its message '
        'once (REH-55)', (tester) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ]);
      await tester.pumpWidget(
        _wrap(repo, roomNotice: 'O Mestre encerrou a sala.'),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('O Mestre encerrou a sala.'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LibraryScreen)),
      );
      expect(container.read(roomExitNoticeProvider), isNull);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('O Mestre encerrou a sala.'), findsNothing);
    });

    testWidgets('no room message: no toast', (tester) async {
      final repo = _FakeSongRepository([
        _song(id: '1', name: 'Ave Maria', author: 'x'),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pump();
      await tester.pump();

      expect(find.text('O Mestre encerrou a sala.'), findsNothing);
      expect(find.text('Não deu para voltar à sala.'), findsNothing);
    });
  });
}
