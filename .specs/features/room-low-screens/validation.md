# Room Low Screens Validation

**Date**: 2026-12-24
**Spec**: `.specs/features/room-low-screens/spec.md`
**Diff range**: `aa2c31f..2e52ec1` (T1–T9, branch `feature/room-low-screens`)
**Verifier**: independent sub-agent (author ≠ verifier)
**Verdict**: PASS

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | cdfc3be |
| T2 | ✅ Done | 85b1bfc; item 4 of #17 did not reproduce, its test is a guard (user-accepted) |
| T3 | ✅ Done | 0143239 |
| T4 | ✅ Done | 7a03336 |
| T5 | ✅ Done | d9cf55b |
| T6 | ✅ Done | 4b45a7b; tasks.md "Done when" boxes for T6 left unchecked (bookkeeping only; tests and gate verified here) |
| T7 | ✅ Done | be60569; "non-socket error propagates" only by the typed `on SocketException`, no test (user-accepted) |
| T8 | ✅ Done | aba22b6; `stability.log` 10/10 green, 3256 tests each, at be60569 |
| T9 | ✅ Done | 2e52ec1 |

---

## Spec-Anchored Acceptance Criteria

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | -------------------- | ----------------------- | ------ |
| RLS-01 | Top of the current line's words (not only the card) in view while the area fits a line | `test/presentation/screens/room_singer/singer_room_screen_test.dart:823` `expect(top, greaterThanOrEqualTo(area.top - 0.5))`, `:825` `expect(top, lessThan(area.bottom))`, `:826-828` first text line whole when `area.height >= firstLine`; used by `expectLineInLyrics` `:840` | ✅ PASS |
| RLS-02 (amended) | 320/360×640 at 200 %, with/without network, metronome, naipe: top of the words inside the lyrics area | `singer_room_screen_test.dart:1368` new state "no network, the metronome and a naipe"; `:1427` `expectWordsInLyrics(tester, line.text)` for every line, at 320 and 360×640 2.0 | ✅ PASS |
| RLS-03 | Test checks `find.text` position, includes offline+metronome+naipe at 320×640 200 % | `singer_room_screen_test.dart:819` `find.text(text)`; `:1368-1380` the state; loop over `[320.0, 360.0]` × 640 at 2.0 | ✅ PASS |
| RLS-04 | No naipe, compact: every option whole; UI_SPEC §6.10 records the exception | `singer_room_screen_test.dart:1411-1418` `expectFullyVisible(... find.text(name))` for Soprano/Tenor/Baixo; `docs/design/UI_SPEC.md:211` "Antes de escolher o naipe, as opções ganham o espaço…" | ✅ PASS |
| RLS-05 | 390×844, 115 % and 130 %, offline, no naipe: "Silenciar" and "Reconectar agora" whole without scrolling | `singer_room_screen_test.dart:1461` `expectFullyVisible(tester, find.text('Silenciar'), tall)`, `:1462` same for 'Reconectar agora'; scales `[1.15, 1.3]`, 3-naipe and SATB songs | ✅ PASS |
| RLS-06 | 390×844, 130 %, offline, metronome, naipe: "Trocar" whole without scrolling | `singer_room_screen_test.dart:1486` `expectFullyVisible(tester, find.byType(NaipeSelector), tall)`; `:1487-1489` "Trocar" asserted **only if present**; `:1497` selector stable over 5 frames | ⚠️ Spec-precision gap (see Gap 1) |
| RLS-07 | SAL-09/SAL-10 across the matrix, both themes | Existing singer matrix in `singer_room_screen_test.dart` green in the build gate (3259/3259) | ✅ PASS |
| RLS-08 | Primary and "Silenciar" whole, no scrolling, whole matrix, worst case | `test/presentation/screens/room_master/master_room_screen_test.dart:1593` `expectFullyVisible(tester, find.byType(PrimaryButton), size)`, `:1594` same for 'Silenciar'; `layoutMatrixSizes` × `[1.0, 1.3, 2.0]`, warning + request + refused + song | ✅ PASS |
| RLS-09 | Fixed priority: primary/Silenciar > warning+"Manter aberta" > "Trecho recusado" > requests | Priority 1: `:1593-1594`; priority 2 over 4: `:1628-1629` `expect(tester.getRect(requests).top, greaterThan(tester.getRect(warning).top))`; priority 3: `:1673` (with warning + request); code `lib/presentation/screens/room_master/master_room_screen.dart:250` requests last | ✅ PASS |
| RLS-10 | Items 2–4 that do not fit move to the scrolling area, whole, never cut | `master_room_screen_test.dart:1630-1633` `ensureVisible(requests)` then `expectFullyVisible(tester, requests, size)` | ✅ PASS |
| RLS-11 | Warning + request at 640 dp, 200 %: warning and "Manter aberta" whole, no scrolling | `master_room_screen_test.dart:1620-1622` `expectFullyVisible` on 'A sala fecha em 5 min sem atividade' and 'Manter aberta', at 320 and 360×640 2.0 | ✅ PASS |
| RLS-12 | After a refused loop end, "Trecho recusado" whole at 320×640 and 360×640 (130 %) and 390×844 (200 %) | `master_room_screen_test.dart:1673` `expectFullyVisible(tester, find.text('Trecho recusado'), size)`, the three sizes × with/without warning+request | ✅ PASS |
| RLS-13 | SAL-01..04 stay green | Existing master tests green in the build gate | ✅ PASS |
| RLS-14 | Peer reset during send: no unhandled error; room as a normal "Sair" | `test/infrastructure/network/tcp_session_transport_test.dart:165-167` `expectLater(sending..., completes)`; `:170` `expect(closed, [masterConnId])`; room-level "Sair" state by `test/presentation/providers/singer_room_notifier_test.dart:382` and `active_room_rehearsal_test.dart:295` (REH-56), 10/10 green in `stability.log` | ✅ PASS (room-state clause indirect, see Gap 2) |
| RLS-15 | Regression test red before, green after | `tcp_session_transport_test.dart:146`; mutant M6 (fix removed) fails it | ✅ PASS |
| RLS-16 | Full suite 10× in a row, the two real-room tests green each time | `.specs/features/room-low-screens/stability.log:3-12` runs 1–10 `exit 0 … +3256: All tests passed!` | ✅ PASS |
| RLS-17 | Visitante tests unchanged and green | Full gate 3259/3259 | ✅ PASS |
| RLS-18 | NavPill width = content (+padding), touch ≥ 48 dp | `test/presentation/widgets/nav_pill_test.dart:204` `lessThan(360)`, `:205` `lessThanOrEqualTo(text.width + 2 * 16 + 0.5)`, `:213-214` `greaterThanOrEqualTo(48)`, `:223` wraps inside 120 dp | ✅ PASS |
| RLS-19 | No `IntrinsicWidth` around NavPill in Mestre/Cantor | Static: `lib/presentation/screens/room_singer/singer_room_screen.dart:258` `topLeft: NavPill(` unwrapped; Mestre has no NavPill (`master_room_screen.dart:166` `IntrinsicWidth` wraps `DestructiveButton`, out of scope) | ✅ PASS (code evidence) |
| RLS-20 | Screens using NavPill pass the layout matrix | Full gate 3259/3259 at 2e52ec1 | ✅ PASS |
| RLS-21 | COMPONENTS.md describes NavPill width | `docs/design/COMPONENTS.md:30` "Largura do próprio rótulo mais o respiro (mínimo 48)…" | ✅ PASS |

