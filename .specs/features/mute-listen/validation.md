# Mute Listen Validation

**Date**: 2026-12-24
**Iteration**: 3 of 3 (fix→re-verify loop)
**Spec**: `.specs/features/mute-listen/spec.md`
**Diff range**: `221c643..ea3c682` (T1 `e46b625`, T2 `3615f8a`, T3 `22d2f41`, T4 `e7b18bb`, T5 `a14cf74`, T6 `5888026`, T7 `ea3c682`)
**Verifier**: independent sub-agent (author ≠ verifier)

**Verdict**: PASS

All 12 ACs and both edge cases have spec-matched evidence. The iteration-2 survivor M15 (engine paused when every track is muted) is now killed by `track_align_notifier_test.dart:343`. 10/10 valid mutants killed. Full build gate passes: 3227 tests.

**History**
- **Iteration 1** (`221c643..e7b18bb`): FAIL. 13/14 mutants killed; M14 ("every track muted → `testing: false`") survived because the all-muted edge case had no test. Fixed by T5 (`a14cf74`), plus doc fix T6 (`5888026`).
- **Iteration 2** (`221c643..5888026`): FAIL. M14 killed; M15 (`_engine.pause()` when every track is muted) survived because the test fake's `pause()` recorded nothing. Fixed by T7 (`ea3c682`): the fake records `paused`, the all-muted test asserts it stays false.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 `ListenToggle` | ✅ Done | `e46b625` |
| T2 Row uses `ListenToggle`, no solo | ✅ Done | `3615f8a` |
| T3 Notifier without solo | ✅ Done | `22d2f41` |
| T4 Instruction text | ✅ Done | `e7b18bb` |
| T5 All-muted edge-case test | ✅ Done | `a14cf74` |
| T6 COMPONENTS props without solo | ✅ Done | `5888026` |
| T7 Fake records `pause()` | ✅ Done | `ea3c682` |

---

## Spec-Anchored Acceptance Criteria

Citations re-read at `ea3c682`. T7 shifted `track_align_notifier_test.dart` by +3 lines after line 47 and +4 after line 342; the other files are unchanged.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| LST-01 | One sound button, no "M"/"S" | `test/presentation/widgets/track_align_row_test.dart:53` `expect(find.byType(ListenToggle), findsOneWidget)`; `:55` `expect(find.byType(MuteSoloToggle), findsNothing)`; `:56` `expect(find.text('M'), findsNothing)` | ✅ PASS |
| LST-02 | Listening: speaker icon + "Ouvir", bg `accentSoft`, text `onAccentSoft` | `test/presentation/widgets/listen_toggle_test.dart:63` `find.byIcon(Icons.volume_up_rounded)` findsOneWidget; `:65` `find.text('Ouvir')`; `:67` `_decoration(tester).color == colors.accentSoft`; `:68` `_textColor(tester,'Ouvir') == colors.onAccentSoft` (light + dark) | ✅ PASS |
| LST-03 | Muted: speaker-off icon + "Mudo", bg `fillSecondary`, text `text2` | `listen_toggle_test.dart:77` `Icons.volume_off_rounded`; `:79` `find.text('Mudo')`; `:81` `color == colors.fillSecondary`; `:82` `_textColor(tester,'Mudo') == colors.text2` (light + dark) | ✅ PASS |
| LST-04 | Tap → `onMuteChanged(!muted)`, one tap | `track_align_row_test.dart:117` `expect(sent, [!muted])` for muted false and true | ✅ PASS |
| LST-05 | Height ≥ `minTouchTarget`; same width in both states | `listen_toggle_test.dart:96` `expect(off.width, on.width)`; `:97-98` `height >= CantaeSpacing.minTouchTarget` at 100/130/200 % | ✅ PASS |
| LST-06 | Switch, label "Som de {naipe}", checked when listening | `listen_toggle_test.dart:108` `on.label == 'Som de Tenor'`; `:109` `isToggled.toBoolOrNull() isTrue`; `:110` `isButton isFalse`; `:115` muted `isToggled isFalse` | ✅ PASS |
| LST-07 | Muted: name `text2`, wave 25 %; listening: name `text` | `track_align_row_test.dart:150` `nameColor() == colors.text2`; `:153` `nameColor() == colors.text`; `:137` `opacity.opacity == 0.25` | ✅ PASS |
| LST-08 | Delay and button drop together, right-aligned, no overflow at 320/390 × 100/130/200 % | `track_align_row_test.dart:606` `tester.takeException() isNull`; `:621` `delay.top >= name.bottom == below`; `:623` `toggle.right closeTo card.right - 13`; `:625`/`:627` delay right-aligned or left of toggle; `test/presentation/screens/track_align/track_align_screen_test.dart:813` `expectLayoutMatrix` | ✅ PASS |
| LST-09 | No solo state/action; no `setTrackSolo` call | `test/presentation/providers/track_align_notifier_test.dart:318` `expect(setup.engine.soloCalls, isEmpty)`; state/action removal enforced by compilation | ✅ PASS |
| LST-10 | Card border always `divider`, 1 dp | `track_align_row_test.dart:166-167` `border.top.color == divider`; `:168` `border.top.width == 1` (muted false and true) | ✅ PASS |
| LST-11 | `setTrackMuted` only for the tapped track; others unchanged | `track_align_notifier_test.dart:309` `mutedCalls == {'soprano': true}`; `:310` `mutedByTrackId == {'soprano': true, 'contralto': false}`; `:313-314`, `:317` | ✅ PASS |
| LST-12 | Exact instruction text | `track_align_screen_test.dart:410-413` `find.text('Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste.')` findsOneWidget | ✅ PASS |

