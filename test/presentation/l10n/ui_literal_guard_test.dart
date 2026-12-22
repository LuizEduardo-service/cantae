// No UI text in code outside the ARB (L10N-11..14). Artifact: on failure,
// every offending file:line is printed in the reason.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'ui_literal_guard.dart';

/// Screens the redesign (#14) rewrites; they migrate there.
const redesign = <String>[
  'lib/presentation/providers/master_loop_control.dart',
  'lib/presentation/providers/master_room_notifier.dart',
  'lib/presentation/providers/singer_room_notifier.dart',
  'lib/presentation/screens/library/library_screen.dart',
  'lib/presentation/screens/profile/profile_edit_screen.dart',
  'lib/presentation/screens/profile/profile_form.dart',
  'lib/presentation/screens/profile/profile_screen.dart',
  'lib/presentation/screens/room_create/room_create_screen.dart',
  'lib/presentation/screens/room_create/song_choice_sheet.dart',
  'lib/presentation/screens/room_join/room_join_screen.dart',
  'lib/presentation/screens/room_master/master_room_screen.dart',
  'lib/presentation/screens/room_singer/singer_room_screen.dart',
];

/// Files not migrated yet; emptied by the l10n tasks T4–T14.
const pending = <String>[
  'lib/presentation/providers/active_room_notifier.dart',
  'lib/presentation/providers/lyrics_editor_notifier.dart',
  'lib/presentation/providers/rehearsal_history_notifier.dart',
  'lib/presentation/providers/room_exit_notice.dart',
  'lib/presentation/providers/room_listening.dart',
  'lib/presentation/providers/room_now_playing_bridge.dart',
  'lib/presentation/providers/solo_player_notifier.dart',
  'lib/presentation/providers/song_editor_notifier.dart',
  'lib/presentation/providers/track_align_notifier.dart',
  'lib/presentation/providers/visitor_room_notifier.dart',
  'lib/presentation/routing/open_solo_player.dart',
  'lib/presentation/screens/coming_soon/coming_soon_screen.dart',
  'lib/presentation/screens/history/rehearsal_history_screen.dart',
  'lib/presentation/screens/lyrics_editor/lyrics_editor_screen.dart',
  'lib/presentation/screens/onboarding/onboarding_screen.dart',
  'lib/presentation/screens/package_import/package_conflict_sheet.dart',
  'lib/presentation/screens/package_import/package_import_screen.dart',
  'lib/presentation/screens/privacy/your_data_screen.dart',
  'lib/presentation/screens/room/display_name_sheet.dart',
  'lib/presentation/screens/room/room_display_name.dart',
  'lib/presentation/screens/room_visitor/visitor_room_screen.dart',
  'lib/presentation/screens/solo_player/solo_player_screen.dart',
  'lib/presentation/screens/song_detail/song_detail_screen.dart',
  'lib/presentation/screens/song_editor/add_naipe_sheet.dart',
  'lib/presentation/screens/song_editor/song_editor_screen.dart',
  'lib/presentation/screens/studio/segment_target_sheet.dart',
  'lib/presentation/screens/studio/studio_result_view.dart',
  'lib/presentation/screens/studio/studio_screen.dart',
  'lib/presentation/screens/track_align/track_align_screen.dart',
  'lib/presentation/widgets/code_input.dart',
  'lib/presentation/widgets/confirm_sheet.dart',
  'lib/presentation/widgets/join_request_row.dart',
  'lib/presentation/widgets/lyric_line_row.dart',
  'lib/presentation/widgets/lyric_view.dart',
  'lib/presentation/widgets/mix_slider.dart',
  'lib/presentation/widgets/mix_track_row.dart',
  'lib/presentation/widgets/naipe_labels.dart',
  'lib/presentation/widgets/participant_row.dart',
  'lib/presentation/widgets/pass_master_sheet.dart',
  'lib/presentation/widgets/playback_progress.dart',
  'lib/presentation/widgets/profile_avatar.dart',
  'lib/presentation/widgets/room_code_display.dart',
  'lib/presentation/widgets/room_tile.dart',
  'lib/presentation/widgets/search_field.dart',
  'lib/presentation/widgets/segment_row.dart',
  'lib/presentation/widgets/song_row.dart',
  'lib/presentation/widgets/tempo_sheet.dart',
  'lib/presentation/widgets/track_align_row.dart',
  'lib/presentation/widgets/voice_part_badge.dart',
  'lib/presentation/widgets/waveform_view.dart',
];

