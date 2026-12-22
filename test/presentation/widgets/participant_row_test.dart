import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/participant_row.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (REH-07/08/09/34/42/43/51):
// - a state shows the wrong words ("pronto" while loading) or the wrong
//   color (ready not in accent, loading not in text2);
// - the naipe badge is missing after a choice, or a person without a naipe
//   shows a naipe letter;
// - the latency is not in ms, not mono, or a weak connection is not in
//   warningInline 600;
// - the screen reader reads name, state and latency as separate items, or
//   never says the connection is weak;
// - the row is under 44 dp, overflows at 360 dp with 130 % text, or breaks
//   in the dark theme.
//
// Failure modes, a Visitante (VIS-13, VIS-31): the row shows a naipe
// badge instead of "V", or the wrong state words; "Recusar" / "Liberar
// áudio" show without a request, call the wrong callback, are under 44 dp
// or do not say whose request they answer; the screen reader does not
// say "Visitante".
Future<void> _pump(
  WidgetTester tester, {
  String name = 'Pedro',
  ParticipantState state = ParticipantState.ready,
  NaipeKey? naipe,
  int? latencyMs,
  bool weak = false,
  ThemeData? theme,
  double textScale = 1,
}) =>
    tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ParticipantRow(
              name: name,
              role: 'Cantor',
              state: state,
              naipe: naipe,
              latencyMs: latencyMs,
              weak: weak,
            ),
          ),
        ),
      ),
    ));

TextSpan _span(WidgetTester tester, String text) {
  final rich = tester.widget<RichText>(find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains(text)));
  final spans = <TextSpan>[];
  rich.text.visitChildren((s) {
    if (s is TextSpan && s.text == text) spans.add(s);
    return true;
  });
  return spans.single;
}

