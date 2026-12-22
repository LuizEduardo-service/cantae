# Naipe Divisions Validation

**Date**: 2026-12-22 (pass 2, re-verify)
**Spec**: `.specs/features/naipe-divisions/spec.md`
**Diff range**: `e1faaa490ebf8df9d8ebd5c337e2b1ffc75ce4f3..HEAD` (8773691, 13 commits; pass 1 was at 8d0c241, fixes 5a08a8e + 8773691)
**Verifier**: independent sub-agent (author ≠ verifier), fresh for pass 2

**Verdict**: PASS

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T10 | ✅ Done | all marked `[x]` in tasks.md; one commit each |
| Fix 1 (M12 / DIV-22 room) | ✅ Done | 5a08a8e |
| Fix 2 (test name) | ✅ Done | 5a08a8e |
| A11y: announce divide/join | ✅ Done | 8773691 (not a Verifier gap; the editor row is rebuilt under a new key and loses focus) |

---

## Spec-Anchored Acceptance Criteria

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| DIV-01 | undivided standard row offers "Dividir em 1 e 2" | `test/presentation/screens/song_editor/song_editor_screen_test.dart:749` - `expect(_inRow('soprano', find.text('Dividir em 1 e 2')), findsOneWidget)` | ✅ |
| DIV-02 | row → "<Naipe> 1" + "<Naipe> 2", both "Sem faixa", in place | `test/presentation/providers/song_editor_notifier_test.dart:724-725` - `slotOf(null, s1).current, isNull` / `s2 ... isNull`; in place: `:708` slot order; screen `song_editor_screen_test.dart:757` (whole row gone); screen reader hears `'Soprano dividido em 1 e 2.'` `:754-755` | ✅ |
| DIV-03 | file goes to division 1, division 2 "Sem faixa" | chosen: `song_editor_notifier_test.dart:710-711`; saved: `:733,739-740` (`kept.division, 1`, same filePath); screen `song_editor_screen_test.dart:758,760` | ✅ |
| DIV-04 | "Juntar" only when S2 has no file; whole row with S1 file | offered on S1 only: `song_editor_screen_test.dart:774-775`; announcement `'Soprano sem divisões.'` `:779-780`; result `:782-784`; not offered while S2 has a file `:793`, `song_editor_notifier_test.dart:787-790`; file back: `:775` | ✅ |
| DIV-05 | add sheet does not offer a divided naipe | `song_editor_notifier_test.dart:821` | ✅ |
| DIV-06 | each track saves its division; never whole + division together | `test/data/library/song_tracks_saver_test.dart:279-281` (1, 2, null); refusal `:328-334` (code + nothing kept); `song_editor_notifier_test.dart:756` | ✅ |
| DIV-07 | saved division → both rows, order 1, 2, in place | `song_editor_notifier_test.dart:859-862`; `song_editor_screen_test.dart:737,742` (order by position) | ✅ |
| DIV-08 | extra naipe row has no divide | `song_editor_screen_test.dart:766` | ✅ |
| DIV-09 | name "Soprano 2"; badge letter+number in naipe color | name `test/presentation/widgets/naipe_labels_test.dart:117-120`; badge text + color both themes `:137,145` | ✅ |
| DIV-10 | 3-char badge widens, no cut, any size/scale | `test/presentation/widgets/voice_part_badge_test.dart:209` - `expectLayoutMatrix` + `expectTextNotCut` for Mz2/Br2 at 18/22/26 | ✅ |
| DIV-11 | Detalhe, Biblioteca, Alinhamento, Modo solo: division in place, 1 before 2 | `song_detail_screen_test.dart:548-555`; `song_row_test.dart:231-232`; `track_align_screen_test.dart:275-282`; `solo_player_screen_test.dart:500-505`; domain `test/domain/entities/song_test.dart:114` | ✅ |
| DIV-12 | only-division song is complete | `test/domain/entities/song_test.dart:32-33` | ✅ |
| DIV-13 | "Seu naipe" lists each division, standard order | `test/domain/rehearsal_room/room_mix_plan_test.dart:183`; `test/presentation/widgets/naipe_selector_test.dart:186-189` | ✅ |
| DIV-14 | only the chosen division is "minha voz"; other division is coro | `room_mix_plan_test.dart:157-167` - gains `{'s1': 0.3, 's2': 0.7, 't': 0.3}`; `test/presentation/providers/room_listening_test.dart:135-136` | ✅ |
| DIV-15 | whole-naipe lyric line is the division singer's | `test/presentation/screens/room_singer/singer_room_screen_test.dart:342` | ✅ |
| DIV-16 | Mestre sees division name and badge | `test/presentation/widgets/participant_row_test.dart:172-173`; wire to master `test/data/rehearsal_room/rehearsal_member_test.dart:449`; `pass_master_sheet_test.dart:66-67` | ✅ |
| DIV-17 | Studio sheet offers both divisions instead of whole | `test/presentation/screens/studio/segment_target_sheet_test.dart:85,89`; `studio_screen_test.dart:363,367` | ✅ |
| DIV-18 | created track has the division; file "<Naipe> <n>.m4a" | `test/data/studio/studio_extractor_test.dart:300,303` (`'Soprano 2.m4a'`); draft round-trip `drift_studio_draft_repository_test.dart:138` | ✅ |
| DIV-19 | `roomProtocolVersion` 6; other version → existing refusal | `test/domain/session/room_entry_rules_test.dart:57` - `expect(roomProtocolVersion, 6)`; refusal pre-existing `test/data/session/room_entry_master_test.dart:280` | ✅ (test name fixed: `:56` "is 6") |
| DIV-20 | `formatVersion` 3, each track has division; v1/v2 open with null | `test/data/package/package_manifest_json_test.dart:164,229,240`; `song_package_exporter_test.dart:113`; v4 newer `song_package_test.dart:168` | ✅ |
| DIV-22 (package) | division ∉{1,2}, on extra, on playback, whole+divided → corrupt | `test/domain/package/song_package_test.dart:203,209,215,223`; string division `package_manifest_json_test.dart:248` | ✅ |
| DIV-22 (wire) | same four cases → invalid message | division 3 `test/data/session/room_rehearsal_message_test.dart:471,482`; custom `:493`; divided playback `test/domain/rehearsal_room/room_song_manifest_test.dart:131-135` - `_expectInvalid(...isPlayback: true, division: 1)`; Soprano whole + Soprano 1 `:138-142` - `_expectInvalid(...)`; S1 + S2 passes `:123-128` - `_failureCode(...), isNull` | ✅ (M12 now killed) |
| DIV-22 ("sem gravar nada") | nothing written | local save `song_tracks_saver_test.dart:334`; package import relies on `accept` before write (pre-existing import tests) | ✅ |
| DIV-21 | v8 → v9 adds column, data kept, division null | `test/infrastructure/database/app_database_migration_test.dart:371-373,394,403-409,423` | ✅ |
| DIV-23 | join with S2 emptied loses nothing | `song_editor_notifier_test.dart:805,811` | ✅ |
| DIV-24 | division is part of track identity (S1 ≠ S2 ≠ S) | `test/domain/package/package_conflict_rule_test.dart:196-197,206-209` (S vs S1); S1 vs S2 `:222-226` - `classify(...soprano(2)...), PackageArrival.conflict`; S1 vs S1 `:227-231` - `isNot(PackageArrival.conflict)` | ✅ |
| DIV-25 | division rows (editor) and 3-char Biblioteca row fit 320 dp / 200% | `song_editor_screen_test.dart:796-818`; `song_row_test.dart:236-254` (`expectLayoutMatrix`, 12 badges) | ✅ |