Map<String, List<UiLiteral>> _scan() {
  final result = <String, List<UiLiteral>>{};
  final files = Directory('lib/presentation')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  for (final file in files) {
    final path = file.path.replaceAll(r'\', '/');
    if (path.startsWith('lib/presentation/theme/')) continue;
    result[path] = findUiLiterals(file.readAsStringSync());
  }
  return result;
}

void main() {
  group('looksLikeUiText (L10N-12)', () {
    for (final text in [
      'Abc',
      'Salvar',
      'água',
      'two words',
      r'$count linhas',
      r'${song.lyrics.length} linhas',
      'Sala de x',
    ]) {
      test('flags "$text"', () => expect(looksLikeUiText(text), isTrue));
    }
    for (final text in [
      'snake_key',
      'songDetail',
      '/songs/detail',
      'assets/fonts/geist/Geist-Regular.ttf',
      'MB',
      r'$minutes:${_two(seconds)}',
      '',
    ]) {
      test('ignores "$text"', () => expect(looksLikeUiText(text), isFalse));
    }
  });

  group('findUiLiterals (L10N-11, 12)', () {
    test('reports the line of each UI literal', () {
      const source = "final a = 1;\nText('Salvar atrasos');\n"
          "Text(\"Começar\", key: Key('row_key'));\n";
      expect(findUiLiterals(source).map((l) => '$l'),
          ['2: Salvar atrasos', '3: Começar']);
    });

    test('keeps an escaped quote inside the literal', () {
      expect(findUiLiterals(r"Text('Ana\'s Coro');").single.text, "Ana's Coro");
    });

    for (final (what, source) in [
      ('an import', "import 'package:cantae/Some Name.dart';"),
      ('an annotation', "@Deprecated('Use outra coisa')"),
      ('a doc comment', "/// Shows 'Salvar atrasos' at the bottom."),
      ('a line comment', "// Text('Salvar atrasos')"),
      ('a trailing comment', "final a = 1; // 'Salvar atrasos'"),
      ('an l10n-ignore line', "Text('Geist Mono'); // l10n-ignore"),
    ]) {
      test('skips $what', () => expect(findUiLiterals(source), isEmpty));
    }
  });

  group('staleEntries (L10N-13, 14)', () {
    final literals = {
      'lib/a.dart': [const UiLiteral(1, 'Salvar')],
      'lib/b.dart': <UiLiteral>[],
    };

    test('a listed file that does not exist is reported', () {
      expect(staleEntries(['lib/gone.dart'], literals).single,
          contains('not found'));
    });

    test('a listed file with no literal left is reported', () {
      expect(staleEntries(['lib/b.dart'], literals).single,
          contains('no UI literal left'));
    });

    test('a listed file that still has literals is fine', () {
      expect(staleEntries(['lib/a.dart'], literals), isEmpty);
    });
  });

  test('lib/presentation has UI text only in the ARB (L10N-11, 13, 14)', () {
    final scan = _scan();
    final allowed = {...redesign, ...pending};
    final offenders = [
      for (final MapEntry(key: path, value: found) in scan.entries)
        if (!allowed.contains(path))
          for (final literal in found) '$path:$literal',
    ];
    expect(offenders, isEmpty,
        reason: 'Move these texts to lib/l10n/app_pt.arb:\n'
            '${offenders.join('\n')}');
    expect(staleEntries(allowed, scan), isEmpty);
  });
}
