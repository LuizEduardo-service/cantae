// Failure modes the shared form must handle (CLAUDE.md: failure-first):
// 1. A blank or space-only name looks valid (PRF-05).
// 2. A pasted name longer than 40 characters is kept whole (PRF-06).
// 3. An invalid image replaces the photo, or fails without a word (PRF-40).
// 4. A cancelled pick shows a toast or drops the photo (PRF-41).
// 5. "Remover foto" keeps the old photo on screen (PRF-42).
// 6. Replacing a photo picked in this form leaves its file behind
//    (PRF-43); the saved photo is only deleted once the edit is saved.
// 7. Two naipes selected at once, or a selected one cannot be cleared
//    (PRF-44).
// 8. The picker cannot open and nothing says so.
// 9. The form breaks in the dark theme or at 360 dp with 130 % font
//    (PRF-51).
import 'dart:ui' show CheckedState;

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/profile/profile_form.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';

class _Host extends StatefulWidget {
  const _Host({this.photoFile});

  final String? photoFile;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final name = TextEditingController();
  Naipe? naipe;
  late String? photoFile = widget.photoFile;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ProfileForm(
            name: name,
            naipe: naipe,
            onNaipeChanged: (n) => setState(() => naipe = n),
            photoFile: photoFile,
            onPhotoChanged: (f) => setState(() => photoFile = f),
          ),
        ),
      );
}

late FakeProfilePhotoFiles _photos;
late InMemoryLocalProfiles _profiles;

Future<void> _open(
  WidgetTester tester, {
  ThemeData? theme,
  String? photoFile,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(_profiles),
      profilePhotoFilesProvider.overrideWithValue(_photos),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: _Host(photoFile: photoFile),
    ),
  ));
  await tester.pumpAndSettle();
}

_HostState _host(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host));

ProfileAvatar _avatar(WidgetTester tester) =>
    tester.widget<ProfileAvatar>(find.byType(ProfileAvatar));

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Lets the toast leave, so no timer outlives the test.
Future<void> _toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 3));

const _hint = 'Digite seu nome para continuar.';

