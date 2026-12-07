import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';

/// "Exportar meus dados" (PKG-31..33): the profile and the rehearsal history
/// as a JSON-ready map. No device id, photo, ids or paths.
abstract final class PersonalDataExport {
  /// [songNameById] holds the songs still in the library; a log whose song
  /// was deleted gets `song: null`. Times are UTC ISO-8601.
  static Map<String, Object?> build(
    LocalProfile profile,
    List<RehearsalLog> logs,
    Map<String, String> songNameById,
    DateTime exportedAt,
  ) =>
      {
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'profile': {
          'displayName': profile.displayName,
          'defaultNaipe': profile.defaultNaipe?.name,
          'showNameInRooms': profile.showNameInRooms,
          'theme': profile.themeChoice.name,
        },
        'rehearsals': [
          for (final log in logs)
            {
              'song': songNameById[log.songId],
              'startedAt': log.startedAt.toUtc().toIso8601String(),
              'durationMs': log.durationMs,
              'mode': log.mode.name,
              'role': log.localRole?.name,
              'participants': log.maxParticipants,
              'loops': log.loopCount,
            },
        ],
      };

  /// `cantae-meus-dados-AAAA-MM-DD.json` for [today] (PKG-31).
  static String fileName(DateTime today) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'cantae-meus-dados-${today.year}-${two(today.month)}-'
        '${two(today.day)}.json';
  }
}
