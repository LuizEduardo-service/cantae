# Telas das abas Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/telas-abas/spec.md`
**Design**: none (layout and text source only; the spec's decisions table is the design)
**Branch**: `feature/telas-abas`
**Status**: In Progress (fix round: T12..T17 from validation.md and the ui-reviewer)

**Rules for every task:** tests assert the spec outcome, not the code; each clause of a compound AC gets its own assertion; texts move to `lib/l10n/app_pt.arb` word for word (ABA-12), with an existing key reused when its value is identical; new keys are prefixed `library…`, `profile…`, `roomCreate…`, `roomJoin…`, `songChoice…`; after ARB edits run `flutter gen-l10n` and commit the generated files; a file with no UI literal left leaves the guard's `redesign` list in the same commit (ABA-11); colors and sizes only from `theme/`; no change to `CantaeScaffold`, `CantaeNavBar`, `SegmentedControl` (shared with `telas-sala`).

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7, `UI_GUIDELINES.md` §2.1, `test/helpers/layout_matrix.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Screens and widgets | widget | ABA-01..14; `expectLayoutMatrix` (320×640, 360×640, 390×844, 600×960 × 1.0/1.3/2.0 × light/dark) per screen | `test/presentation/screens/...`, `test/presentation/widgets/...` | `flutter test <file>` |
| l10n guard | widget (static scan) | ABA-11: the 7 files out of `redesign` and with no literal | `test/presentation/l10n/ui_literal_guard_test.dart` | `flutter test test/presentation/l10n` |
| Docs (UI_SPEC) | none | build gate only | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files> test/presentation/l10n` |
| Build | Last task of a phase | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Biblioteca

```
T1 → T2 → T3 → T4
```

### Phase 2: Perfil

```
T5 → T6 → T7
```

### Phase 3: Salas and docs

```
T8 → T9 → T10 → T11
```

### Phase 4: Fix round (Verifier FAIL, ui-reviewer REJECTED)

```
T12 → T13 → T14 → T15 → T16 → T17
```

---

## Task Breakdown

### T1: Biblioteca texts from the ARB, plural count [x]

**What**: Every Biblioteca text read from the ARB; the count uses a plural ("1 música", "3 músicas", "0 músicas") with the number in Geist Mono; `library_screen.dart` leaves the guard's `redesign` list.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: None
**Requirement**: ABA-03, ABA-06, ABA-11, ABA-12

**Done when**:

- [x] "1 música" with one song, "3 músicas" with three, "0 músicas" when filtered to nothing; the number's style is Geist Mono
- [x] Loading, empty, filtered-empty and error texts unchanged (existing tests pass untouched, except "1 músicas" → "1 música")
- [x] Guard test passes with the file out of `redesign`

**Tests**: widget
**Gate**: quick

---

### T2: "Nova música" beside "Importar" at the top [x]

**What**: With songs, the top line shows the NavPills "Nova música" (→ `song-create`) and "Importar" (→ `package-import`), wrapping when narrow; with an empty library, only "Importar".
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T1
**Requirement**: ABA-01, ABA-02

**Done when**:

- [x] With songs: both pills above the title; "Nova música" opens song-create; "Importar" opens package-import
- [x] Empty: no "Nova música" pill; "Cadastrar primeira música" and "Abrir pacote .cantae" stay
- [x] At 320 dp / 200 % both pills whole inside the screen

**Tests**: widget
**Gate**: quick

---

### T3: One scrolling area on the Biblioteca [x]

**What**: Search, filters, count, sort and list scroll together under the title; count and sort wrap when they don't fit; filtered-empty shows inside the scroll area.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T2
**Requirement**: ABA-04, ABA-05, ABA-06, ABA-10, ABA-13

**Done when**:

- [x] Scrolling moves the search field and the song list together
- [x] At 320×640 / 200 % no overflow, and the first song row is reached by scrolling
- [x] "Nada encontrado para "…"" and "Limpar busca" are inside the scroll area; "Limpar busca" empties the field and the filter
- [x] `expectLayoutMatrix` passes for loading, populated, empty, filtered-empty and error

**Tests**: widget
**Gate**: quick

---

### T4: Long song title wraps to 2 lines [x]

**What**: `SongRow` title at most 2 lines, badges below it at 200 % with a long title.
**Where**: `lib/presentation/widgets/song_row.dart`
**Depends on**: T3
**Requirement**: ABA-14

**Done when**:

- [x] A long title at 320 dp / 200 % takes 2 lines at most, ellipsis after
- [x] The badges sit below the title

**Tests**: widget
**Gate**: build (end of phase)

---

### T5: Profile form texts from the ARB [x]

**What**: Every `ProfileForm` text read from the ARB; the file leaves `redesign`.
**Where**: `lib/presentation/screens/profile/profile_form.dart`
**Depends on**: None (phase order)
**Requirement**: ABA-11, ABA-12

**Done when**:

- [x] Existing form tests pass untouched (texts word for word)
- [x] Guard test passes with the file out of `redesign`

**Tests**: widget
**Gate**: quick

---

### T6: Perfil texts from the ARB and the layout matrix [x]

**What**: Every Perfil text read from the ARB; the screen passes the matrix; the file leaves `redesign`.
**Where**: `lib/presentation/screens/profile/profile_screen.dart`
**Depends on**: T5
**Requirement**: ABA-07, ABA-10, ABA-11, ABA-12

**Done when**:

- [x] Existing Perfil tests pass untouched
- [x] `expectLayoutMatrix` passes with card, "Aparência", "Nas salas, mostrar" and "Seus dados" present

**Tests**: widget
**Gate**: quick

---

### T7: Editar perfil texts and the fixed footer across the matrix [x]

**What**: Every Editar perfil text read from the ARB; "Salvar perfil" visible without scrolling in every matrix cell; the file leaves `redesign`.
**Where**: `lib/presentation/screens/profile/profile_edit_screen.dart`
**Depends on**: T6
**Requirement**: ABA-08, ABA-10, ABA-11, ABA-12

**Done when**:

- [x] `expectLayoutMatrix` passes; in each cell "Salvar perfil" lies inside the screen
- [x] Existing tests pass untouched

**Tests**: widget
**Gate**: build (end of phase)

---

### T8: Song choice sheet texts and the matrix [x]

**What**: Every "Música da sala" sheet text read from the ARB; the open sheet passes the matrix; the file leaves `redesign`.
**Where**: `lib/presentation/screens/room_create/song_choice_sheet.dart`
**Depends on**: None (phase order)
**Requirement**: ABA-09, ABA-10, ABA-11, ABA-12

**Done when**:

- [x] Existing sheet tests pass untouched
- [x] `expectLayoutMatrix` passes with the sheet open and "Sem música" reachable

**Tests**: widget
**Gate**: quick

---

### T9: Criar sala texts and the fixed footer across the matrix [x]

**What**: Every Criar sala text read from the ARB (public `HostSectionLabel`, `HostPeopleSections` unchanged); "Começar a conduzir" inside the screen in every cell; the file leaves `redesign`.
**Where**: `lib/presentation/screens/room_create/room_create_screen.dart`
**Depends on**: T8
**Requirement**: ABA-09, ABA-10, ABA-11, ABA-12

**Done when**:

- [x] `expectLayoutMatrix` passes on the ready room with a request and a person; "Começar a conduzir" inside the screen in each cell
- [x] Existing tests pass untouched

**Tests**: widget
**Gate**: quick

---

### T10: Entrar em sala texts and the matrix [x]

**What**: Every Entrar em sala text read from the ARB; the screen passes the matrix with its footer ("Entrar como") inside the screen; the file leaves `redesign`.
**Where**: `lib/presentation/screens/room_join/room_join_screen.dart`
**Depends on**: T9
**Requirement**: ABA-09, ABA-10, ABA-11, ABA-12

**Done when**:

- [x] `expectLayoutMatrix` passes; the "Entrar como" control inside the screen in each cell
- [x] Existing tests pass untouched

**Tests**: widget
**Gate**: quick

---

### T11: UI_SPEC §6.2 with "Nova música" at the top [x]

**What**: §6.2 "Topo" names "Nova música" and "Importar"; the provisional "Nova música no fim da lista" goes; the content line says it all scrolls as one area.
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: T10
**Requirement**: ABA-01, ABA-04

**Done when**:

- [x] §6.2 matches the screen; full gate green

**Tests**: none
**Gate**: build

---

### T12: ABA-09 wording for Entrar em sala [x]

**What**: ABA-09 in spec.md says where each screen's action lives: Criar sala's "Começar a conduzir" in the fixed footer; Entrar em sala's "Entrar" in the code card and "Entrar como" in the fixed footer (UI_SPEC §6.8).
**Where**: `.specs/features/telas-abas/spec.md`
**Depends on**: None (phase order)
**Requirement**: ABA-09

**Done when**:

- [x] ABA-09 matches UI_SPEC §6.8 (Verifier spec-precision gap closed)

**Tests**: none
**Gate**: quick

---

### T13: Entrar em sala with the keyboard open [x]

**What**: While the keyboard is open the "Entrar como" footer hides and the code card scrolls into view, so the code field and "Entrar" sit fully above the keyboard; without it, "Entrar" is reachable above the footer.
**Where**: `lib/presentation/screens/room_join/room_join_screen.dart`
**Depends on**: T12
**Requirement**: ABA-09, ABA-10

**Done when**:

- [x] 320×640 and 360×640, 100/130/200 %, Cantor and Visitante, 260 dp keyboard: no overflow, code field and "Entrar" inside the area above the keyboard (red first)
- [x] Every matrix size and scale without keyboard: "Entrar" and the code field reachable, above the footer

**Tests**: widget
**Gate**: quick

---

### T14: Titles capped like the scaffold's [x]

**What**: Perfil, Editar perfil and Entrar em sala put their title in `CantaeScaffold(title:)`, which caps its growth.
**Where**: `lib/presentation/screens/profile/profile_screen.dart`
**Depends on**: T13
**Requirement**: ABA-07, ABA-08, ABA-09

**Done when**:

- [x] At 200 % each title's text scale equals the Biblioteca title's (red first)

**Tests**: widget
**Gate**: quick

---

### T15: Count and "Nada encontrado" announced [x]

**What**: The Biblioteca count and the filtered-empty message are live regions.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T14
**Requirement**: ABA-03, ABA-13

**Done when**:

- [x] Both carry the live-region flag (red first)

**Tests**: widget
**Gate**: quick

---

### T16: Sort position pinned [x]

**What**: Test that the sort sits below the count at 320×640 / 200 % and beside it at 390 dp / 100 % (Verifier M5).
**Where**: `test/presentation/screens/library/library_screen_test.dart`
**Depends on**: T15
**Requirement**: ABA-05

**Done when**:

- [x] The test fails with the sort always beside the count, passes on the code

**Tests**: widget
**Gate**: quick

---

### T17: Skeleton row height from tokens [ ]

**What**: The loading skeleton row's height comes from spacing tokens, not a literal 56.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T16
**Requirement**: ABA-06

**Done when**:

- [ ] No literal height; full gate green

**Tests**: widget
**Gate**: build
