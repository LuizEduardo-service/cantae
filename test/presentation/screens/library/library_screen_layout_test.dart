// ABA-10: the Biblioteca in every size, font scale and theme. Kept apart
// from library_screen_test.dart, which loads the Geist glyphs: with real
// glyphs, `textContrastGuideline` reads the anti-aliased edges of a wide
// title as its text color and reports a false low contrast.
import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';
import '../../../helpers/layout_matrix.dart';

class _Repo implements SongRepository {
  _Repo(List<Song> songs) : _result = Future.value(Result.success(songs));
  _Repo.failing()
      : _result = Future.value(
            Result.failure(StorageFailure(code: 'db_unreachable')));
  _Repo.pending()
      : _result = Completer<Result<List<Song>, StorageFailure>>().future;

  final Future<Result<List<Song>, StorageFailure>> _result;

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() => _result;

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

/// The screen alone (no router: nothing is tapped).
Widget _matrixScreen(SongRepository repository, {String query = ''}) =>
    ProviderScope(
      overrides: [
        songRepositoryProvider.overrideWithValue(repository),
        localProfileRepositoryProvider
            .overrideWithValue(InMemoryLocalProfiles('ana')),
        profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
        searchQueryProvider.overrideWith((ref) => query),
      ],
      child: const LibraryScreen(),
    );

void main() {
  // ABA-10, ABA-06: every state fits every size, scale and theme.
  testWidgets('populated fits every size, font scale and theme (ABA-10)',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => _matrixScreen(_Repo(_choir(3))),
      settle: true,
      verify: (_) {
        expect(find.text('Nova música'), findsOneWidget);
        expect(find.text('3 músicas'), findsOneWidget);
        expectTextNotCut(tester, find.text('Nova música'));
        expectTextNotCut(tester, find.text('Importar'));
      },
    );
  });

  testWidgets(
      'filtered-empty fits every size, font scale and theme '
      '(ABA-10)', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => _matrixScreen(_Repo(_choir(1)), query: 'zzzz'),
      settle: true,
      // Lower parts may sit past the fold; the count says which state.
      verify: (_) => expect(find.text('0 músicas'), findsOneWidget),
    );
  });

  testWidgets('empty fits every size, font scale and theme (ABA-10)',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => _matrixScreen(_Repo(const [])),
      settle: true,
      verify: (_) => expect(find.text('Nenhuma música ainda'), findsOneWidget),
    );
  });

  testWidgets('error fits every size, font scale and theme (ABA-10)',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => _matrixScreen(_Repo.failing()),
      settle: true,
      verify: (_) => expect(find.text('Tentar de novo'), findsOneWidget),
    );
  });

  testWidgets('loading fits every size, font scale and theme (ABA-10)',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => _matrixScreen(_Repo.pending()),
      verify: (_) => expect(find.byType(TextField), findsOneWidget),
    );
  });
}
