import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the Biblioteca says after a room closed on its own ("O Mestre
/// encerrou a sala.", "Não deu para voltar à sala."). The room screen sets
/// it while leaving; a toast there could vanish with the closing screen.
final roomExitNoticeProvider = StateProvider<String?>((ref) => null);
