import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';

/// What the Biblioteca says after a room closed on its own ("O Mestre
/// encerrou a sala.", "Não deu para voltar à sala."). The room screen sets
/// it while leaving; a toast there could vanish with the closing screen.
final roomExitNoticeProvider = StateProvider<String?>((ref) => null);

/// "A sala fechou depois de 30 min sem atividade." (CTL-29).
String get roomIdleClosedNotice => l10nPtBr.roomIdleClosed;

/// What the room screen that opens after "Passar mestre" says: "Você agora
/// é o Mestre." on the new master, "Pedro agora é o Mestre." on the old
/// one (CTL-37). Set while the roles swap; the screen shows it as a toast.
final roomRoleNoticeProvider = StateProvider<String?>((ref) => null);