**Status**: ✅ All ACs covered (pass 1 gap on DIV-22 wire closed)

---

## Discrimination Sensor

### Pass 1 (at 8d0c241)

Scratch: `git worktree add ../cantae-verify-div HEAD`, drift codegen run there, worktree removed after; real tree `git status --porcelain` empty before and after.

| # | File | Mutation | Killed? |
| - | ---- | -------- | ------- |
| M1 | `lib/domain/library/song_rules.dart` | whole + divided returns null | ✅ (`song_package_test`, `song_rules_test`) |
| M2 | `lib/domain/library/song_rules.dart` | `division != 1 && != 2` → `division > 2` (0 allowed) | ✅ |
| M3 | `lib/domain/rehearsal_room/room_mix_plan.dart` | `NaipeKey ==` ignores division | ✅ |
| M4 | `lib/domain/rehearsal_room/room_mix_plan.dart` | options `[null,1,2]` → `[null,2,1]` | ✅ |
| M5 | `lib/data/session/room_application_message.dart` | `_readDivision` accepts custom naipe | ✅ |
| M6 | `lib/domain/entities/song.dart` | `naipeTracks` puts 2 before 1 | ✅ |
| M7 | `lib/presentation/providers/song_editor_notifier.dart` | divide moves file to division 2 | ✅ |
| M8 | `lib/domain/studio/studio_draft.dart` | `matchesTrack` ignores division | ✅ |
| M9 | `lib/data/studio/studio_extractor.dart` | file name without the number | ✅ |
| M10 | `lib/infrastructure/database/app_database.dart` | v8→v9 skips studio `targetDivision` column | ✅ |
| M11 | `lib/presentation/widgets/naipe_labels.dart` | `naipeKeyName` drops division | ✅ |
| M12 | `lib/domain/rehearsal_room/room_song_manifest.dart` | `validate` skips `divisionRuleCode` | ❌ Survived (test/domain/rehearsal_room, test/data/session, test/data/rehearsal_room: 464 passed) |
| M13 | `lib/domain/package/package_conflict_rule.dart` | conflict key drops division | ✅ |
| M14 | `lib/presentation/providers/song_editor_notifier.dart` | `canJoin` ignores S2 file | ✅ |
| M15 | `lib/presentation/providers/song_editor_notifier.dart` | divided naipe offered again in add sheet | ✅ |

