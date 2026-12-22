// Widgets and notifiers read the ARB without a delegate (L10N-03, 04).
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
}
