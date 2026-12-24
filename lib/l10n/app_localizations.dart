import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('pt')];

  /// App name, shown by the system (task switcher).
  ///
  /// In pt, this message translates to:
  /// **'Cantaê'**
  String get appTitle;

  /// No description provided for @naipeSoprano.
  ///
  /// In pt, this message translates to:
  /// **'Soprano'**
  String get naipeSoprano;

  /// No description provided for @naipeContralto.
  ///
  /// In pt, this message translates to:
  /// **'Contralto'**
  String get naipeContralto;

  /// No description provided for @naipeTenor.
  ///
  /// In pt, this message translates to:
  /// **'Tenor'**
  String get naipeTenor;

  /// No description provided for @naipeBass.
  ///
  /// In pt, this message translates to:
  /// **'Baixo'**
  String get naipeBass;

  /// No description provided for @naipeOther.
  ///
  /// In pt, this message translates to:
  /// **'Outro naipe'**
  String get naipeOther;

  /// No description provided for @naipeNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum'**
  String get naipeNone;

  /// No description provided for @naipeHeading.
  ///
  /// In pt, this message translates to:
  /// **'Naipe'**
  String get naipeHeading;

  /// No description provided for @trackPlayback.
  ///
  /// In pt, this message translates to:
  /// **'Playback'**
  String get trackPlayback;

  /// No description provided for @naipeWithDynamics.
  ///
  /// In pt, this message translates to:
  /// **'{naipe} · {dynamics}'**
  String naipeWithDynamics(String naipe, String dynamics);

  /// No description provided for @roomCodeLabel.
  ///
  /// In pt, this message translates to:
  /// **'Código da sala'**
  String get roomCodeLabel;

  /// No description provided for @confirmTypeHint.
  ///
  /// In pt, this message translates to:
  /// **'Digite {phrase}'**
  String confirmTypeHint(String phrase);

  /// No description provided for @joinRequestAsVisitor.
  ///
  /// In pt, this message translates to:
  /// **'quer entrar como Visitante'**
  String get joinRequestAsVisitor;

  /// No description provided for @joinRequestAsSinger.
  ///
  /// In pt, this message translates to:
  /// **'quer entrar como Cantor'**
  String get joinRequestAsSinger;

  /// No description provided for @reject.
  ///
  /// In pt, this message translates to:
  /// **'Recusar'**
  String get reject;

  /// No description provided for @rejectPerson.
  ///
  /// In pt, this message translates to:
  /// **'Recusar {name}'**
  String rejectPerson(String name);

  /// No description provided for @approve.
  ///
  /// In pt, this message translates to:
  /// **'Aprovar'**
  String get approve;

  /// No description provided for @approvePerson.
  ///
  /// In pt, this message translates to:
  /// **'Aprovar {name}'**
  String approvePerson(String name);

  /// No description provided for @approveAsVisitor.
  ///
  /// In pt, this message translates to:
  /// **'Aprovar como visitante'**
  String get approveAsVisitor;

  /// No description provided for @approvePersonAsVisitor.
  ///
  /// In pt, this message translates to:
  /// **'Aprovar {name} como visitante'**
  String approvePersonAsVisitor(String name);

  /// No description provided for @roomFullCount.
  ///
  /// In pt, this message translates to:
  /// **'Sala cheia: 8 de 8.'**
  String get roomFullCount;

  /// No description provided for @lyricCurrentLine.
  ///
  /// In pt, this message translates to:
  /// **'Linha atual'**
  String get lyricCurrentLine;

  /// No description provided for @lyricLineTextHint.
  ///
  /// In pt, this message translates to:
  /// **'Texto da linha'**
  String get lyricLineTextHint;

  /// No description provided for @lyricDynamicsHint.
  ///
  /// In pt, this message translates to:
  /// **'Dinâmica (opcional)'**
  String get lyricDynamicsHint;

  /// No description provided for @lyricLineEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Linha sem texto'**
  String get lyricLineEmpty;

  /// No description provided for @done.
  ///
  /// In pt, this message translates to:
  /// **'Concluir'**
  String get done;

  /// No description provided for @edit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get edit;

  /// No description provided for @lyricNextIsYours.
  ///
  /// In pt, this message translates to:
  /// **'Próxima é sua'**
  String get lyricNextIsYours;

  /// No description provided for @lyricNext.
  ///
  /// In pt, this message translates to:
  /// **'Próxima'**
  String get lyricNext;

  /// No description provided for @mixMoreYou.
  ///
  /// In pt, this message translates to:
  /// **'mais você'**
  String get mixMoreYou;

  /// No description provided for @mixEven.
  ///
  /// In pt, this message translates to:
  /// **'meio a meio'**
  String get mixEven;

  /// No description provided for @mixMoreChoir.
  ///
  /// In pt, this message translates to:
  /// **'mais coro'**
  String get mixMoreChoir;

  /// No description provided for @mixMyVoice.
  ///
  /// In pt, this message translates to:
  /// **'Minha voz'**
  String get mixMyVoice;

  /// No description provided for @mixChoir.
  ///
  /// In pt, this message translates to:
  /// **'Coro'**
  String get mixChoir;

  /// No description provided for @mixSliderLabel.
  ///
  /// In pt, this message translates to:
  /// **'Minha voz e coro'**
  String get mixSliderLabel;

  /// No description provided for @mute.
  ///
  /// In pt, this message translates to:
  /// **'Mudo'**
  String get mute;

  /// No description provided for @solo.
  ///
  /// In pt, this message translates to:
  /// **'Solo'**
  String get solo;

  /// No description provided for @listen.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir'**
  String get listen;

  /// No description provided for @soundOf.
  ///
  /// In pt, this message translates to:
  /// **'Som de {name}'**
  String soundOf(String name);

  /// No description provided for @trackVolume.
  ///
  /// In pt, this message translates to:
  /// **'Volume do {track}'**
  String trackVolume(String track);

  /// No description provided for @roomNaipeToast.
  ///
  /// In pt, this message translates to:
  /// **'Naipe: {naipe}'**
  String roomNaipeToast(String naipe);

  /// No description provided for @roomAudioSilenced.
  ///
  /// In pt, this message translates to:
  /// **'Áudio silenciado'**
  String get roomAudioSilenced;

  /// No description provided for @roomAudioBack.
  ///
  /// In pt, this message translates to:
  /// **'Áudio de volta'**
  String get roomAudioBack;

  /// No description provided for @roleVisitor.
  ///
  /// In pt, this message translates to:
  /// **'Visitante'**
  String get roleVisitor;

  /// No description provided for @participantOffline.
  ///
  /// In pt, this message translates to:
  /// **'sem rede'**
  String get participantOffline;

  /// No description provided for @participantReady.
  ///
  /// In pt, this message translates to:
  /// **'pronto'**
  String get participantReady;

  /// No description provided for @participantNoAudio.
  ///
  /// In pt, this message translates to:
  /// **'sem áudio'**
  String get participantNoAudio;

  /// No description provided for @participantAskedAudio.
  ///
  /// In pt, this message translates to:
  /// **'pediu áudio'**
  String get participantAskedAudio;

  /// No description provided for @participantLoading.
  ///
  /// In pt, this message translates to:
  /// **'carregando'**
  String get participantLoading;

  /// No description provided for @participantFailed.
  ///
  /// In pt, this message translates to:
  /// **'falha ao carregar'**
  String get participantFailed;

  /// No description provided for @latencyMs.
  ///
  /// In pt, this message translates to:
  /// **'{ms} ms'**
  String latencyMs(int ms);

  /// No description provided for @connectionWeak.
  ///
  /// In pt, this message translates to:
  /// **'conexão fraca'**
  String get connectionWeak;

  /// No description provided for @refuseAudioFor.
  ///
  /// In pt, this message translates to:
  /// **'Recusar áudio para {name}'**
  String refuseAudioFor(String name);

  /// No description provided for @grantAudio.
  ///
  /// In pt, this message translates to:
  /// **'Liberar áudio'**
  String get grantAudio;

  /// No description provided for @grantAudioFor.
  ///
  /// In pt, this message translates to:
  /// **'Liberar áudio para {name}'**
  String grantAudioFor(String name);

  /// No description provided for @passMaster.
  ///
  /// In pt, this message translates to:
  /// **'Passar mestre'**
  String get passMaster;

  /// No description provided for @nameWithNaipe.
  ///
  /// In pt, this message translates to:
  /// **'{name}, {naipe}'**
  String nameWithNaipe(String name, String naipe);

  /// No description provided for @songPosition.
  ///
  /// In pt, this message translates to:
  /// **'Posição da música'**
  String get songPosition;

  /// Screen reader value of the position bar when its times are hidden, e.g. 0:52 de 2:58.
  ///
  /// In pt, this message translates to:
  /// **'{position} de {duration}'**
  String songPositionOf(String position, String duration);

  /// No description provided for @profilePhoto.
  ///
  /// In pt, this message translates to:
  /// **'Foto de perfil'**
  String get profilePhoto;

  /// No description provided for @profilePhotoOf.
  ///
  /// In pt, this message translates to:
  /// **'Foto de perfil de {name}'**
  String profilePhotoOf(String name);

  /// No description provided for @roomCodeInstruction.
  ///
  /// In pt, this message translates to:
  /// **'Mostre este código para quem vai cantar. Ele aparece só nesta tela.'**
  String get roomCodeInstruction;

  /// No description provided for @roomCodeCopied.
  ///
  /// In pt, this message translates to:
  /// **'Código copiado'**
  String get roomCodeCopied;

  /// No description provided for @roomCodeSpoken.
  ///
  /// In pt, this message translates to:
  /// **'Código da sala {digits}'**
  String roomCodeSpoken(String digits);

  /// No description provided for @copy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get copy;

  /// No description provided for @noSongChosen.
  ///
  /// In pt, this message translates to:
  /// **'Sem música escolhida'**
  String get noSongChosen;

  /// No description provided for @roomOf.
  ///
  /// In pt, this message translates to:
  /// **'Sala de {name}'**
  String roomOf(String name);

  /// No description provided for @roomOfWithSong.
  ///
  /// In pt, this message translates to:
  /// **'Sala de {name}, {song}'**
  String roomOfWithSong(String name, String song);

  /// No description provided for @searchSongOrAuthor.
  ///
  /// In pt, this message translates to:
  /// **'Buscar música ou autor'**
  String get searchSongOrAuthor;

  /// No description provided for @segmentChooseNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Escolher naipe'**
  String get segmentChooseNaipe;

  /// No description provided for @segmentIssueNoTarget.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o naipe deste trecho.'**
  String get segmentIssueNoTarget;

  /// No description provided for @segmentIssueTooShort.
  ///
  /// In pt, this message translates to:
  /// **'Trecho curto demais (mínimo 0,5 s).'**
  String get segmentIssueTooShort;

  /// No description provided for @segmentIssueDuplicate.
  ///
  /// In pt, this message translates to:
  /// **'Dois trechos para {name}. Mude o destino de um deles.'**
  String segmentIssueDuplicate(String name);

  /// No description provided for @invalidTime.
  ///
  /// In pt, this message translates to:
  /// **'Tempo inválido.'**
  String get invalidTime;

  /// No description provided for @segmentIssueOverlap.
  ///
  /// In pt, this message translates to:
  /// **'Trechos sobrepostos'**
  String get segmentIssueOverlap;

  /// No description provided for @segmentTarget.
  ///
  /// In pt, this message translates to:
  /// **'Destino: {name}'**
  String segmentTarget(String name);

  /// No description provided for @durationSpoken.
  ///
  /// In pt, this message translates to:
  /// **'Duração {time}'**
  String durationSpoken(String time);

  /// No description provided for @segmentStart.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get segmentStart;

  /// No description provided for @segmentEnd.
  ///
  /// In pt, this message translates to:
  /// **'Fim'**
  String get segmentEnd;

  /// No description provided for @stop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get stop;

  /// No description provided for @stopSegmentOf.
  ///
  /// In pt, this message translates to:
  /// **'Parar trecho de {name}'**
  String stopSegmentOf(String name);

  /// No description provided for @listenSegmentOf.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir trecho de {name}'**
  String listenSegmentOf(String name);

  /// No description provided for @remove.
  ///
  /// In pt, this message translates to:
  /// **'Remover'**
  String get remove;

  /// No description provided for @removeSegmentOf.
  ///
  /// In pt, this message translates to:
  /// **'Remover trecho de {name}'**
  String removeSegmentOf(String name);

  /// No description provided for @tempoTitle.
  ///
  /// In pt, this message translates to:
  /// **'Andamento'**
  String get tempoTitle;

  /// No description provided for @tempoBpmRange.
  ///
  /// In pt, this message translates to:
  /// **'Entre 30 e 300'**
  String get tempoBpmRange;

  /// No description provided for @tempoBeatsLabel.
  ///
  /// In pt, this message translates to:
  /// **'Tempos por compasso'**
  String get tempoBeatsLabel;

  /// No description provided for @tempoBeatsRange.
  ///
  /// In pt, this message translates to:
  /// **'Entre 2 e 16'**
  String get tempoBeatsRange;

  /// No description provided for @tempoAccentOn.
  ///
  /// In pt, this message translates to:
  /// **'Com acento'**
  String get tempoAccentOn;

  /// No description provided for @tempoAccentOff.
  ///
  /// In pt, this message translates to:
  /// **'Sem acento'**
  String get tempoAccentOff;

  /// No description provided for @tempoNotSaved.
  ///
  /// In pt, this message translates to:
  /// **'Andamento não salvo'**
  String get tempoNotSaved;

  /// No description provided for @tempoSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar andamento'**
  String get tempoSave;

  /// No description provided for @naipeAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos'**
  String get naipeAll;

  /// No description provided for @handleStartOf.
  ///
  /// In pt, this message translates to:
  /// **'Início de {name}'**
  String handleStartOf(String name);

  /// No description provided for @handleEndOf.
  ///
  /// In pt, this message translates to:
  /// **'Fim de {name}'**
  String handleEndOf(String name);

  /// No description provided for @soloLeaveRoomFirst.
  ///
  /// In pt, this message translates to:
  /// **'Saia da sala para usar o Modo solo.'**
  String get soloLeaveRoomFirst;

  /// No description provided for @roleNoticeNewMaster.
  ///
  /// In pt, this message translates to:
  /// **'{name} agora é o Mestre.'**
  String roleNoticeNewMaster(String name);

  /// No description provided for @roleNoticeYouAreMaster.
  ///
  /// In pt, this message translates to:
  /// **'Você agora é o Mestre.'**
  String get roleNoticeYouAreMaster;

  /// No description provided for @roomIdleClosed.
  ///
  /// In pt, this message translates to:
  /// **'A sala fechou depois de 30 min sem atividade.'**
  String get roomIdleClosed;

  /// No description provided for @roomEndedByMaster.
  ///
  /// In pt, this message translates to:
  /// **'O Mestre encerrou a sala.'**
  String get roomEndedByMaster;

  /// No description provided for @roomRejoinFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para voltar à sala.'**
  String get roomRejoinFailed;

  /// No description provided for @connectionWeakTitle.
  ///
  /// In pt, this message translates to:
  /// **'Conexão fraca'**
  String get connectionWeakTitle;

  /// No description provided for @statusOffline.
  ///
  /// In pt, this message translates to:
  /// **'× Sem rede'**
  String get statusOffline;

  /// No description provided for @waitingMasterSong.
  ///
  /// In pt, this message translates to:
  /// **'Aguardando o Mestre escolher a música'**
  String get waitingMasterSong;

  /// No description provided for @roomPlayingAt.
  ///
  /// In pt, this message translates to:
  /// **'Sala de {name} · tocando {time}'**
  String roomPlayingAt(String name, String time);

  /// No description provided for @roomPausedAt.
  ///
  /// In pt, this message translates to:
  /// **'Sala de {name} · pausado {time}'**
  String roomPausedAt(String name, String time);

  /// No description provided for @roomStopped.
  ///
  /// In pt, this message translates to:
  /// **'Sala de {name} · parado'**
  String roomStopped(String name);

  /// No description provided for @loopRepeating.
  ///
  /// In pt, this message translates to:
  /// **'Repetindo trecho {start}–{end}'**
  String loopRepeating(String start, String end);

  /// Why the master's loop button is off: the room is not playing.
  ///
  /// In pt, this message translates to:
  /// **'Inicie a música para marcar o loop.'**
  String get roomLoopStartFirst;

  /// No description provided for @masterRoomStartAll.
  ///
  /// In pt, this message translates to:
  /// **'Iniciar para todos'**
  String get masterRoomStartAll;

  /// No description provided for @masterRoomPauseAll.
  ///
  /// In pt, this message translates to:
  /// **'Pausar para todos'**
  String get masterRoomPauseAll;

  /// No description provided for @masterRoomResumeAll.
  ///
  /// In pt, this message translates to:
  /// **'Continuar para todos'**
  String get masterRoomResumeAll;

  /// Sala do Mestre title without a song; also why the start is off.
  ///
  /// In pt, this message translates to:
  /// **'Escolha a música do ensaio'**
  String get masterRoomChooseSongTitle;

  /// No description provided for @masterRoomTrackFailed.
  ///
  /// In pt, this message translates to:
  /// **'Uma faixa desta música não abre neste aparelho.'**
  String get masterRoomTrackFailed;

  /// No description provided for @masterRoomLoadingHere.
  ///
  /// In pt, this message translates to:
  /// **'Carregando a música neste aparelho'**
  String get masterRoomLoadingHere;

  /// No description provided for @masterRoomHandingOver.
  ///
  /// In pt, this message translates to:
  /// **'Passando o mestre para {name}…'**
  String masterRoomHandingOver(String name);

  /// No description provided for @masterRoomClosingSoon.
  ///
  /// In pt, this message translates to:
  /// **'A sala fecha em 5 min sem atividade'**
  String get masterRoomClosingSoon;

  /// No description provided for @masterRoomNobodyToPass.
  ///
  /// In pt, this message translates to:
  /// **'Ninguém pode receber agora. Só quem já carregou a música.'**
  String get masterRoomNobodyToPass;

  /// No description provided for @masterRoomNoTempo.
  ///
  /// In pt, this message translates to:
  /// **'Esta música não tem andamento.'**
  String get masterRoomNoTempo;

  /// No description provided for @masterRoomWeak.
  ///
  /// In pt, this message translates to:
  /// **'{name} está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador.'**
  String masterRoomWeak(String name);

  /// Room position and song length, e.g. 0:52 de 2:58.
  ///
  /// In pt, this message translates to:
  /// **'{position} de {duration}'**
  String masterRoomTimeOf(String position, String duration);

  /// No description provided for @masterRoomPlaying.
  ///
  /// In pt, this message translates to:
  /// **'Tocando · {time}'**
  String masterRoomPlaying(String time);

  /// No description provided for @masterRoomPaused.
  ///
  /// In pt, this message translates to:
  /// **'Pausado · {time}'**
  String masterRoomPaused(String time);

  /// No description provided for @masterRoomReadyCount.
  ///
  /// In pt, this message translates to:
  /// **'{ready} de {total} prontos'**
  String masterRoomReadyCount(int ready, int total);

  /// No description provided for @masterRoomAndMore.
  ///
  /// In pt, this message translates to:
  /// **'{name} e mais {count}'**
  String masterRoomAndMore(String name, int count);

  /// No description provided for @masterRoomStillLoading.
  ///
  /// In pt, this message translates to:
  /// **'{ready} · {who} ainda carregando'**
  String masterRoomStillLoading(String ready, String who);

  /// No description provided for @masterRoomPersonLeft.
  ///
  /// In pt, this message translates to:
  /// **'{name} saiu da sala.'**
  String masterRoomPersonLeft(String name);

  /// No description provided for @masterRoomAskedAudio.
  ///
  /// In pt, this message translates to:
  /// **'{name} pediu áudio.'**
  String masterRoomAskedAudio(String name);

  /// No description provided for @masterRoomMetronomeOnAll.
  ///
  /// In pt, this message translates to:
  /// **'Metrônomo ligado para todos'**
  String get masterRoomMetronomeOnAll;

  /// No description provided for @masterRoomMetronomeOffAll.
  ///
  /// In pt, this message translates to:
  /// **'Metrônomo desligado para todos'**
  String get masterRoomMetronomeOffAll;

  /// No description provided for @masterRoomPassFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para passar o mestre.'**
  String get masterRoomPassFailed;

  /// No description provided for @masterRoomPassTitle.
  ///
  /// In pt, this message translates to:
  /// **'Passar mestre para {name}?'**
  String masterRoomPassTitle(String name);

  /// No description provided for @masterRoomPassMessage.
  ///
  /// In pt, this message translates to:
  /// **'{name} passa a controlar a sala. Você continua cantando.'**
  String masterRoomPassMessage(String name);

  /// No description provided for @masterRoomKeepMaster.
  ///
  /// In pt, this message translates to:
  /// **'Continuar como mestre'**
  String get masterRoomKeepMaster;

  /// No description provided for @masterRoomEndTitle.
  ///
  /// In pt, this message translates to:
  /// **'Encerrar a sala?'**
  String get masterRoomEndTitle;

  /// No description provided for @masterRoomEndMessage.
  ///
  /// In pt, this message translates to:
  /// **'Todos saem e o áudio para.'**
  String get masterRoomEndMessage;

  /// No description provided for @masterRoomEndConfirm.
  ///
  /// In pt, this message translates to:
  /// **'Encerrar sala'**
  String get masterRoomEndConfirm;

  /// No description provided for @masterRoomEnd.
  ///
  /// In pt, this message translates to:
  /// **'Encerrar'**
  String get masterRoomEnd;

  /// Button that opens the join requests sheet.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{0 pedidos para entrar} =1{1 pedido para entrar} other{{count} pedidos para entrar}}'**
  String masterRoomRequests(int count);

  /// No description provided for @masterRoomRequestsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Pedidos para entrar'**
  String get masterRoomRequestsTitle;

  /// No description provided for @masterRoomNoRequests.
  ///
  /// In pt, this message translates to:
  /// **'Ninguém pediu para entrar ainda'**
  String get masterRoomNoRequests;

  /// Sala do Mestre top line; the code shows in Geist Mono.
  ///
  /// In pt, this message translates to:
  /// **'Sala {code}'**
  String masterRoomCode(String code);

  /// No description provided for @masterRoomChooseSong.
  ///
  /// In pt, this message translates to:
  /// **'Escolher música'**
  String get masterRoomChooseSong;

  /// No description provided for @masterRoomChangeSong.
  ///
  /// In pt, this message translates to:
  /// **'Trocar música'**
  String get masterRoomChangeSong;

  /// No description provided for @masterRoomChooseOther.
  ///
  /// In pt, this message translates to:
  /// **'Escolha outra música para o ensaio.'**
  String get masterRoomChooseOther;

  /// No description provided for @masterRoomPeople.
  ///
  /// In pt, this message translates to:
  /// **'Pessoas'**
  String get masterRoomPeople;

  /// No description provided for @masterRoomInRoom.
  ///
  /// In pt, this message translates to:
  /// **'Na sala · {count} de 8'**
  String masterRoomInRoom(int count);

  /// No description provided for @masterRoomYou.
  ///
  /// In pt, this message translates to:
  /// **'Você'**
  String get masterRoomYou;

  /// No description provided for @masterRoomRoleMaster.
  ///
  /// In pt, this message translates to:
  /// **'Mestre'**
  String get masterRoomRoleMaster;

  /// No description provided for @masterRoomRoleSinger.
  ///
  /// In pt, this message translates to:
  /// **'Cantor'**
  String get masterRoomRoleSinger;

  /// No description provided for @masterRoomYourNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Seu naipe'**
  String get masterRoomYourNaipe;

  /// No description provided for @masterRoomKeepOpen.
  ///
  /// In pt, this message translates to:
  /// **'Manter aberta'**
  String get masterRoomKeepOpen;

  /// No description provided for @singerRoomMasterLine.
  ///
  /// In pt, this message translates to:
  /// **'Mestre: {name}'**
  String singerRoomMasterLine(String name);

  /// The room loop caption with who repeats it: Repetindo trecho 0:41–1:12 · Mestre: Marina.
  ///
  /// In pt, this message translates to:
  /// **'{loop} · {masterLine}'**
  String singerRoomLoopCaption(String loop, String masterLine);

  /// No description provided for @singerRoomChooseNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Escolha seu naipe'**
  String get singerRoomChooseNaipe;

  /// No description provided for @singerRoomSynced.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizado'**
  String get singerRoomSynced;

  /// No description provided for @singerRoomAudioGoesOn.
  ///
  /// In pt, this message translates to:
  /// **'Seu áudio continua tocando'**
  String get singerRoomAudioGoesOn;

  /// No description provided for @singerRoomAudioPaused.
  ///
  /// In pt, this message translates to:
  /// **'Seu áudio está pausado.'**
  String get singerRoomAudioPaused;

  /// No description provided for @singerRoomOfflineBody.
  ///
  /// In pt, this message translates to:
  /// **'A faixa já está no aparelho. Pausas e loops do Mestre chegam quando a rede voltar.'**
  String get singerRoomOfflineBody;

  /// No description provided for @singerRoomAttempt.
  ///
  /// In pt, this message translates to:
  /// **'Reconectando… tentativa {attempt}'**
  String singerRoomAttempt(int attempt);

  /// No description provided for @singerRoomReconnect.
  ///
  /// In pt, this message translates to:
  /// **'Reconectar agora'**
  String get singerRoomReconnect;

  /// No description provided for @singerRoomLeaveMessage.
  ///
  /// In pt, this message translates to:
  /// **'Seu áudio para.'**
  String get singerRoomLeaveMessage;

  /// No description provided for @singerRoomRejoinHint.
  ///
  /// In pt, this message translates to:
  /// **'Peça para entrar de novo ou saia da sala.'**
  String get singerRoomRejoinHint;

  /// No description provided for @singerRoomAskAgain.
  ///
  /// In pt, this message translates to:
  /// **'Pedir para entrar de novo'**
  String get singerRoomAskAgain;

  /// No description provided for @visitorNoAudio.
  ///
  /// In pt, this message translates to:
  /// **'Você está sem áudio'**
  String get visitorNoAudio;

  /// No description provided for @visitorRequestSent.
  ///
  /// In pt, this message translates to:
  /// **'Pedido enviado'**
  String get visitorRequestSent;

  /// No description provided for @visitorAudioGranted.
  ///
  /// In pt, this message translates to:
  /// **'Áudio liberado'**
  String get visitorAudioGranted;

  /// No description provided for @songLoadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para carregar a música.'**
  String get songLoadFailed;

  /// No description provided for @songLoading.
  ///
  /// In pt, this message translates to:
  /// **'Carregando a música…'**
  String get songLoading;

  /// No description provided for @visitorOwnSong.
  ///
  /// In pt, this message translates to:
  /// **'Você já tem esta música.'**
  String get visitorOwnSong;

  /// No description provided for @noSyncedLyrics.
  ///
  /// In pt, this message translates to:
  /// **'Esta música não tem letra sincronizada.'**
  String get noSyncedLyrics;

  /// No description provided for @visitorAudioRefused.
  ///
  /// In pt, this message translates to:
  /// **'{name} não liberou o áudio.'**
  String visitorAudioRefused(String name);

  /// No description provided for @visitorApproved.
  ///
  /// In pt, this message translates to:
  /// **'{name} aprovou você como Visitante.'**
  String visitorApproved(String name);

  /// No description provided for @saveFailedTryAgain.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para salvar. Tente de novo.'**
  String get saveFailedTryAgain;

  /// No description provided for @onboardingLocalTitle.
  ///
  /// In pt, this message translates to:
  /// **'Tudo fica neste aparelho'**
  String get onboardingLocalTitle;

  /// No description provided for @onboardingLocalBody.
  ///
  /// In pt, this message translates to:
  /// **'Você não precisa de conta nem de nuvem. Suas músicas e seu perfil ficam só neste celular, e a sua foto não sai dele.'**
  String get onboardingLocalBody;

  /// No description provided for @onboardingNameTitle.
  ///
  /// In pt, this message translates to:
  /// **'Como o grupo vai te chamar?'**
  String get onboardingNameTitle;

  /// No description provided for @onboardingRoomsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nas salas'**
  String get onboardingRoomsTitle;

  /// No description provided for @showNameInRooms.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar meu nome nas salas'**
  String get showNameInRooms;

  /// No description provided for @onboardingRoomsHint.
  ///
  /// In pt, this message translates to:
  /// **'Desligado, o Mestre vê \"Cantor sem nome\" quando você pede para entrar. Dá para mudar depois no Perfil.'**
  String get onboardingRoomsHint;

  /// No description provided for @continueAction.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get continueAction;

  /// No description provided for @start.
  ///
  /// In pt, this message translates to:
  /// **'Começar'**
  String get start;

  /// No description provided for @back.
  ///
  /// In pt, this message translates to:
  /// **'Voltar'**
  String get back;

  /// No description provided for @onboardingStep.
  ///
  /// In pt, this message translates to:
  /// **'Passo {step} de 3'**
  String onboardingStep(int step);

  /// No description provided for @comingSoonTitle.
  ///
  /// In pt, this message translates to:
  /// **'Em breve'**
  String get comingSoonTitle;

  /// No description provided for @comingSoonBody.
  ///
  /// In pt, this message translates to:
  /// **'Essa tela ainda está sendo construída.'**
  String get comingSoonBody;

  /// No description provided for @displayNameTooLong.
  ///
  /// In pt, this message translates to:
  /// **'Use até {max} caracteres.'**
  String displayNameTooLong(int max);

  /// No description provided for @displayNameSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar o nome.'**
  String get displayNameSaveFailed;

  /// No description provided for @displayNameTitle.
  ///
  /// In pt, this message translates to:
  /// **'Como você quer aparecer na sala?'**
  String get displayNameTitle;

  /// No description provided for @displayNameHint.
  ///
  /// In pt, this message translates to:
  /// **'O Mestre vê esse nome quando você pede para entrar.'**
  String get displayNameHint;

  /// No description provided for @yourName.
  ///
  /// In pt, this message translates to:
  /// **'Seu nome'**
  String get yourName;

  /// No description provided for @saveName.
  ///
  /// In pt, this message translates to:
  /// **'Salvar nome'**
  String get saveName;

  /// No description provided for @unnamedMaster.
  ///
  /// In pt, this message translates to:
  /// **'Mestre sem nome'**
  String get unnamedMaster;

  /// No description provided for @unnamedSinger.
  ///
  /// In pt, this message translates to:
  /// **'Cantor sem nome'**
  String get unnamedSinger;

  /// No description provided for @leaveRoomTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair da sala?'**
  String get leaveRoomTitle;

  /// No description provided for @visitorLeaveBody.
  ///
  /// In pt, this message translates to:
  /// **'Você deixa de acompanhar o ensaio.'**
  String get visitorLeaveBody;

  /// No description provided for @stayInRoom.
  ///
  /// In pt, this message translates to:
  /// **'Continuar na sala'**
  String get stayInRoom;

  /// No description provided for @leaveRoom.
  ///
  /// In pt, this message translates to:
  /// **'Sair da sala'**
  String get leaveRoom;

  /// No description provided for @leave.
  ///
  /// In pt, this message translates to:
  /// **'Sair'**
  String get leave;

  /// No description provided for @requestAudio.
  ///
  /// In pt, this message translates to:
  /// **'Pedir áudio'**
  String get requestAudio;

  /// No description provided for @cancelRequest.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar pedido'**
  String get cancelRequest;

  /// No description provided for @audioBack.
  ///
  /// In pt, this message translates to:
  /// **'Voltar o áudio'**
  String get audioBack;

  /// No description provided for @silence.
  ///
  /// In pt, this message translates to:
  /// **'Silenciar'**
  String get silence;

  /// No description provided for @checkWifiAndSpace.
  ///
  /// In pt, this message translates to:
  /// **'Confira o Wi‑Fi e o espaço livre no aparelho.'**
  String get checkWifiAndSpace;

  /// No description provided for @tryAgain.
  ///
  /// In pt, this message translates to:
  /// **'Tentar de novo'**
  String get tryAgain;

  /// No description provided for @visitorFooter.
  ///
  /// In pt, this message translates to:
  /// **'Visitantes acompanham a letra. Só o Mestre controla a sala.'**
  String get visitorFooter;

  /// No description provided for @megabytes.
  ///
  /// In pt, this message translates to:
  /// **'{size} MB'**
  String megabytes(String size);

  /// No description provided for @deleteSongTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar música'**
  String get deleteSongTitle;

  /// No description provided for @cannotBeUndone.
  ///
  /// In pt, this message translates to:
  /// **'Essa ação não pode ser desfeita.'**
  String get cannotBeUndone;

  /// No description provided for @cancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @deletePermanently.
  ///
  /// In pt, this message translates to:
  /// **'Apagar definitivamente'**
  String get deletePermanently;

  /// No description provided for @deleteSongFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível apagar a música.'**
  String get deleteSongFailed;

  /// No description provided for @library.
  ///
  /// In pt, this message translates to:
  /// **'Biblioteca'**
  String get library;

  /// No description provided for @songNotFoundTitle.
  ///
  /// In pt, this message translates to:
  /// **'Música não encontrada'**
  String get songNotFoundTitle;

  /// No description provided for @songNotFoundBody.
  ///
  /// In pt, this message translates to:
  /// **'Essa música não existe mais ou nunca existiu na sua biblioteca.'**
  String get songNotFoundBody;

  /// No description provided for @backToLibrary.
  ///
  /// In pt, this message translates to:
  /// **'Voltar à Biblioteca'**
  String get backToLibrary;

  /// No description provided for @songOpenFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir a música'**
  String get songOpenFailedTitle;

  /// No description provided for @songOpenFailedBody.
  ///
  /// In pt, this message translates to:
  /// **'Verifique sua conexão com o armazenamento e tente de novo.'**
  String get songOpenFailedBody;

  /// No description provided for @songOriginReceived.
  ///
  /// In pt, this message translates to:
  /// **'Recebida'**
  String get songOriginReceived;

  /// No description provided for @songOriginCreated.
  ///
  /// In pt, this message translates to:
  /// **'Criada por você'**
  String get songOriginCreated;

  /// No description provided for @songIncompleteSuffix.
  ///
  /// In pt, this message translates to:
  /// **' · Incompleta'**
  String get songIncompleteSuffix;

  /// No description provided for @naipesHeading.
  ///
  /// In pt, this message translates to:
  /// **'Naipes'**
  String get naipesHeading;

  /// No description provided for @prepareHeading.
  ///
  /// In pt, this message translates to:
  /// **'Preparar'**
  String get prepareHeading;

  /// No description provided for @cutInStudio.
  ///
  /// In pt, this message translates to:
  /// **'Cortar áudio no Studio'**
  String get cutInStudio;

  /// No description provided for @alignEntries.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar entradas'**
  String get alignEntries;

  /// No description provided for @syncLyricsNone.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar letra · Letra não sincronizada'**
  String get syncLyricsNone;

  /// No description provided for @syncLyricsLines.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar letra · {count, plural, =0{0 linhas} =1{1 linha} other{{count} linhas}}'**
  String syncLyricsLines(int count);

  /// No description provided for @rehearsalsHeading.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios'**
  String get rehearsalsHeading;

  /// No description provided for @deleteFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível apagar'**
  String get deleteFailedTitle;

  /// No description provided for @deleteFromSong.
  ///
  /// In pt, this message translates to:
  /// **'Apagar desta música'**
  String get deleteFromSong;

  /// No description provided for @rehearseAlone.
  ///
  /// In pt, this message translates to:
  /// **'Ensaiar só'**
  String get rehearseAlone;

  /// No description provided for @rehearseGroup.
  ///
  /// In pt, this message translates to:
  /// **'Ensaiar em grupo'**
  String get rehearseGroup;

  /// No description provided for @exportNeedsTrack.
  ///
  /// In pt, this message translates to:
  /// **'Adicione uma faixa antes de exportar.'**
  String get exportNeedsTrack;

  /// No description provided for @exportFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para criar o pacote. Tente de novo.'**
  String get exportFailed;

  /// No description provided for @exportPreparing.
  ///
  /// In pt, this message translates to:
  /// **'Preparando pacote…'**
  String get exportPreparing;

  /// No description provided for @export.
  ///
  /// In pt, this message translates to:
  /// **'Exportar'**
  String get export;

  /// No description provided for @discardCutTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar corte?'**
  String get discardCutTitle;

  /// No description provided for @discardCutBody.
  ///
  /// In pt, this message translates to:
  /// **'O áudio e os trechos deste corte serão apagados. As faixas da música não mudam.'**
  String get discardCutBody;

  /// No description provided for @discard.
  ///
  /// In pt, this message translates to:
  /// **'Descartar'**
  String get discard;

  /// No description provided for @cutInProgress.
  ///
  /// In pt, this message translates to:
  /// **'Você tem um corte em andamento.'**
  String get cutInProgress;

  /// No description provided for @resumeCut.
  ///
  /// In pt, this message translates to:
  /// **'Retomar corte'**
  String get resumeCut;

  /// No description provided for @uploadTrack.
  ///
  /// In pt, this message translates to:
  /// **'Enviar faixa'**
  String get uploadTrack;

  /// No description provided for @pastRehearsals.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios anteriores'**
  String get pastRehearsals;

  /// No description provided for @pastRehearsalsCount.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios anteriores ({count})'**
  String pastRehearsalsCount(int count);

  /// No description provided for @songNameEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Informe o nome da música.'**
  String get songNameEmpty;

  /// No description provided for @useUpTo80.
  ///
  /// In pt, this message translates to:
  /// **'Use até 80 caracteres.'**
  String get useUpTo80;

  /// No description provided for @trackFileUnsupported.
  ///
  /// In pt, this message translates to:
  /// **'Este arquivo não é um áudio aceito (MP3, M4A ou WAV).'**
  String get trackFileUnsupported;

  /// No description provided for @trackFileTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo maior que 100 MB.'**
  String get trackFileTooLarge;

  /// No description provided for @pickerFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir os arquivos.'**
  String get pickerFailed;

  /// No description provided for @naipeNameEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Informe o nome do naipe.'**
  String get naipeNameEmpty;

  /// No description provided for @useUpTo24.
  ///
  /// In pt, this message translates to:
  /// **'Use até 24 caracteres.'**
  String get useUpTo24;

  /// No description provided for @naipeNameReserved.
  ///
  /// In pt, this message translates to:
  /// **'Esse nome é de um naipe padrão.'**
  String get naipeNameReserved;

  /// No description provided for @naipeNameDuplicate.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um naipe com esse nome.'**
  String get naipeNameDuplicate;

  /// No description provided for @fileReadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler este arquivo.'**
  String get fileReadFailed;

  /// No description provided for @songSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar a música. Tente de novo.'**
  String get songSaveFailed;

  /// No description provided for @customNaipeLimit.
  ///
  /// In pt, this message translates to:
  /// **'Até 4 naipes extras por música.'**
  String get customNaipeLimit;

  /// No description provided for @addNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar naipe'**
  String get addNaipe;

  /// No description provided for @existingNaipes.
  ///
  /// In pt, this message translates to:
  /// **'Naipes já criados'**
  String get existingNaipes;

  /// No description provided for @addNamed.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar {name}'**
  String addNamed(String name);

  /// No description provided for @newNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Novo naipe'**
  String get newNaipe;

  /// No description provided for @createNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Criar naipe'**
  String get createNaipe;

  /// No description provided for @discardChangesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar alterações?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesBody.
  ///
  /// In pt, this message translates to:
  /// **'As mudanças nesta música ainda não foram salvas.'**
  String get discardChangesBody;

  /// No description provided for @keepEditing.
  ///
  /// In pt, this message translates to:
  /// **'Continuar editando'**
  String get keepEditing;

  /// No description provided for @discardChanges.
  ///
  /// In pt, this message translates to:
  /// **'Descartar alterações'**
  String get discardChanges;

  /// No description provided for @songLoadFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível carregar a música'**
  String get songLoadFailedTitle;

  /// No description provided for @songUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'A música não pôde ser lida neste aparelho.'**
  String get songUnreadable;

  /// No description provided for @saveSong.
  ///
  /// In pt, this message translates to:
  /// **'Salvar música'**
  String get saveSong;

  /// No description provided for @newSong.
  ///
  /// In pt, this message translates to:
  /// **'Nova música'**
  String get newSong;

  /// No description provided for @tracksTitle.
  ///
  /// In pt, this message translates to:
  /// **'Faixas'**
  String get tracksTitle;

  /// No description provided for @readOnly.
  ///
  /// In pt, this message translates to:
  /// **'Só leitura'**
  String get readOnly;

  /// No description provided for @readOnlyReceivedBody.
  ///
  /// In pt, this message translates to:
  /// **'Músicas recebidas de uma sala não podem ter as faixas trocadas.'**
  String get readOnlyReceivedBody;

  /// No description provided for @nameLabel.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get nameLabel;

  /// No description provided for @authorOptional.
  ///
  /// In pt, this message translates to:
  /// **'Autor (opcional)'**
  String get authorOptional;

  /// No description provided for @filesUnavailable.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos indisponíveis'**
  String get filesUnavailable;

  /// No description provided for @songNotSaved.
  ///
  /// In pt, this message translates to:
  /// **'Música não salva'**
  String get songNotSaved;

  /// No description provided for @checkingFile.
  ///
  /// In pt, this message translates to:
  /// **'Conferindo arquivo…'**
  String get checkingFile;

  /// No description provided for @noTrack.
  ///
  /// In pt, this message translates to:
  /// **'Sem faixa'**
  String get noTrack;

  /// No description provided for @trackSaved.
  ///
  /// In pt, this message translates to:
  /// **'Faixa salva'**
  String get trackSaved;

  /// No description provided for @fileWithSize.
  ///
  /// In pt, this message translates to:
  /// **'{name} · {size}'**
  String fileWithSize(String name, String size);

  /// No description provided for @replaceTrackOfTitle.
  ///
  /// In pt, this message translates to:
  /// **'Trocar a faixa de {name}?'**
  String replaceTrackOfTitle(String name);

  /// No description provided for @replaceTrackBody.
  ///
  /// In pt, this message translates to:
  /// **'A faixa nova entra com atraso zero quando você salvar.'**
  String get replaceTrackBody;

  /// No description provided for @replaceTrack.
  ///
  /// In pt, this message translates to:
  /// **'Trocar faixa'**
  String get replaceTrack;

  /// No description provided for @removeTrackOfTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover a faixa de {name}?'**
  String removeTrackOfTitle(String name);

  /// No description provided for @removeTrackBody.
  ///
  /// In pt, this message translates to:
  /// **'A faixa sai desta música quando você salvar.'**
  String get removeTrackBody;

  /// No description provided for @removeTrack.
  ///
  /// In pt, this message translates to:
  /// **'Remover faixa'**
  String get removeTrack;

  /// No description provided for @dropNaipeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Tirar {name} desta música?'**
  String dropNaipeTitle(String name);

  /// No description provided for @dropNaipeBody.
  ///
  /// In pt, this message translates to:
  /// **'A faixa deste naipe sai da música quando você salvar. O naipe continua disponível para outras músicas.'**
  String get dropNaipeBody;

  /// No description provided for @dropNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Tirar naipe'**
  String get dropNaipe;

  /// No description provided for @playbackOptional.
  ///
  /// In pt, this message translates to:
  /// **'Playback (opcional)'**
  String get playbackOptional;

  /// No description provided for @chooseFile.
  ///
  /// In pt, this message translates to:
  /// **'Escolher arquivo'**
  String get chooseFile;

  /// No description provided for @chooseFileOf.
  ///
  /// In pt, this message translates to:
  /// **'Escolher arquivo de {name}'**
  String chooseFileOf(String name);

  /// No description provided for @replace.
  ///
  /// In pt, this message translates to:
  /// **'Trocar'**
  String get replace;

  /// No description provided for @replaceTrackOf.
  ///
  /// In pt, this message translates to:
  /// **'Trocar faixa de {name}'**
  String replaceTrackOf(String name);

  /// No description provided for @removeTrackOf.
  ///
  /// In pt, this message translates to:
  /// **'Remover faixa de {name}'**
  String removeTrackOf(String name);

  /// No description provided for @dropNaipeOf.
  ///
  /// In pt, this message translates to:
  /// **'Tirar {name} desta música'**
  String dropNaipeOf(String name);

  /// No description provided for @lyricsUnsavedBody.
  ///
  /// In pt, this message translates to:
  /// **'A letra editada ainda não foi salva.'**
  String get lyricsUnsavedBody;

  /// No description provided for @lyricsSaved.
  ///
  /// In pt, this message translates to:
  /// **'Letra salva'**
  String get lyricsSaved;

  /// No description provided for @lyricsOpenFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir a letra'**
  String get lyricsOpenFailedTitle;

  /// No description provided for @songUnreadableTryAgain.
  ///
  /// In pt, this message translates to:
  /// **'A música não pôde ser lida neste aparelho. Tente de novo.'**
  String get songUnreadableTryAgain;

  /// No description provided for @stopListening.
  ///
  /// In pt, this message translates to:
  /// **'Parar de ouvir'**
  String get stopListening;

  /// No description provided for @listenWithLyrics.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir com a letra'**
  String get listenWithLyrics;

  /// No description provided for @noTracksToListenTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sem faixas para ouvir'**
  String get noTracksToListenTitle;

  /// No description provided for @noTracksToListenBody.
  ///
  /// In pt, this message translates to:
  /// **'Cadastre e alinhe as faixas desta música para marcar os tempos. Você já pode digitar a letra.'**
  String get noTracksToListenBody;

  /// No description provided for @alignTracks.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar faixas'**
  String get alignTracks;

  /// No description provided for @listenFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ouvir'**
  String get listenFailedTitle;

  /// No description provided for @saveFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar'**
  String get saveFailedTitle;

  /// No description provided for @noLinesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma linha ainda'**
  String get noLinesTitle;

  /// No description provided for @noLinesBody.
  ///
  /// In pt, this message translates to:
  /// **'Acrescente as linhas da letra para marcar o tempo de cada uma.'**
  String get noLinesBody;

  /// No description provided for @addLine.
  ///
  /// In pt, this message translates to:
  /// **'Acrescentar linha'**
  String get addLine;

  /// No description provided for @saveLyrics.
  ///
  /// In pt, this message translates to:
  /// **'Salvar letra'**
  String get saveLyrics;

  /// No description provided for @lyricsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Letra'**
  String get lyricsTitle;

  /// No description provided for @markRefused.
  ///
  /// In pt, this message translates to:
  /// **'Marcação recusada'**
  String get markRefused;

  /// No description provided for @markNow.
  ///
  /// In pt, this message translates to:
  /// **'Marcar agora'**
  String get markNow;

  /// No description provided for @pause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get pause;

  /// No description provided for @allLinesMarked.
  ///
  /// In pt, this message translates to:
  /// **'Todas as linhas marcadas'**
  String get allLinesMarked;

  /// No description provided for @nextLine.
  ///
  /// In pt, this message translates to:
  /// **'Próxima: {text}'**
  String nextLine(String text);

  /// No description provided for @lyricsPlayFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível tocar as faixas desta música.'**
  String get lyricsPlayFailed;

  /// No description provided for @markBeforePrevious.
  ///
  /// In pt, this message translates to:
  /// **'Esse momento vem antes da linha anterior.'**
  String get markBeforePrevious;

  /// No description provided for @lyricsSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar a letra.'**
  String get lyricsSaveFailed;

  /// No description provided for @delaysUnsavedBody.
  ///
  /// In pt, this message translates to:
  /// **'Os atrasos editados ainda não foram salvos.'**
  String get delaysUnsavedBody;

  /// No description provided for @delaysSaved.
  ///
  /// In pt, this message translates to:
  /// **'Atrasos salvos'**
  String get delaysSaved;

  /// No description provided for @noTracksTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sem faixas'**
  String get noTracksTitle;

  /// No description provided for @noTracksAlignBody.
  ///
  /// In pt, this message translates to:
  /// **'Grave ou envie pelo menos uma faixa antes de alinhar entradas.'**
  String get noTracksAlignBody;

  /// No description provided for @audioLoadFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível carregar o áudio'**
  String get audioLoadFailedTitle;

  /// No description provided for @checkTrackFiles.
  ///
  /// In pt, this message translates to:
  /// **'Verifique os arquivos das faixas e tente de novo.'**
  String get checkTrackFiles;

  /// No description provided for @alignIntro.
  ///
  /// In pt, this message translates to:
  /// **'Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste.'**
  String get alignIntro;

  /// No description provided for @testSegment.
  ///
  /// In pt, this message translates to:
  /// **'Testar trecho'**
  String get testSegment;

  /// No description provided for @testSegmentHint.
  ///
  /// In pt, this message translates to:
  /// **'As ondas acima mostram este trecho.'**
  String get testSegmentHint;

  /// No description provided for @delay.
  ///
  /// In pt, this message translates to:
  /// **'Atraso'**
  String get delay;

  /// No description provided for @delayOf.
  ///
  /// In pt, this message translates to:
  /// **'Atraso de {name}'**
  String delayOf(String name);

  /// No description provided for @trackTime.
  ///
  /// In pt, this message translates to:
  /// **'{position} / {duration}'**
  String trackTime(String position, String duration);

  /// No description provided for @trackEntersIn.
  ///
  /// In pt, this message translates to:
  /// **'entra em {time}'**
  String trackEntersIn(String time);

  /// No description provided for @trackTimeOf.
  ///
  /// In pt, this message translates to:
  /// **'Tempo de {name}: {position} de {duration}'**
  String trackTimeOf(String name, String position, String duration);

  /// No description provided for @trackPositionOf.
  ///
  /// In pt, this message translates to:
  /// **'Tempo de {name}: {position}'**
  String trackPositionOf(String name, String position);

  /// No description provided for @trackEntersOf.
  ///
  /// In pt, this message translates to:
  /// **'Tempo de {name}: entra em {time}'**
  String trackEntersOf(String name, String time);

  /// No description provided for @listenInLoop.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir em loop'**
  String get listenInLoop;

  /// No description provided for @saveDelays.
  ///
  /// In pt, this message translates to:
  /// **'Salvar atrasos'**
  String get saveDelays;

  /// No description provided for @delaysSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar os atrasos.'**
  String get delaysSaveFailed;

  /// No description provided for @studioUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para ler este áudio. Use MP3, M4A ou WAV.'**
  String get studioUnreadable;

  /// No description provided for @studioTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'Este áudio é grande demais para o Studio.'**
  String get studioTooLarge;

  /// No description provided for @studioNoSpace.
  ///
  /// In pt, this message translates to:
  /// **'Falta espaço no celular para extrair as faixas.'**
  String get studioNoSpace;

  /// No description provided for @leaveStudioTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair do Studio?'**
  String get leaveStudioTitle;

  /// No description provided for @leaveStudioBody.
  ///
  /// In pt, this message translates to:
  /// **'Guarde o rascunho para continuar o corte depois.'**
  String get leaveStudioBody;

  /// No description provided for @keepDraft.
  ///
  /// In pt, this message translates to:
  /// **'Guardar rascunho'**
  String get keepDraft;

  /// No description provided for @discardDraft.
  ///
  /// In pt, this message translates to:
  /// **'Descartar rascunho'**
  String get discardDraft;

  /// No description provided for @discardDraftTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar rascunho?'**
  String get discardDraftTitle;

  /// No description provided for @discardDraftBody.
  ///
  /// In pt, this message translates to:
  /// **'Os trechos deste corte serão apagados. A música não muda.'**
  String get discardDraftBody;

  /// No description provided for @overlapTitle.
  ///
  /// In pt, this message translates to:
  /// **'Há trechos sobrepostos'**
  String get overlapTitle;

  /// No description provided for @overlapBody.
  ///
  /// In pt, this message translates to:
  /// **'Parte do áudio vai entrar em mais de uma faixa.'**
  String get overlapBody;

  /// No description provided for @extractAnyway.
  ///
  /// In pt, this message translates to:
  /// **'Extrair assim mesmo'**
  String get extractAnyway;

  /// No description provided for @replaceTracksTitle.
  ///
  /// In pt, this message translates to:
  /// **'Substituir faixas?'**
  String get replaceTracksTitle;

  /// No description provided for @replaceTracksBody.
  ///
  /// In pt, this message translates to:
  /// **'Estes naipes já têm faixa: {names}. As faixas novas entram no lugar delas.'**
  String replaceTracksBody(String names);

  /// No description provided for @replaceTracks.
  ///
  /// In pt, this message translates to:
  /// **'Substituir faixas'**
  String get replaceTracks;

  /// No description provided for @songFallback.
  ///
  /// In pt, this message translates to:
  /// **'Música'**
  String get songFallback;

  /// No description provided for @readingAudio.
  ///
  /// In pt, this message translates to:
  /// **'Lendo o áudio…'**
  String get readingAudio;

  /// No description provided for @noAudioTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum áudio ainda'**
  String get noAudioTitle;

  /// No description provided for @noAudioBody.
  ///
  /// In pt, this message translates to:
  /// **'Importe o áudio com os naipes em sequência.'**
  String get noAudioBody;

  /// No description provided for @importAudio.
  ///
  /// In pt, this message translates to:
  /// **'Importar áudio'**
  String get importAudio;

  /// No description provided for @audioUnavailableTitle.
  ///
  /// In pt, this message translates to:
  /// **'Áudio indisponível'**
  String get audioUnavailableTitle;

  /// No description provided for @audioUnavailableBody.
  ///
  /// In pt, this message translates to:
  /// **'O áudio deste corte não está mais disponível.'**
  String get audioUnavailableBody;

  /// No description provided for @importOtherAudio.
  ///
  /// In pt, this message translates to:
  /// **'Importar outro áudio'**
  String get importOtherAudio;

  /// No description provided for @extractTracks.
  ///
  /// In pt, this message translates to:
  /// **'Extrair faixas'**
  String get extractTracks;

  /// No description provided for @cancelExtraction.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar extração'**
  String get cancelExtraction;

  /// No description provided for @studioTitle.
  ///
  /// In pt, this message translates to:
  /// **'Studio'**
  String get studioTitle;

  /// No description provided for @durationLabel.
  ///
  /// In pt, this message translates to:
  /// **'Duração {time}'**
  String durationLabel(String time);

  /// No description provided for @waveformFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para desenhar a forma de onda.'**
  String get waveformFailed;

  /// No description provided for @segmentsHeading.
  ///
  /// In pt, this message translates to:
  /// **'Trechos'**
  String get segmentsHeading;

  /// No description provided for @addSegment.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar trecho'**
  String get addSegment;

  /// No description provided for @maxSegments.
  ///
  /// In pt, this message translates to:
  /// **'Máximo de 16 trechos.'**
  String get maxSegments;

  /// No description provided for @extractingTracks.
  ///
  /// In pt, this message translates to:
  /// **'Extraindo faixas…'**
  String get extractingTracks;

  /// No description provided for @extractingSegment.
  ///
  /// In pt, this message translates to:
  /// **'{name}: {percent} %'**
  String extractingSegment(String name, int percent);

  /// No description provided for @segmentTargetTitle.
  ///
  /// In pt, this message translates to:
  /// **'Destino do trecho'**
  String get segmentTargetTitle;

  /// No description provided for @noTrackCreated.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma faixa foi criada.'**
  String get noTrackCreated;

  /// No description provided for @tracksCreated.
  ///
  /// In pt, this message translates to:
  /// **'Faixas criadas'**
  String get tracksCreated;

  /// No description provided for @segmentsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Trechos que falharam'**
  String get segmentsFailed;

  /// No description provided for @sourceFileQuestion.
  ///
  /// In pt, this message translates to:
  /// **'O que fazer com o arquivo-fonte?'**
  String get sourceFileQuestion;

  /// No description provided for @keepSourceForLater.
  ///
  /// In pt, this message translates to:
  /// **'Guardar para recortar depois'**
  String get keepSourceForLater;

  /// No description provided for @deleteSourceFile.
  ///
  /// In pt, this message translates to:
  /// **'Apagar arquivo-fonte'**
  String get deleteSourceFile;

  /// No description provided for @loopEndBeforeStart.
  ///
  /// In pt, this message translates to:
  /// **'O fim do trecho precisa vir depois do início.'**
  String get loopEndBeforeStart;

  /// No description provided for @metronomeFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível preparar o metrônomo.'**
  String get metronomeFailed;

  /// No description provided for @tempoSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar o andamento.'**
  String get tempoSaveFailed;

  /// No description provided for @soloSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Modo solo'**
  String get soloSubtitle;

  /// No description provided for @tempoSaved.
  ///
  /// In pt, this message translates to:
  /// **'Andamento salvo'**
  String get tempoSaved;

  /// No description provided for @playFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível tocar'**
  String get playFailedTitle;

  /// No description provided for @pausedOtherAudio.
  ///
  /// In pt, this message translates to:
  /// **'Música pausada: outro áudio começou'**
  String get pausedOtherAudio;

  /// No description provided for @pausedHeadphones.
  ///
  /// In pt, this message translates to:
  /// **'Música pausada: fone desconectado'**
  String get pausedHeadphones;

  /// No description provided for @worksOffline.
  ///
  /// In pt, this message translates to:
  /// **'Funciona offline'**
  String get worksOffline;

  /// No description provided for @songNoTracksTitle.
  ///
  /// In pt, this message translates to:
  /// **'Esta música ainda não tem faixas'**
  String get songNoTracksTitle;

  /// No description provided for @songNoTracksBody.
  ///
  /// In pt, this message translates to:
  /// **'Envie ao menos uma faixa para ensaiar esta música.'**
  String get songNoTracksBody;

  /// No description provided for @noSyncedLyricsYet.
  ///
  /// In pt, this message translates to:
  /// **'Esta música ainda não tem letra sincronizada'**
  String get noSyncedLyricsYet;

  /// No description provided for @mixByNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Mix por naipe'**
  String get mixByNaipe;

  /// No description provided for @metronome.
  ///
  /// In pt, this message translates to:
  /// **'Metrônomo'**
  String get metronome;

  /// No description provided for @tempoSummary.
  ///
  /// In pt, this message translates to:
  /// **'{bpm} BPM · {beats} tempos'**
  String tempoSummary(int bpm, int beats);

  /// No description provided for @adjustTempo.
  ///
  /// In pt, this message translates to:
  /// **'Ajustar andamento'**
  String get adjustTempo;

  /// No description provided for @loopRefused.
  ///
  /// In pt, this message translates to:
  /// **'Trecho recusado'**
  String get loopRefused;

  /// No description provided for @metronomeOff.
  ///
  /// In pt, this message translates to:
  /// **'Metrônomo desligado'**
  String get metronomeOff;

  /// No description provided for @receivedNoTempo.
  ///
  /// In pt, this message translates to:
  /// **'Música recebida: só quem criou pode definir o andamento.'**
  String get receivedNoTempo;

  /// No description provided for @play.
  ///
  /// In pt, this message translates to:
  /// **'Tocar'**
  String get play;

  /// No description provided for @metronomeBpm.
  ///
  /// In pt, this message translates to:
  /// **'Metrônomo ♩ {bpm}'**
  String metronomeBpm(int bpm);

  /// No description provided for @loopOff.
  ///
  /// In pt, this message translates to:
  /// **'Desligar loop'**
  String get loopOff;

  /// No description provided for @markLoopEnd.
  ///
  /// In pt, this message translates to:
  /// **'Marcar fim do loop'**
  String get markLoopEnd;

  /// No description provided for @markLoopStart.
  ///
  /// In pt, this message translates to:
  /// **'Marcar início do loop'**
  String get markLoopStart;

  /// No description provided for @keepBoth.
  ///
  /// In pt, this message translates to:
  /// **'Manter as duas'**
  String get keepBoth;

  /// No description provided for @ignoreThePackage.
  ///
  /// In pt, this message translates to:
  /// **'Ignorar o pacote'**
  String get ignoreThePackage;

  /// No description provided for @replaceMine.
  ///
  /// In pt, this message translates to:
  /// **'Substituir a minha'**
  String get replaceMine;

  /// No description provided for @packageIntact.
  ///
  /// In pt, this message translates to:
  /// **'✓ Pacote íntegro'**
  String get packageIntact;

  /// No description provided for @alreadyHaveSong.
  ///
  /// In pt, this message translates to:
  /// **'Você já tem esta música'**
  String get alreadyHaveSong;

  /// No description provided for @yourVersion.
  ///
  /// In pt, this message translates to:
  /// **'Sua versão'**
  String get yourVersion;

  /// No description provided for @fromPackage.
  ///
  /// In pt, this message translates to:
  /// **'Do pacote'**
  String get fromPackage;

  /// No description provided for @replaceWarning.
  ///
  /// In pt, this message translates to:
  /// **'Suas faixas, alinhamento e letra desta música serão trocados pelos do pacote.'**
  String get replaceWarning;

  /// No description provided for @chooseOption.
  ///
  /// In pt, this message translates to:
  /// **'Escolha uma opção'**
  String get chooseOption;

  /// No description provided for @importAsCopy.
  ///
  /// In pt, this message translates to:
  /// **'Importar como cópia'**
  String get importAsCopy;

  /// No description provided for @ignorePackage.
  ///
  /// In pt, this message translates to:
  /// **'Ignorar pacote'**
  String get ignorePackage;

  /// No description provided for @replaceMySong.
  ///
  /// In pt, this message translates to:
  /// **'Substituir minha música'**
  String get replaceMySong;

  /// No description provided for @noVersion.
  ///
  /// In pt, this message translates to:
  /// **'Sem versão'**
  String get noVersion;

  /// No description provided for @versionLabel.
  ///
  /// In pt, this message translates to:
  /// **'Versão {version}'**
  String versionLabel(String version);

  /// No description provided for @trackCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{0 faixas} =1{1 faixa} other{{count} faixas}}'**
  String trackCount(int count);

  /// No description provided for @lineCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{0 linhas} =1{1 linha} other{{count} linhas}}'**
  String lineCount(int count);

  /// No description provided for @pickerOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para abrir o seletor de arquivos.'**
  String get pickerOpenFailed;

  /// No description provided for @songImported.
  ///
  /// In pt, this message translates to:
  /// **'Música importada.'**
  String get songImported;

  /// No description provided for @packageIgnored.
  ///
  /// In pt, this message translates to:
  /// **'Pacote ignorado.'**
  String get packageIgnored;

  /// No description provided for @songReplaced.
  ///
  /// In pt, this message translates to:
  /// **'Música substituída.'**
  String get songReplaced;

  /// No description provided for @importFailedTryAgain.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para importar a música. Tente de novo.'**
  String get importFailedTryAgain;

  /// No description provided for @importFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para importar'**
  String get importFailedTitle;

  /// No description provided for @packageNewer.
  ///
  /// In pt, this message translates to:
  /// **'Este pacote é de uma versão mais nova do Cantaê.'**
  String get packageNewer;

  /// No description provided for @packageCorrupt.
  ///
  /// In pt, this message translates to:
  /// **'Este pacote está corrompido ou foi alterado.'**
  String get packageCorrupt;

  /// No description provided for @chooseOtherPackage.
  ///
  /// In pt, this message translates to:
  /// **'Escolher outro pacote'**
  String get chooseOtherPackage;

  /// No description provided for @verifyingPackage.
  ///
  /// In pt, this message translates to:
  /// **'Verificando pacote…'**
  String get verifyingPackage;

  /// No description provided for @historyLoadErrorTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível carregar os ensaios'**
  String get historyLoadErrorTitle;

  /// No description provided for @historyLoadErrorBody.
  ///
  /// In pt, this message translates to:
  /// **'Os ensaios não puderam ser lidos neste aparelho.'**
  String get historyLoadErrorBody;

  /// No description provided for @historyDeleteAllTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar todos os ensaios?'**
  String get historyDeleteAllTitle;

  /// No description provided for @historyDeleteSongTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar os ensaios desta música?'**
  String get historyDeleteSongTitle;

  /// No description provided for @historyDeleteAllBody.
  ///
  /// In pt, this message translates to:
  /// **'Os ensaios de todas as músicas deste aparelho vão sumir. Isso não pode ser desfeito.'**
  String get historyDeleteAllBody;

  /// No description provided for @historyDeleteSongBody.
  ///
  /// In pt, this message translates to:
  /// **'Os ensaios de \"{song}\" vão sumir. Isso não pode ser desfeito.'**
  String historyDeleteSongBody(String song);

  /// No description provided for @historyDeleteAllAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar todos'**
  String get historyDeleteAllAction;

  /// No description provided for @historyDeleteSongAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar ensaios'**
  String get historyDeleteSongAction;

  /// No description provided for @historyDeleted.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios apagados'**
  String get historyDeleted;

  /// No description provided for @historySubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Registrados só neste aparelho.'**
  String get historySubtitle;

  /// No description provided for @historyDeleteErrorTitle.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios não apagados'**
  String get historyDeleteErrorTitle;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum ensaio registrado ainda'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In pt, this message translates to:
  /// **'Ensaios no Modo solo com pelo menos 1 minuto de música tocando aparecem aqui.'**
  String get historyEmptyBody;

  /// No description provided for @rehearseNow.
  ///
  /// In pt, this message translates to:
  /// **'Ensaiar agora'**
  String get rehearseNow;

  /// No description provided for @deleteAll.
  ///
  /// In pt, this message translates to:
  /// **'Apagar tudo'**
  String get deleteAll;

  /// No description provided for @historyStatRehearsals.
  ///
  /// In pt, this message translates to:
  /// **'ensaios'**
  String get historyStatRehearsals;

  /// No description provided for @historyStatTime.
  ///
  /// In pt, this message translates to:
  /// **'tempo'**
  String get historyStatTime;

  /// No description provided for @historyStatLoops.
  ///
  /// In pt, this message translates to:
  /// **'loops'**
  String get historyStatLoops;

  /// No description provided for @loopCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{sem loops} =1{1 loop} other{{count} loops}}'**
  String loopCount(int count);

  /// No description provided for @deleteRehearsalsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível apagar os ensaios.'**
  String get deleteRehearsalsFailed;

  /// No description provided for @personalExportFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para exportar seus dados. Tente de novo.'**
  String get personalExportFailed;

  /// No description provided for @eraseAllTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar tudo deste aparelho?'**
  String get eraseAllTitle;

  /// No description provided for @eraseAllBody.
  ///
  /// In pt, this message translates to:
  /// **'Seu perfil, suas músicas e tudo que o Cantaê guardou neste aparelho vão sumir. Não dá para desfazer.'**
  String get eraseAllBody;

  /// No description provided for @eraseLastTitle.
  ///
  /// In pt, this message translates to:
  /// **'Última confirmação'**
  String get eraseLastTitle;

  /// No description provided for @eraseLastBody.
  ///
  /// In pt, this message translates to:
  /// **'Isto some deste aparelho:\n• Perfil e foto\n• Preferências\n• Músicas e faixas\n• Letras\n• Histórico de ensaios\n• Temporários'**
  String get eraseLastBody;

  /// No description provided for @eraseConfirmWord.
  ///
  /// In pt, this message translates to:
  /// **'APAGAR'**
  String get eraseConfirmWord;

  /// No description provided for @eraseFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para apagar tudo. Tente de novo.'**
  String get eraseFailed;

  /// No description provided for @profile.
  ///
  /// In pt, this message translates to:
  /// **'Perfil'**
  String get profile;

  /// No description provided for @yourDataTitle.
  ///
  /// In pt, this message translates to:
  /// **'Seus dados'**
  String get yourDataTitle;

  /// No description provided for @calculating.
  ///
  /// In pt, this message translates to:
  /// **'Calculando…'**
  String get calculating;

  /// No description provided for @storageError.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para calcular o espaço.'**
  String get storageError;

  /// No description provided for @storageUsed.
  ///
  /// In pt, this message translates to:
  /// **'Espaço usado'**
  String get storageUsed;

  /// No description provided for @storageTracks.
  ///
  /// In pt, this message translates to:
  /// **'Faixas de áudio'**
  String get storageTracks;

  /// No description provided for @storageDatabase.
  ///
  /// In pt, this message translates to:
  /// **'Letras e histórico'**
  String get storageDatabase;

  /// No description provided for @storagePhoto.
  ///
  /// In pt, this message translates to:
  /// **'Foto'**
  String get storagePhoto;

  /// No description provided for @storageTemp.
  ///
  /// In pt, this message translates to:
  /// **'Temporários'**
  String get storageTemp;

  /// No description provided for @erasing.
  ///
  /// In pt, this message translates to:
  /// **'Apagando…'**
  String get erasing;

  /// No description provided for @eraseEverything.
  ///
  /// In pt, this message translates to:
  /// **'Apagar perfil e tudo deste aparelho'**
  String get eraseEverything;

  /// No description provided for @exporting.
  ///
  /// In pt, this message translates to:
  /// **'Exportando…'**
  String get exporting;

  /// No description provided for @exportMyData.
  ///
  /// In pt, this message translates to:
  /// **'Exportar meus dados'**
  String get exportMyData;

  /// No description provided for @naipeMezzoSoprano.
  ///
  /// In pt, this message translates to:
  /// **'Mezzo-soprano'**
  String get naipeMezzoSoprano;

  /// No description provided for @naipeBaritone.
  ///
  /// In pt, this message translates to:
  /// **'Barítono'**
  String get naipeBaritone;

  /// No description provided for @songIncomplete.
  ///
  /// In pt, this message translates to:
  /// **'Incompleta'**
  String get songIncomplete;

  /// No description provided for @standardNaipesHeading.
  ///
  /// In pt, this message translates to:
  /// **'Naipes padrão'**
  String get standardNaipesHeading;

  /// No description provided for @naipeOfLine.
  ///
  /// In pt, this message translates to:
  /// **'Naipe: {name}'**
  String naipeOfLine(String name);

  /// A division of a naipe: Soprano 2.
  ///
  /// In pt, this message translates to:
  /// **'{naipe} {number}'**
  String naipeDivision(String naipe, int number);

  /// Editor row action: split a standard naipe into divisions 1 and 2.
  ///
  /// In pt, this message translates to:
  /// **'Dividir em 1 e 2'**
  String get divideNaipe;

  /// Screen reader label of divideNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Dividir {naipe} em 1 e 2'**
  String divideNaipeOf(String naipe);

  /// Editor row action: turn divisions 1 and 2 back into the whole naipe.
  ///
  /// In pt, this message translates to:
  /// **'Juntar divisões'**
  String get joinDivisions;

  /// Screen reader label of joinDivisions.
  ///
  /// In pt, this message translates to:
  /// **'Juntar as divisões de {naipe}'**
  String joinDivisionsOf(String naipe);

  /// Screen reader announcement after "Dividir em 1 e 2".
  ///
  /// In pt, this message translates to:
  /// **'{naipe} dividido em 1 e 2.'**
  String naipeDividedAnnouncement(String naipe);

  /// Screen reader announcement after "Juntar divisões".
  ///
  /// In pt, this message translates to:
  /// **'{naipe} sem divisões.'**
  String divisionsJoinedAnnouncement(String naipe);

  /// Button that shows the naipe options again when only the chosen naipe shows.
  ///
  /// In pt, this message translates to:
  /// **'Trocar'**
  String get changeNaipe;

  /// Screen reader label of changeNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Trocar naipe, agora {naipe}'**
  String changeNaipeOf(String naipe);

  /// Screen reader announcement when "Trocar" shows the naipe options.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o naipe.'**
  String get naipeOptionsShown;

  /// Title and tab label of the Ensaiar tab.
  ///
  /// In pt, this message translates to:
  /// **'Ensaiar'**
  String get rehearseTitle;

  /// Sentence under the Ensaiar title.
  ///
  /// In pt, this message translates to:
  /// **'Ensaie com o grupo no mesmo Wi‑Fi. Cada um ouve o próprio naipe no fone.'**
  String get rehearseIntro;

  /// Heading of the rooms found on the local network.
  ///
  /// In pt, this message translates to:
  /// **'Salas neste Wi‑Fi'**
  String get roomsOnWifi;

  /// Hint under the rooms on the Ensaiar tab.
  ///
  /// In pt, this message translates to:
  /// **'Toque numa sala e digite o código que aparece na tela do Mestre.'**
  String get rehearseRoomHint;

  /// Secondary action of the Ensaiar tab.
  ///
  /// In pt, this message translates to:
  /// **'Entrar com código'**
  String get joinWithCode;

  /// Primary action of the Ensaiar tab.
  ///
  /// In pt, this message translates to:
  /// **'Criar sala'**
  String get createRoom;

  /// Live status while looking for rooms on the Ensaiar tab.
  ///
  /// In pt, this message translates to:
  /// **'Procurando…'**
  String get searchingRooms;

  /// Banner title when no room was found.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma sala neste Wi‑Fi'**
  String get noRoomsTitle;

  /// Banner message when no room was found.
  ///
  /// In pt, this message translates to:
  /// **'Confira se você está no mesmo Wi‑Fi do Mestre.'**
  String get noRoomsMessage;

  /// Banner message when no room was found, on iOS.
  ///
  /// In pt, this message translates to:
  /// **'Confira se você está no mesmo Wi‑Fi do Mestre. Se você negou o acesso à rede local, libere nos ajustes.'**
  String get noRoomsMessageIos;

  /// Action that looks for rooms again.
  ///
  /// In pt, this message translates to:
  /// **'Procurar de novo'**
  String get searchAgain;

  /// Banner title when the local network permission is denied.
  ///
  /// In pt, this message translates to:
  /// **'Sem acesso à rede local'**
  String get noLocalNetworkTitle;

  /// Banner message when the local network permission is denied.
  ///
  /// In pt, this message translates to:
  /// **'Libere o acesso à rede local para o Cantaê nos ajustes do aparelho.'**
  String get noLocalNetworkMessage;

  /// Action that opens the system settings.
  ///
  /// In pt, this message translates to:
  /// **'Abrir ajustes'**
  String get openSettings;

  /// No description provided for @libraryImport.
  ///
  /// In pt, this message translates to:
  /// **'Importar'**
  String get libraryImport;

  /// No description provided for @libraryLoadErrorTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível carregar sua biblioteca'**
  String get libraryLoadErrorTitle;

  /// No description provided for @libraryLoadErrorMessage.
  ///
  /// In pt, this message translates to:
  /// **'Verifique o armazenamento do aparelho e tente de novo.'**
  String get libraryLoadErrorMessage;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma música ainda'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyMessage.
  ///
  /// In pt, this message translates to:
  /// **'Cadastre sua primeira música ou importe um pacote .cantae para começar.'**
  String get libraryEmptyMessage;

  /// No description provided for @libraryCreateFirstSong.
  ///
  /// In pt, this message translates to:
  /// **'Cadastrar primeira música'**
  String get libraryCreateFirstSong;

  /// No description provided for @libraryOpenPackage.
  ///
  /// In pt, this message translates to:
  /// **'Abrir pacote .cantae'**
  String get libraryOpenPackage;

  /// No description provided for @libraryNearbyRehearsal.
  ///
  /// In pt, this message translates to:
  /// **'Tem ensaio rolando por perto?'**
  String get libraryNearbyRehearsal;

  /// No description provided for @libraryJoinRoom.
  ///
  /// In pt, this message translates to:
  /// **'Entrar em sala'**
  String get libraryJoinRoom;

  /// No description provided for @libraryFilterAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get libraryFilterAll;

  /// No description provided for @libraryFilterCreated.
  ///
  /// In pt, this message translates to:
  /// **'Criadas'**
  String get libraryFilterCreated;

  /// No description provided for @libraryFilterReceived.
  ///
  /// In pt, this message translates to:
  /// **'Recebidas'**
  String get libraryFilterReceived;

  /// No description provided for @librarySongCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{0 músicas} =1{1 música} other{{count} músicas}}'**
  String librarySongCount(int count);

  /// No description provided for @librarySortName.
  ///
  /// In pt, this message translates to:
  /// **'Nome (A-Z)'**
  String get librarySortName;

  /// No description provided for @librarySortLastRehearsed.
  ///
  /// In pt, this message translates to:
  /// **'Último ensaio'**
  String get librarySortLastRehearsed;

  /// No description provided for @libraryNothingFound.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get libraryNothingFound;

  /// No description provided for @libraryNothingFoundFor.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado para \"{query}\"'**
  String libraryNothingFoundFor(String query);

  /// No description provided for @libraryClearSearch.
  ///
  /// In pt, this message translates to:
  /// **'Limpar busca'**
  String get libraryClearSearch;

  /// No description provided for @profilePhotosOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para abrir as fotos.'**
  String get profilePhotosOpenFailed;

  /// No description provided for @profilePhotoInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Escolha uma foto JPG, PNG ou HEIC de até 10 MB.'**
  String get profilePhotoInvalid;

  /// No description provided for @profilePhotoStoreFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para guardar a foto. Tente de novo.'**
  String get profilePhotoStoreFailed;

  /// No description provided for @profileChoosePhoto.
  ///
  /// In pt, this message translates to:
  /// **'Escolher foto (opcional)'**
  String get profileChoosePhoto;

  /// No description provided for @profileRemovePhoto.
  ///
  /// In pt, this message translates to:
  /// **'Remover foto'**
  String get profileRemovePhoto;

  /// No description provided for @profileDisplayName.
  ///
  /// In pt, this message translates to:
  /// **'Nome de exibição'**
  String get profileDisplayName;

  /// No description provided for @profileNameHint.
  ///
  /// In pt, this message translates to:
  /// **'Digite seu nome para continuar.'**
  String get profileNameHint;

  /// No description provided for @profileDefaultNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Naipe padrão (opcional)'**
  String get profileDefaultNaipe;

  /// No description provided for @profileLoading.
  ///
  /// In pt, this message translates to:
  /// **'Carregando seu perfil…'**
  String get profileLoading;

  /// No description provided for @profileLoadError.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para abrir seu perfil.'**
  String get profileLoadError;

  /// No description provided for @profileThemeLight.
  ///
  /// In pt, this message translates to:
  /// **'Claro'**
  String get profileThemeLight;

  /// No description provided for @profileThemeDark.
  ///
  /// In pt, this message translates to:
  /// **'Escuro'**
  String get profileThemeDark;

  /// No description provided for @profileThemeSystem.
  ///
  /// In pt, this message translates to:
  /// **'Sistema'**
  String get profileThemeSystem;

  /// No description provided for @profileThemeLightHelp.
  ///
  /// In pt, this message translates to:
  /// **'Fundo claro sempre.'**
  String get profileThemeLightHelp;

  /// No description provided for @profileThemeDarkHelp.
  ///
  /// In pt, this message translates to:
  /// **'Fundo escuro, bom para ensaiar com pouca luz.'**
  String get profileThemeDarkHelp;

  /// No description provided for @profileThemeSystemHelp.
  ///
  /// In pt, this message translates to:
  /// **'Segue o tema do celular.'**
  String get profileThemeSystemHelp;

  /// No description provided for @profileThemeLightApplied.
  ///
  /// In pt, this message translates to:
  /// **'Tema claro aplicado.'**
  String get profileThemeLightApplied;

  /// No description provided for @profileThemeDarkApplied.
  ///
  /// In pt, this message translates to:
  /// **'Tema escuro aplicado.'**
  String get profileThemeDarkApplied;

  /// No description provided for @profileThemeSystemApplied.
  ///
  /// In pt, this message translates to:
  /// **'Tema do sistema aplicado.'**
  String get profileThemeSystemApplied;

  /// No description provided for @profileNameShown.
  ///
  /// In pt, this message translates to:
  /// **'Meu nome visível nas salas.'**
  String get profileNameShown;

  /// No description provided for @profileNameHidden.
  ///
  /// In pt, this message translates to:
  /// **'Meu nome oculto nas salas.'**
  String get profileNameHidden;

  /// No description provided for @profileAppearance.
  ///
  /// In pt, this message translates to:
  /// **'Aparência'**
  String get profileAppearance;

  /// No description provided for @profileInRoomsShow.
  ///
  /// In pt, this message translates to:
  /// **'Nas salas, mostrar'**
  String get profileInRoomsShow;

  /// No description provided for @profileMyName.
  ///
  /// In pt, this message translates to:
  /// **'Meu nome'**
  String get profileMyName;

  /// No description provided for @profilePrivacy.
  ///
  /// In pt, this message translates to:
  /// **'Privacidade e exclusão'**
  String get profilePrivacy;

  /// No description provided for @profilePrivacyWithSize.
  ///
  /// In pt, this message translates to:
  /// **'Privacidade e exclusão, {size}'**
  String profilePrivacyWithSize(String size);

  /// No description provided for @profileNoDefaultNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Sem naipe padrão'**
  String get profileNoDefaultNaipe;

  /// No description provided for @profileSaved.
  ///
  /// In pt, this message translates to:
  /// **'Perfil salvo.'**
  String get profileSaved;

  /// No description provided for @profileEditTitle.
  ///
  /// In pt, this message translates to:
  /// **'Editar perfil'**
  String get profileEditTitle;

  /// No description provided for @profileSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar perfil'**
  String get profileSave;

  /// No description provided for @songChoiceReadError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler a biblioteca.'**
  String get songChoiceReadError;

  /// No description provided for @songChoiceEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Sua biblioteca ainda não tem músicas. A sala funciona sem música.'**
  String get songChoiceEmpty;

  /// No description provided for @songChoiceTitle.
  ///
  /// In pt, this message translates to:
  /// **'Música da sala'**
  String get songChoiceTitle;

  /// No description provided for @songChoiceNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem música'**
  String get songChoiceNone;

  /// No description provided for @songChoiceRowLabel.
  ///
  /// In pt, this message translates to:
  /// **'{title}, {subtitle}'**
  String songChoiceRowLabel(String title, String subtitle);

  /// No description provided for @roomCreateEndTitle.
  ///
  /// In pt, this message translates to:
  /// **'Encerrar sala?'**
  String get roomCreateEndTitle;

  /// No description provided for @roomCreateEndMessage.
  ///
  /// In pt, this message translates to:
  /// **'Quem está na sala ou pedindo para entrar vai sair dela.'**
  String get roomCreateEndMessage;

  /// No description provided for @roomCreateEnd.
  ///
  /// In pt, this message translates to:
  /// **'Encerrar sala'**
  String get roomCreateEnd;

  /// No description provided for @roomCreateFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível criar a sala.'**
  String get roomCreateFailedTitle;

  /// No description provided for @roomCreateFailedMessage.
  ///
  /// In pt, this message translates to:
  /// **'Confira se o Wi‑Fi está ligado e tente de novo.'**
  String get roomCreateFailedMessage;

  /// No description provided for @roomCreateVisible.
  ///
  /// In pt, this message translates to:
  /// **'Visível neste Wi‑Fi'**
  String get roomCreateVisible;

  /// No description provided for @roomCreateStart.
  ///
  /// In pt, this message translates to:
  /// **'Começar a conduzir'**
  String get roomCreateStart;

  /// No description provided for @roomCreateGenerating.
  ///
  /// In pt, this message translates to:
  /// **'Gerando código'**
  String get roomCreateGenerating;

  /// No description provided for @roomCreateNoSong.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma música escolhida'**
  String get roomCreateNoSong;

  /// No description provided for @roomCreateChooseSong.
  ///
  /// In pt, this message translates to:
  /// **'Escolher música'**
  String get roomCreateChooseSong;

  /// No description provided for @roomCreateChangeSong.
  ///
  /// In pt, this message translates to:
  /// **'Trocar música'**
  String get roomCreateChangeSong;

  /// No description provided for @roomCreateNobodyAsked.
  ///
  /// In pt, this message translates to:
  /// **'Ninguém pediu para entrar ainda'**
  String get roomCreateNobodyAsked;

  /// No description provided for @roomCreateAsking.
  ///
  /// In pt, this message translates to:
  /// **'Pedindo para entrar · {count}'**
  String roomCreateAsking(int count);

  /// No description provided for @roomCreateInRoom.
  ///
  /// In pt, this message translates to:
  /// **'Na sala · {count} de 8'**
  String roomCreateInRoom(int count);

  /// No description provided for @roomCreateYou.
  ///
  /// In pt, this message translates to:
  /// **'Você'**
  String get roomCreateYou;

  /// No description provided for @roomCreateMaster.
  ///
  /// In pt, this message translates to:
  /// **'Mestre'**
  String get roomCreateMaster;

  /// No description provided for @roomCreateSinger.
  ///
  /// In pt, this message translates to:
  /// **'Cantor'**
  String get roomCreateSinger;

  /// No description provided for @roomCreateSongSection.
  ///
  /// In pt, this message translates to:
  /// **'Música'**
  String get roomCreateSongSection;

  /// No description provided for @roomCreateChange.
  ///
  /// In pt, this message translates to:
  /// **'Trocar'**
  String get roomCreateChange;

  /// No description provided for @roomJoinTitle.
  ///
  /// In pt, this message translates to:
  /// **'Entrar em sala'**
  String get roomJoinTitle;

  /// No description provided for @roomJoinHint.
  ///
  /// In pt, this message translates to:
  /// **'Digite o código que aparece na tela do Mestre.'**
  String get roomJoinHint;

  /// No description provided for @roomJoinHintMaster.
  ///
  /// In pt, this message translates to:
  /// **'Digite o código que aparece na tela de {master}.'**
  String roomJoinHintMaster(String master);

  /// No description provided for @roomJoinAs.
  ///
  /// In pt, this message translates to:
  /// **'Entrar como'**
  String get roomJoinAs;

  /// No description provided for @roomJoinSinger.
  ///
  /// In pt, this message translates to:
  /// **'Cantor'**
  String get roomJoinSinger;

  /// No description provided for @roomJoinVisitorNote.
  ///
  /// In pt, this message translates to:
  /// **'Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar.'**
  String get roomJoinVisitorNote;

  /// No description provided for @roomJoinEnter.
  ///
  /// In pt, this message translates to:
  /// **'Entrar'**
  String get roomJoinEnter;

  /// No description provided for @roomJoinTheMaster.
  ///
  /// In pt, this message translates to:
  /// **'o Mestre'**
  String get roomJoinTheMaster;

  /// No description provided for @roomJoinSearching.
  ///
  /// In pt, this message translates to:
  /// **'Procurando salas…'**
  String get roomJoinSearching;

  /// No description provided for @roomJoinAwaitingTitle.
  ///
  /// In pt, this message translates to:
  /// **'Aguardando {master} aprovar'**
  String roomJoinAwaitingTitle(String master);

  /// No description provided for @roomJoinAwaitingMessage.
  ///
  /// In pt, this message translates to:
  /// **'O pedido aparece na tela do Mestre.'**
  String get roomJoinAwaitingMessage;

  /// No description provided for @roomJoinCodeNotFoundTitle.
  ///
  /// In pt, this message translates to:
  /// **'Código não encontrado'**
  String get roomJoinCodeNotFoundTitle;

  /// No description provided for @roomJoinCodeNotFoundMessage.
  ///
  /// In pt, this message translates to:
  /// **'Confira o código na tela do Mestre.'**
  String get roomJoinCodeNotFoundMessage;

  /// No description provided for @roomJoinTypeAgain.
  ///
  /// In pt, this message translates to:
  /// **'Digitar de novo'**
  String get roomJoinTypeAgain;

  /// No description provided for @roomJoinRejectedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Entrada recusada'**
  String get roomJoinRejectedTitle;

  /// No description provided for @roomJoinRejectedMessage.
  ///
  /// In pt, this message translates to:
  /// **'{master} não aprovou a entrada.'**
  String roomJoinRejectedMessage(String master);

  /// No description provided for @roomJoinOtherRoom.
  ///
  /// In pt, this message translates to:
  /// **'Escolher outra sala'**
  String get roomJoinOtherRoom;

  /// No description provided for @roomJoinFullTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sala cheia (8 de 8)'**
  String get roomJoinFullTitle;

  /// No description provided for @roomJoinFullMessage.
  ///
  /// In pt, this message translates to:
  /// **'A sala já tem o máximo de pessoas.'**
  String get roomJoinFullMessage;

  /// No description provided for @roomJoinVersionTitle.
  ///
  /// In pt, this message translates to:
  /// **'Versão do app incompatível'**
  String get roomJoinVersionTitle;

  /// No description provided for @roomJoinVersionMessage.
  ///
  /// In pt, this message translates to:
  /// **'Atualize o Cantaê nos dois aparelhos.'**
  String get roomJoinVersionMessage;

  /// No description provided for @roomJoinExpiredTitle.
  ///
  /// In pt, this message translates to:
  /// **'O Mestre não respondeu'**
  String get roomJoinExpiredTitle;

  /// No description provided for @roomJoinExpiredMessage.
  ///
  /// In pt, this message translates to:
  /// **'O pedido passou do tempo sem resposta.'**
  String get roomJoinExpiredMessage;

  /// No description provided for @roomJoinLostTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível falar com a sala'**
  String get roomJoinLostTitle;

  /// No description provided for @roomJoinLostMessage.
  ///
  /// In pt, this message translates to:
  /// **'Confira o Wi‑Fi e tente de novo.'**
  String get roomJoinLostMessage;

  /// No description provided for @roomJoinMasterChangedTitle.
  ///
  /// In pt, this message translates to:
  /// **'A sala mudou de Mestre'**
  String get roomJoinMasterChangedTitle;

  /// No description provided for @roomJoinMasterChangedMessage.
  ///
  /// In pt, this message translates to:
  /// **'Peça para entrar de novo.'**
  String get roomJoinMasterChangedMessage;

  /// No description provided for @roomJoinAskAgain.
  ///
  /// In pt, this message translates to:
  /// **'Pedir para entrar de novo'**
  String get roomJoinAskAgain;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
