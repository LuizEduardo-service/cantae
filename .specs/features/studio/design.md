# Studio — corte de áudio — Design

**Spec**: `.specs/features/studio/spec.md`
**Context**: `.specs/features/studio/context.md`
**Status**: Approved (2026-12-13)

---

## Spike (2026-12-13, emulador Android API 37, x86_64)

`ffmpeg_kit_flutter_new_audio` **2.6.2** (LGPL-3.0, sem GPL), num worktree descartável. Fonte MP3 estéreo de 20 min, 192 kbps, 28,8 MB, quatro tons de 5 min.

| Medida | Resultado |
| --- | --- |
| Duração pelo FFprobe | 1 200 000 ms em 584 ms |
| Forma de onda (decodificar para PCM mono 2 kHz + 2 000 picos num isolate) | 10,0 s, 4,8 MB de PCM |
| Corte com `-ss` antes de `-i`, `-t`, reencode `aac` 192 kbps 44,1 kHz | 11,7–12,5 s por trecho de 5 min; 4 trechos em ~48 s |
| Precisão (duração pedida × duração do M4A) | **0 ms** nos 4 trechos, inclusive 600 500 → 900 250 |
| Progresso | 24–26 eventos de estatística por trecho (campo `time`) |
| Cancelar no meio | `ReturnCode.isCancel`; **deixa um M4A parcial** (1,18 MB) |
| PNG renomeado para `.mp3` | FFprobe sem duração; decodificar falha |
| Tamanho do APK release (`--target-platform android-arm64`) | 25,8 MB → 102,8 MB. O plugin leva as `.so` das três ABIs: arm64-v8a 22,3 → 42,9 MB (**+20,6 MB**), armeabi-v7a +37,6 MB, x86_64 +22,2 MB. |

**Conclusões que entram no design:** o reencode AAC atinge a precisão de 50 ms com folga; a extração de 20 min cabe na meta de 2 min; o cancelamento exige apagar a saída parcial (o design já escreve só em pasta temporária); a decodificação real separa um arquivo falso de um áudio.

A versão 3.0.0 exige iOS 15; o projeto suporta iOS 14 (CLAUDE.md), então fica `^2.6.2` (≥ 2.6.2, < 3.0.0; iOS 14.0, Android minSdk 24, Flutter ≥ 3.41).

---

## Architecture Overview

O Studio segue as camadas do projeto. O domínio guarda as regras dos trechos e os contratos; o FFmpeg fica atrás de um port (`AudioToolkit`) em `infrastructure/`, como `file_picker` e `archive` antes dele (AD-013, AD-022). A publicação das faixas **reusa o `SongTracksSaver`** do envio de faixa, que já importa arquivos pelo hash, salva a música numa operação só, desfaz em falha e libera os arquivos que saíram.

```mermaid
graph TD
    UI[StudioScreen + widgets] --> N[StudioNotifier]
    N --> SR[StudioSourceImporter]
    N --> EX[StudioExtractor]
    N --> PV[SegmentPreviewPlayer]
    N --> REPO[StudioDraftRepository]
    SR --> TK[AudioToolkit port]
    EX --> TK
    EX --> INS[TrackFileInspector]
    EX --> SAV[SongTracksSaver]
    EX --> FS[FreeSpaceReader port]
    SR --> PICK[TrackFilePicker]
    TK -.-> FF[FfmpegAudioToolkit / ffmpeg_kit_flutter_new_audio]
    PV -.-> JA[just_audio setClip]
    REPO -.-> DB[(drift: studio_sources, studio_segments)]
    FS -.-> CH[canal cantae/storage]
```

Estados do Studio (`StudioState`, sealed):

