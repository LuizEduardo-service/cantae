import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/profile/profile_rules.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (PRF-23..25, PRF-40):
// - a photo that is not JPG, JPEG, PNG or HEIC is accepted;
// - an accepted extension is refused because of its letter case;
// - a file name with no extension, or with the extension only in the middle
//   ("foto.png.pdf"), is accepted;
// - a photo of exactly 10 MB is refused, or one byte more is accepted;
// - the refusal carries a code other than `profile.photo-invalid`;
// - a profile with "Meu nome" off still hands its name to the room;
// - a profile with "Meu nome" on hands no name, or a name it never saved.
String? _photoError(String fileName, int sizeBytes) =>
    checkPhoto(fileName: fileName, sizeBytes: sizeBytes)
        .when(success: (_) => null, failure: (f) => f.code);

void main() {
  group('checkPhoto (PRF-40)', () {
    test('JPG, JPEG, PNG and HEIC are accepted in any letter case', () {
      for (final name in [
        'ana.jpg',
        'ana.jpeg',
        'ana.png',
        'ana.heic',
        'ANA.JPG',
        'Ana.Jpeg',
        'ana.PNG',
        'ana.HeIc',
      ]) {
        expect(_photoError(name, 1024), isNull, reason: name);
      }
    });

    test('other types are refused with profile.photo-invalid', () {
      for (final name in ['ana.pdf', 'ana.gif', 'ana.webp', 'ana.png.pdf']) {
        expect(_photoError(name, 1024), 'profile.photo-invalid', reason: name);
      }
    });

    test('a name without an extension is refused', () {
      expect(_photoError('ana', 1024), 'profile.photo-invalid');
      expect(_photoError('png', 1024), 'profile.photo-invalid');
      expect(_photoError('ana.', 1024), 'profile.photo-invalid');
    });

    test('exactly 10 MB is accepted; one byte more is refused', () {
      expect(photoMaxSizeBytes, 10 * 1024 * 1024);
      expect(_photoError('ana.png', photoMaxSizeBytes), isNull);
      expect(
        _photoError('ana.png', photoMaxSizeBytes + 1),
        'profile.photo-invalid',
      );
    });
  });

  group('roomIdentity (PRF-23..25)', () {
    test('"Meu nome" on hands the saved name to the room', () {
      const profile = LocalProfile(deviceId: 'd', displayName: 'Ana Souza');
      final identity = roomIdentity(profile);
      expect(identity, isA<NamedRoomIdentity>());
      expect((identity as NamedRoomIdentity).name, 'Ana Souza');
    });

    test('"Meu nome" off hides the name', () {
      const profile = LocalProfile(
        deviceId: 'd',
        displayName: 'Ana Souza',
        showNameInRooms: false,
      );
      expect(roomIdentity(profile), isA<HiddenRoomIdentity>());
    });

    test('a profile with no saved name never hands a name', () {
      expect(
        roomIdentity(const LocalProfile(deviceId: 'd')),
        isA<HiddenRoomIdentity>(),
      );
    });
  });
}
