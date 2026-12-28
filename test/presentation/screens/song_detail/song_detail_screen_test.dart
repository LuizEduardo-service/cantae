import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:cantae/data/library/library_file_releaser.dart';
import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/repositories/rehearsal_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/rehearsal_providers.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:cantae/presentation/screens/song_detail/song_detail_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../fixtures/room_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository({
    required Future<Result<Song, Failure>> Function(String id) getById,
    Future<Result<Unit, Failure>> Function(String id)? delete,
  })  : _getById = getById,
        _delete = delete ?? ((_) async => const Result.success(Unit()));

  final Future<Result<Song, Failure>> Function(String id) _getById;
  final Future<Result<Unit, Failure>> Function(String id) _delete;

  @override
  Future<Result<Song, Failure>> getById(String id) => _getById(id);

  @override
  Future<Result<Unit, Failure>> delete(String id) => _delete(id);

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async =>
      const Result.success(<Song>[]);

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

class _FakeRehearsals implements RehearsalRepository {
  _FakeRehearsals(this.count);

  final int count;

  @override
  Future<Result<List<RehearsalLog>, StorageFailure>> getAll() =>
      throw UnimplementedError();

  @override
  Future<Result<List<RehearsalLog>, StorageFailure>> getBySong(
    String songId,
  ) async =>
      Result.success([
        for (var i = 0; i < count; i++)
          RehearsalLog(
            id: 'log-$i',
            songId: songId,
            startedAt: DateTime(2026, 11, 25, 19, i),
            endedAt: DateTime(2026, 11, 25, 19, i + 1),
            durationMs: 60000,
            mode: RehearsalMode.solo,
            maxParticipants: 1,
            loopCount: 0,
          ),
      ]);

  @override
  Future<Result<Unit, StorageFailure>> add(RehearsalLog log) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteBySong(String songId) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/songs/s1',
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
            SongDetailScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/track-align/:id',
        name: 'track-align',
        builder: (context, state) =>
            Text('route:track-align:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/lyrics-editor/:id',
        name: 'lyrics-editor',
        builder: (context, state) =>
            Text('route:lyrics-editor:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/solo-player/:id',
        name: 'solo-player',
        builder: (context, state) =>
            Text('route:solo-player:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/song-history/:id',
        name: 'song-history',
        builder: (context, state) =>
            Text('route:song-history:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/song-editor/:id',
        name: 'track-upload',
        builder: (_, state) => Text(
          'route:track-upload:${state.pathParameters['id']}'
          '${state.uri.query.isEmpty ? '' : '?${state.uri.query}'}',
        ),
      ),
      GoRoute(
        path: '/room/create',
        name: 'room-create',
        builder: (_, state) => Text('route:room-create?${state.uri.query}'),
      ),
      // Approved change (studio T22): `studio` takes the song id.
      GoRoute(
        path: '/studio/:id',
        name: 'studio',
        builder: (_, state) =>
            Text('route:studio:${state.pathParameters['id']}'),
      ),
      for (final name in [
        'package-import',
      ])
        GoRoute(
          path: '/$name',
          name: name,
          builder: (context, state) => Text('route:$name'),
        ),
    ],
  );
}

/// Stands in for the pack builder: no disk, the file named by the rule.
class _FakeExporter implements SongPackageExporter {
  final exported = <String>[];
  Future<Result<String, PackageFailure>> Function(Song song) onExport =
      (song) async => Result.success(
          '/tmp/cantae-share/${SongPackage.fileName(song.name)}');

  @override
  Future<Result<String, PackageFailure>> export(Song song) {
    exported.add(song.id);
    return onExport(song);
  }
}

class _FakeSharer implements FileSharer {
  final shared = <String>[];
  ShareOutcome outcome = ShareOutcome.shared;

  @override
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  }) async {
    shared.add(path);
    return Result.success(outcome);
  }
}

/// A draft per song id, in memory (STU-51, STU-52).
class _FakeDrafts implements StudioDraftRepository {
  _FakeDrafts({this.has = false});

  bool has;
  final discarded = <String>[];

