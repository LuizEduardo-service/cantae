import 'dart:convert';
import 'dart:io';

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 1 × 1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Future<void> _pump(WidgetTester tester, Widget child, {ThemeData? theme}) =>
    tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    ));

/// Lets a missing file fail to load outside the fake clock.
Future<void> _settleImage(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('avatar_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('ProfileAvatar', () {
    testWidgets('without a photo: the name initial on accentSoft (PRF-04)',
        (tester) async {
      await _pump(tester, const ProfileAvatar(name: 'ana Souza'));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(find.text('A'), findsOneWidget);
      final circle = tester.widget<Container>(find
          .descendant(
            of: find.byType(ProfileAvatar),
            matching: find.byType(Container),
          )
          .first);
      final decoration = circle.decoration! as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(decoration.color, colors.accentSoft);
    });

    testWidgets('without a name: a person glyph', (tester) async {
      await _pump(tester, const ProfileAvatar(name: null));

      expect(find.byIcon(Icons.person_outline), findsOneWidget);
    });

    // Decoding a real file hangs the test binding, so the test drives the
    // Image's own frame and error builders instead.
    testWidgets('with a photo: shows the file once it has a frame (PRF-13)',
        (tester) async {
      final photo = File('${dir.path}/photo-1.png')..writeAsBytesSync(_png);
      await _pump(
        tester,
        ProfileAvatar(name: 'Ana', photoPath: photo.path),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(
        ((image.image as ResizeImage).imageProvider as FileImage).file.path,
        photo.path,
      );
      final context = tester.element(find.byType(Image));
      const loaded = SizedBox(key: ValueKey('loaded'));
      expect(image.frameBuilder!(context, loaded, 0, false), same(loaded));
      expect(image.frameBuilder!(context, loaded, null, false),
          isNot(same(loaded)));
    });

    testWidgets('photo file missing: falls back to the initial (PRF-50)',
        (tester) async {
      await _pump(
        tester,
        ProfileAvatar(name: 'Ana', photoPath: '${dir.path}/gone.png'),
      );
      await _settleImage(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('A'), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      await _pump(
        tester,
        image.errorBuilder!(
          tester.element(find.byType(Image)),
          const PathNotFoundException('gone.png', OSError()),
          null,
        ),
      );
      expect(find.text('A'), findsOneWidget);
    });

    // Regression (phase 3 review): a 10 MB photo was decoded at full size
    // for a 44 dp circle.
    testWidgets('decodes the photo at the circle size, not the full image',
        (tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await _pump(
        tester,
        ProfileAvatar(name: 'Ana', photoPath: '${dir.path}/photo-1.png'),
      );

      final provider = tester.widget<Image>(find.byType(Image)).image;
      expect(provider, isA<ResizeImage>());
      expect(
        (provider as ResizeImage).width,
        (CantaeSpacing.minTouchTarget * 3).toInt(),
      );
    });

    testWidgets('size sets the circle', (tester) async {
      await _pump(tester, const ProfileAvatar(name: 'Ana', size: 72));

      expect(tester.getSize(find.byType(ProfileAvatar)), const Size(72, 72));
    });

    testWidgets('reads as one image labelled with the name', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const ProfileAvatar(name: 'Ana Souza'));

      final node = tester.getSemantics(find.byType(ProfileAvatar));
      expect(node.label, 'Foto de perfil de Ana Souza');
      expect(node.flagsCollection.isImage, isTrue);
      handle.dispose();
    });

    testWidgets('renders under the dark theme with its tokens', (tester) async {
      await _pump(tester, const ProfileAvatar(name: 'Ana'),
          theme: AppTheme.dark);
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<Text>(find.text('A')).style!.color,
        colors.onAccentSoft,
      );
    });

    testWidgets('the initial fits the circle at 130 % font', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, const ProfileAvatar(name: 'Wagner'));

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ProfileAvatar)),
        const Size.square(CantaeSpacing.minTouchTarget),
      );
    });
  });
}
