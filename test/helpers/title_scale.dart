import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/cantae_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The font size a page title reaches at [scale] through
/// `CantaeScaffold(title:)`, as on the Biblioteca: the capped growth every
/// page title follows (UI_SPEC: titles up to 1.6×).
Future<double> scaffoldTitleSize(WidgetTester tester, double scale) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: const CantaeScaffold(title: 'Biblioteca', body: SizedBox()),
    ),
  ));
  return renderedFontSize(tester, find.text('Biblioteca'));
}

/// The font size [finder]'s text is drawn at, after the text scaler.
double renderedFontSize(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
}
