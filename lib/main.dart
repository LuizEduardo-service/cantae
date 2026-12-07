import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'domain/entities/local_profile.dart';
import 'infrastructure/audio/background_audio_bootstrap.dart';
import 'presentation/providers/background_audio_providers.dart';
import 'presentation/providers/profile_notifier.dart';
import 'presentation/providers/room_providers.dart';
import 'presentation/routing/app_router.dart';
import 'presentation/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before any screen plays (BGA-01/02); never throws (BGA-18).
  final audio = await bootstrapBackgroundAudio();
  // The profile is read before the first frame, through the app's one
  // database, so the saved theme and route show at once (PRF-18). The
  // override reads [saved] lazily: it is set before anything watches it.
  LocalProfile? saved;
  final container = ProviderContainer(overrides: [
    playbackRemoteProvider.overrideWithValue(audio.remote),
    audioInterruptionsProvider.overrideWithValue(audio.interruptions),
    initialProfileProvider.overrideWith((ref) => saved),
  ]);
  saved = (await container.read(localProfileRepositoryProvider).load())
      .when(success: (p) => p, failure: (_) => null);
  runApp(UncontrolledProviderScope(
    container: container,
    child: const CantaeApp(),
  ));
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
      title: 'Cantaê',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (choice) {
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark => ThemeMode.dark,
        ThemeChoice.system || null => AppTheme.defaultThemeMode,
      },
      routerConfig: router,
    );
  }
}
