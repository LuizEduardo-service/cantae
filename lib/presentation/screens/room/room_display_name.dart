import '../../../domain/entities/local_profile.dart';
import '../../../domain/profile/profile_rules.dart';

/// The name a room gets from this device (PRF-23..25): the saved name with
/// "Meu nome" on, otherwise "Mestre sem nome" for the master (the room
/// reads "Sala de Mestre sem nome") or "Cantor sem nome" for a request.
/// Only the name is sent; the photo stays on the device (PRF-26).
String roomDisplayName(LocalProfile profile, {required bool asMaster}) =>
    switch (roomIdentity(profile)) {
      NamedRoomIdentity(:final name) => name,
      HiddenRoomIdentity() => asMaster ? 'Mestre sem nome' : 'Cantor sem nome',
    };