**Status**: ✅ All ACs covered; ⚠️ 1 spec-precision gap (RLS-06), 1 indirect clause (RLS-14).

---

## Discrimination Sensor

Scratch: `git worktree add --detach D:\tmp_cantae_flutter\verify_mut HEAD` (+ `flutter pub get`, gitignored `app_database.g.dart` copied in). Baseline of each filtered test set green before mutating.

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| M1 | `lib/presentation/widgets/lyric_view.dart:197` | Words not ensured visible: `[context, _words.currentContext]` → `[context]` | singer "the controls win" | ✅ Killed (6 fail, e.g. `top 301.0 > 297.5` at 320×640 2.0) |
| M2 | `lib/presentation/screens/room_singer/singer_room_screen.dart:110` | Measured switch never set: `_footerOverflow = true` → `false` | singer RLS-05/06 | ✅ Killed (4 fail, all 130 % cases; the 115 % cases pass, item-4 guard) |
| M3 | `lib/presentation/screens/room_master/master_room_screen.dart:196-201` | Fixed part put back into the scrolling footer, `footerFixed: null` | master RLS-08 | ✅ Killed (8 fail) |
| M4 | `master_room_screen.dart:250` | `_TopBlock` order reverted (requests before warning) | master RLS-10/11 | ✅ Killed (2/2 fail) |
| M5 | `master_room_screen.dart:1140-1147` | `_RefusedBanner` `ensureVisible` calls removed | master RLS-12 | ✅ Killed (3 fail: the with-warning variants) |
| M6 | `lib/infrastructure/network/tcp_session_transport.dart:101-104` | `on SocketException` clause removed | `tcp_session_transport_test.dart` | ✅ Killed (regression test fails) |
| M7 | `lib/presentation/widgets/nav_pill.dart:59` | `widthFactor: 1` removed | `nav_pill_test.dart` | ✅ Killed (`Actual: <360.0>`) |

