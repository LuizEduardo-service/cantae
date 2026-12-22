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

  /// No description provided for @listen.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir'**
  String get listen;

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

  /// No description provided for @songMissingNaipe.
  ///
  /// In pt, this message translates to:
  /// **'Falta {naipe}'**
  String songMissingNaipe(String naipe);

  /// No description provided for @songMissingNaipes.
  ///
  /// In pt, this message translates to:
  /// **'Faltam {count} naipes'**
  String songMissingNaipes(int count);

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
  /// **'Sincronizar letra · {count, plural, =1{1 linha} other{{count} linhas}}'**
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

  /// No description provided for @uploadTrackOf.
  ///
  /// In pt, this message translates to:
  /// **'Enviar faixa de {naipe}'**
  String uploadTrackOf(String naipe);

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
