// Widgets and notifiers read the ARB without a delegate (L10N-03, 04).
import 'dart:convert';
import 'dart:io';

import 'package:cantae/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('context.l10n reads pt-BR in an app without the delegate',
      (tester) async {
    late String title;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        title = context.l10n.appTitle;
        return const SizedBox();
      }),
    ));
    expect(title, 'Cantaê');
  });

  test('l10nProvider gives notifiers the pt-BR texts', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(l10nProvider).appTitle, 'Cantaê');
  });

  // In pt the CLDR "one" case covers 0 too, and gen-l10n turns "=1" into
  // "one": without "=0", zero read "1 linha" (L10N-10).
  test('zero reads as plural, never "1 linha"', () {
    expect(l10nPtBr.lineCount(0), '0 linhas');
    expect(l10nPtBr.trackCount(0), '0 faixas');
    expect(l10nPtBr.lineCount(1), '1 linha');
    expect(l10nPtBr.trackCount(3), '3 faixas');
    expect(l10nPtBr.loopCount(0), 'sem loops');
    expect(l10nPtBr.loopCount(1), '1 loop');
    expect(l10nPtBr.loopCount(8), '8 loops');
  });

  // L10N-15: quotes inside ARB texts survive generation.
  test('texts with quotes read word for word', () {
    expect(
      l10nPtBr.onboardingRoomsHint,
      'Desligado, o Mestre vê "Cantor sem nome" quando você pede para '
      'entrar. Dá para mudar depois no Perfil.',
    );
    expect(
      l10nPtBr.historyDeleteSongBody('Ave Maria'),
      'Os ensaios de "Ave Maria" vão sumir. Isso não pode ser desfeito.',
    );
  });

  test('every plural in the ARB has a =0 branch', () {
    final arb = jsonDecode(File('lib/l10n/app_pt.arb').readAsStringSync())
        as Map<String, dynamic>;
    final missing = [
      for (final MapEntry(:key, :value) in arb.entries)
        if (value is String &&
            value.contains(', plural,') &&
            !value.contains('=0{'))
          key,
    ];
    expect(missing, isEmpty);
  });
}