void main() {
  setUp(() {
    _photos = FakeProfilePhotoFiles();
    _profiles = InMemoryLocalProfiles('ana');
  });

  testWidgets(
      'shows the avatar initial, "Escolher foto (opcional)", the name field '
      'and the naipe grid with none chosen (PRF-04, NAI-02)', (tester) async {
    await _open(tester);

    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(_avatar(tester).photoPath, isNull);
    expect(find.text('Escolher foto (opcional)'), findsOneWidget);
    expect(find.text('Remover foto'), findsNothing);
    expect(find.widgetWithText(TextField, 'Nome de exibição'), findsOneWidget);
    const order = [
      'Soprano',
      'Mezzo-soprano',
      'Contralto',
      'Tenor',
      'Barítono',
      'Baixo',
    ];
    for (final label in order) {
      final tile = tester.widget<ChoiceTile>(
        find.widgetWithText(ChoiceTile, label),
      );
      expect(tile.selected, isFalse, reason: label);
    }
    // Three rows of two, in the standard order.
    final at = [for (final l in order) tester.getTopLeft(find.text(l))];
    for (var row = 0; row < 3; row++) {
      expect(at[row * 2].dy, at[row * 2 + 1].dy, reason: 'row $row');
      expect(at[row * 2].dx, lessThan(at[row * 2 + 1].dx), reason: 'row $row');
      if (row > 0) expect(at[row * 2].dy, greaterThan(at[row * 2 - 1].dy));
    }
  });

  testWidgets('the typed name shows in the avatar initial', (tester) async {
    await _open(tester);

    await tester.enterText(find.byType(TextField), 'Ana Souza');
    await tester.pump();

    expect(_avatar(tester).name, 'Ana Souza');
  });

  testWidgets('an empty or space-only name shows the hint (PRF-05)',
      (tester) async {
    await _open(tester);
    expect(find.text(_hint), findsOneWidget);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(find.text(_hint), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' Ana ');
    await tester.pump();
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('a pasted 41-character name keeps the first 40 (PRF-06)',
      (tester) async {
    await _open(tester);

    await tester.enterText(find.byType(TextField), 'a' * 40 + 'b');
    await tester.pump();

    expect(_host(tester).name.text, 'a' * 40);
  });

  testWidgets(
      'a valid photo is stored and shown in the avatar, with "Remover foto" '
      '(PRF-39)', (tester) async {
    await _open(tester);

    await _tap(tester, 'Escolher foto (opcional)');

    expect(_photos.stored, ['photo-1.png']);
    expect(_host(tester).photoFile, 'photo-1.png');
    expect(
        _avatar(tester).photoPath, FakeProfilePhotoFiles.pathOf('photo-1.png'));
    expect(find.text('Remover foto'), findsOneWidget);
  });

  testWidgets(
      'an invalid image keeps the photo and shows "Escolha uma foto JPG, PNG '
      'ou HEIC de até 10 MB." (PRF-40)', (tester) async {
    await _open(tester, photoFile: 'photo-old.png');
    _photos.storeFailure = StorageFailure(code: 'profile.photo-invalid');

    await _tap(tester, 'Escolher foto (opcional)');

    expect(find.text('Escolha uma foto JPG, PNG ou HEIC de até 10 MB.'),
        findsOneWidget);
    expect(_host(tester).photoFile, 'photo-old.png');
    expect(_avatar(tester).photoPath,
        FakeProfilePhotoFiles.pathOf('photo-old.png'));
    await _toastGone(tester);
  });

  testWidgets('a cancelled pick keeps the photo, without a toast (PRF-41)',
      (tester) async {
    await _open(tester, photoFile: 'photo-old.png');
    _photos.nextPick = const Result.success(null);

    await _tap(tester, 'Escolher foto (opcional)');

    expect(_photos.stored, isEmpty);
    expect(_host(tester).photoFile, 'photo-old.png');
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('a picker that cannot open says "Não deu para abrir as fotos."',
      (tester) async {
    await _open(tester);
    _photos.nextPick =
        Result.failure(StorageFailure(code: 'profile.picker_failed'));

    await _tap(tester, 'Escolher foto (opcional)');

    expect(find.text('Não deu para abrir as fotos.'), findsOneWidget);
    expect(_host(tester).photoFile, isNull);
    await _toastGone(tester);
  });

  testWidgets(
      '"Remover foto" shows the initial again and deletes a photo picked '
      'here (PRF-42)', (tester) async {
    await _open(tester);
    await _tap(tester, 'Escolher foto (opcional)');

    await _tap(tester, 'Remover foto');

    expect(_host(tester).photoFile, isNull);
    expect(_avatar(tester).photoPath, isNull);
    expect(find.text('Remover foto'), findsNothing);
    expect(_photos.deleted, ['photo-1.png']);
  });

  testWidgets(
      'replacing a photo picked here deletes its file; the saved photo '
      'stays until the edit is saved (PRF-43)', (tester) async {
    _profiles
      ..displayName = 'Ana'
      ..photoFile = 'photo-saved.png';
    await _open(tester, photoFile: 'photo-saved.png');

    await _tap(tester, 'Escolher foto (opcional)');
    expect(_photos.deleted, isEmpty);
    await _tap(tester, 'Escolher foto (opcional)');

    expect(_host(tester).photoFile, 'photo-2.png');
    expect(_photos.deleted, ['photo-1.png']);

    await _tap(tester, 'Remover foto');
    expect(_photos.deleted, ['photo-1.png', 'photo-2.png']);
  });

  testWidgets(
      'a naipe is the only one selected; tapping it again clears it '
      '(PRF-44)', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);

    await _tap(tester, 'Tenor');
    expect(_host(tester).naipe, Naipe.tenor);
    await _tap(tester, 'Baixo');
    expect(_host(tester).naipe, Naipe.bass);
    expect(
      tester
          .widget<ChoiceTile>(find.widgetWithText(ChoiceTile, 'Tenor'))
          .selected,
      isFalse,
    );
    expect(
      tester
          .getSemantics(find
              .byWidgetPredicate((w) => w is ChoiceTile && w.label == 'Baixo'))
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );

    await _tap(tester, 'Baixo');
    expect(_host(tester).naipe, isNull);
    semantics.dispose();
  });

  testWidgets('renders in the dark theme', (tester) async {
    await _open(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('Nome de exibição'), findsOneWidget);
  });

  testWidgets('360 dp at 130 %: no overflow, every target at least 44 dp',
      (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _open(tester, photoFile: 'photo-old.png');

    expect(tester.takeException(), isNull);
    for (final target in [
      find.widgetWithText(TonalButton, 'Escolher foto (opcional)'),
      find.widgetWithText(TonalButton, 'Remover foto'),
      find.byType(ChoiceTile).first,
      find.byType(TextField),
    ]) {
      expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
    }
  });
}
