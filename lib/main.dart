import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'domain/entities/local_profile.dart';
import 'infrastructure/audio/background_audio_bootstrap.dart';
import 'infrastructure/studio/studio_bootstrap.dart';
import 'l10n/app_localizations.dart';
import 'presentation/providers/background_audio_providers.dart';
import 'presentation/providers/profile_notifier.dart';
import 'presentation/providers/room_providers.dart';
import 'presentation/routing/app_router.dart';
import 'presentation/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before any screen plays (BGA-01/02); never throws (BGA-18).
  final audio = await bootstrapBackgroundAudio();
  // Before the Studio can extract (STU-60); never throws.
  await bootstrapStudio();
  final container = await bootstrapContainer([
    playbackRemoteProvider.overrideWithValue(audio.remote),
    audioInterruptionsProvider.overrideWithValue(audio.interruptions),
  ]);
  runApp(UncontrolledProviderScope(
    container: container,
    child: const CantaeApp(),
  ));
}

/// The app's container with the profile already read, through the app's
/// one database, so the saved theme and route show on the first frame
/// (PRF-18). The override reads [saved] lazily: it is set before anything
/// watches it. Tests pass their database in [overrides].
Future<ProviderContainer> bootstrapContainer(List<Override> overrides) async {
  LocalProfile? saved;
  final container = ProviderContainer(overrides: [
    ...overrides,
    initialProfileProvider.overrideWith((ref) => saved),
  ]);
  saved = (await container.read(localProfileRepositoryProvider).load())
      .when(success: (p) => p, failure: (_) => null);
  return container;
}

class CantaeApp extends ConsumerWidget {
  const CantaeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final choice = ref.watch(
      profileProvider.select((p) => p.valueOrNull?.themeChoice),
    );

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (choice) {
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark => ThemeMode.dark,
        ThemeChoice.system || null => AppTheme.defaultThemeMode,
      },
      routerConfig: router,
      // Flutter's 'pt' is Brazilian Portuguese, Material's texts included.
      locale: const Locale('pt'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
    );
  }
}