```mermaid
stateDiagram-v2
    [*] --> Loading
    Loading --> Empty: sem rascunho
    Loading --> Editing: rascunho com fonte
    Loading --> SourceMissing: fonte sumiu (STU-53)
    Empty --> Reading: arquivo escolhido
    Reading --> Editing: fonte aceita
    Reading --> Empty: erro (toast STU-05/06)
    Editing --> Extracting: Extrair faixas (após sheets)
    Extracting --> Editing: cancelado (STU-36)
    Extracting --> Result: todos processados
    Result --> [*]: Alinhar / Apagar fonte / Guardar
    SourceMissing --> Empty: Descartar / Importar outro
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `SongTracksSaver` + `TrackChoice` | `lib/data/library/song_tracks_saver.dart` | Publicação das faixas extraídas: as faixas atuais entram como `TrackChoice.kept`, menos as dos destinos substituídos; cada trecho válido vira `TrackChoice.newFile` (atraso 0). Cobre STU-35, STU-39, STU-40. |
| `TrackFileInspector` | `lib/data/library/track_file_inspector.dart` | Hash SHA-256, formato pelo conteúdo e limite de 100 MB de cada M4A gerado, num isolate (STU-33, STU-34). |
| `TrackFileImporter` | `lib/data/library/track_file_importer.dart` | Usado pelo saver: nome pelo hash, cópia `.part` + rename. |
| `LibraryFileReleaser` | `lib/data/library/library_file_releaser.dart` | Usado pelo saver para liberar arquivo antigo não usado (STU-40). |
| `TrackFilePicker` (port) + `FilePickerTrackFilePicker` | `lib/domain/library/track_file_picker.dart`, `lib/infrastructure/files/` | Escolher a fonte e soltar as cópias do seletor. |
| `detectAudioFormat` / `AudioFormat` / `audioHeaderLength` | `lib/domain/library/audio_file_check.dart:30` | Detectar MP3/AAC/M4A/WAV pelo cabeçalho; o Studio aplica o próprio limite de tamanho (400 MB), sem passar por `checkTrackFile` (que embute os 100 MB). |
| `LibraryStoragePaths` | `lib/data/transfer/library_storage_paths.dart` | Raiz `library/`; o rascunho fica em `library/studio/<songId>/`. |
| `LocalDataEraserImpl` | `lib/infrastructure/files/local_data_eraser_impl.dart` | Já apaga toda linha de toda tabela e as pastas `library/` e temporária: cobre STU-57 sem mudança. |
| Canal `cantae/system_settings` | `MainActivity.kt`, `AppDelegate.swift` | Padrão para o canal novo `cantae/storage` (espaço livre). |
| `just_audio` `setClip` | dependência existente | Prévia limitada ao trecho (STU-23..25). |
| `ConfirmSheet`, `ChoiceTile`, `EmptyState`, `InlineBanner`, `Toast`, `CantaeScaffold`, `NavPill`, `PrimaryButton`/`SecondaryButton`/`TonalButton`/`DestructiveButton`, `VoicePartBadge`, `MonoNumbersText`, `PlaybackProgress` (régua) | `lib/presentation/widgets/` | Telas e sheets do Studio. |
| `naipeDisplayName`, `voicePartForNaipe` | `lib/presentation/widgets/naipe_labels.dart` | Nome e cor do destino. |

### Integration Points

| System | Integration Method |
| --- | --- |
| Rota `studio` | Passa a `/studio/:id` (nome `studio`), aberta pelo Detalhe e pelo vazio do Alinhamento com `pathParameters: {'id': song.id}`. |
| Detalhe da música | Lê `studioDraftExistsProvider(songId)` para o banner "Você tem um corte em andamento." (STU-51/52). Ao apagar a música, chama `StudioDraftRepository.discard(songId)` (STU-54). |
| Banco | Migração v7 → v8: `createTable(studioSourcesTable)` e `createTable(studioSegmentsTable)`, só aditiva (AD-009). |
| Startup | `bootstrapStudio()` em `main.dart` apaga `<temp>/studio/` (STU-60). |
| Alinhamento | "Alinhar entradas" do resultado faz `goNamed('track-align', {'id'})`. |
| Pacote / sala / backup | Nada a mudar: exportador e sala leem só `song.tracks`; o rascunho nunca é uma faixa (STU-56). Teste de prova no E2E. |

---

## Components

### Domain (`lib/domain/studio/`, puro, sem Flutter/plugin)

#### `TimeCode`
- **Purpose**: Converter `mm:ss.s` ↔ ms.
- **Interfaces**: `static Result<int, ValidationFailure> parse(String text)`; `static String format(int ms)` (ex.: `05:23.5`; acima de 60 min não ocorre pelo limite).
- **Failure codes**: `time.format`.

#### `SegmentTarget`
- **Purpose**: Destino de um trecho: naipe padrão, naipe próprio (id) ou Playback.
- **Interfaces**: `SegmentTarget.naipe(Naipe)`, `.custom(String customNaipeId)`, `.playback()`; igualdade por valor; `bool matchesTrack(SongTrack t)`.

#### `StudioSegment` (entity)
- `id`, `startMs`, `endMs` (fim excluso), `target` (nullable), `status` (`draft | extracted | failed`), `order`.

#### `StudioSource` (entity)
- `songId`, `fileName` (exibição), `format`, `durationMs`, `sizeBytes`, `sha256`, `hasWaveform`.

#### `StudioLimits`
- `maxSourceBytes = 400 MB`, `maxSourceMs = 60 min`, `minSegmentMs = 500`, `maxSegments = 16`, `toleranceMs = 50`, `defaultSegmentMs = 10 000`, `outputBitrate = 192 000`.

#### `SegmentRules`
- **Purpose**: Problemas de cada trecho e se a extração pode começar.
- **Interfaces**:
  - `static Map<String, List<SegmentIssue>> check(List<StudioSegment> segments, int sourceMs)` — `noTarget`, `tooShort`, `duplicateTarget`, `outOfBounds`, `overlap` (informativo).
  - `static bool canExtract(...)` — nenhum problema bloqueante e ao menos um trecho não extraído.
  - `static Result<StudioSegment, ValidationFailure> moveStart/moveEnd(segment, ms, sourceMs)` — STU-17 (`time.out_of_range`, `time.order`).
  - `static StudioSegment newAt(int playheadMs, int sourceMs, String id)` — STU-10.
- **Reuses**: nada; failure-first tests antes do código (AD-005).

#### `ExtractionPlan`
- **Purpose**: A partir da música atual e dos trechos, quais faixas serão substituídas (STU-29, STU-61).
- **Interfaces**: `static ExtractionPlan build(Song song, List<StudioSegment> segments)` → `replaced: List<SegmentTarget>`, `segments` em ordem, `estimatedBytes` (duração × 192 kbps / 8 × 1,1).

#### Ports
- `AudioToolkit`:
  - `Future<Result<int, StudioFailure>> probeDurationMs(String path)` — `studio.unreadable`.
  - `Future<Result<Uint8List, StudioFailure>> waveform(String path, {required int peaksPerSecond})` — picos 0–255.
  - `ExtractionJob extract({required String source, required int startMs, required int endMs, required String output})` — `progress` (Stream<int ms>), `done` (Future<Result<Unit, StudioFailure>>), `cancel()`.
- `StudioDraftRepository`: `load(songId)`, `saveSource`, `saveSegments(songId, segments)`, `discard(songId)` (linhas + pasta), `exists(songId)`.
- `FreeSpaceReader`: `Future<int?> freeBytes()` (nulo = desconhecido → não bloqueia).

### Data (`lib/data/studio/`)

#### `StudioSourceImporter`
- **Purpose**: STU-03..08: copiar a fonte escolhida para `library/studio/<songId>/source.<ext>` (`.part` + rename), sniff do cabeçalho, limite de 400 MB, `probeDurationMs`, limite de 60 min, forma de onda em `waveform.bin`, salvar a linha. Em qualquer falha apaga o que criou e devolve `studio.unreadable` ou `studio.too_large`.
- **Reuses**: `detectAudioFormat` (cabeçalho), `sha256OfFile`, `TrackFilePicker.releaseTemporaryFiles`.

#### `StudioExtractor`
- **Purpose**: STU-31..40.
- **Flow**: `freeBytes` < `estimatedBytes + 50 MB` → `studio.no_space`. Pasta `<temp>/studio/<runId>/`. Para cada trecho: `extract` → `TrackFileInspector.inspect` → `probeDurationMs` dentro de ±50 ms → válido ou falha (marca `failed`). Cancelar: `job.cancel()`, apaga a pasta da execução, devolve `cancelled` sem tocar na música. No fim: `SongTracksSaver.save` com as faixas atuais (menos as substituídas) + novas; marca trechos `extracted`/`failed` no repositório; apaga a pasta da execução.
- **Interfaces**: `Stream<ExtractionProgress> run(Song song, StudioDraft draft)` → eventos `progress(segmentId, percent)`, `finished(ExtractionResult)`, `cancelled`; `cancel()`.

#### `DriftStudioDraftRepository`
- Tabelas novas, `discard` em transação + apagar a pasta `library/studio/<songId>/`.

### Infrastructure

#### `FfmpegAudioToolkit` (`lib/infrastructure/audio/ffmpeg_audio_toolkit.dart`)
- Argumentos sempre por lista (`executeWithArgumentsAsync`), tempos formatados em segundos com 3 casas por código próprio, caminhos gerados pelo app (STU-58). Comando de corte: `['-y','-ss',start,'-i',src,'-t',dur,'-vn','-c:a','aac','-b:a','192k','-ar','44100',out]`. Forma de onda: decodifica para PCM mono 2 kHz num arquivo temporário e reduz a picos com `Isolate.run`. Logs do FFmpeg nunca vão para `print` (callback de log nulo e `FFmpegKitConfig.enableLogCallback` silencioso) — STU-59.

#### `MethodChannelFreeSpaceReader` + canal `cantae/storage`
- Android: `StatFs(filesDir.path).availableBytes`. iOS: `volumeAvailableCapacityForImportantUsageKey` da pasta Documents.

#### `bootstrapStudio()` — apaga `<temp>/studio/` no início (STU-60).

### Presentation

#### `StudioNotifier` (`lib/presentation/providers/studio_notifier.dart`)
- `StateNotifierProvider.autoDispose.family<StudioNotifier, StudioState, String>` por música. Salva os trechos a cada mudança (STU-47) com debounce de 300 ms enquanto arrasta. Dono do `SegmentPreviewPlayer` (dispose para a prévia, STU-27). Depois de publicar: `ref.invalidate(songsProvider)` e `songByIdProvider(id)` (lição L-048).

#### `SegmentPreviewPlayer`
- Um `AudioPlayer` do `just_audio`: `setFilePath(source)`, `setClip(start, end)`, `play`; ao `completed` pausa e volta ao início do clipe (STU-24); mudança de limite chama `setClip` de novo (STU-25).

#### Telas e widgets
- `StudioScreen` (`screens/studio/`): estados da máquina acima; rodapé com uma única primária por estado ("Importar áudio", "Extrair faixas", "Alinhar entradas").
- `WaveformView` (componente novo): picos, régua de tempo (Geist Mono), playhead, regiões dos trechos na cor do naipe + letra, área sobreposta hachurada, alças de 44 dp com `Semantics(slider, increased/decreased ±100 ms)` (STU-64).
- `SegmentRow` (componente novo): `VoicePartBadge` + destino, campos `mm:ss.s` de início e fim (Geist Mono), duração, mensagens de problema, "Ouvir"/"Parar", "Remover".
- `SegmentTargetSheet`: `ChoiceTile`s em rádio (naipes padrão, próprios, Playback) — STU-14.
- Sheets com `ConfirmSheet`: sobreposição (STU-28), substituição (STU-29), sair (STU-49), descartar (STU-50/52).
- `StudioResultView`: faixas criadas, falhas, escolha sobre a fonte (STU-41..46).

---

## Data Models

```dart
// lib/infrastructure/database/tables/studio_sources_table.dart
class StudioSourcesTable extends Table {
  String get tableName => 'studio_sources';
  TextColumn get songId => text().references(SongsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get fileName => text()();      // exibição
  TextColumn get format => text()();        // AudioFormat.name
  IntColumn get durationMs => integer()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256 => text()();
  BoolColumn get hasWaveform => boolean()();
  Set<Column> get primaryKey => {songId};   // um rascunho por música
}

// lib/infrastructure/database/tables/studio_segments_table.dart
class StudioSegmentsTable extends Table {
  String get tableName => 'studio_segments';
  TextColumn get id => text()();
  TextColumn get songId => text().references(StudioSourcesTable, #songId, onDelete: KeyAction.cascade)();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  TextColumn get targetKind => text().nullable()();     // naipe | custom | playback
  TextColumn get targetNaipe => text().nullable()();    // Naipe.name
  TextColumn get targetCustomNaipeId => text().nullable()();
  TextColumn get status => text()();                    // draft | extracted | failed
  IntColumn get position => integer()();
  Set<Column> get primaryKey => {id};
}
```

Arquivos: `library/studio/<songId>/source.<ext>`, `library/studio/<songId>/waveform.bin` (1 byte por pico, 10 picos/s → 36 000 bytes para 60 min). Temporários de extração: `<temp>/studio/<runId>/<segmentId>.m4a`.

`SongTrack` **não muda**: as colunas de auditoria do PRD (`sourceType`, `segmentStartMs`…) não têm leitor no Núcleo; ficam fora (sem especulação). A faixa gerada usa `fileName` = "<destino>.m4a" e `fileSizeBytes` do inspector.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| Fonte com formato errado ou que não decodifica | `studio.unreadable`; arquivos criados apagados | Toast STU-05; Studio volta ao vazio |
| Fonte > 400 MB ou > 60 min | `studio.too_large`; cópia apagada (tamanho checado antes de copiar) | Toast STU-06 |
| Forma de onda falha | `hasWaveform = false`, segue | Régua sem picos + aviso STU-63 |
| Espaço insuficiente | `studio.no_space` antes de começar | Toast STU-38 |
| Um trecho falha (FFmpeg, inspeção, duração fora de ±50 ms, > 100 MB) | Trecho `failed`; temporário apagado; os outros seguem | Resultado lista a falha (STU-37/41) |
| Cancelar | `job.cancel()`, pasta da execução apagada, música intacta | Volta ao Studio (STU-36) |
| `SongTracksSaver` falha | Saver já desfaz os arquivos importados; trechos voltam a `draft` | Resultado STU-46 com "Tentar de novo" |
| App morto no meio | `<temp>/studio/` apagado no próximo início | Rascunho intacto (STU-60) |
| Fonte do rascunho sumiu | Estado `SourceMissing` | STU-53 |
| Plataforma sem o canal de espaço | `freeBytes` nulo → não bloqueia | Falha cai no STU-37 se faltar espaço |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| Dependência nativa grande (FFmpeg) | `pubspec.yaml` | APK universal +77 MB; por ABI, ~+21 MB num celular arm64 | Variante só de áudio. Publicar como App Bundle (a loja entrega só a ABI do aparelho) ou `--split-per-abi`; registrado no AD-023 e levado à Fase 6 (release). |
| LGPL-3.0 | dependência nova | Obrigação de aviso de licença e de permitir trocar a biblioteca | Android `.so` e iOS XCFramework são ligados dinamicamente; o `LICENSES/NOTICE.txt` do pacote entra na tela de licenças do Flutter (`LicenseRegistry`) numa tarefa. |
| iOS não compila nem roda aqui (sem Mac) | `AppDelegate.swift`, plugin iOS | Código Swift do canal e o plugin no iOS ficam sem prova | Swift mínimo, no padrão do canal existente; roteiro de dispositivo cobre iOS. |
| Teste com FFmpeg só roda em aparelho/emulador | `FfmpegAudioToolkit` | `flutter test` não exercita o motor | Port `AudioToolkit` com fake nos testes de widget/E2E; teste de integração no emulador para o toolkit real (padrão do spike). |
| Rota `studio` sem id | `lib/presentation/routing/app_router.dart:106` | Chamadores atuais não passam a música | Muda para `/studio/:id`; os dois chamadores (`song_detail_screen.dart:244`, `track_align_screen.dart:175`) passam o id. Testes de rota existentes são atualizados (mudança aprovada). |
| Provider cacheado depois de publicar | `library_providers.dart:14`, `song_detail_providers.dart:13` | Tela velha após extrair | Invalida os dois e o E2E confere na tela (lição L-048). |
| Uso de armazenamento | `file_storage_usage_reader.dart` | Fonte do rascunho conta como "biblioteca" | Aceitável (é espaço real do app); conferido no E2E de privacidade. |

---

## Tech Decisions

| Decision | Choice | Rationale |
| --- | --- | --- |
| Motor de corte | `ffmpeg_kit_flutter_new_audio ^2.6.2` atrás do port `AudioToolkit` | Escolha do usuário; spike: 0 ms de erro, 4 × 5 min em ~48 s; iOS 14 mantido. → **AD-023** |
| Sempre reencodar | AAC-LC 192 kbps 44,1 kHz em M4A | Precisão medida; stream copy fora do Núcleo. |
| Publicação | `SongTracksSaver` existente, uma operação | Já atômico e testado; nada novo para garantir STU-39. |
| Rascunho | Duas tabelas novas + pasta `library/studio/<songId>/` | Sobrevive ao app; apagado pelo "Apagar tudo" sem mudança. |
| Espaço livre | Canal `cantae/storage` | Sem dependência; segue o canal existente. |
| `SongTrack` | Sem colunas novas | Auditoria do PRD não tem leitor no Núcleo. |
