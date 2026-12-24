// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Cantaê';

  @override
  String get naipeSoprano => 'Soprano';

  @override
  String get naipeContralto => 'Contralto';

  @override
  String get naipeTenor => 'Tenor';

  @override
  String get naipeBass => 'Baixo';

  @override
  String get naipeOther => 'Outro naipe';

  @override
  String get naipeNone => 'Nenhum';

  @override
  String get naipeHeading => 'Naipe';

  @override
  String get trackPlayback => 'Playback';

  @override
  String naipeWithDynamics(String naipe, String dynamics) {
    return '$naipe · $dynamics';
  }

  @override
  String get roomCodeLabel => 'Código da sala';

  @override
  String confirmTypeHint(String phrase) {
    return 'Digite $phrase';
  }

  @override
  String get joinRequestAsVisitor => 'quer entrar como Visitante';

  @override
  String get joinRequestAsSinger => 'quer entrar como Cantor';

  @override
  String get reject => 'Recusar';

  @override
  String rejectPerson(String name) {
    return 'Recusar $name';
  }

  @override
  String get approve => 'Aprovar';

  @override
  String approvePerson(String name) {
    return 'Aprovar $name';
  }

  @override
  String get approveAsVisitor => 'Aprovar como visitante';

  @override
  String approvePersonAsVisitor(String name) {
    return 'Aprovar $name como visitante';
  }

  @override
  String get roomFullCount => 'Sala cheia: 8 de 8.';

  @override
  String get lyricCurrentLine => 'Linha atual';

  @override
  String get lyricLineTextHint => 'Texto da linha';

  @override
  String get lyricDynamicsHint => 'Dinâmica (opcional)';

  @override
  String get lyricLineEmpty => 'Linha sem texto';

  @override
  String get done => 'Concluir';

  @override
  String get edit => 'Editar';

  @override
  String get lyricNextIsYours => 'Próxima é sua';

  @override
  String get lyricNext => 'Próxima';

  @override
  String get mixMoreYou => 'mais você';

  @override
  String get mixEven => 'meio a meio';

  @override
  String get mixMoreChoir => 'mais coro';

  @override
  String get mixMyVoice => 'Minha voz';

  @override
  String get mixChoir => 'Coro';

  @override
  String get mixSliderLabel => 'Minha voz e coro';

  @override
  String get mute => 'Mudo';

  @override
  String get solo => 'Solo';

  @override
  String get listen => 'Ouvir';

  @override
  String soundOf(String name) {
    return 'Som de $name';
  }

  @override
  String trackVolume(String track) {
    return 'Volume do $track';
  }

  @override
  String roomNaipeToast(String naipe) {
    return 'Naipe: $naipe';
  }

  @override
  String get roomAudioSilenced => 'Áudio silenciado';

  @override
  String get roomAudioBack => 'Áudio de volta';

  @override
  String get roleVisitor => 'Visitante';

  @override
  String get participantOffline => 'sem rede';

  @override
  String get participantReady => 'pronto';

  @override
  String get participantNoAudio => 'sem áudio';

  @override
  String get participantAskedAudio => 'pediu áudio';

  @override
  String get participantLoading => 'carregando';

  @override
  String get participantFailed => 'falha ao carregar';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get connectionWeak => 'conexão fraca';

  @override
  String refuseAudioFor(String name) {
    return 'Recusar áudio para $name';
  }

  @override
  String get grantAudio => 'Liberar áudio';

  @override
  String grantAudioFor(String name) {
    return 'Liberar áudio para $name';
  }

  @override
  String get passMaster => 'Passar mestre';

  @override
  String nameWithNaipe(String name, String naipe) {
    return '$name, $naipe';
  }

  @override
  String get songPosition => 'Posição da música';

  @override
  String songPositionOf(String position, String duration) {
    return '$position de $duration';
  }

  @override
  String get profilePhoto => 'Foto de perfil';

  @override
  String profilePhotoOf(String name) {
    return 'Foto de perfil de $name';
  }

  @override
  String get roomCodeInstruction =>
      'Mostre este código para quem vai cantar. Ele aparece só nesta tela.';

  @override
  String get roomCodeCopied => 'Código copiado';

  @override
  String roomCodeSpoken(String digits) {
    return 'Código da sala $digits';
  }

  @override
  String get copy => 'Copiar';

  @override
  String get noSongChosen => 'Sem música escolhida';

  @override
  String roomOf(String name) {
    return 'Sala de $name';
  }

  @override
  String roomOfWithSong(String name, String song) {
    return 'Sala de $name, $song';
  }

  @override
  String get searchSongOrAuthor => 'Buscar música ou autor';

  @override
  String get segmentChooseNaipe => 'Escolher naipe';

  @override
  String get segmentIssueNoTarget => 'Escolha o naipe deste trecho.';

  @override
  String get segmentIssueTooShort => 'Trecho curto demais (mínimo 0,5 s).';

  @override
  String segmentIssueDuplicate(String name) {
    return 'Dois trechos para $name. Mude o destino de um deles.';
  }

  @override
  String get invalidTime => 'Tempo inválido.';

  @override
  String get segmentIssueOverlap => 'Trechos sobrepostos';

  @override
  String segmentTarget(String name) {
    return 'Destino: $name';
  }

  @override
  String durationSpoken(String time) {
    return 'Duração $time';
  }

  @override
  String get segmentStart => 'Início';

  @override
  String get segmentEnd => 'Fim';

  @override
  String get stop => 'Parar';

  @override
  String stopSegmentOf(String name) {
    return 'Parar trecho de $name';
  }

  @override
  String listenSegmentOf(String name) {
    return 'Ouvir trecho de $name';
  }

  @override
  String get remove => 'Remover';

  @override
  String removeSegmentOf(String name) {
    return 'Remover trecho de $name';
  }

  @override
  String get tempoTitle => 'Andamento';

  @override
  String get tempoBpmRange => 'Entre 30 e 300';

  @override
  String get tempoBeatsLabel => 'Tempos por compasso';

  @override
  String get tempoBeatsRange => 'Entre 2 e 16';

  @override
  String get tempoAccentOn => 'Com acento';

  @override
  String get tempoAccentOff => 'Sem acento';

  @override
  String get tempoNotSaved => 'Andamento não salvo';

  @override
  String get tempoSave => 'Salvar andamento';

  @override
  String get naipeAll => 'Todos';

  @override
  String handleStartOf(String name) {
    return 'Início de $name';
  }

  @override
  String handleEndOf(String name) {
    return 'Fim de $name';
  }

  @override
  String get soloLeaveRoomFirst => 'Saia da sala para usar o Modo solo.';

  @override
  String roleNoticeNewMaster(String name) {
    return '$name agora é o Mestre.';
  }

  @override
  String get roleNoticeYouAreMaster => 'Você agora é o Mestre.';

  @override
  String get roomIdleClosed => 'A sala fechou depois de 30 min sem atividade.';

  @override
  String get roomEndedByMaster => 'O Mestre encerrou a sala.';

  @override
  String get roomRejoinFailed => 'Não deu para voltar à sala.';

  @override
  String get connectionWeakTitle => 'Conexão fraca';

  @override
  String get statusOffline => '× Sem rede';

  @override
  String get waitingMasterSong => 'Aguardando o Mestre escolher a música';

  @override
  String roomPlayingAt(String name, String time) {
    return 'Sala de $name · tocando $time';
  }

  @override
  String roomPausedAt(String name, String time) {
    return 'Sala de $name · pausado $time';
  }

  @override
  String roomStopped(String name) {
    return 'Sala de $name · parado';
  }

  @override
  String loopRepeating(String start, String end) {
    return 'Repetindo trecho $start–$end';
  }

  @override
  String get roomLoopStartFirst => 'Inicie a música para marcar o loop.';

  @override
  String get masterRoomStartAll => 'Iniciar para todos';

  @override
  String get masterRoomPauseAll => 'Pausar para todos';

  @override
  String get masterRoomResumeAll => 'Continuar para todos';

  @override
  String get masterRoomChooseSongTitle => 'Escolha a música do ensaio';

  @override
  String get masterRoomTrackFailed =>
      'Uma faixa desta música não abre neste aparelho.';

  @override
  String get masterRoomLoadingHere => 'Carregando a música neste aparelho';

  @override
  String masterRoomHandingOver(String name) {
    return 'Passando o mestre para $name…';
  }

  @override
  String get masterRoomClosingSoon => 'A sala fecha em 5 min sem atividade';

  @override
  String get masterRoomNobodyToPass =>
      'Ninguém pode receber agora. Só quem já carregou a música.';

  @override
  String get masterRoomNoTempo => 'Esta música não tem andamento.';

  @override
  String masterRoomWeak(String name) {
    return '$name está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador.';
  }

  @override
  String masterRoomTimeOf(String position, String duration) {
    return '$position de $duration';
  }

  @override
  String masterRoomPlaying(String time) {
    return 'Tocando · $time';
  }

  @override
  String masterRoomPaused(String time) {
    return 'Pausado · $time';
  }

  @override
  String masterRoomReadyCount(int ready, int total) {
    return '$ready de $total prontos';
  }

  @override
  String masterRoomAndMore(String name, int count) {
    return '$name e mais $count';
  }

  @override
  String masterRoomStillLoading(String ready, String who) {
    return '$ready · $who ainda carregando';
  }

  @override
  String masterRoomPersonLeft(String name) {
    return '$name saiu da sala.';
  }

  @override
  String masterRoomAskedAudio(String name) {
    return '$name pediu áudio.';
  }

  @override
  String get masterRoomMetronomeOnAll => 'Metrônomo ligado para todos';

  @override
  String get masterRoomMetronomeOffAll => 'Metrônomo desligado para todos';

  @override
  String get masterRoomPassFailed => 'Não deu para passar o mestre.';

  @override
  String masterRoomPassTitle(String name) {
    return 'Passar mestre para $name?';
  }

  @override
  String masterRoomPassMessage(String name) {
    return '$name passa a controlar a sala. Você continua cantando.';
  }

  @override
  String get masterRoomKeepMaster => 'Continuar como mestre';

  @override
  String get masterRoomEndTitle => 'Encerrar a sala?';

  @override
  String get masterRoomEndMessage => 'Todos saem e o áudio para.';

  @override
  String get masterRoomEndConfirm => 'Encerrar sala';

  @override
  String get masterRoomEnd => 'Encerrar';

  @override
  String masterRoomRequests(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pedidos para entrar',
      one: '1 pedido para entrar',
      zero: '0 pedidos para entrar',
    );
    return '$_temp0';
  }

  @override
  String get masterRoomRequestsTitle => 'Pedidos para entrar';

  @override
  String get masterRoomNoRequests => 'Ninguém pediu para entrar ainda';

  @override
  String masterRoomCode(String code) {
    return 'Sala $code';
  }

  @override
  String get masterRoomChooseSong => 'Escolher música';

  @override
  String get masterRoomChangeSong => 'Trocar música';

  @override
  String get masterRoomChooseOther => 'Escolha outra música para o ensaio.';

  @override
  String get masterRoomPeople => 'Pessoas';

  @override
  String masterRoomInRoom(int count) {
    return 'Na sala · $count de 8';
  }

  @override
  String get masterRoomYou => 'Você';

  @override
  String get masterRoomRoleMaster => 'Mestre';

  @override
  String get masterRoomRoleSinger => 'Cantor';

  @override
  String get masterRoomYourNaipe => 'Seu naipe';

  @override
  String get masterRoomKeepOpen => 'Manter aberta';

  @override
  String singerRoomMasterLine(String name) {
    return 'Mestre: $name';
  }

  @override
  String singerRoomLoopCaption(String loop, String masterLine) {
    return '$loop · $masterLine';
  }

  @override
  String get singerRoomChooseNaipe => 'Escolha seu naipe';

  @override
  String get singerRoomSynced => 'Sincronizado';

  @override
  String get singerRoomAudioGoesOn => 'Seu áudio continua tocando';

  @override
  String get singerRoomAudioPaused => 'Seu áudio está pausado.';

  @override
  String get singerRoomOfflineBody =>
      'A faixa já está no aparelho. Pausas e loops do Mestre chegam quando a rede voltar.';

  @override
  String singerRoomAttempt(int attempt) {
    return 'Reconectando… tentativa $attempt';
  }

  @override
  String get singerRoomReconnect => 'Reconectar agora';

  @override
  String get singerRoomLeaveMessage => 'Seu áudio para.';

  @override
  String get singerRoomRejoinHint =>
      'Peça para entrar de novo ou saia da sala.';

  @override
  String get singerRoomAskAgain => 'Pedir para entrar de novo';

  @override
  String get visitorNoAudio => 'Você está sem áudio';

  @override
  String get visitorRequestSent => 'Pedido enviado';

  @override
  String get visitorAudioGranted => 'Áudio liberado';

  @override
  String get songLoadFailed => 'Não deu para carregar a música.';

  @override
  String get songLoading => 'Carregando a música…';

  @override
  String get visitorOwnSong => 'Você já tem esta música.';

  @override
  String get noSyncedLyrics => 'Esta música não tem letra sincronizada.';

  @override
  String visitorAudioRefused(String name) {
    return '$name não liberou o áudio.';
  }

  @override
  String visitorApproved(String name) {
    return '$name aprovou você como Visitante.';
  }

  @override
  String get saveFailedTryAgain => 'Não deu para salvar. Tente de novo.';

  @override
  String get onboardingLocalTitle => 'Tudo fica neste aparelho';

  @override
  String get onboardingLocalBody =>
      'Você não precisa de conta nem de nuvem. Suas músicas e seu perfil ficam só neste celular, e a sua foto não sai dele.';

  @override
  String get onboardingNameTitle => 'Como o grupo vai te chamar?';

  @override
  String get onboardingRoomsTitle => 'Nas salas';

  @override
  String get showNameInRooms => 'Mostrar meu nome nas salas';

  @override
  String get onboardingRoomsHint =>
      'Desligado, o Mestre vê \"Cantor sem nome\" quando você pede para entrar. Dá para mudar depois no Perfil.';

  @override
  String get continueAction => 'Continuar';

  @override
  String get start => 'Começar';

  @override
  String get back => 'Voltar';

  @override
  String onboardingStep(int step) {
    return 'Passo $step de 3';
  }

  @override
  String get comingSoonTitle => 'Em breve';

  @override
  String get comingSoonBody => 'Essa tela ainda está sendo construída.';

  @override
  String displayNameTooLong(int max) {
    return 'Use até $max caracteres.';
  }

  @override
  String get displayNameSaveFailed => 'Não foi possível salvar o nome.';

  @override
  String get displayNameTitle => 'Como você quer aparecer na sala?';

  @override
  String get displayNameHint =>
      'O Mestre vê esse nome quando você pede para entrar.';

  @override
  String get yourName => 'Seu nome';

  @override
  String get saveName => 'Salvar nome';

  @override
  String get unnamedMaster => 'Mestre sem nome';

  @override
  String get unnamedSinger => 'Cantor sem nome';

  @override
  String get leaveRoomTitle => 'Sair da sala?';

  @override
  String get visitorLeaveBody => 'Você deixa de acompanhar o ensaio.';

  @override
  String get stayInRoom => 'Continuar na sala';

  @override
  String get leaveRoom => 'Sair da sala';

  @override
  String get leave => 'Sair';

  @override
  String get requestAudio => 'Pedir áudio';

  @override
  String get cancelRequest => 'Cancelar pedido';

  @override
  String get audioBack => 'Voltar o áudio';

  @override
  String get silence => 'Silenciar';

  @override
  String get checkWifiAndSpace =>
      'Confira o Wi‑Fi e o espaço livre no aparelho.';

  @override
  String get tryAgain => 'Tentar de novo';

  @override
  String get visitorFooter =>
      'Visitantes acompanham a letra. Só o Mestre controla a sala.';

  @override
  String megabytes(String size) {
    return '$size MB';
  }

  @override
  String get deleteSongTitle => 'Apagar música';

  @override
  String get cannotBeUndone => 'Essa ação não pode ser desfeita.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get deletePermanently => 'Apagar definitivamente';

  @override
  String get deleteSongFailed => 'Não foi possível apagar a música.';

  @override
  String get library => 'Biblioteca';

  @override
  String get songNotFoundTitle => 'Música não encontrada';

  @override
  String get songNotFoundBody =>
      'Essa música não existe mais ou nunca existiu na sua biblioteca.';

  @override
  String get backToLibrary => 'Voltar à Biblioteca';

  @override
  String get songOpenFailedTitle => 'Não foi possível abrir a música';

  @override
  String get songOpenFailedBody =>
      'Verifique sua conexão com o armazenamento e tente de novo.';

  @override
  String get songOriginReceived => 'Recebida';

  @override
  String get songOriginCreated => 'Criada por você';

  @override
  String get songIncompleteSuffix => ' · Incompleta';

  @override
  String get naipesHeading => 'Naipes';

  @override
  String get prepareHeading => 'Preparar';

  @override
  String get cutInStudio => 'Cortar áudio no Studio';

  @override
  String get alignEntries => 'Alinhar entradas';

  @override
  String get syncLyricsNone => 'Sincronizar letra · Letra não sincronizada';

  @override
  String syncLyricsLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linhas',
      one: '1 linha',
      zero: '0 linhas',
    );
    return 'Sincronizar letra · $_temp0';
  }

  @override
  String get rehearsalsHeading => 'Ensaios';

  @override
  String get deleteFailedTitle => 'Não foi possível apagar';

  @override
  String get deleteFromSong => 'Apagar desta música';

  @override
  String get rehearseAlone => 'Ensaiar só';

  @override
  String get rehearseGroup => 'Ensaiar em grupo';

  @override
  String get exportNeedsTrack => 'Adicione uma faixa antes de exportar.';

  @override
  String get exportFailed => 'Não deu para criar o pacote. Tente de novo.';

  @override
  String get exportPreparing => 'Preparando pacote…';

  @override
  String get export => 'Exportar';

  @override
  String get discardCutTitle => 'Descartar corte?';

  @override
  String get discardCutBody =>
      'O áudio e os trechos deste corte serão apagados. As faixas da música não mudam.';

  @override
  String get discard => 'Descartar';

  @override
  String get cutInProgress => 'Você tem um corte em andamento.';

  @override
  String get resumeCut => 'Retomar corte';

  @override
  String get uploadTrack => 'Enviar faixa';

  @override
  String get pastRehearsals => 'Ensaios anteriores';

  @override
  String pastRehearsalsCount(int count) {
    return 'Ensaios anteriores ($count)';
  }

  @override
  String get songNameEmpty => 'Informe o nome da música.';

  @override
  String get useUpTo80 => 'Use até 80 caracteres.';

  @override
  String get trackFileUnsupported =>
      'Este arquivo não é um áudio aceito (MP3, M4A ou WAV).';

  @override
  String get trackFileTooLarge => 'Arquivo maior que 100 MB.';

  @override
  String get pickerFailed => 'Não foi possível abrir os arquivos.';

  @override
  String get naipeNameEmpty => 'Informe o nome do naipe.';

  @override
  String get useUpTo24 => 'Use até 24 caracteres.';

  @override
  String get naipeNameReserved => 'Esse nome é de um naipe padrão.';

  @override
  String get naipeNameDuplicate => 'Já existe um naipe com esse nome.';

  @override
  String get fileReadFailed => 'Não foi possível ler este arquivo.';

  @override
  String get songSaveFailed =>
      'Não foi possível salvar a música. Tente de novo.';

  @override
  String get customNaipeLimit => 'Até 4 naipes extras por música.';

  @override
  String get addNaipe => 'Adicionar naipe';

  @override
  String get existingNaipes => 'Naipes já criados';

  @override
  String addNamed(String name) {
    return 'Adicionar $name';
  }

  @override
  String get newNaipe => 'Novo naipe';

  @override
  String get createNaipe => 'Criar naipe';

  @override
  String get discardChangesTitle => 'Descartar alterações?';

  @override
  String get discardChangesBody =>
      'As mudanças nesta música ainda não foram salvas.';

  @override
  String get keepEditing => 'Continuar editando';

  @override
  String get discardChanges => 'Descartar alterações';

  @override
  String get songLoadFailedTitle => 'Não foi possível carregar a música';

  @override
  String get songUnreadable => 'A música não pôde ser lida neste aparelho.';

  @override
  String get saveSong => 'Salvar música';

  @override
  String get newSong => 'Nova música';

  @override
  String get tracksTitle => 'Faixas';

  @override
  String get readOnly => 'Só leitura';

  @override
  String get readOnlyReceivedBody =>
      'Músicas recebidas de uma sala não podem ter as faixas trocadas.';

  @override
  String get nameLabel => 'Nome';

  @override
  String get authorOptional => 'Autor (opcional)';

  @override
  String get filesUnavailable => 'Arquivos indisponíveis';

  @override
  String get songNotSaved => 'Música não salva';

  @override
  String get checkingFile => 'Conferindo arquivo…';

  @override
  String get noTrack => 'Sem faixa';

  @override
  String get trackSaved => 'Faixa salva';

  @override
  String fileWithSize(String name, String size) {
    return '$name · $size';
  }

  @override
  String replaceTrackOfTitle(String name) {
    return 'Trocar a faixa de $name?';
  }

  @override
  String get replaceTrackBody =>
      'A faixa nova entra com atraso zero quando você salvar.';

  @override
  String get replaceTrack => 'Trocar faixa';

  @override
  String removeTrackOfTitle(String name) {
    return 'Remover a faixa de $name?';
  }

  @override
  String get removeTrackBody => 'A faixa sai desta música quando você salvar.';

  @override
  String get removeTrack => 'Remover faixa';

  @override
  String dropNaipeTitle(String name) {
    return 'Tirar $name desta música?';
  }

  @override
  String get dropNaipeBody =>
      'A faixa deste naipe sai da música quando você salvar. O naipe continua disponível para outras músicas.';

  @override
  String get dropNaipe => 'Tirar naipe';

  @override
  String get playbackOptional => 'Playback (opcional)';

  @override
  String get chooseFile => 'Escolher arquivo';

  @override
  String chooseFileOf(String name) {
    return 'Escolher arquivo de $name';
  }

  @override
  String get replace => 'Trocar';

  @override
  String replaceTrackOf(String name) {
    return 'Trocar faixa de $name';
  }

  @override
  String removeTrackOf(String name) {
    return 'Remover faixa de $name';
  }

  @override
  String dropNaipeOf(String name) {
    return 'Tirar $name desta música';
  }

  @override
  String get lyricsUnsavedBody => 'A letra editada ainda não foi salva.';

  @override
  String get lyricsSaved => 'Letra salva';

  @override
  String get lyricsOpenFailedTitle => 'Não foi possível abrir a letra';

  @override
  String get songUnreadableTryAgain =>
      'A música não pôde ser lida neste aparelho. Tente de novo.';

  @override
  String get stopListening => 'Parar de ouvir';

  @override
  String get listenWithLyrics => 'Ouvir com a letra';

  @override
  String get noTracksToListenTitle => 'Sem faixas para ouvir';

  @override
  String get noTracksToListenBody =>
      'Cadastre e alinhe as faixas desta música para marcar os tempos. Você já pode digitar a letra.';

  @override
  String get alignTracks => 'Alinhar faixas';

  @override
  String get listenFailedTitle => 'Não foi possível ouvir';

  @override
  String get saveFailedTitle => 'Não foi possível salvar';

  @override
  String get noLinesTitle => 'Nenhuma linha ainda';

  @override
  String get noLinesBody =>
      'Acrescente as linhas da letra para marcar o tempo de cada uma.';

  @override
  String get addLine => 'Acrescentar linha';

  @override
  String get saveLyrics => 'Salvar letra';

  @override
  String get lyricsTitle => 'Letra';

  @override
  String get markRefused => 'Marcação recusada';

  @override
  String get markNow => 'Marcar agora';

  @override
  String get pause => 'Pausar';

  @override
  String get allLinesMarked => 'Todas as linhas marcadas';

  @override
  String nextLine(String text) {
    return 'Próxima: $text';
  }

  @override
  String get lyricsPlayFailed =>
      'Não foi possível tocar as faixas desta música.';

  @override
  String get markBeforePrevious => 'Esse momento vem antes da linha anterior.';

  @override
  String get lyricsSaveFailed => 'Não foi possível salvar a letra.';

  @override
  String get delaysUnsavedBody => 'Os atrasos editados ainda não foram salvos.';

  @override
  String get delaysSaved => 'Atrasos salvos';

  @override
  String get noTracksTitle => 'Sem faixas';

  @override
  String get noTracksAlignBody =>
      'Grave ou envie pelo menos uma faixa antes de alinhar entradas.';

  @override
  String get audioLoadFailedTitle => 'Não foi possível carregar o áudio';

  @override
  String get checkTrackFiles =>
      'Verifique os arquivos das faixas e tente de novo.';

  @override
  String get alignIntro =>
      'Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste.';

  @override
  String get testSegment => 'Testar trecho';

  @override
  String get testSegmentHint => 'As ondas acima mostram este trecho.';

  @override
  String get delay => 'Atraso';

  @override
  String delayOf(String name) {
    return 'Atraso de $name';
  }

  @override
  String trackTime(String position, String duration) {
    return '$position / $duration';
  }

  @override
  String trackEntersIn(String time) {
    return 'entra em $time';
  }

  @override
  String trackTimeOf(String name, String position, String duration) {
    return 'Tempo de $name: $position de $duration';
  }

  @override
  String trackPositionOf(String name, String position) {
    return 'Tempo de $name: $position';
  }

  @override
  String trackEntersOf(String name, String time) {
    return 'Tempo de $name: entra em $time';
  }

  @override
  String get listenInLoop => 'Ouvir em loop';

  @override
  String get saveDelays => 'Salvar atrasos';

  @override
  String get delaysSaveFailed => 'Não foi possível salvar os atrasos.';

  @override
  String get studioUnreadable =>
      'Não deu para ler este áudio. Use MP3, M4A ou WAV.';

  @override
  String get studioTooLarge => 'Este áudio é grande demais para o Studio.';

  @override
  String get studioNoSpace => 'Falta espaço no celular para extrair as faixas.';

  @override
  String get leaveStudioTitle => 'Sair do Studio?';

  @override
  String get leaveStudioBody =>
      'Guarde o rascunho para continuar o corte depois.';

  @override
  String get keepDraft => 'Guardar rascunho';

  @override
  String get discardDraft => 'Descartar rascunho';

  @override
  String get discardDraftTitle => 'Descartar rascunho?';

  @override
  String get discardDraftBody =>
      'Os trechos deste corte serão apagados. A música não muda.';

  @override
  String get overlapTitle => 'Há trechos sobrepostos';

  @override
  String get overlapBody => 'Parte do áudio vai entrar em mais de uma faixa.';

  @override
  String get extractAnyway => 'Extrair assim mesmo';

  @override
  String get replaceTracksTitle => 'Substituir faixas?';

  @override
  String replaceTracksBody(String names) {
    return 'Estes naipes já têm faixa: $names. As faixas novas entram no lugar delas.';
  }

  @override
  String get replaceTracks => 'Substituir faixas';

  @override
  String get songFallback => 'Música';

  @override
  String get readingAudio => 'Lendo o áudio…';

  @override
  String get noAudioTitle => 'Nenhum áudio ainda';

  @override
  String get noAudioBody => 'Importe o áudio com os naipes em sequência.';

  @override
  String get importAudio => 'Importar áudio';

  @override
  String get audioUnavailableTitle => 'Áudio indisponível';

  @override
  String get audioUnavailableBody =>
      'O áudio deste corte não está mais disponível.';

  @override
  String get importOtherAudio => 'Importar outro áudio';

  @override
  String get extractTracks => 'Extrair faixas';

  @override
  String get cancelExtraction => 'Cancelar extração';

  @override
  String get studioTitle => 'Studio';

  @override
  String durationLabel(String time) {
    return 'Duração $time';
  }

  @override
  String get waveformFailed => 'Não deu para desenhar a forma de onda.';

  @override
  String get segmentsHeading => 'Trechos';

  @override
  String get addSegment => 'Adicionar trecho';

  @override
  String get maxSegments => 'Máximo de 16 trechos.';

  @override
  String get extractingTracks => 'Extraindo faixas…';

  @override
  String extractingSegment(String name, int percent) {
    return '$name: $percent %';
  }

  @override
  String get segmentTargetTitle => 'Destino do trecho';

  @override
  String get noTrackCreated => 'Nenhuma faixa foi criada.';

  @override
  String get tracksCreated => 'Faixas criadas';

  @override
  String get segmentsFailed => 'Trechos que falharam';

  @override
  String get sourceFileQuestion => 'O que fazer com o arquivo-fonte?';

  @override
  String get keepSourceForLater => 'Guardar para recortar depois';

  @override
  String get deleteSourceFile => 'Apagar arquivo-fonte';

  @override
  String get loopEndBeforeStart =>
      'O fim do trecho precisa vir depois do início.';

  @override
  String get metronomeFailed => 'Não foi possível preparar o metrônomo.';

  @override
  String get tempoSaveFailed => 'Não foi possível salvar o andamento.';

  @override
  String get soloSubtitle => 'Modo solo';

  @override
  String get tempoSaved => 'Andamento salvo';

  @override
  String get playFailedTitle => 'Não foi possível tocar';

  @override
  String get pausedOtherAudio => 'Música pausada: outro áudio começou';

  @override
  String get pausedHeadphones => 'Música pausada: fone desconectado';

  @override
  String get worksOffline => 'Funciona offline';

  @override
  String get songNoTracksTitle => 'Esta música ainda não tem faixas';

  @override
  String get songNoTracksBody =>
      'Envie ao menos uma faixa para ensaiar esta música.';

  @override
  String get noSyncedLyricsYet =>
      'Esta música ainda não tem letra sincronizada';

  @override
  String get mixByNaipe => 'Mix por naipe';

  @override
  String get metronome => 'Metrônomo';

  @override
  String tempoSummary(int bpm, int beats) {
    return '$bpm BPM · $beats tempos';
  }

  @override
  String get adjustTempo => 'Ajustar andamento';

  @override
  String get loopRefused => 'Trecho recusado';

  @override
  String get metronomeOff => 'Metrônomo desligado';

  @override
  String get receivedNoTempo =>
      'Música recebida: só quem criou pode definir o andamento.';

  @override
  String get play => 'Tocar';

  @override
  String metronomeBpm(int bpm) {
    return 'Metrônomo ♩ $bpm';
  }

  @override
  String get loopOff => 'Desligar loop';

  @override
  String get markLoopEnd => 'Marcar fim do loop';

  @override
  String get markLoopStart => 'Marcar início do loop';

  @override
  String get keepBoth => 'Manter as duas';

  @override
  String get ignoreThePackage => 'Ignorar o pacote';

  @override
  String get replaceMine => 'Substituir a minha';

  @override
  String get packageIntact => '✓ Pacote íntegro';

  @override
  String get alreadyHaveSong => 'Você já tem esta música';

  @override
  String get yourVersion => 'Sua versão';

  @override
  String get fromPackage => 'Do pacote';

  @override
  String get replaceWarning =>
      'Suas faixas, alinhamento e letra desta música serão trocados pelos do pacote.';

  @override
  String get chooseOption => 'Escolha uma opção';

  @override
  String get importAsCopy => 'Importar como cópia';

  @override
  String get ignorePackage => 'Ignorar pacote';

  @override
  String get replaceMySong => 'Substituir minha música';

  @override
  String get noVersion => 'Sem versão';

  @override
  String versionLabel(String version) {
    return 'Versão $version';
  }

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count faixas',
      one: '1 faixa',
      zero: '0 faixas',
    );
    return '$_temp0';
  }

  @override
  String lineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linhas',
      one: '1 linha',
      zero: '0 linhas',
    );
    return '$_temp0';
  }

  @override
  String get pickerOpenFailed => 'Não deu para abrir o seletor de arquivos.';

  @override
  String get songImported => 'Música importada.';

  @override
  String get packageIgnored => 'Pacote ignorado.';

  @override
  String get songReplaced => 'Música substituída.';

  @override
  String get importFailedTryAgain =>
      'Não deu para importar a música. Tente de novo.';

  @override
  String get importFailedTitle => 'Não deu para importar';

  @override
  String get packageNewer => 'Este pacote é de uma versão mais nova do Cantaê.';

  @override
  String get packageCorrupt => 'Este pacote está corrompido ou foi alterado.';

  @override
  String get chooseOtherPackage => 'Escolher outro pacote';

  @override
  String get verifyingPackage => 'Verificando pacote…';

  @override
  String get historyLoadErrorTitle => 'Não foi possível carregar os ensaios';

  @override
  String get historyLoadErrorBody =>
      'Os ensaios não puderam ser lidos neste aparelho.';

  @override
  String get historyDeleteAllTitle => 'Apagar todos os ensaios?';

  @override
  String get historyDeleteSongTitle => 'Apagar os ensaios desta música?';

  @override
  String get historyDeleteAllBody =>
      'Os ensaios de todas as músicas deste aparelho vão sumir. Isso não pode ser desfeito.';

  @override
  String historyDeleteSongBody(String song) {
    return 'Os ensaios de \"$song\" vão sumir. Isso não pode ser desfeito.';
  }

  @override
  String get historyDeleteAllAction => 'Apagar todos';

  @override
  String get historyDeleteSongAction => 'Apagar ensaios';

  @override
  String get historyDeleted => 'Ensaios apagados';

  @override
  String get historySubtitle => 'Registrados só neste aparelho.';

  @override
  String get historyDeleteErrorTitle => 'Ensaios não apagados';

  @override
  String get historyEmptyTitle => 'Nenhum ensaio registrado ainda';

  @override
  String get historyEmptyBody =>
      'Ensaios no Modo solo com pelo menos 1 minuto de música tocando aparecem aqui.';

  @override
  String get rehearseNow => 'Ensaiar agora';

  @override
  String get deleteAll => 'Apagar tudo';

  @override
  String get historyStatRehearsals => 'ensaios';

  @override
  String get historyStatTime => 'tempo';

  @override
  String get historyStatLoops => 'loops';

  @override
  String loopCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count loops',
      one: '1 loop',
      zero: 'sem loops',
    );
    return '$_temp0';
  }

  @override
  String get deleteRehearsalsFailed => 'Não foi possível apagar os ensaios.';

  @override
  String get personalExportFailed =>
      'Não deu para exportar seus dados. Tente de novo.';

  @override
  String get eraseAllTitle => 'Apagar tudo deste aparelho?';

  @override
  String get eraseAllBody =>
      'Seu perfil, suas músicas e tudo que o Cantaê guardou neste aparelho vão sumir. Não dá para desfazer.';

  @override
  String get eraseLastTitle => 'Última confirmação';

  @override
  String get eraseLastBody =>
      'Isto some deste aparelho:\n• Perfil e foto\n• Preferências\n• Músicas e faixas\n• Letras\n• Histórico de ensaios\n• Temporários';

  @override
  String get eraseConfirmWord => 'APAGAR';

  @override
  String get eraseFailed => 'Não deu para apagar tudo. Tente de novo.';

  @override
  String get profile => 'Perfil';

  @override
  String get yourDataTitle => 'Seus dados';

  @override
  String get calculating => 'Calculando…';

  @override
  String get storageError => 'Não deu para calcular o espaço.';

  @override
  String get storageUsed => 'Espaço usado';

  @override
  String get storageTracks => 'Faixas de áudio';

  @override
  String get storageDatabase => 'Letras e histórico';

  @override
  String get storagePhoto => 'Foto';

  @override
  String get storageTemp => 'Temporários';

  @override
  String get erasing => 'Apagando…';

  @override
  String get eraseEverything => 'Apagar perfil e tudo deste aparelho';

  @override
  String get exporting => 'Exportando…';

  @override
  String get exportMyData => 'Exportar meus dados';

  @override
  String get naipeMezzoSoprano => 'Mezzo-soprano';

  @override
  String get naipeBaritone => 'Barítono';

  @override
  String get songIncomplete => 'Incompleta';

  @override
  String get standardNaipesHeading => 'Naipes padrão';

  @override
  String naipeOfLine(String name) {
    return 'Naipe: $name';
  }

  @override
  String naipeDivision(String naipe, int number) {
    return '$naipe $number';
  }

  @override
  String get divideNaipe => 'Dividir em 1 e 2';

  @override
  String divideNaipeOf(String naipe) {
    return 'Dividir $naipe em 1 e 2';
  }

  @override
  String get joinDivisions => 'Juntar divisões';

  @override
  String joinDivisionsOf(String naipe) {
    return 'Juntar as divisões de $naipe';
  }

  @override
  String naipeDividedAnnouncement(String naipe) {
    return '$naipe dividido em 1 e 2.';
  }

  @override
  String divisionsJoinedAnnouncement(String naipe) {
    return '$naipe sem divisões.';
  }

  @override
  String get changeNaipe => 'Trocar';

  @override
  String changeNaipeOf(String naipe) {
    return 'Trocar naipe, agora $naipe';
  }

  @override
  String get naipeOptionsShown => 'Escolha o naipe.';

  @override
  String get rehearseTitle => 'Ensaiar';

  @override
  String get rehearseIntro =>
      'Ensaie com o grupo no mesmo Wi‑Fi. Cada um ouve o próprio naipe no fone.';

  @override
  String get roomsOnWifi => 'Salas neste Wi‑Fi';

  @override
  String get rehearseRoomHint =>
      'Toque numa sala e digite o código que aparece na tela do Mestre.';

  @override
  String get joinWithCode => 'Entrar com código';

  @override
  String get createRoom => 'Criar sala';

  @override
  String get searchingRooms => 'Procurando…';

  @override
  String get noRoomsTitle => 'Nenhuma sala neste Wi‑Fi';

  @override
  String get noRoomsMessage => 'Confira se você está no mesmo Wi‑Fi do Mestre.';

  @override
  String get noRoomsMessageIos =>
      'Confira se você está no mesmo Wi‑Fi do Mestre. Se você negou o acesso à rede local, libere nos ajustes.';

  @override
  String get searchAgain => 'Procurar de novo';

  @override
  String get noLocalNetworkTitle => 'Sem acesso à rede local';

  @override
  String get noLocalNetworkMessage =>
      'Libere o acesso à rede local para o Cantaê nos ajustes do aparelho.';

  @override
  String get openSettings => 'Abrir ajustes';

  @override
  String get libraryImport => 'Importar';

  @override
  String get libraryLoadErrorTitle =>
      'Não foi possível carregar sua biblioteca';

  @override
  String get libraryLoadErrorMessage =>
      'Verifique o armazenamento do aparelho e tente de novo.';

  @override
  String get libraryEmptyTitle => 'Nenhuma música ainda';

  @override
  String get libraryEmptyMessage =>
      'Cadastre sua primeira música ou importe um pacote .cantae para começar.';

  @override
  String get libraryCreateFirstSong => 'Cadastrar primeira música';

  @override
  String get libraryOpenPackage => 'Abrir pacote .cantae';

  @override
  String get libraryNearbyRehearsal => 'Tem ensaio rolando por perto?';

  @override
  String get libraryJoinRoom => 'Entrar em sala';

  @override
  String get libraryFilterAll => 'Todas';

  @override
  String get libraryFilterCreated => 'Criadas';

  @override
  String get libraryFilterReceived => 'Recebidas';

  @override
  String librarySongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count músicas',
      one: '1 música',
      zero: '0 músicas',
    );
    return '$_temp0';
  }

  @override
  String get librarySortName => 'Nome (A-Z)';

  @override
  String get librarySortLastRehearsed => 'Último ensaio';

  @override
  String get libraryNothingFound => 'Nada encontrado';

  @override
  String libraryNothingFoundFor(String query) {
    return 'Nada encontrado para \"$query\"';
  }

  @override
  String get libraryClearSearch => 'Limpar busca';

  @override
  String get profilePhotosOpenFailed => 'Não deu para abrir as fotos.';

  @override
  String get profilePhotoInvalid =>
      'Escolha uma foto JPG, PNG ou HEIC de até 10 MB.';

  @override
  String get profilePhotoStoreFailed =>
      'Não deu para guardar a foto. Tente de novo.';

  @override
  String get profileChoosePhoto => 'Escolher foto (opcional)';

  @override
  String get profileRemovePhoto => 'Remover foto';

  @override
  String get profileDisplayName => 'Nome de exibição';

  @override
  String get profileNameHint => 'Digite seu nome para continuar.';

  @override
  String get profileDefaultNaipe => 'Naipe padrão (opcional)';

  @override
  String get profileLoading => 'Carregando seu perfil…';

  @override
  String get profileLoadError => 'Não deu para abrir seu perfil.';

  @override
  String get profileThemeLight => 'Claro';

  @override
  String get profileThemeDark => 'Escuro';

  @override
  String get profileThemeSystem => 'Sistema';

  @override
  String get profileThemeLightHelp => 'Fundo claro sempre.';

  @override
  String get profileThemeDarkHelp =>
      'Fundo escuro, bom para ensaiar com pouca luz.';

  @override
  String get profileThemeSystemHelp => 'Segue o tema do celular.';

  @override
  String get profileThemeLightApplied => 'Tema claro aplicado.';

  @override
  String get profileThemeDarkApplied => 'Tema escuro aplicado.';

  @override
  String get profileThemeSystemApplied => 'Tema do sistema aplicado.';

  @override
  String get profileNameShown => 'Meu nome visível nas salas.';

  @override
  String get profileNameHidden => 'Meu nome oculto nas salas.';

  @override
  String get profileAppearance => 'Aparência';

  @override
  String get profileInRoomsShow => 'Nas salas, mostrar';

  @override
  String get profileMyName => 'Meu nome';

  @override
  String get profilePrivacy => 'Privacidade e exclusão';

  @override
  String profilePrivacyWithSize(String size) {
    return 'Privacidade e exclusão, $size';
  }

  @override
  String get profileNoDefaultNaipe => 'Sem naipe padrão';

  @override
  String get profileSaved => 'Perfil salvo.';

  @override
  String get profileEditTitle => 'Editar perfil';

  @override
  String get profileSave => 'Salvar perfil';

  @override
  String get songChoiceReadError => 'Não foi possível ler a biblioteca.';

  @override
  String get songChoiceEmpty =>
      'Sua biblioteca ainda não tem músicas. A sala funciona sem música.';

  @override
  String get songChoiceTitle => 'Música da sala';

  @override
  String get songChoiceNone => 'Sem música';

  @override
  String songChoiceRowLabel(String title, String subtitle) {
    return '$title, $subtitle';
  }

  @override
  String get roomCreateEndTitle => 'Encerrar sala?';

  @override
  String get roomCreateEndMessage =>
      'Quem está na sala ou pedindo para entrar vai sair dela.';

  @override
  String get roomCreateEnd => 'Encerrar sala';

  @override
  String get roomCreateFailedTitle => 'Não foi possível criar a sala.';

  @override
  String get roomCreateFailedMessage =>
      'Confira se o Wi‑Fi está ligado e tente de novo.';

  @override
  String get roomCreateVisible => 'Visível neste Wi‑Fi';

  @override
  String get roomCreateStart => 'Começar a conduzir';

  @override
  String get roomCreateGenerating => 'Gerando código';

  @override
  String get roomCreateNoSong => 'Nenhuma música escolhida';

  @override
  String get roomCreateChooseSong => 'Escolher música';

  @override
  String get roomCreateChangeSong => 'Trocar música';

  @override
  String get roomCreateNobodyAsked => 'Ninguém pediu para entrar ainda';

  @override
  String roomCreateAsking(int count) {
    return 'Pedindo para entrar · $count';
  }

  @override
  String roomCreateInRoom(int count) {
    return 'Na sala · $count de 8';
  }

  @override
  String get roomCreateYou => 'Você';

  @override
  String get roomCreateMaster => 'Mestre';

  @override
  String get roomCreateSinger => 'Cantor';

  @override
  String get roomCreateSongSection => 'Música';

  @override
  String get roomCreateChange => 'Trocar';

  @override
  String get roomJoinTitle => 'Entrar em sala';

  @override
  String get roomJoinHint => 'Digite o código que aparece na tela do Mestre.';

  @override
  String roomJoinHintMaster(String master) {
    return 'Digite o código que aparece na tela de $master.';
  }

  @override
  String get roomJoinAs => 'Entrar como';

  @override
  String get roomJoinSinger => 'Cantor';

  @override
  String get roomJoinVisitorNote =>
      'Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar.';

  @override
  String get roomJoinEnter => 'Entrar';

  @override
  String get roomJoinTheMaster => 'o Mestre';

  @override
  String get roomJoinSearching => 'Procurando salas…';

  @override
  String roomJoinAwaitingTitle(String master) {
    return 'Aguardando $master aprovar';
  }

  @override
  String get roomJoinAwaitingMessage => 'O pedido aparece na tela do Mestre.';

  @override
  String get roomJoinCodeNotFoundTitle => 'Código não encontrado';

  @override
  String get roomJoinCodeNotFoundMessage =>
      'Confira o código na tela do Mestre.';

  @override
  String get roomJoinTypeAgain => 'Digitar de novo';

  @override
  String get roomJoinRejectedTitle => 'Entrada recusada';

  @override
  String roomJoinRejectedMessage(String master) {
    return '$master não aprovou a entrada.';
  }

  @override
  String get roomJoinOtherRoom => 'Escolher outra sala';

  @override
  String get roomJoinFullTitle => 'Sala cheia (8 de 8)';

  @override
  String get roomJoinFullMessage => 'A sala já tem o máximo de pessoas.';

  @override
  String get roomJoinVersionTitle => 'Versão do app incompatível';

  @override
  String get roomJoinVersionMessage => 'Atualize o Cantaê nos dois aparelhos.';

  @override
  String get roomJoinExpiredTitle => 'O Mestre não respondeu';

  @override
  String get roomJoinExpiredMessage => 'O pedido passou do tempo sem resposta.';

  @override
  String get roomJoinLostTitle => 'Não foi possível falar com a sala';

  @override
  String get roomJoinLostMessage => 'Confira o Wi‑Fi e tente de novo.';

  @override
  String get roomJoinMasterChangedTitle => 'A sala mudou de Mestre';

  @override
  String get roomJoinMasterChangedMessage => 'Peça para entrar de novo.';

  @override
  String get roomJoinAskAgain => 'Pedir para entrar de novo';
}
