// The real app speaks pt-BR, its own texts and Material's (L10N-01, 02).
import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/l10n/app_localizations.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/profile_fakes.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('the real app is in pt-BR with its and Material\'s texts',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      localProfileRepositoryProvider.overrideWith(
        (ref) => DriftLocalProfileRepository(db, newId: () => 'ana-phone'),
      ),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
      initialProfileProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
    await tester.pump();

    final context = tester.element(find.byType(Navigator).first);
    // Flutter's 'pt' is Brazilian Portuguese; Portugal is 'pt_PT'.
    expect(Localizations.localeOf(context), const Locale('pt'));
    expect(AppLocalizations.of(context).appTitle, 'Cantaê');
    expect(MaterialLocalizations.of(context).backButtonTooltip, 'Voltar');

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.supportedLocales, [const Locale('pt')]);
  });
}