**Sensor depth**: expanded (15 mutations; wire/package validation is a trust boundary)
**Pass 1 outcome (superseded by pass 2)**: 14/15 killed - FAIL ❌

### Pass 2 (at 8773691)

Scratch: `git worktree add ../cantae-reverify-div HEAD`, `dart run build_runner build --delete-conflicting-outputs` there, mutate, run, `git checkout -- lib` after each, `git worktree remove --force`. Real tree `git status --porcelain` = `?? .specs/features/naipe-divisions/validation.md` before and after.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| M12 | `lib/domain/rehearsal_room/room_song_manifest.dart:114-122` | `divisionRuleCode(...) == null` → `(... == null \|\| true)` | ✅ by `room_song_manifest_test.dart` "a divided playback is invalid", "Soprano whole next to Soprano 1 is invalid" (+569 -2) |
| N1 | `lib/presentation/screens/song_editor/song_editor_screen.dart:577` | remove `_announce(... divisionsJoinedAnnouncement ...)` on join | ✅ by `song_editor_screen_test.dart` "Juntar divisões shows on Soprano 1 while Soprano 2 is empty" |
| N2 | `lib/domain/library/song_rules.dart:96` | drop `track.isPlayback \|\|` (divided playback allowed) | ✅ by `song_package_test.dart` "a division on the playback is corrupt" |
| N3 | `lib/presentation/providers/song_editor_notifier.dart:584` | `kept(saved.withDivision(s.slot.division))` → `kept(saved)` | ✅ by `song_editor_notifier_test.dart` "a saved Soprano divided is kept as Soprano 1 on save" |
| N4 | `lib/domain/library/song_rules.dart:97` | `!standardNaipes.contains(track.naipe)` → `false` (division on extra naipe) | ✅ by `song_package_test.dart` "a division on an extra naipe is corrupt" |

(A first M12 attempt in pass 2 was malformed by `&&`/`\|\|` precedence and widened the whole condition; discarded and re-run as above.)

**Result**: 5/5 killed - PASS ✅

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ one shared `divisionRuleCode` for save, package and room |
| Surgical changes | ✅ (T7 also fixes Alinhamento save dropping fields; declared in tasks.md) |
| No scope creep | ✅ |
| Matches patterns | ✅ |
| Spec-anchored outcome check | ✅ |
| Per-layer coverage | ✅ `RoomSongManifest.validate` division rule now tested |
| Every test maps to an AC | ✅ (tests carry DIV ids in comments) |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §3/§5/§7 | ✅ |

---

## Edge Cases

- [x] DIV-23: join after removing S2 file keeps S1 file
- [x] DIV-24: S vs S1 is conflict; S1 vs S2 is conflict, S1 vs S1 is not
- [x] DIV-25: editor and Biblioteca at 320 dp / 200%

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (in scratch worktree at HEAD)
- **Pass 1 (8d0c241)**: format 0 changes, analyze no issues, check_layers OK, 2817 passed, 0 failed, 0 skipped
- **Pass 2 (8773691)**: format 510 files / 0 changed, analyze no issues, check_layers OK, **2821 passed, 0 failed, 0 skipped**, exit 0 (+4 = 3 manifest division tests + 1 S1/S2 conflict test; announcement asserts added inside existing tests)
- **Test count before feature**: not run at e1faaa4
- **Delta**: +71 new `test`/`testWidgets` declarations (76 added, 5 renamed for version bumps; none deleted), plus parameterized expansions
- **Failures**: none

---

## Fix Plans

Pass 1 fixes closed: Fix 1 (M12, DIV-22 room) by 5a08a8e - `room_song_manifest_test.dart:121-143`; Fix 2 (test name) by 5a08a8e - `room_entry_rules_test.dart:56`. No open fix tasks.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| DIV-01..DIV-21, DIV-23..DIV-25 | Implemented | ✅ Verified |
| DIV-22 | ❌ Needs Fix (pass 1) | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 25/25 ACs matched spec outcome
**Sensor**: pass 1 14/15; pass 2 5/5 killed (M12 now killed)
**Gate**: 2821 passed, 0 failed

**What works**: domain rule, DB migration, package v3, wire v6 reader and room manifest division rule, editor divide/join with screen-reader announcement, lists ordering, room options/mix/lyrics/participant, Studio target and file name.

**Issues found**: none open.

**Next steps**: none from validation; UI work still owes the `ui-reviewer` pass per CLAUDE.md (outside this Verifier's scope).
