import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/studio/drift_studio_draft_repository.dart';
import '../../data/studio/studio_extractor.dart';
import '../../data/studio/studio_source_importer.dart';
import '../../domain/studio/studio_ports.dart';
import '../../infrastructure/audio/ffmpeg_audio_toolkit.dart';
import '../../infrastructure/files/method_channel_free_space_reader.dart';
import 'song_repository_provider.dart';
import 'track_upload_providers.dart';

/// FFmpeg behind the port (AD-023). Overridden in tests with a fake.
final audioToolkitProvider = Provider<AudioToolkit>(
  (ref) => const FfmpegAudioToolkit(),
);

/// Overridden in tests.
final freeSpaceReaderProvider = Provider<FreeSpaceReader>(
  (ref) => const MethodChannelFreeSpaceReader(),
);

Future<Directory> _resolveStudioRoot() async {
  final docs = await getApplicationDocumentsDirectory();
  final root = Directory(p.join(docs.path, 'library', 'studio'));
  if (!await root.exists()) await root.create(recursive: true);
  return root;
}

/// `library/studio/`, where each song's draft keeps its files. Overridden
/// in tests with a temporary folder.
final studioRootProvider = Provider<Future<Directory> Function()>(
  (ref) => _resolveStudioRoot,
);

/// The app's temporary folder; extraction runs in `<temp>/studio/`.
/// Overridden in tests.
final studioTempProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

final studioDraftRepositoryProvider = Provider<StudioDraftRepository>(
  (ref) => DriftStudioDraftRepository(
    ref.watch(appDatabaseProvider),
    resolveStudioRoot: ref.watch(studioRootProvider),
  ),
);

final studioSourceImporterProvider = Provider<StudioSourceImporter>(
  (ref) => StudioSourceImporter(
    toolkit: ref.watch(audioToolkitProvider),
    drafts: ref.watch(studioDraftRepositoryProvider),
    picker: ref.watch(trackFilePickerProvider),
    resolveStudioRoot: ref.watch(studioRootProvider),
  ),
);

final studioExtractorProvider = Provider<StudioExtractor>(
  (ref) => StudioExtractor(
    toolkit: ref.watch(audioToolkitProvider),
    drafts: ref.watch(studioDraftRepositoryProvider),
    saver: ref.watch(songTracksSaverProvider),
    freeSpace: ref.watch(freeSpaceReaderProvider),
    customNaipes: ref.watch(customNaipeRepositoryProvider),
    resolveStudioRoot: ref.watch(studioRootProvider),
    resolveTemp: ref.watch(studioTempProvider),
  ),
);
