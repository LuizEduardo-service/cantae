import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/screens/room_master/master_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/listen_toggle.dart';
import 'package:cantae/presentation/widgets/mix_track_row.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';

class _Calls {
  final volumes = <double>[];
  var mutes = 0;
}

Widget _row(
  _Calls calls, {
  Naipe? naipe = Naipe.tenor,
  String label = 'Tenor',
  double volume = 1.0,
  bool muted = false,
  ThemeData? theme,
  Widget? besideVolume,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: MixTrackRow(
            naipe: naipe,
            label: label,
            volume: volume,
            muted: muted,
            onVolumeChanged: calls.volumes.add,
            onMuteToggled: () => calls.mutes++,
            besideVolume: besideVolume,
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadGeistFonts);

  group('MixTrackRow', () {
    testWidgets('a naipe row shows its selo and name', (tester) async {
      await tester.pumpWidget(_row(_Calls()));

      expect(find.byType(VoicePartBadge), findsOneWidget);
      expect(find.text('Tenor'), findsOneWidget);
    });

    testWidgets('the Playback row shows "Playback" and no naipe selo',
        (tester) async {
      await tester.pumpWidget(_row(_Calls(), naipe: null, label: 'Playback'));

      expect(find.text('Playback'), findsOneWidget);
      expect(find.byType(VoicePartBadge), findsNothing);
    });

    testWidgets('dragging the volume reports the new value', (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(_row(calls));

      await tester.drag(find.byType(Slider), const Offset(-2000, 0));
      await tester.pump();

      expect(calls.volumes, isNotEmpty);
      expect(calls.volumes.last, 0.0);
    });

    testWidgets('volume slider reads "Volume do Tenor" with a percent value',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_row(_Calls(), volume: 0.3));

      final node =
          tester.getSemantics(find.bySemanticsLabel('Volume do Tenor'));
      expect(node.value, '30 %');
      handle.dispose();
    });

    testWidgets('one sound button, "Ouvir" or "Mudo", reports its tap',
        (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(_row(calls));

      expect(find.byType(ListenToggle), findsOneWidget);
      expect(find.text('M'), findsNothing);
      expect(find.text('S'), findsNothing);
      await tester.tap(find.text('Ouvir'));
      expect(calls.mutes, 1);

      await tester.pumpWidget(_row(calls, muted: true));
      expect(find.text('Mudo'), findsOneWidget);
      final colors = AppTheme.light.extension<CantaeColors>()!;
      expect(tester.widget<Text>(find.text('Tenor')).style!.color, colors.text2,
          reason: 'a muted track dims its name');
    });

    testWidgets('the sound is announced as a switch, on while heard',
        (tester) async {
      final handle = tester.ensureSemantics();
      for (final muted in [false, true]) {
        await tester.pumpWidget(_row(_Calls(), muted: muted));
        final node = tester.getSemantics(find.bySemanticsLabel('Som de Tenor'));
        expect(node.flagsCollection.isToggled.toBoolOrNull(), !muted);
      }
      handle.dispose();
    });

    for (final (width, scale, below) in [
      (390.0, 1.0, false),
      (320.0, 1.3, false),
      (320.0, 2.0, true),
    ]) {
      testWidgets(
          '$width dp at $scale: the button sits '
          '${below ? 'below' : 'beside'} the whole name', (tester) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
            _row(_Calls(), naipe: Naipe.contralto, label: 'Contralto'));

        expect(tester.takeException(), isNull);
        final name = tester.getRect(find.text('Contralto'));
        final button = tester.getRect(find.byType(ListenToggle));
        expect(button.right, closeTo(width - 20, 1));
        expect(button.height, greaterThanOrEqualTo(48));
        expect(button.top >= name.bottom, below);
        expect(tester.widget<Text>(find.text('Contralto')).maxLines, isNull);
      });
    }

    testWidgets(
        '320 dp at 130 %: a button beside the volume stays 8 dp away from the '
        'sound button and leaves room to drag', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(_row(_Calls(),
          naipe: null,
          label: 'Metrônomo',
          besideVolume: RoomSilenceButton(silenced: true, onPressed: () {})));

      expect(tester.takeException(), isNull);
      expect(find.text('Voltar o áudio'), findsOneWidget);
      final sound = tester.getRect(find.byType(ListenToggle));
      final silence = tester.getRect(find.byType(RoomSilenceButton));
      expect(silence.top - sound.bottom, greaterThanOrEqualTo(8));
      expect(
          tester.getSize(find.byType(Slider)).width, greaterThanOrEqualTo(96));
    });

    testWidgets('renders under the dark theme', (tester) async {
      await tester
          .pumpWidget(_row(_Calls(), muted: true, theme: AppTheme.dark));

      expect(tester.takeException(), isNull);
      expect(find.text('Tenor'), findsOneWidget);
    });
  });
}
