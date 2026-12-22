# Naipes Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/naipes/spec.md`
**Design**: inline (decisions in the spec's assumptions table)
**Branch**: `feature/naipes`
**Status**: Ready (execution inline, as in `l10n`)

**Rules for every task:** tests first for new behavior (red, then green); each clause of a compound AC gets its own assertion (lesson L-038); new UI text goes to `lib/l10n/app_pt.arb`; colors only from `theme/`.

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`lib/domain/`) | unit | NAI-01, 06, 21 | `test/domain/...` | `flutter test <file>` |
| Data (wire, package, Studio) | unit | NAI-05, 17, 18, 20 | `test/data/...` | `flutter test <file>` |
| Widgets and screens | widget | NAI-02..04, 08..16, 19; 320 dp / 200% where the AC says so | `test/presentation/...` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task of a phase | `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Domain and data

```
T1 → T2 → T3 → T4 → T5
```

### Phase 2: Screens

```
T6 → T7 → T8
```

### Phase 3: Closing

```
T9
```

---

## Task Breakdown

### T1: Mezzo-soprano and Barítono in the enum, badge and names [x]

**What**: `Naipe.mezzoSoprano` and `Naipe.baritone` appended after `custom`; `standardNaipes` constant in display order; `VoicePart.mezzo` / `VoicePart.baritono` with the approved colors and letters Mz / Br; names in the ARB; every exhaustive switch over `Naipe` maps the new values (`naipeDisplayName`, `voicePartForNaipe`, Studio file names).
**Where**: `lib/domain/entities/naipe.dart`, `lib/presentation/theme/voice_part_colors.dart`, `lib/presentation/widgets/voice_part_badge.dart`, `lib/presentation/widgets/naipe_labels.dart`, `lib/data/studio/studio_extractor.dart`, `lib/l10n/app_pt.arb`
**Depends on**: None
**Requirement**: NAI-01, NAI-03, NAI-05

**Done when**:

- [x] `standardNaipes` equals the 6 in order; old enum indices unchanged (soprano 0, contralto 1, tenor 2, bass 3, custom 4)
- [x] Badge shows "Mz" / "Br" with the approved background and text colors in light and dark
- [x] Display names "Mezzo-soprano" and "Barítono"; Studio file names `Mezzo-soprano.m4a` / `Barítono.m4a`

**Tests**: unit + widget
**Gate**: quick

---

### T2: Complete with one naipe track [x]

**What**: `Song.isComplete` true with ≥ 1 non-playback track; RF15 updated in both PRDs; new AD in `.specs/STATE.md`.
**Where**: `lib/domain/entities/song.dart`, `lib/presentation/widgets/song_row.dart`, `docs/prd-cantae-mvp-consolidado.md`, `docs/prd-cantae-refatorado.md`, `.specs/STATE.md`
**Depends on**: T1
**Requirement**: NAI-06, NAI-07, NAI-22

**Done when**:

- [x] Biblioteca row: only filled badges of the naipes it has, in order; "Incompleta" with no naipe track (tests that encoded the old rule rewritten to the new one, incl. the package-conflict e2e signal)
- [x] Only Tenor → complete; only a custom naipe → complete; only playback → incomplete; no tracks → incomplete

**Tests**: unit
**Gate**: quick

---

### T3: One list of standard naipes everywhere [x]

**What**: replace the copied lists with `standardNaipes` (mix plan, editor notifier, Detalhe, Alinhamento, Studio target sheet, profile form, profile repository); `NaipeSelector` takes the badge letter instead of the first character.
**Where**: `lib/domain/rehearsal_room/room_mix_plan.dart`, `lib/presentation/screens/track_align/track_align_screen.dart`, `lib/presentation/screens/studio/segment_target_sheet.dart`, `lib/presentation/screens/profile/profile_form.dart`, `lib/presentation/widgets/naipe_selector.dart`, `lib/data/repositories/drift_local_profile_repository.dart`
**Depends on**: T2
**Requirement**: NAI-02, NAI-04, NAI-19, NAI-21

**Done when**:

- [x] Mix plan orders the 6 standard naipes and treats the new ones like the others
- [x] `NaipeSelector` letters are S, Mz, C, T, Br, B with no repeats
- [x] Studio target sheet and profile form list the 6 in order; profile keeps an old default and accepts the new ones
- [x] Alinhamento lists tracks in the standard order

**Tests**: unit + widget
**Gate**: quick

---

### T4: Room protocol version 5 [x]

**What**: `roomProtocolVersion` 4 → 5; round-trip of track, lyric line and naipe choice with the new naipes.
**Where**: `lib/domain/session/room_entry_rules.dart`, `test/data/session/`
**Depends on**: T3
**Requirement**: NAI-17

**Done when**:

- [x] Version is 5; the new naipes survive encode/decode in all three messages; an old index decodes to the same naipe

**Tests**: unit
**Gate**: quick

---

### T5: Package format version 2 [x]

**What**: `SongPackage.formatVersion` 1 → 2; reader accepts 1 and 2 (today `song_package.dart:43` calls a lower version corrupt).
**Where**: `lib/domain/package/song_package.dart`, `lib/data/package/package_manifest_json.dart`
**Depends on**: T4
**Requirement**: NAI-18, NAI-20

**Done when**:

- [x] Export writes 2; a version-1 file still imports; the new naipes round-trip in tracks and lyrics; version 3 reads `newer-version`

**Tests**: unit
**Gate**: build

---

### T6: Editor lists only naipes with a track [x]

**What**: the editor starts with the Playback row only (new song) or the saved naipes; "Adicionar naipe" sheet lists free standard naipes first, then "Naipes já criados" and "Novo naipe"; choosing a standard naipe inserts its row in order and opens the picker; removing or cancelling drops the row; extras limit applies to extras only; the route's `naipe` opens that row.
**Where**: `lib/presentation/providers/song_editor_notifier.dart`, `lib/presentation/screens/song_editor/`, `lib/domain/library/song_rules.dart`
**Depends on**: None (phase order)
**Requirement**: NAI-09, NAI-10, NAI-11, NAI-12, NAI-13, NAI-23

**Done when**:

- [x] Each AC clause has its own widget or notifier test, including the route case and the extras limit

**Tests**: widget
**Gate**: quick

---

### T7: Detalhe lists only naipes with a track [x]

**What**: the Naipes group shows only naipes with a track, standard in order then extras; one "Enviar faixa" row under them (created songs) opens "Faixas"; the Preparar rows read once for the screen reader.
**Where**: `lib/presentation/screens/song_detail/song_detail_screen.dart`
**Depends on**: T6
**Requirement**: NAI-08

**Done when**:

- [x] Song with Barítono and Soprano shows Soprano then Barítono and no empty slots; song with no naipe track shows "Enviar faixa"; received song keeps read-only rules

**Tests**: widget
**Gate**: quick

---

### T8: Naipe picker in the lyric line [x]

**What**: replace the segmented control with a button (badge + name, or "Sem naipe") that opens a sheet with the 6 standard naipes and "Nenhum". Also fixes two layouts the new row exposed: the line header leaves the text a few pixels at 200 % (the button now drops to its own line) and "Acrescentar linha" overflows (flexible text, 48 dp token).
**Where**: `lib/presentation/widgets/lyric_line_row.dart`, `lib/presentation/screens/lyrics_editor/`
**Depends on**: T7
**Requirement**: NAI-14, NAI-15, NAI-16

**Done when**:

- [x] Button ≥ 48 dp; sheet lists the options in order with the current one marked; choosing saves and closes; fits 320 dp at 200%

**Tests**: widget
**Gate**: build

---

### T9: Docs [ ]

**What**: `UI_SPEC.md` §6.3, §6.4, §6.5, §6.6; `DESIGN_SYSTEM.md` §2.3 (two new rows and the Mz / Br letters); `COMPONENTS.md` for `NaipeSelector`, `LyricLineRow` and the badge.
**Where**: `docs/design/`
**Depends on**: None (phase order)
**Requirement**: NAI-02, NAI-03 (documentation)

**Done when**:

- [ ] Docs describe the new behavior; build gate green

**Tests**: none (docs only)
**Gate**: build

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | T3 | T3 → T4 | ✅ |
| T5 | T4 | T4 → T5 | ✅ |
| T6 | None (phase order) | start of Phase 2 | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | None (phase order) | start of Phase 3 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | Domain + widgets | unit + widget | unit + widget | ✅ |
| T2 | Domain | unit | unit | ✅ |
| T3 | Domain + widgets | unit + widget | unit + widget | ✅ |
| T4 | Data | unit | unit | ✅ |
| T5 | Data | unit | unit | ✅ |
| T6–T8 | Widgets and screens | widget | widget | ✅ |
| T9 | Docs | none | none | ✅ |
