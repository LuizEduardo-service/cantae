import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _named = AsyncData(LocalProfile(deviceId: 'd', displayName: 'Ana'));
const _unnamed = AsyncData(LocalProfile(deviceId: 'd'));

void main() {
  group('redirectFor (PRF-01/02/33)', () {
    test('no name: every route goes to the onboarding', () {
      for (final location in [
        '/',
        '/songs/abc',
        '/room/join',
        '/profile',
        '/profile/data',
      ]) {
        expect(redirectFor(_unnamed, location), '/onboarding',
            reason: location);
      }
    });

    test('no name: the onboarding itself stays (no loop)', () {
      expect(redirectFor(_unnamed, '/onboarding'), isNull);
    });

    test('a blank name counts as no name', () {
      expect(
        redirectFor(
          const AsyncData(LocalProfile(deviceId: 'd', displayName: '')),
          '/',
        ),
        '/onboarding',
      );
    });

    test('named: the onboarding sends to the Biblioteca', () {
      expect(redirectFor(_named, '/onboarding'), '/');
    });

    test('named: other routes stay', () {
      expect(redirectFor(_named, '/'), isNull);
      expect(redirectFor(_named, '/profile/data'), isNull);
    });

    test('still loading: no redirect', () {
      expect(redirectFor(const AsyncLoading<LocalProfile>(), '/'), isNull);
      expect(
        redirectFor(const AsyncLoading<LocalProfile>(), '/onboarding'),
        isNull,
      );
    });

    test('read error: no redirect, so no loop and no onboarding', () {
      final error = AsyncError<LocalProfile>(
        StorageFailure(code: 'local_profile_read_failed'),
        StackTrace.empty,
      );
      expect(redirectFor(error, '/'), isNull);
      expect(redirectFor(error, '/onboarding'), isNull);
    });
  });
}
