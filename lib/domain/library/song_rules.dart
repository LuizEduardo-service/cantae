import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song_track.dart';

const int maxSongNameLength = 80;
const int maxAuthorLength = 80;
const int maxCustomNaipeNameLength = 24;
const int maxCustomNaipesPerSong = 4;

/// Names a custom naipe may not take, compared trimmed and lowercased.
const Set<String> _reservedNaipeNames = {
  'soprano',
  'contralto',
  'tenor',
  'baixo',
  'mezzo-soprano',
  'barítono',
  'playback',
};

/// The key that identifies a custom naipe by name: trimmed and lowercased,
/// the same rule as `custom_naipes.name_key` and [validateCustomNaipeName].
String customNaipeNameKey(String name) => name.trim().toLowerCase();

/// Checks the song form (UPL-05). Both values come back trimmed.
Result<({String name, String author}), ValidationFailure> validateSongFields({
  required String name,
  required String author,
}) {
  final trimmedName = name.trim();
  final trimmedAuthor = author.trim();
  if (trimmedName.isEmpty) {
    return Result.failure(ValidationFailure(code: 'song_name_empty'));
  }
  if (trimmedName.length > maxSongNameLength) {
    return Result.failure(ValidationFailure(code: 'song_name_too_long'));
  }
  if (trimmedAuthor.length > maxAuthorLength) {
    return Result.failure(ValidationFailure(code: 'song_author_too_long'));
  }
  return Result.success((name: trimmedName, author: trimmedAuthor));
}

/// Checks a new custom naipe name against the device list (UPL-14).
/// Returns the trimmed name.
Result<String, ValidationFailure> validateCustomNaipeName(
  String raw, {
  required Iterable<CustomNaipe> existing,
}) {
  final name = raw.trim();
  final key = name.toLowerCase();
  if (name.isEmpty) {
    return Result.failure(ValidationFailure(code: 'naipe_name_empty'));
  }
  if (name.length > maxCustomNaipeNameLength) {
    return Result.failure(ValidationFailure(code: 'naipe_name_too_long'));
  }
  if (_reservedNaipeNames.contains(key)) {
    return Result.failure(ValidationFailure(code: 'naipe_name_reserved'));
  }
  if (existing.any((n) => n.name.trim().toLowerCase() == key)) {
    return Result.failure(ValidationFailure(code: 'naipe_name_duplicate'));
  }
  return Result.success(name);
}

/// Checks where track divisions appear (DIV-06, DIV-22): only 1 or 2, only
/// on a standard naipe track that is not the playback, and never next to the
/// whole naipe.
Result<void, ValidationFailure> validateSongTracks(List<SongTrack> tracks) {
  final code = divisionRuleCode([
    for (final t in tracks)
      (naipe: t.naipe, division: t.division, isPlayback: t.isPlayback),
  ]);
  return code == null
      ? const Result.success(null)
      : Result.failure(ValidationFailure(code: code));
}

/// The rule of [validateSongTracks] for tracks in any shape (a package or
/// room manifest): null when the divisions are valid, else the failure code.
String? divisionRuleCode(
  Iterable<({Naipe naipe, int? division, bool isPlayback})> tracks,
) {
  final whole = <Naipe>{};
  final divided = <Naipe>{};
  for (final track in tracks) {
    final division = track.division;
    if (division == null) {
      if (!track.isPlayback) whole.add(track.naipe);
      continue;
    }
    if ((division != 1 && division != 2) ||
        track.isPlayback ||
        !standardNaipes.contains(track.naipe)) {
      return 'track_division_invalid';
    }
    divided.add(track.naipe);
  }
  return whole.any(divided.contains) ? 'track_naipe_whole_and_divided' : null;
}