  @override
  Future<Result<bool, StorageFailure>> exists(String songId) async =>
      Result.success(has);

  @override
  Future<Result<Unit, StorageFailure>> discard(String songId) async {
    discarded.add(songId);
    has = false;
    return const Result.success(Unit());
  }

  @override
  Future<Result<StudioDraft?, StorageFailure>> load(String songId) async =>
      const Result.success(null);

  @override
  Future<Result<Unit, StorageFailure>> saveSource(StudioSource source) async =>
      const Result.success(Unit());

  @override
  Future<Result<Unit, StorageFailure>> saveSegments(
    String songId,
    List<StudioSegment> segments,
  ) async =>
      const Result.success(Unit());
}

late _FakeExporter _exporter;
late _FakeSharer _sharer;

/// Records the paths handed over for deletion instead of touching disk.
class _RecordingReleaser extends LibraryFileReleaser {
  _RecordingReleaser(SongRepository repository)
      : super(
          repository: repository,
          resolveRoot: () async => throw UnimplementedError(),
        );

  final released = <String>[];

  @override
  Future<int> release(Iterable<String> paths) async {
    released.addAll(paths);
    return 0;
  }
}

Widget _wrap(
  SongRepository repository, {
  ThemeData? theme,
  int rehearsals = 0,
  _RecordingReleaser? releaser,
  bool inRoom = false,
  StudioDraftRepository? drafts,
}) {
  return ProviderScope(
    overrides: _overrides(
      repository,
      rehearsals: rehearsals,
      releaser: releaser,
      inRoom: inRoom,
      drafts: drafts,
    ),
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: _buildRouter(),
    ),
  );
}

List<Override> _overrides(
  SongRepository repository, {
  int rehearsals = 0,
  _RecordingReleaser? releaser,
  bool inRoom = false,
  StudioDraftRepository? drafts,
}) =>
    [
      songRepositoryProvider.overrideWithValue(repository),
      studioDraftRepositoryProvider.overrideWithValue(drafts ?? _FakeDrafts()),
      activeRoomProvider
          .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: inRoom)),
      libraryFileReleaserProvider
          .overrideWithValue(releaser ?? _RecordingReleaser(repository)),
      rehearsalRepositoryProvider
          .overrideWithValue(_FakeRehearsals(rehearsals)),
      songPackageExporterProvider.overrideWithValue(_exporter),
      fileSharerProvider.overrideWithValue(_sharer),
    ];

Song _completeSong({SongOrigin origin = SongOrigin.created}) {
  return Song(
    id: 's1',
    name: 'Ave Maria',
    author: 'Schubert',
    origin: origin,
    tracks: const [
      SongTrack(id: 't1', filePath: 'a.wav', naipe: Naipe.soprano),
      SongTrack(id: 't2', filePath: 'b.wav', naipe: Naipe.contralto),
      SongTrack(id: 't3', filePath: 'c.wav', naipe: Naipe.tenor),
      SongTrack(id: 't4', filePath: 'd.wav', naipe: Naipe.bass),
    ],
  );
}

Song _incompleteSong({SongOrigin origin = SongOrigin.created}) {
  return Song(
    id: 's1',
    name: 'Ave Maria',
    author: 'Schubert',
    origin: origin,
    tracks: const [
      SongTrack(id: 't1', filePath: 'a.wav', naipe: Naipe.soprano),
    ],
  );
}

