import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/package/personal_data_exporter.dart';
import '../../domain/package/package_ports.dart';
import 'rehearsal_providers.dart';
import 'room_providers.dart';
import 'song_export_notifier.dart';
import 'song_repository_provider.dart';

/// Writes the "Meus dados" file. Overridden in tests.
final personalDataExporterProvider = Provider<PersonalDataExporter>(
  (ref) => PersonalDataExporter(
    profiles: ref.watch(localProfileRepositoryProvider),
    rehearsals: ref.watch(rehearsalRepositoryProvider),
    songs: ref.watch(songRepositoryProvider),
    resolveTemp: getTemporaryDirectory,
  ),
);

enum PersonalDataExportStatus { idle, exporting }

/// "Exportar meus dados" on Seus dados (PKG-31, PKG-34, PKG-35).
final personalDataExportProvider = StateNotifierProvider.autoDispose<
    PersonalDataExportNotifier, PersonalDataExportStatus>(
  (ref) => PersonalDataExportNotifier(
    exporter: () => ref.read(personalDataExporterProvider),
    sharer: () => ref.read(fileSharerProvider),
  ),
);

class PersonalDataExportNotifier
    extends StateNotifier<PersonalDataExportStatus> {
  PersonalDataExportNotifier({
    required PersonalDataExporter Function() exporter,
    required FileSharer Function() sharer,
  })  : _exporter = exporter,
        _sharer = sharer,
        super(PersonalDataExportStatus.idle);

  final PersonalDataExporter Function() _exporter;
  final FileSharer Function() _sharer;
  final _failures = StreamController<void>.broadcast();

  /// One-shot: the file could not be written or shared (PKG-34). A closed
  /// share sheet is not a failure.
  Stream<void> get failures => _failures.stream;

  /// Writes the file, then opens the share sheet. Ignored while exporting
  /// (PKG-35).
  Future<void> export() async {
    if (state == PersonalDataExportStatus.exporting) return;
    state = PersonalDataExportStatus.exporting;
    final ok = await _run();
    if (!mounted) return;
    state = PersonalDataExportStatus.idle;
    if (!ok) _failures.add(null);
  }

  Future<bool> _run() async {
    final path = (await _exporter().export())
        .when<String?>(success: (p) => p, failure: (_) => null);
    if (path == null) return false;
    return (await _sharer().share(path, mimeType: 'application/json'))
        .isSuccess;
  }

  @override
  void dispose() {
    unawaited(_failures.close());
    super.dispose();
  }
}