void main() {
  const states = {
    ParticipantState.ready: 'pronto',
    ParticipantState.loading: 'carregando',
    ParticipantState.failed: 'falha ao carregar',
    ParticipantState.offline: 'sem rede',
  };

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    final colors = theme.extension<CantaeColors>()!;
    for (final MapEntry(key: state, value: word) in states.entries) {
      testWidgets(
          '${state.name} reads "Cantor · $word" '
          '(${theme.brightness.name})', (tester) async {
        await _pump(tester, state: state, theme: theme);

        expect(tester.takeException(), isNull);
        expect(find.text('Pedro'), findsOneWidget);
        expect(find.textContaining('Cantor · $word'), findsOneWidget);
        final color = _span(tester, word).style!.color;
        switch (state) {
          case ParticipantState.ready:
            expect(color, colors.accent);
          case ParticipantState.loading:
          case ParticipantState.offline:
            expect(color, colors.text2);
          case ParticipantState.failed:
            expect(color, colors.warningInline);
        }
      });
    }

    testWidgets(
        'latency is mono in ms; weak is warningInline 600 '
        '(${theme.brightness.name})', (tester) async {
      await _pump(tester, latencyMs: 38, theme: theme);
      final normal = tester.widget<Text>(find.text('38 ms'));
      expect(normal.style!.fontFamily, 'Geist Mono');
      expect(normal.style!.color, colors.text2);

      await _pump(tester, latencyMs: 212, weak: true, theme: theme);
      final weak = tester.widget<Text>(find.text('212 ms'));
      expect(weak.style!.fontFamily, 'Geist Mono');
      expect(weak.style!.color, colors.warningInline);
      expect(weak.style!.fontWeight, FontWeight.w600);
    });
  }

  testWidgets('shows the chosen naipe badge (REH-34)', (tester) async {
    await _pump(tester, naipe: const NaipeKey(Naipe.tenor));

    final badge = tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
    expect(badge.variant, VoicePartBadgeVariant.filled);
    expect(badge.part, VoicePart.tenor);
    expect(find.text('T'), findsOneWidget);
  });

  testWidgets('a custom naipe shows its initial on the neutral badge',
      (tester) async {
    await _pump(tester,
        naipe: const NaipeKey(Naipe.custom, customName: 'Solista'));

    final badge = tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
    expect(badge.variant, VoicePartBadgeVariant.custom);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('without a naipe the badge is neutral and has no letter',
      (tester) async {
    await _pump(tester);

    final badge = tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
    expect(badge.variant, VoicePartBadgeVariant.missing);
    for (final letter in ['S', 'C', 'T', 'B']) {
      expect(find.text(letter), findsNothing);
    }
  });

  testWidgets('without a latency nothing shows on the right', (tester) async {
    await _pump(tester);

    expect(find.textContaining('ms'), findsNothing);
  });

  testWidgets('is one item for the screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, naipe: const NaipeKey(Naipe.tenor), latencyMs: 38);

    expect(find.bySemanticsLabel('Pedro, Tenor, Cantor, pronto, 38 ms'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Pedro'), findsNothing);
    expect(find.bySemanticsLabel('38 ms'), findsNothing);
    semantics.dispose();
  });

  // DIV-16: the Mestre sees the division's name and badge.
  testWidgets('a singer on Soprano 2 reads "Soprano 2" with the S2 badge',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester,
        naipe: const NaipeKey(Naipe.soprano, division: 2), latencyMs: 38);

    expect(find.text('S2'), findsOneWidget);
    expect(find.bySemanticsLabel('Pedro, Soprano 2, Cantor, pronto, 38 ms'),
        findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the screen reader says the connection is weak', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester,
        state: ParticipantState.loading, latencyMs: 212, weak: true);

    expect(
        find.bySemanticsLabel('Pedro, Cantor, carregando, 212 ms, '
            'conexão fraca'),
        findsOneWidget);
    semantics.dispose();
  });

  testWidgets('is ≥ 44 dp and fits 360 dp at 130 % in the dark theme',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      name: 'Maria Aparecida dos Santos Albuquerque',
      state: ParticipantState.failed,
      naipe: const NaipeKey(Naipe.contralto),
      latencyMs: 1250,
      weak: true,
      theme: AppTheme.dark,
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ParticipantRow)).height,
        greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    expect(find.text('1250 ms'), findsOneWidget);
  });

  group('Visitante', () {
    Future<List<String>> pumpVisitor(
      WidgetTester tester, {
      ParticipantState state = ParticipantState.loading,
      AudioAccess audio = AudioAccess.none,
      ThemeData? theme,
      double textScale = 1,
    }) async {
      final calls = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: theme ?? AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ParticipantRow.visitor(
                name: 'Ana',
                state: state,
                audio: audio,
                onGrantAudio: () => calls.add('grant'),
                onRefuseAudio: () => calls.add('refuse'),
              ),
            ),
          ),
        ),
      ));
      return calls;
    }

    const words = {
      (ParticipantState.loading, AudioAccess.none): 'sem áudio',
      (ParticipantState.loading, AudioAccess.requested): 'pediu áudio',
      (ParticipantState.loading, AudioAccess.granted): 'carregando',
      (ParticipantState.ready, AudioAccess.granted): 'pronto',
      (ParticipantState.failed, AudioAccess.granted): 'falha ao carregar',
      (ParticipantState.offline, AudioAccess.none): 'sem rede',
    };
    for (final MapEntry(key: (state, audio), value: word) in words.entries) {
      testWidgets('${state.name} with ${audio.name} reads "Visitante · $word"',
          (tester) async {
        await pumpVisitor(tester, state: state, audio: audio);

        expect(find.textContaining('Visitante · $word'), findsOneWidget);
        final badge =
            tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
        expect(badge.variant, VoicePartBadgeVariant.visitor);
        expect(find.text('V'), findsOneWidget);
        expect(find.text('Liberar áudio'),
            word == 'pediu áudio' ? findsOneWidget : findsNothing);
      });
    }

    testWidgets(
        'regression: a Visitante playing a song it already had reads '
        '"pronto", not "sem áudio" (VIS-47)', (tester) async {
      await pumpVisitor(tester, state: ParticipantState.ready);

      expect(find.textContaining('Visitante · pronto'), findsOneWidget);
      expect(find.textContaining('sem áudio'), findsNothing);
    });

    testWidgets('"Recusar" and "Liberar áudio" answer the request (VIS-31)',
        (tester) async {
      final calls = await pumpVisitor(tester, audio: AudioAccess.requested);

      await tester.tap(find.text('Recusar'));
      await tester.tap(find.text('Liberar áudio'));

      expect(calls, ['refuse', 'grant']);
    });

    testWidgets('the screen reader reads "Ana, Visitante, pediu áudio"',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpVisitor(tester, audio: AudioAccess.requested);

      expect(
          find.bySemanticsLabel('Ana, Visitante, pediu áudio'), findsOneWidget);
      final grant =
          tester.getSemantics(find.bySemanticsLabel('Liberar áudio para Ana'));
      expect(grant.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(find.bySemanticsLabel('Recusar áudio para Ana'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('buttons are 44 dp; fits 360 dp at 130 % in the dark theme',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpVisitor(tester,
          audio: AudioAccess.requested, theme: AppTheme.dark, textScale: 1.3);

      expect(tester.takeException(), isNull);
      for (final label in ['Recusar', 'Liberar áudio']) {
        final button =
            find.ancestor(of: find.text(label), matching: find.byType(InkWell));
        expect(tester.getSize(button).height,
            greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      }
    });
  });
}
