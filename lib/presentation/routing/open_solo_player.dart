import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import '../providers/active_room_notifier.dart';
import '../widgets/toast.dart';

/// Opens the Modo solo for [songId], unless this device is in a room: the
/// room owns the audio engine, so a toast says to leave it first (REH-71).
void openSoloPlayer(BuildContext context, WidgetRef ref, String songId) {
  if (ref.read(activeRoomProvider) != null) {
    Toast.show(context, context.l10n.soloLeaveRoomFirst);
    return;
  }
  context.goNamed('solo-player', pathParameters: {'id': songId});
}