**Status**: ✅ 12/12 ACs covered with spec-matched assertions, 0 spec-precision gaps.

Minor note (non-blocking, carried over): LST-11 checks `mutedCalls` through a map, so a duplicate `setTrackMuted` call for the same track would go unnoticed. The spec outcome (only that track, others unchanged) is asserted.

---

## Edge Cases

- [x] **All tracks muted while testing → loop keeps running in silence, no warning.** `track_align_notifier_test.dart:336-337` mutes soprano and contralto after `toggleTest()`; `:341` `state.testing isTrue`; `:342` `engine.stopped isFalse`; `:343` `engine.paused isFalse`; `:344` `notifier.position.value == 1500`. Kills M14 and M15. "No warning": no warning path exists in the notifier or screen.
- [x] **Button keeps its width when the state changes, delay not pushed.** `listen_toggle_test.dart:96` `expect(off.width, on.width)`; `track_align_row_test.dart:623` toggle pinned to the card's right edge.

---

## Discrimination Sensor

Scratch: `git worktree add --detach D:/tmp_cantae_flutter/wt_ml3 HEAD` (`ea3c682`), gitignored `lib/infrastructure/database/app_database.g.dart` copied in, `flutter pub get`. Each mutant ran the 4 scoped test files and the file was restored after. Baseline in scratch: 110 passed.

| # | File | Mutation | Killed? |
| - | ---- | -------- | ------- |
| M15 | `lib/presentation/providers/track_align_notifier.dart:205` | When every track is muted, `await _engine.pause()` (testing stays true) | ✅ Killed (`track_align_notifier_test.dart:343`) |
| M14 | `track_align_notifier.dart:205` | When every track is muted, `state = copyWith(testing: false)` | ✅ Killed (`:341`) |
| M1 | `lib/presentation/widgets/listen_toggle.dart:67` | Swap `accentSoft`/`fillSecondary` | ✅ Killed (LST-02/03) |
| M4 | `listen_toggle.dart:54` | `toggled: !listening` | ✅ Killed (LST-06) |
| M7 | `lib/presentation/widgets/track_align_row.dart:113` | Tap sends current state | ✅ Killed (LST-04) |
| M11 | `track_align_notifier.dart:203` | Mute applies to every track | ✅ Killed (LST-11) |
| M12 | `track_align_notifier.dart:205` | Also calls `setTrackSolo` | ✅ Killed (LST-09/11) |
| M18 (new) | `track_align_notifier.dart:203` | State keeps only the tapped track (others' mute state dropped) | ✅ Killed (LST-11, `:310`) |
| M19 (new) | `track_align_row.dart:159` | Name always `text`, even muted | ✅ Killed (LST-07) |
| M20 (new) | `track_align_row.dart:189` | Muted wave at 50 % instead of 25 % | ✅ Killed (LST-07, ALT-15) |
| M21 (new) | `listen_toggle.dart:44` | Width from the current label only | ⚪ Invalid (compile error, not counted) |

**Sensor depth**: expanded (10 valid mutations: both edge-case survivors from earlier iterations, 5 re-runs, 3 new)
**Result**: 10/10 killed - PASS ✅
**Isolation**: worktree removed and pruned; real tree `git status --porcelain` identical before and after (` M .specs/LESSONS.md`, ` M .specs/lessons.json`, `?? .specs/features/mute-listen/validation.md`).

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (T7 test-only: fake + one assertion + comment) |
| No scope creep | ✅ |
| Matches patterns | ✅ (`paused` mirrors the existing `stopped` flag) |
| Spec-anchored outcome check | ✅ |
| Per-layer coverage expectation | ✅ widget/notifier/screen per tasks.md matrix |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §3/§5/§7 | ✅ |

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (real tree, HEAD `ea3c682`)
- **Result**: exit 0. Format: 524 files, 0 changed. Analyze: no issues. Layers: OK. Tests: 3227 passed, 0 failed, 0 skipped.
- **Scoped count**: 109 at `e7b18bb` → 110 at `ea3c682` (+1, T5). No test removed or weakened.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| LST-01..LST-12 | Implemented | ✅ Verified |
| Edge case: all muted, loop silent | ⚠️ Misses engine pause (M15) | ✅ Verified |
| Edge case: button keeps width | ✅ Verified | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 12/12 ACs matched spec outcome, 0 spec-precision gaps
**Sensor**: 10/10 mutations killed
**Gate**: 3227 passed

**Lessons**: L-087 and L-088 (from iterations 1 and 2) stay candidates; this feature cannot corroborate itself. Clean pass, nothing new recorded.

**Next steps**: none for verification. Spec traceability statuses can move to Verified.