**Sensor depth**: lightweight+ (7 mutants, one per fix)
**Result**: 7/7 killed - PASS ✅
**Isolation**: real-tree `git status --porcelain` empty before and after; worktree removed, scratch dir deleted.

Note: M5 survives the three no-warning variants of RLS-12 individually (there the banner is already in view); the with-warning variants kill it.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ |
| No scope creep | ✅ |
| Matches patterns | ✅ (post-frame measure + `ensureVisible`, as in `telas-sala`) |
| Spec-anchored outcome check | ⚠️ RLS-06 gap |
| Per-layer coverage (widget/screen/infra per Test Coverage Matrix) | ✅ |
| Every test maps to a requirement | ✅ (test names carry RLS ids) |
| Guidelines followed: `CLAUDE.md` Testing Rules, `AGENTS.md` §3/§7 | ✅ (failure modes listed in each new test block) |

---

## Edge Cases

- [x] Visitante unchanged (RLS-17): full gate green.
- [ ] Warning goes away in the worst case → lower-priority items fixed again: no dedicated test; layout is rebuilt from state (`_TopBlock` built only when `closingSoonText != null`, `master_room_screen.dart:176-178`), so low risk. See Gap 3.
- [ ] Font scale change with the room open → re-measure: singer `_measureFooter` resets `_footerOverflow` on shape change (`singer_room_screen.dart:96`), no test in this feature. See Gap 3.

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (clean worktree at 2e52ec1)
- **Result**: format 0, analyze "No issues found!", layers OK, `+3259: All tests passed!`, 0 failed, 0 skipped
- **Test count**: 3256 at be60569 (stability.log) → 3259 at HEAD (+3 NavPill tests)

---

## Gaps (non-blocking)

1. **RLS-06 "Trocar" asserted only when present** - `singer_room_screen_test.dart:1487-1489`. A probe in scratch showed `find.text('Trocar')` finds 0 widgets in both RLS-06 cases (3-naipe and SATB at 390 dp: the options fit one line and stay open), so the "Trocar whole" clause is never exercised; the test effectively asserts the open `NaipeSelector` whole (`:1486`), which M2 does kill. Proposed fix task: either amend RLS-06 to "the naipe choice (options or chosen + Trocar) whole" or add a state where the options collapse to "Trocar" at 390×844 130 % and assert it unconditionally.
2. **RLS-14 room-state clause indirect** - the transport test asserts only `closedConnections` once; "room as a normal Sair" rests on the real-room tests (`singer_room_notifier_test.dart:382`, `active_room_rehearsal_test.dart:295`) staying green 10×. Accept as is or add a notifier-level assertion after a mid-send reset.
3. **Edge cases untested** (warning disappearing; font scale change) - add one master test toggling `closingSoon` off and checking the requests button is back in view without scrolling, and one singer test changing `textScaler` 1.0→1.3 at 390×844.
4. **Bookkeeping**: tasks.md T6 "Done when" boxes unchecked.

---

## Requirement Traceability Update

RLS-01..05, RLS-07..21: Implemented → ✅ Verified. RLS-06: Implemented → ✅ Verified with spec-precision gap flagged.

---

## Summary

**Overall**: ✅ Ready
**Spec-anchored check**: 21/21 covered; 1 spec-precision gap (RLS-06)
**Sensor**: 7/7 killed
**Gate**: 3259 passed, 0 failed
