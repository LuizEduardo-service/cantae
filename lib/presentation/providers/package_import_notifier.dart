import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/package/song_package_importer.dart';
import '../../domain/package/package_conflict_rule.dart';
import '../../domain/package/package_ports.dart';
import '../../infrastructure/files/file_picker_song_package_picker.dart';
import 'library_providers.dart';
import 'song_detail_providers.dart';
import 'song_export_notifier.dart';
import 'song_repository_provider.dart';
import 'track_upload_providers.dart';

/// The system chooser for a `.cantae` file. Overridden in tests.
final songPackagePickerProvider = Provider<SongPackagePicker>(
  (ref) => const FilePickerSongPackagePicker(),
);

/// Opens and saves packs. Overridden in tests.
final songPackageImporterProvider = Provider<SongPackageImporter>(
  (ref) => SongPackageImporter(
    archive: ref.watch(songPackageArchiveProvider),
    songs: ref.watch(songRepositoryProvider),
    customNaipes: ref.watch(customNaipeRepositoryProvider),
    trackFiles: ref.watch(trackFileImporterProvider),
    releaser: ref.watch(libraryFileReleaserProvider),
    newId: ref.watch(newIdProvider),
    resolveTemp: getTemporaryDirectory,
  ),
);

/// Why a pack was refused (PKG-12, PKG-13).
enum PackageImportError { corrupt, newerVersion }

/// How the import ended; each maps to one toast, or none (PKG-10, PKG-14,
/// PKG-25..29, PKG-39, PKG-40).
enum PackageImportOutcome {
  cancelled,
  pickFailed,
  imported,
  alreadyHave,
  ignored,
  replaced,
  saveFailed,
}

sealed class PackageImportState {
  const PackageImportState();
}

/// The system chooser is open (PKG-09).
final class ImportPicking extends PackageImportState {
  const ImportPicking();
}

/// "Verificando pacote…" (PKG-11).
final class ImportVerifying extends PackageImportState {
  const ImportVerifying();
}

final class ImportRefused extends PackageImportState {
  const ImportRefused(this.error);

  final PackageImportError error;
}

/// The conflict sheet (PKG-20..24); [choice] is null until one is picked.
final class ImportConflict extends PackageImportState {
  const ImportConflict(this.staged, this.fileName, [this.choice]);

  final StagedImport staged;
  final String fileName;
  final PackageChoice? choice;
}

final class ImportSaving extends PackageImportState {
  const ImportSaving();
}

/// The end; [songId] is the song to open, when there is one.
final class ImportFinished extends PackageImportState {
  const ImportFinished(this.outcome, [this.songId]);

  final PackageImportOutcome outcome;
  final String? songId;
}

/// The "Importar" flow of the `package-import` screen.
final packageImportProvider = StateNotifierProvider.autoDispose<
    PackageImportNotifier, PackageImportState>(
  (ref) => PackageImportNotifier(
    picker: ref.watch(songPackagePickerProvider),
    importer: ref.watch(songPackageImporterProvider),
    onSaved: (songId) {
      ref.invalidate(songsProvider);
      ref.invalidate(songByIdProvider(songId));
    },
  ),
);

class PackageImportNotifier extends StateNotifier<PackageImportState> {
  PackageImportNotifier({
    required SongPackagePicker picker,
    required SongPackageImporter importer,
    required void Function(String songId) onSaved,
  })  : _picker = picker,
        _importer = importer,
        _onSaved = onSaved,
        super(const ImportPicking());

  final SongPackagePicker _picker;
  final SongPackageImporter _importer;
  final void Function(String songId) _onSaved;
  bool _picking = false;

  /// Opens the chooser, then checks the chosen pack (PKG-09). Runs once.
  Future<void> start() async {
    if (_picking || state is! ImportPicking) return;
    _picking = true;
    final picked = await _picker.pick();
    _picking = false;
    if (!mounted) return;
    PickedPackage? file;
    var failed = false;
    picked.when(success: (f) => file = f, failure: (_) => failed = true);
    if (failed) return _finish(PackageImportOutcome.pickFailed);
    if (file == null) return _finish(PackageImportOutcome.cancelled);

    state = const ImportVerifying();
    final opened = await _importer.open(file!.path);
    if (!mounted) return;
    StagedImport? staged;
    String? code;
    opened.when(success: (s) => staged = s, failure: (f) => code = f.code);
    if (staged == null) return _refused(code!);
    await _arrived(staged!, file!.name);
  }

  Future<void> _arrived(StagedImport staged, String fileName) async {
    switch (staged.arrival) {
      case PackageArrival.identical:
        await _finish(PackageImportOutcome.alreadyHave, staged.manifest.songId);
      case PackageArrival.isNew:
        await _save(staged, null);
      case PackageArrival.conflict:
        state = ImportConflict(staged, fileName);
    }
  }

  Future<void> _refused(String code) async {
    if (code == 'package.newer-version') {
      state = const ImportRefused(PackageImportError.newerVersion);
    } else if (code == 'package.corrupt') {
      state = const ImportRefused(PackageImportError.corrupt);
    } else {
      // The library could not be read: nothing was imported (PKG-40).
      await _finish(PackageImportOutcome.saveFailed);
    }
  }

  /// "Escolher outro pacote" from the error state.
  Future<void> retry() async {
    if (state is! ImportRefused) return;
    state = const ImportPicking();
    await start();
  }

  /// A tile on the conflict sheet (PKG-21).
  void choose(PackageChoice choice) {
    final s = state;
    if (s is ImportConflict) {
      state = ImportConflict(s.staged, s.fileName, choice);
    }
  }

  /// The sheet's confirm button; nothing while no choice is made (PKG-22).
  Future<void> confirm() async {
    final s = state;
    if (s is! ImportConflict || s.choice == null) return;
    await _save(s.staged, s.choice);
  }

  /// "Cancelar", the sheet closed, or back from the error state (PKG-28).
  Future<void> cancel() async {
    final s = state;
    if (s is ImportConflict) {
      await _importer.cancel(s.staged);
    } else if (s is! ImportRefused) {
      return;
    }
    if (mounted) await _finish(PackageImportOutcome.cancelled);
  }

  Future<void> _save(StagedImport staged, PackageChoice? choice) async {
    state = const ImportSaving();
    final saved = await _importer.commit(staged, choice);
    if (!mounted) return;
    final id = saved.when<String?>(success: (id) => id, failure: (_) => null);
    if (id == null) return _finish(PackageImportOutcome.saveFailed);
    if (choice != PackageChoice.ignore) _onSaved(id);
    await _finish(
      switch (choice) {
        PackageChoice.ignore => PackageImportOutcome.ignored,
        PackageChoice.replace => PackageImportOutcome.replaced,
        PackageChoice.keepBoth || null => PackageImportOutcome.imported,
      },
      id,
    );
  }

  Future<void> _finish(PackageImportOutcome outcome, [String? songId]) async {
    state = ImportFinished(outcome, songId);
    await _picker.releaseTemporaryFiles();
  }
}
