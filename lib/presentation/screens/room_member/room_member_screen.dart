import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/active_room_notifier.dart';
import '../room_singer/singer_room_screen.dart';
import '../room_visitor/visitor_room_screen.dart';

/// The `room-member` route: the Tela do Visitante for a person the master
/// admitted as Visitante, else the Tela do Cantor (VIS-05, VIS-07). A
/// Cantor request approved as Visitante switches here when the master's
/// access message arrives, with no new navigation (VIS-06).
class RoomMemberScreen extends ConsumerStatefulWidget {
  const RoomMemberScreen({super.key});

  @override
  ConsumerState<RoomMemberScreen> createState() => _RoomMemberScreenState();
}

class _RoomMemberScreenState extends ConsumerState<RoomMemberScreen> {
  /// The last role seen: once the room is gone, the open screen stays to
  /// take the person to the Biblioteca with its own notice.
  bool _visitor = false;

  @override
  Widget build(BuildContext context) {
    final member = ref.watch(activeRoomProvider)?.member;
    if (member == null) return _screen(_visitor);
    return StreamBuilder<bool>(
      stream: member.view.map((v) => v.visitor).distinct(),
      initialData: member.current.visitor,
      builder: (context, visitor) => _screen(_visitor = visitor.data!),
    );
  }

  Widget _screen(bool visitor) =>
      visitor ? const VisitorRoomScreen() : const SingerRoomScreen();
}