void main() {
  setUp(() {
    _exporter = _FakeExporter();
    _sharer = _FakeSharer();
  });

  group('SongDetailScreen', () {
    testWidgets('loading: shows a progress indicator, no naipes or footer', (
      tester,
    ) async {
      final completer = Completer<Result<Song, Failure>>();
      final repo = _FakeSongRepository(getById: (_) => completer.future);
      await tester.pumpWidget(_wrap(repo));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(PrimaryButton), findsNothing);
      completer.complete(Result.success(_completeSong()));
      await tester.pumpAndSettle();
    });

    testWidgets('não encontrada: shows EmptyState and no header/footer', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async =>
            Result.failure(NotFoundFailure(code: 'song_not_found')),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Música não encontrada'), findsOneWidget);
      expect(find.text('Ave Maria'), findsNothing);
    });

    testWidgets(
      'não encontrada: "Voltar à Biblioteca" navigates to the library route',
      (tester) async {
        final repo = _FakeSongRepository(
          getById: (_) async =>
              Result.failure(NotFoundFailure(code: 'song_not_found')),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Voltar à Biblioteca'));
        await tester.pumpAndSettle();

        expect(find.text('route:library'), findsOneWidget);
      },
    );

    testWidgets('erro: shows an InlineBanner with a retry action', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async =>
            Result.failure(StorageFailure(code: 'song_db_error')),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets(
      'completa: header shows author + "Criada por você", no "Incompleta" suffix',
      (tester) async {
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(_completeSong()),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        expect(find.text('Ave Maria'), findsOneWidget);
        expect(find.textContaining('Schubert'), findsOneWidget);
        expect(find.textContaining('Criada por você'), findsOneWidget);
        expect(find.textContaining('Incompleta'), findsNothing);
        // NAI-08: one way to add tracks, under the naipes.
        expect(find.text('Enviar faixa'), findsOneWidget);
      },
    );

    // NAI-08: only the naipes with a track, standard in order, no empty
    // "falta" rows.
    testWidgets('lists only the naipes with a track, in the standard order',
        (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => const Result.success(Song(
          id: 's1',
          name: 'Ave Maria',
          author: 'Schubert',
          tracks: [
            SongTrack(id: 'b', filePath: 'b.wav', naipe: Naipe.baritone),
            SongTrack(id: 's', filePath: 's.wav', naipe: Naipe.soprano),
          ],
        )),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Contralto'), findsNothing);
      expect(find.text('Baixo'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Soprano')).dy,
        lessThan(tester.getTopLeft(find.text('Barítono')).dy),
      );
      expect(
        find.byWidgetPredicate((w) =>
            w is VoicePartBadge && w.variant == VoicePartBadgeVariant.missing),
        findsNothing,
      );
    });

    testWidgets(
      'incompleta: only a playback track flags "Incompleta" (NAI-06)',
      (tester) async {
        final repo = _FakeSongRepository(
          getById: (_) async => const Result.success(Song(
            id: 's1',
            name: 'Ave Maria',
            author: 'Schubert',
            playbackTrack: SongTrack(
              id: 'pb',
              filePath: 'pb.wav',
              naipe: Naipe.custom,
              isPlayback: true,
            ),
          )),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        expect(find.textContaining('Incompleta'), findsOneWidget);
      },
    );

    testWidgets(
      'nenhum naipe cadastrado (tracks vazio): nenhuma linha de naipe, só "Enviar faixa" (NAI-08)',
      (tester) async {
        const song = Song(id: 's1', name: 'Ave Maria', author: 'Schubert');
        final repo = _FakeSongRepository(
          getById: (_) async => const Result.success(song),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Incompleta'), findsOneWidget);
        expect(find.text('Enviar faixa'), findsOneWidget);
        expect(find.byType(VoicePartBadge), findsNothing);
      },
    );

    testWidgets('"Enviar faixa" opens this song\'s tracks (UPL-17, NAI-08)',
        (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_incompleteSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Enviar faixa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar faixa'));
      await tester.pumpAndSettle();

      expect(find.text('route:track-upload:s1'), findsOneWidget);
    });

    testWidgets(
        'regression: "Enviar faixa" is one button of at least 48 dp, apart '
        'from the naipe names', (tester) async {
      final semantics = tester.ensureSemantics();
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_incompleteSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      final button = find.bySemanticsLabel('Enviar faixa');
      expect(button, findsOneWidget);
      expect(
        tester.getSemantics(button),
        matchesSemantics(
          label: 'Enviar faixa',
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(size.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      final name = tester.getSemantics(find.text('Soprano'));
      expect(name.label, isNot(contains('Enviar faixa')));
      expect(name.getSemanticsData().flagsCollection.isButton, isFalse);
      semantics.dispose();
    });

    // DIV-11: divisions in the naipe's place, 1 before 2.
    testWidgets('Soprano 1 and 2 are listed before Tenor, with S1 and S2',
        (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => const Result.success(Song(
          id: 's1',
          name: 'Ave Maria',
          author: 'Arcadelt',
          tracks: [
            SongTrack(id: 't', filePath: 't.wav', naipe: Naipe.tenor),
            SongTrack(
                id: 's2', filePath: 'b.wav', naipe: Naipe.soprano, division: 2),
            SongTrack(
                id: 's1', filePath: 'a.wav', naipe: Naipe.soprano, division: 1),
          ],
        )),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('S1'), findsOneWidget);
      expect(find.text('S2'), findsOneWidget);
      final ys = [
        for (final t in ['Soprano 1', 'Soprano 2', 'Tenor'])
          tester.getTopLeft(find.text(t)).dy,
      ];
      expect(ys[0], lessThan(ys[1]));
      expect(ys[1], lessThan(ys[2]));
    });

    testWidgets(
        'a custom naipe track is listed with its name and initial '
        '(UPL-16)', (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => const Result.success(Song(
          id: 's1',
          name: 'Ave Maria',
          author: 'Schubert',
          tracks: [
            SongTrack(id: 't1', filePath: 'a.wav', naipe: Naipe.soprano),
            SongTrack(
              id: 't2',
              filePath: 'b.wav',
              naipe: Naipe.custom,
              customNaipe: CustomNaipe(id: 'n1', name: 'Solista'),
            ),
          ],
        )),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('Solista'), findsOneWidget);
      expect(find.text('S'), findsNWidgets(2));
      // NAI-08: standard naipes, then extras, then "Enviar faixa".
      final ys = [
        for (final t in ['Soprano', 'Solista', 'Enviar faixa'])
          tester.getTopLeft(find.text(t)).dy,
      ];
      expect(ys[0], lessThan(ys[1]));
      expect(ys[1], lessThan(ys[2]));
    });

    testWidgets('Preparar rows navigate to their own placeholder routes', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Cortar áudio no Studio'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.textContaining('Cortar áudio no Studio'));
      await tester.pumpAndSettle();
      expect(find.text('route:studio:s1'), findsOneWidget);
    });

    testWidgets('"Alinhar entradas" navigates to the track-align route', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Alinhar entradas'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.textContaining('Alinhar entradas'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Alinhar entradas'));
      await tester.pumpAndSettle();
      expect(find.text('route:track-align:s1'), findsOneWidget);
    });

    testWidgets('"Sincronizar letra" navigates to the lyrics-editor route', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Sincronizar letra'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.textContaining('Sincronizar letra'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Sincronizar letra'));
      await tester.pumpAndSettle();
      expect(find.text('route:lyrics-editor:s1'), findsOneWidget);
    });

    // l10n L10N-08/09: no lines keeps the old label; then "1 linha", "2 linhas".
    for (final (count, text) in [
      (0, 'Sincronizar letra · Letra não sincronizada'),
      (1, 'Sincronizar letra · 1 linha'),
      (2, 'Sincronizar letra · 2 linhas'),
    ]) {
      testWidgets('$count lyric line(s) read "$text"', (tester) async {
        final song = _completeSong();
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(Song(
            id: song.id,
            name: song.name,
            author: song.author,
            origin: song.origin,
            tracks: song.tracks,
            lyrics: [
              for (var i = 0; i < count; i++)
                LyricLine(text: 'Ave Maria $i', onsetMs: i * 1000),
            ],
          )),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('Sincronizar letra'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(text), findsOneWidget);
      });
    }

    // rehearsal-history HIST-08: the row shows the count and opens this
    // song's history (the route now carries the song id).
    testWidgets('"Ensaios anteriores (2)" opens the history of this song', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo, rehearsals: 2));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Ensaios anteriores (2)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Ensaios anteriores (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ensaios anteriores (2)'));
      await tester.pumpAndSettle();
      expect(find.text('route:song-history:s1'), findsOneWidget);
    });

    testWidgets('without rehearsals the row reads "Ensaios anteriores"', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Ensaios anteriores'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ensaios anteriores'), findsOneWidget);
    });

    // PRD UX §6.16: history is for every role, so a received (read-only)
    // song still shows it, without the rest of "Preparar".
    testWidgets('a received song shows its history but not "Preparar"', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async =>
            Result.success(_completeSong(origin: SongOrigin.received)),
      );
      await tester.pumpWidget(_wrap(repo, rehearsals: 1));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Ensaios anteriores (1)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ensaios anteriores (1)'), findsOneWidget);
      expect(find.text('Alinhar entradas'), findsNothing);
      expect(find.text('Preparar'), findsNothing);
    });

    // "Exportar" builds the pack and opens the share sheet (PKG-01..04,
    // PKG-08, PKG-38); it no longer goes to package-import (approved).
    group('"Exportar"', () {
      Future<void> open(
        WidgetTester tester,
        Song song, {
        ThemeData? theme,
      }) async {
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(song),
        );
        await tester.pumpWidget(_wrap(repo, theme: theme));
        await tester.pumpAndSettle();
      }

      for (final (label, theme) in [
        ('light', AppTheme.light),
        ('dark', AppTheme.dark),
      ]) {
        testWidgets(
            '$label theme, 360 dp at 130 %: "Preparando pacote…" fits with '
            'a 44 dp target (PKG-38)', (tester) async {
          tester.view.physicalSize = const Size(360, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final building = Completer<Result<String, PackageFailure>>();
          _exporter.onExport = (_) => building.future;
          await open(tester, _completeSong(), theme: theme);

          await tester.tap(find.text('Exportar'));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(find.text('Preparando pacote…'), findsOneWidget);
          final pill = find.ancestor(
            of: find.text('Preparando pacote…'),
            matching: find.byType(NavPill),
          );
          expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
          expect(tester.getSize(pill).width, greaterThanOrEqualTo(44));

          building.complete(
              const Result.success('/tmp/cantae-share/Ave Maria.cantae'));
          await tester.pumpAndSettle();
        });
      }

      testWidgets('a tap shares "<nome>.cantae" (PKG-01)', (tester) async {
        await open(tester, _completeSong());

        await tester.tap(find.text('Exportar'));
        await tester.pumpAndSettle();

        expect(_exporter.exported, ['s1']);
        expect(_sharer.shared, ['/tmp/cantae-share/Ave Maria.cantae']);
        expect(find.text('route:package-import'), findsNothing);
        expect(find.byIcon(Icons.check), findsNothing);
      });

      testWidgets(
          'while preparing it reads "Preparando pacote…" as a live region '
          'and ignores a second tap (PKG-02, PKG-38)', (tester) async {
        final handle = tester.ensureSemantics();
        final building = Completer<Result<String, PackageFailure>>();
        _exporter.onExport = (_) => building.future;
        await open(tester, _completeSong());

        await tester.tap(find.text('Exportar'));
        await tester.pump();

        expect(find.text('Exportar'), findsNothing);
        expect(find.text('Preparando pacote…'), findsOneWidget);
        final pill = tester.getSemantics(find.ancestor(
          of: find.byType(NavPill).last,
          matching: find.byWidgetPredicate(
              (w) => w is Semantics && (w.properties.liveRegion ?? false)),
        ));
        expect(pill.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
        expect(
          tester
              .getSemantics(find.text('Preparando pacote…'))
              .flagsCollection
              .isEnabled,
          Tristate.isFalse,
        );
        await tester.tap(find.text('Preparando pacote…'));
        await tester.pump();
        expect(_exporter.exported, ['s1']);

        building.complete(
            const Result.success('/tmp/cantae-share/Ave Maria.cantae'));
        await tester.pumpAndSettle();
        expect(find.text('Exportar'), findsOneWidget);
        expect(_sharer.shared, hasLength(1));
        handle.dispose();
      });

      testWidgets(
          'a song without tracks says "Adicione uma faixa antes de '
          'exportar." and opens no share sheet (PKG-03)', (tester) async {
        _exporter.onExport = (_) async =>
            Result.failure(PackageFailure(code: 'package.no-tracks'));
        await open(tester, _completeSong());

        await tester.tap(find.text('Exportar'));
        await tester.pump();

        expect(
            find.text('Adicione uma faixa antes de exportar.'), findsOneWidget);
        expect(_sharer.shared, isEmpty);
        await tester.pump(const Duration(seconds: 3));
      });

      testWidgets(
          'a failed pack says "Não deu para criar o pacote. Tente de '
          'novo." and opens no share sheet (PKG-04)', (tester) async {
        _exporter.onExport = (_) async =>
            Result.failure(PackageFailure(code: 'package.build-failed'));
        await open(tester, _completeSong());

        await tester.tap(find.text('Exportar'));
        await tester.pump();

        expect(find.text('Não deu para criar o pacote. Tente de novo.'),
            findsOneWidget);
        expect(_sharer.shared, isEmpty);
        await tester.pump(const Duration(seconds: 3));
      });

      testWidgets(
          'a share sheet closed with no choice shows no toast '
          '(PKG-08)', (tester) async {
        _sharer.outcome = ShareOutcome.dismissed;
        await open(tester, _completeSong());

        await tester.tap(find.text('Exportar'));
        await tester.pumpAndSettle();

        expect(_sharer.shared, hasLength(1));
        expect(find.byIcon(Icons.check), findsNothing);
        expect(find.text('Exportar'), findsOneWidget);
      });
    });

    testWidgets('rodapé: "Ensaiar só" navigates to the solo-player route', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ensaiar só'));
      await tester.pumpAndSettle();
      expect(find.text('route:solo-player:s1'), findsOneWidget);
    });

    testWidgets(
        'rodapé: in a room "Ensaiar só" stays here with "Saia da sala para '
        'usar o Modo solo." (REH-71)', (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo, inRoom: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ensaiar só'));
      await tester.pump();

      expect(find.text('Saia da sala para usar o Modo solo.'), findsOneWidget);
      expect(find.text('route:solo-player:s1'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'rodapé: "Ensaiar em grupo" opens Criar sala with this song (ROOM-07)',
        (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ensaiar em grupo'));
      await tester.pumpAndSettle();
      expect(find.text('route:room-create?songId=s1'), findsOneWidget);
    });

    testWidgets(
      'origin == received: hides Preparar and "Enviar faixa", keeps ensaiar/excluir',
      (tester) async {
        final repo = _FakeSongRepository(
          getById: (_) async =>
              Result.success(_incompleteSong(origin: SongOrigin.received)),
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        expect(find.textContaining('Recebida'), findsOneWidget);
        expect(find.textContaining('Preparar'), findsNothing);
        expect(find.text('Enviar faixa'), findsNothing);
        expect(find.text('Ensaiar só'), findsOneWidget);
        expect(find.text('Ensaiar em grupo'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Apagar desta música'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Apagar desta música'), findsOneWidget);
      },
    );

    testWidgets(
      'excluir: confirmar no ConfirmSheet chama delete e navega para a Biblioteca',
      (tester) async {
        String? deletedId;
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(_completeSong()),
          delete: (id) async {
            deletedId = id;
            return const Result.success(Unit());
          },
        );
        final releaser = _RecordingReleaser(repo);
        await tester.pumpWidget(_wrap(repo, releaser: releaser));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Apagar desta música'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apagar definitivamente'));
        await tester.pumpAndSettle();

        expect(deletedId, equals('s1'));
        expect(find.text('route:library'), findsOneWidget);
        expect(releaser.released, ['a.wav', 'b.wav', 'c.wav', 'd.wav'],
            reason: 'the files of the deleted song go for deletion');
      },
    );

    testWidgets(
      'excluir: cancelar no ConfirmSheet não chama delete e permanece na tela',
      (tester) async {
        var deleteCalled = false;
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(_completeSong()),
          delete: (id) async {
            deleteCalled = true;
            return const Result.success(Unit());
          },
        );
        await tester.pumpWidget(_wrap(repo));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Apagar desta música'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();

        expect(deleteCalled, isFalse);
        expect(find.text('route:library'), findsNothing);
        expect(find.text('Apagar desta música'), findsOneWidget);
      },
    );

    testWidgets(
      'excluir: falha no repositório mostra InlineBanner e não navega',
      (tester) async {
        final repo = _FakeSongRepository(
          getById: (_) async => Result.success(_completeSong()),
          delete: (_) async => Result.failure(StorageFailure(code: 'x')),
        );
        final releaser = _RecordingReleaser(repo);
        await tester.pumpWidget(_wrap(repo, releaser: releaser));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Apagar desta música'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apagar desta música'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apagar definitivamente'));
        await tester.pumpAndSettle();

        expect(find.text('Não foi possível apagar'), findsOneWidget);
        expect(find.text('route:library'), findsNothing);
        expect(releaser.released, isEmpty);
      },
    );

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo, theme: AppTheme.dark));
      await tester.pumpAndSettle();

      expect(find.text('Ave Maria'), findsOneWidget);
    });
  });
  group('corte pendente (STU-51, STU-52)', () {
    Future<_FakeDrafts> open(WidgetTester tester,
        {bool has = true, ThemeData? theme}) async {
      final drafts = _FakeDrafts(has: has);
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo, drafts: drafts, theme: theme));
      await tester.pumpAndSettle();
      return drafts;
    }

    testWidgets('a song with a draft shows the banner', (tester) async {
      await open(tester);

      expect(find.text('Você tem um corte em andamento.'), findsOneWidget);
      expect(find.text('Retomar corte'), findsOneWidget);
      expect(find.text('Descartar'), findsOneWidget);
    });

    testWidgets('a song without a draft shows no banner', (tester) async {
      await open(tester, has: false);

      expect(find.text('Você tem um corte em andamento.'), findsNothing);
    });

    testWidgets('"Retomar corte" opens the Studio of the song', (tester) async {
      await open(tester);

      await tester.tap(find.text('Retomar corte'));
      await tester.pumpAndSettle();

      expect(find.text('route:studio:s1'), findsOneWidget);
    });

    testWidgets('"Descartar" asks first; "Cancelar" keeps the draft',
        (tester) async {
      final drafts = await open(tester);

      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(find.text('Descartar corte?'), findsOneWidget);
      expect(drafts.discarded, isEmpty);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(drafts.discarded, isEmpty);
      expect(find.text('Você tem um corte em andamento.'), findsOneWidget);
    });

    testWidgets('confirming "Descartar" removes the draft and the banner',
        (tester) async {
      final drafts = await open(tester);

      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(DestructiveButton, 'Descartar'));
      await tester.pumpAndSettle();

      expect(drafts.discarded, ['s1']);
      expect(find.text('Você tem um corte em andamento.'), findsNothing);
    });

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('360 dp at 130 %, ${theme.brightness.name}: the banner fits',
          (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await open(tester, theme: theme);

        expect(tester.takeException(), isNull);
        expect(find.text('Você tem um corte em andamento.'), findsOneWidget);
        for (final action in ['Retomar corte', 'Descartar']) {
          expect(
            tester.getSize(find.widgetWithText(InkWell, action)).height,
            greaterThanOrEqualTo(44),
          );
        }
      });
    }
  });
  group('apagar a música com um corte (STU-54)', () {
    Future<void> deleteSong(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.text('Apagar desta música'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Apagar desta música'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar desta música'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar definitivamente'));
      for (var i = 0;
          i < 100 && find.text('route:library').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets('the draft folder and rows go with the song', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final root = Directory.systemTemp.createTempSync('cantae_detail_studio');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final drafts =
          DriftStudioDraftRepository(db, resolveStudioRoot: () async => root);
      final folder = Directory(p.join(root.path, 's1'));
      await tester.runAsync(() async {
        await db.into(db.songsTable).insert(SongsTableCompanion.insert(
              id: 's1',
              name: 'Ave Maria',
              author: 'Schubert',
              version: '',
            ));
        await drafts.saveSource(const StudioSource(
          songId: 's1',
          fileName: 'ensaio-geral.mp3',
          format: AudioFormat.mp3,
          durationMs: 60000,
          sizeBytes: 3,
          sha256: 'ab',
          hasWaveform: false,
        ));
        await drafts.saveSegments('s1', const [
          StudioSegment(id: 'x', startMs: 0, endMs: 5000, order: 0),
        ]);
        folder.createSync();
        File(p.join(folder.path, 'source.mp3')).writeAsBytesSync([1, 2, 3]);
      });
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      await tester.pumpWidget(_wrap(repo, drafts: drafts));
      for (var i = 0;
          i < 100 &&
              find.text('Você tem um corte em andamento.').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }

      await deleteSong(tester);

      expect(find.text('route:library'), findsOneWidget);
      expect(folder.existsSync(), isFalse, reason: 'the draft folder goes');
      final exists = await tester.runAsync(() => drafts.exists('s1'));
      expect(exists!.when(success: (e) => e, failure: (_) => true), isFalse,
          reason: 'the draft rows go');
    });

    testWidgets('a song without a draft deletes as before', (tester) async {
      final drafts = _FakeDrafts();
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(_completeSong()),
      );
      final releaser = _RecordingReleaser(repo);
      await tester.pumpWidget(_wrap(repo, drafts: drafts, releaser: releaser));
      await tester.pumpAndSettle();

      await deleteSong(tester);

      expect(find.text('route:library'), findsOneWidget);
      expect(find.text('Não foi possível apagar'), findsNothing);
      expect(releaser.released, isNotEmpty);
    });
  });

  // LMX-02, LMX-03, LMX-20, LMX-24: 4 sizes x 3 font scales x 2 themes.
  group('layout matrix', () {
    setUpAll(loadGeistFonts);

    void verify(WidgetTester tester) {
      expectTextNotCut(tester, find.text('Ave Maria'));
      expectTextNotCut(tester, find.text('Ensaiar só'));
      expectTextNotCut(tester, find.text('Ensaiar em grupo'));
    }

    testWidgets(
        'complete song with a custom naipe and a pending cut fits (LMX-02)',
        (tester) async {
      final repo = _FakeSongRepository(
        getById: (_) async => Result.success(Song(
          id: 's1',
          name: 'Ave Maria',
          author: 'Schubert',
          tracks: [
            ..._completeSong().tracks,
            const SongTrack(
              id: 't5',
              filePath: 'e.wav',
              naipe: Naipe.custom,
              customNaipe: CustomNaipe(id: 'n1', name: 'Solista'),
            ),
          ],
        )),
      );
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: _overrides(repo, drafts: _FakeDrafts(has: true)),
          child: const SongDetailScreen(songId: 's1'),
        ),
        settle: true,
        // The top, then the custom naipe row the list builds only on scroll.
        prepare: (_) async {
          expect(find.textContaining('Incompleta'), findsNothing);
          expectTextNotCut(tester, find.text('Ave Maria'));
          expectTextNotCut(
              tester, find.text('Você tem um corte em andamento.'));
          await tester.scrollUntilVisible(find.text('Solista'), 100);
          // At the list's top edge: no line half above it for the contrast
          // check to sample.
          await tester.ensureVisible(find.text('Solista'));
          await tester.pumpAndSettle();
        },
        verify: (_) {
          expectTextNotCut(tester, find.text('Solista'));
          expectTextNotCut(tester, find.text('Ensaiar só'));
          expectTextNotCut(tester, find.text('Ensaiar em grupo'));
        },
      );
    });

    testWidgets('incomplete song fits (LMX-03)', (tester) async {
      final repo = _FakeSongRepository(
        // AD-024: one naipe track completes a song; only a playback does not.
        getById: (_) async => const Result.success(Song(
          id: 's1',
          name: 'Ave Maria',
          author: 'Schubert',
          playbackTrack: SongTrack(
            id: 'pb',
            filePath: 'pb.wav',
            naipe: Naipe.custom,
            isPlayback: true,
          ),
        )),
      );
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: _overrides(repo),
          child: const SongDetailScreen(songId: 's1'),
        ),
        settle: true,
        verify: (_) {
          expect(find.textContaining('Incompleta'), findsOneWidget);
          verify(tester);
        },
      );
    });
  });
}
