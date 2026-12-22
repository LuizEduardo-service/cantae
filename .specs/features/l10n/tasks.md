# L10n Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/l10n/spec.md`
**Design**: inline (decisions in the spec's assumptions table: `context.l10n` with pt-BR fallback, `l10nProvider`, generated files in git, guard test)
**Branch**: `feature/l10n`
**Status**: Ready (execution inline, as in `layout-base`)

**Migration rule (every Phase 2 task):** move each UI literal of the task's files to `lib/l10n/app_pt.arb` with the same text, read it with `context.l10n.<key>` in widgets or `ref.read(l10nProvider).<key>` in notifiers, regenerate with `flutter gen-l10n`, remove the files from the guard's `pending` list, and keep every existing test's expected text unchanged (L10N-06). Keys are camelCase, prefixed by screen (`songDetail...`, `studio...`); shared ones get no prefix.

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec. Guidelines found: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| App wiring (`lib/main.dart`, `lib/l10n/`) | widget | L10N-01..04 | `test/presentation/l10n/l10n_test.dart` | `flutter test <file>` |
| Guard (`test/presentation/l10n/`) | unit (self-test) | Each clause of L10N-11..14 has its own failing case | `test/presentation/l10n/ui_literal_guard_test.dart` | `flutter test <file>` |
| Migrated widget or screen | widget (existing) | Existing tests pass unchanged; the guard covers the file; plural ACs get a new test | `test/presentation/...` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test test/presentation/l10n <task test dirs>` |
| Build | Last task of a phase | `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Foundation

```
T1 → T2 → T3
```

### Phase 2: Migration

```
T4 → T5 → T6 → T7 → T8 → T9 → T10 → T11 → T12 → T13 → T14
```

### Phase 3: Closing

```
T15
```

---

## Task Breakdown

### T1: Localization wiring in the app [x]

**What**: add `flutter_localizations` and `intl` (SDK), `generate: true`, `l10n.yaml` (`arb-dir: lib/l10n`, `template-arb-file: app_pt.arb`, `nullable-getter: false`), `app_pt.arb` with `appTitle`; `CantaeApp` declares pt-BR locale, supported locales and delegates; generated files committed.
**Where**: `pubspec.yaml`, `l10n.yaml`, `lib/l10n/`, `lib/main.dart`
**Depends on**: None
**Requirement**: L10N-01, L10N-02

**Done when**:

- [x] Test mounts the real `CantaeApp`: `AppLocalizations.of` not null, `backButtonTooltip == 'Voltar'`, app locale pt-BR (Flutter's `pt` is Brazilian; `pt_PT` is Portugal, so the locale is `Locale('pt')`)

**Tests**: widget
**Gate**: quick

---

### T2: `context.l10n` and `l10nProvider` [x]

**What**: extension on `BuildContext` returning `AppLocalizations`, falling back to `lookupAppLocalizations(pt_BR)` without a delegate; `l10nProvider` returning the pt-BR instance.
**Where**: `lib/l10n/l10n.dart`
**Depends on**: T1
**Requirement**: L10N-03, L10N-04

**Done when**:

- [x] Test: plain `MaterialApp` without delegates reads `appTitle` through `context.l10n`
- [x] Test: `ProviderContainer().read(l10nProvider).appTitle` is the ARB text

**Tests**: widget
**Gate**: quick

---

### T3: Guard test against UI literals [x]

**What**: a test that scans `lib/presentation/**.dart` and fails on UI literals with file:line. Two lists: `redesign` (#14 files, permanent) and `pending` (files not yet migrated, emptied by Phase 2). Fails on a listed file that is missing or has no literal left.
**Where**: `test/presentation/l10n/ui_literal_guard.dart`, `test/presentation/l10n/ui_literal_guard_test.dart`
**Depends on**: T2
**Requirement**: L10N-11, L10N-12, L10N-13, L10N-14

**Done when**:

- [x] Self-tests: a literal in a non-listed source fails with file:line (L10N-11)
- [x] Self-tests, one per clause: `'Abc'`, `'água'`, `'two words'` flagged; import, comment, annotation, `// l10n-ignore`, `'snake_key'`, `'/route'` not flagged (L10N-12)
- [x] Self-tests: a listed path that does not exist fails (L10N-13); a listed file with no literal fails (L10N-14)
- [x] The real scan passes with the current lists

**Note (T3):** the scan found 62 files: 12 of the #14 screens and notifiers in `redesign`, 50 in `pending`. `assert` messages are developer text and get `// l10n-ignore` (L10N-16). A capital counts only at the start of a word, so camelCase keys are not text.

**Tests**: unit
**Gate**: build

---

### T4: Shared widgets [x]

**What**: migrate every file of `lib/presentation/widgets/`. Context-free helpers (`naipeDisplayName`, `naipeLabel`, `trackDisplayName`, `mixLabelText`, `describeSegmentTarget`, `NaipeSelector.nameOf`) take `AppLocalizations` as first argument; their callers in screens pass `context.l10n`. `RoomListening` (uses `naipeDisplayName`) is migrated here too, with an optional `l10n` defaulting to `l10nPtBr`.
**Where**: `lib/presentation/widgets/`, `lib/presentation/providers/room_listening.dart`, helper call sites, `lib/l10n/app_pt.arb`
**Depends on**: None (phase order)
**Requirement**: L10N-05, L10N-06, L10N-07, L10N-15, L10N-16

**Done when**:

- [x] Files out of `pending`; guard and full suite green (2701), the only test edit is `naipe_labels_test` passing `l10nPtBr` to `trackDisplayName`
- [x] `assert` messages marked `// l10n-ignore` (L10N-16)

**Note (T4):** widgets A–M and N–Z were one task in the end: the helper signature change reached every widget that names a naipe.

**Tests**: widget
**Gate**: build

---

### T5: Routing [x]

**What**: `lib/presentation/routing/open_solo_player.dart`. `formatMegabytes` ("12,4 MB") moved later, once the guard read nested interpolation (see fix after T6).
**Where**: that file, `lib/l10n/app_pt.arb`
**Depends on**: T4
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] File out of `pending`; guard and its tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T6: Shared room providers, onboarding, coming soon, room, visitor [x]

**What**: `active_room_notifier`, `room_now_playing_bridge`, `room_exit_notice`, `visitor_room_notifier`, and screens `onboarding`, `coming_soon`, `room`, `room_member`, `room_visitor`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T5
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Note (T6):** code with neither a `BuildContext` nor a `ref` (room states, `roomDisplayName`, `roomIdleClosedNotice`, `ActiveRoomNotifier`) reads `l10nPtBr`, marked as a shortcut in `lib/l10n/l10n.dart`; notifiers with a `ref` read `l10nProvider`. Full suite green (2701) with no test edit.

**Tests**: widget
**Gate**: quick

---

### T7: Song detail, with the line-count plural [x]

**What**: `song_detail` screen and `song_detail_providers`; "Sincronizar letra · {count} linha(s)" becomes an ICU plural.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T6
**Requirement**: L10N-05, L10N-08, L10N-09

**Done when**:

- [x] New test: 1 line shows "Sincronizar letra · 1 linha"; 2 lines show "2 linhas" (red first). With no line the screen already reads "Letra não sincronizada"; L10N-09 corrected to ≥ 2
- [x] Files out of `pending`; existing tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T8: Song editor [x]

**What**: `song_editor` screens and sheets, `song_editor_notifier`, `track_upload_providers`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T7
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T9: Lyrics editor [x]

**What**: `lyrics_editor` screen and `lyrics_editor_notifier`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T8
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T10: Track align [x]

**What**: `track_align` screen and `track_align_notifier`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T9
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T11: Studio [x]

**What**: `studio` screens and sheets, `studio_notifier`, `studio_providers`, `segment_preview_player`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T10
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T12: Solo player [x]

**What**: `solo_player` screen, `solo_player_notifier`, `click_track_builder_provider`, `background_audio_providers` if they carry UI text.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T11
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: quick

---

### T13: Package import, with track and line plurals [x]

**What**: `package_import` screen and conflict sheet, `package_import_notifier`, `song_export_notifier`; the "1 faixa / N faixas" and "1 linha / N linhas" counts become ICU plurals.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T12
**Requirement**: L10N-05, L10N-10

**Done when**:

- [x] Existing conflict-sheet tests green unchanged; new test for "1 faixa" / "0 linhas"
- [x] Files out of `pending`

**Note (T13):** the new "0 linhas" case caught a bug: gen-l10n turns `=1` into the `one` case, and pt's CLDR `one` covers 0, so zero read "1 linha". Every plural now has `=0`, and `l10n_access_test` fails on a plural without it.

**Tests**: widget
**Gate**: quick

---

### T14: History and your data [x]

**What**: `history` and `privacy` screens, `rehearsal_history_notifier`, `personal_data_export_notifier`, `rehearsal_providers`.
**Where**: those files, `lib/l10n/app_pt.arb`
**Depends on**: T13
**Requirement**: L10N-05, L10N-06, L10N-07

**Done when**:

- [x] Files out of `pending`; guard and their tests green unchanged

**Tests**: widget
**Gate**: build

---

### T15: Drop the pending list and document the rule [ ]

**What**: remove the empty `pending` list from the guard (only `redesign` stays); document ARB location, `context.l10n`, `l10nProvider` and the guard in `AGENTS.md` §3 and `docs/design/UI_GUIDELINES.md`.
**Where**: `test/presentation/l10n/ui_literal_guard_test.dart`, `AGENTS.md`, `docs/design/UI_GUIDELINES.md`
**Depends on**: None (phase order)
**Requirement**: L10N-13

**Done when**:

- [ ] Guard has only the #14 list; build gate green

**Tests**: unit
**Gate**: build

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | None (phase order) | start of Phase 2 | ✅ |
| T5 | T4 | T4 → T5 | ✅ |
| T6 | T5 | T5 → T6 | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | T8 | T8 → T9 | ✅ |
| T10 | T9 | T9 → T10 | ✅ |
| T11 | T10 | T10 → T11 | ✅ |
| T12 | T11 | T11 → T12 | ✅ |
| T13 | T12 | T12 → T13 | ✅ |
| T14 | T13 | T13 → T14 | ✅ |
| T15 | None (phase order) | start of Phase 3 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | App wiring | widget | widget | ✅ |
| T2 | App wiring | widget | widget | ✅ |
| T3 | Guard | unit | unit | ✅ |
| T4–T14 | Migrated widget or screen | widget | widget | ✅ |
| T15 | Guard | unit | unit | ✅ |
