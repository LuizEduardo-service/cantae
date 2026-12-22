import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// The app has one language, so without a delegate (a bare `MaterialApp` in
/// a widget test) the pt-BR texts are still the right ones. The real app
/// registers the delegate (`test/presentation/l10n/l10n_test.dart`).
final AppLocalizations l10nPtBr = lookupAppLocalizations(const Locale('pt'));

extension L10nContext on BuildContext {
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ?? l10nPtBr;
}

/// Texts for notifiers, which have no `BuildContext`. Plain classes take an
/// optional `AppLocalizations` that defaults to [l10nPtBr].
final l10nProvider = Provider<AppLocalizations>((ref) => l10nPtBr);
