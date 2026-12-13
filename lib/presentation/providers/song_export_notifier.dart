import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/package/song_package_exporter.dart';
import '../../domain/entities/song.dart';
import '../../domain/package/package_ports.dart';
import '../../infrastructure/files/share_plus_file_sharer.dart';
import '../../infrastructure/files/zip_song_package_archive.dart';

/// Reads and writes `.cantae` ZIPs (AD-022).
final songPackageArchiveProvider = Provider<SongPackageArchive>(
  (ref) => const ZipSongPackageArchive(),
);

/// The system share sheet. Overridden in tests with a fake.
final fileSharerProvider = Provider<FileSharer>(
  (ref) => const SharePlusFileSharer(),
);

/// Builds a song's pack in the temp folder. Overridden in tests.
final songPackageExporterProvider = Provider<SongPackageExporter>(
  (ref) => SongPackageExporter(
    archive: ref.watch(songPackageArchiveProvider),
    resolveTemp: getTemporaryDirectory,
  ),
);

enum SongExportStatus { idle, preparing }

/// How an export ended. The screen shows a toast for [noTracks] (PKG-03)
/// and [failed] (PKG-04), none for [dismissed] (PKG-08) or [done].
enum SongExportEvent { noTracks, failed, dismissed, done }

/// "Exportar" on the Detalhe, per song id (PKG-01..04, PKG-08).
final songExportProvider = StateNotifierProvider.autoDispose
    .family<SongExportNotifier, SongExportStatus, String>(
  (ref, songId) => SongExportNotifier(
    exporter: () => ref.read(songPackageExporterProvider),
    sharer: () => ref.read(fileSharerProvider),
  ),
);

class SongExportNotifier extends StateNotifier<SongExportStatus> {
  SongExportNotifier({
    required SongPackageExporter Function() exporter,
    required FileSharer Function() sharer,
  })  : _exporter = exporter,
        _sharer = sharer,
        super(SongExportStatus.idle);

  final SongPackageExporter Function() _exporter;
  final FileSharer Function() _sharer;
  final _events = StreamController<SongExportEvent>.broadcast();

  /// One-shot endings: a broadcast stream, so a rebuild that listens again
  /// never sees an old one.
  Stream<SongExportEvent> get events => _events.stream;

  /// Builds the pack, then opens the share sheet. Ignored while a pack is
  /// being prepared (PKG-02).
  Future<void> export(Song song) async {
    if (state == SongExportStatus.preparing) return;
    state = SongExportStatus.preparing;
    final event = await _run(song);
    if (!mounted) return;
    state = SongExportStatus.idle;
    _events.add(event);
  }

  Future<SongExportEvent> _run(Song song) async {
    String? path;
    String? code;
    (await _exporter().export(song))
        .when(success: (p) => path = p, failure: (f) => code = f.code);
    if (code == 'package.no-tracks') return SongExportEvent.noTracks;
    if (path == null) return SongExportEvent.failed;
    return (await _sharer().share(path!, mimeType: 'application/zip')).when(
      success: (o) => o == ShareOutcome.dismissed
          ? SongExportEvent.dismissed
          : SongExportEvent.done,
      failure: (_) => SongExportEvent.failed,
    );
  }

  @override
  void dispose() {
    unawaited(_events.close());
    super.dispose();
  }
}
