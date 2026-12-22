# Naipe Divisions Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/naipe-divisions/spec.md`
**Design**: inline (decisions in the spec's assumptions table)
**Branch**: `feature/naipe-divisions`
**Status**: Ready (execution inline, as in `naipes`)

**Rules for every task:** tests first for new behavior (red, then green); each clause of a compound AC gets its own assertion (L-038); a guard test sets up the input the guard filters (L-064); a fixed order is asserted by position (L-065); a widget that lays out a list that grows reruns `expectLayoutMatrix` (L-066); new UI text goes to `lib/l10n/app_pt.arb`; colors only from `theme/`.

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`lib/domain/`) | unit | DIV-06, 12, 14, 22 | `test/domain/...` | `flutter test <file>` |
| Data (DB, wire, package, Studio) | unit | DIV-18..22, 24 | `test/data/...`, `test/infrastructure/...` | `flutter test <file>` |
| Widgets and screens | widget | DIV-01..11, 13, 15..17, 23, 25; `expectLayoutMatrix` where the AC names sizes | `test/presentation/...` | `flutter test <dir>` |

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
T1 → T2 → T3 → T4
```

### Phase 2: Screens

```
T5 → T6 → T7 → T8 → T9
```

### Phase 3: Closing

```
T10 → T11
```

---

## Task Breakdown

### T1: Division in the domain [x]

**What**: `SongTrack.division` (null, 1 or 2; only on a standard, non-playback naipe); `NaipeKey.division` in equality; one domain ordering of tracks (standard order, then division 1, 2, then extras); `song_rules` refuses a song with the whole naipe and a division of it, or a division outside 1–2, or on an extra / playback; `Song.isComplete` counts divisions.
**Where**: `lib/domain/entities/song_track.dart`, `lib/domain/rehearsal_room/room_mix_plan.dart`, `lib/domain/library/song_rules.dart`, `lib/domain/entities/naipe.dart`
**Depends on**: None
**Requirement**: DIV-06, DIV-12, DIV-14 (mix plan), DIV-22 (domain rule)

**Done when**:

- [x] Mix plan with S1, S2, T and choice S2: S2 is voice, S1 and T are choir
- [x] Rules refuse whole + division of the same naipe, division 3, division on an extra or playback
- [x] A song with only division tracks is complete

**Tests**: unit
**Gate**: quick

---

### T2: Division in the database [x]

**What**: nullable `division` integer column in `song_tracks`; `schemaVersion` 9 with an additive `stepByStep` step; mapper and saver read and write it.
**Where**: `lib/infrastructure/database/tables/song_tracks_table.dart`, `lib/infrastructure/database/app_database.dart`, `lib/data/mappers/song_track_mapper.dart`, `lib/data/library/song_tracks_saver.dart`
**Depends on**: T1
**Requirement**: DIV-06 (persistence), DIV-21

**Done when**:

- [x] A v8 database migrates with its tracks intact and division null
- [x] S1 and S2 tracks round-trip through the repository

**Tests**: unit (drift in-memory)
**Gate**: quick

---

### T3: Package format version 3 [x]

**What**: `formatVersion` 3, `oldestFormatVersion` stays 1; manifest track carries `division`; import refuses bad divisions (DIV-22) as corrupt; the conflict rule keys tracks by naipe + division.
**Where**: `lib/domain/package/*`, `lib/data/package/*`
**Depends on**: T2
**Requirement**: DIV-20, DIV-22 (package), DIV-24

**Done when**:

- [x] Export writes 3 and division; versions 1 and 2 still import with null division; version 4 reads newer-version
- [x] Division 3, division on an extra, or S with S1 in the same package is refused as corrupt
- [x] Conflict comparison treats S1, S2 and S as different tracks

**Tests**: unit
**Gate**: quick

---

### T4: Room protocol version 6 [x]

**What**: `roomProtocolVersion` 6; the song manifest track, the naipe choice and the participant naipe carry the division; the reader refuses bad divisions; host and member build the mix with the division.
**Where**: `lib/data/session/room_application_message.dart`, `lib/domain/rehearsal_room/room_song_manifest.dart`, `lib/data/rehearsal_room/*`, `lib/domain/session/room_entry_rules.dart`
**Depends on**: T3
**Requirement**: DIV-14 (wire), DIV-19, DIV-22 (wire)

**Done when**:

- [x] Manifest, naipe choice and participant naipe round-trip with division 1 and 2 and with none
- [x] A division 3 or a division on a custom naipe is a malformed message
- [x] Version 5 peers are refused with the version message

**Tests**: unit
**Gate**: build (end of phase)

---

### T5: Division name and badge [x]

**What**: `naipe_labels.dart` names a division "<Naipe> <n>"; `VoicePartBadge` takes an optional division, shows letter + number ("S2", "Mz1") in the naipe color, and widens to fit 3 characters (the glyph line height is 1, which also fixes the letter cut at the bottom of an 18 dp badge); `NaipeBadge` passes the division.
**Where**: `lib/presentation/widgets/naipe_labels.dart`, `lib/presentation/widgets/voice_part_badge.dart`, `lib/l10n/app_pt.arb`
**Depends on**: None (phase order)
**Requirement**: DIV-09, DIV-10

**Done when**:

- [x] Names "Soprano 1", "Mezzo-soprano 2"; badges "S1", "Mz2", "Br1" in the naipe color
- [x] `expectLayoutMatrix` with "Mz2" and "Br2" at every badge size: text not cut

**Tests**: widget
**Gate**: quick

---

### T6: Divide and join in the editor [x]

**What**: editor slots carry the division; "Dividir em 1 e 2" on an undivided standard row (file goes to 1); "Juntar divisões" on division 1 when 2 has no file; a loaded song with any division shows both rows; the add sheet does not offer a divided naipe; extras have no divide action.
**Where**: `lib/presentation/providers/song_editor_notifier.dart`, `lib/presentation/screens/song_editor/*`, `lib/l10n/app_pt.arb`
**Depends on**: T5
**Requirement**: DIV-01..DIV-08, DIV-23, DIV-25 (editor)

**Done when**:

- [x] Each of DIV-01..08 and DIV-23 has its own assertion
- [x] Divide, pick S1 and S2, save, reopen: both rows with their files (save request in the notifier test, storage in the saver test, reopen in the notifier load test)
- [x] Editor with S1, S2 rows passes `expectLayoutMatrix` (320 dp / 200%)

**Tests**: widget (notifier + screen)
**Gate**: quick

---

### T7: Divisions in the lists [x]

**What**: Detalhe, Biblioteca (`SongRow`), Alinhamento and Modo solo list divisions in place of the naipe, 1 before 2, with the division name and badge. Also fixes the Alinhamento save, which rebuilt each track without its extra naipe, file name, size (and division).
**Where**: `lib/presentation/screens/song_detail/*`, `lib/presentation/widgets/song_row.dart`, `lib/presentation/screens/track_align/*`, `lib/presentation/screens/solo_player/*`
**Depends on**: T6
**Requirement**: DIV-11, DIV-25 (Biblioteca)

**Done when**:

- [x] Song with T, S2, S1: each list shows S1, S2, T in that order (by position)
- [x] `SongRow` with 6 naipes all divided passes `expectLayoutMatrix`

**Tests**: widget
**Gate**: quick

---

### T8: Divisions in the room screens [x]

**What**: "Seu naipe" lists divisions as their own options; the participant row shows the division; the lyric view treats whole-naipe lines as the singer's own for either division.
**Where**: `lib/presentation/widgets/naipe_selector.dart`, `lib/presentation/widgets/participant_row.dart`, `lib/presentation/widgets/lyric_view.dart`, `lib/presentation/providers/*room*`
**Depends on**: T7
**Requirement**: DIV-13, DIV-15, DIV-16

**Done when**:

- [x] Selector for S1, S2, T offers "Soprano 1", "Soprano 2", "Tenor" in order; choosing S2 reports S2
- [x] Singer on S2 sees a "Soprano" lyric line as theirs
- [x] Master's participant row reads "Soprano 2" with the S2 badge

**Tests**: widget
**Gate**: quick

---

### T9: Divisions in the Studio [x]

**What**: `SegmentTarget` carries the division; the target sheet offers the two divisions of a divided naipe instead of the whole one; the extractor names the file "<Naipe> <n>.m4a" and saves the division.
**Where**: `lib/domain/studio/studio_draft.dart`, `lib/presentation/screens/studio/segment_target_sheet.dart`, `lib/data/studio/studio_extractor.dart`, `lib/data/studio/drift_studio_draft_repository.dart`
**Depends on**: T8
**Requirement**: DIV-17, DIV-18

**Done when**:

- [x] Sheet for a song with S1, S2 offers "Soprano 1" and "Soprano 2", not "Soprano"
- [x] A segment saved to S2 creates a track with division 2 named "Soprano 2.m4a"

**Tests**: unit + widget
**Gate**: build (end of phase)

---

### T10: Docs [x]

**What**: `UI_SPEC.md` §6.3–6.5, §6.9/6.10 (naipe choice), §6.18 (Studio); `COMPONENTS.md` (`VoicePartBadge` with number, `NaipeSelector`, editor row actions); `DESIGN_SYSTEM.md` §2.3 (division badge); AD entry in `.specs/STATE.md` for the division model.
**Where**: `docs/design/`, `.specs/STATE.md`
**Depends on**: None (phase order)
**Requirement**: DIV-09, DIV-10 (documentation)

**Done when**:

- [x] Docs describe the new behavior; build gate green

**Tests**: none (docs only)
**Gate**: build

---

### T11: Chosen naipe with "Trocar" when the options stack [x]

**What**: `NaipeSelector` collapses to the chosen naipe (badge + name) and a "Trocar" button when its options would stack; "Trocar" shows them again; picking one collapses. Options that fit stay a one-tap `SegmentedControl`. `SegmentedControl` exposes the stacking rule so both use one check. Docs: `COMPONENTS.md` `NaipeSelector`, `UI_SPEC.md` §6.9/6.10.
**Where**: `lib/presentation/widgets/naipe_selector.dart`, `lib/presentation/widgets/segmented_control.dart`, `lib/l10n/app_pt.arb`, `docs/design/`
**Depends on**: T10
**Requirement**: DIV-26, DIV-27

**Done when**:

- [x] 8 options at 390 dp with S2 chosen: "Soprano 2", S2 badge and "Trocar" show, no other option
- [x] "Trocar" shows the options; picking T1 reports T1 and collapses again
- [x] Nothing chosen: all options show, no "Trocar"
- [x] 3 options that fit with one chosen: no "Trocar", one tap switches
- [x] Collapsed selector passes `expectLayoutMatrix`

**Tests**: widget
**Gate**: build

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | T3 | T3 → T4 | ✅ |
| T5 | None (phase order) | start of Phase 2 | ✅ |
| T6 | T5 | T5 → T6 | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | T8 | T8 → T9 | ✅ |
| T10 | None (phase order) | start of Phase 3 | ✅ |
| T11 | T10 | T10 → T11 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | Domain | unit | unit | ✅ |
| T2–T4 | Data | unit | unit | ✅ |
| T5–T8 | Widgets and screens | widget | widget | ✅ |
| T9 | Domain + data + widget | unit + widget | unit + widget | ✅ |
| T10 | Docs | none | none | ✅ |
| T11 | Widget | widget | widget | ✅ |
