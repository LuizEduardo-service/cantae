# Telas das abas Validation

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-abas/spec.md`
**Diff range**: `develop..HEAD` (dac374a..e8e1b54; fix round a2a7544..e8e1b54)
**Verifier**: independent sub-agent (author ≠ verifier), iteration 2

**Result:** PASS

Both iteration-1 gaps are closed. M5 is now killed by the new sort-position test, and ABA-09 names where each action lives. All 14 ACs have spec-anchored evidence and the gate is green. The sensor killed 6 of 8 mutants. The 2 survivors (K2, K7) are equivalent mutants: on every path built in the scratch, the `ensureVisible` block they disable changes nothing observable. That is a minimum-code note, not a test gap.

---

## Iteration 1 (FAIL, for the record)

- M5 survived: no test pinned the sort below the count when the two do not fit side by side. Fixed by T16 (`LT:276-304`). M5 is killed now.
- ABA-09 had a spec-precision gap: the spec said "primary action in the fixed footer", but on Entrar em sala "Entrar" is in the code card (§6.8). Fixed by T12, which rewrote ABA-09 (`spec.md:72`).

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1..T11 | ✅ Done | verified in iteration 1 |
| T12..T17 | ✅ Done | fix round, all `[x]` in tasks.md |

---

## Spec-Anchored Acceptance Criteria

Paths: `LT` = `test/presentation/screens/library/library_screen_test.dart`, `LL` = `test/presentation/screens/library/library_screen_layout_test.dart`, `JT` = `test/presentation/screens/room_join/room_join_screen_test.dart`, `PT` = `test/presentation/screens/profile/profile_screen_test.dart`, `ET` = `test/presentation/screens/profile/profile_edit_screen_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| ABA-01 | With songs, the top line shows "Nova música" and "Importar"; each opens its screen | `LT:596-599`: the bottom of both pills is `lessThanOrEqualTo(title)`. `LT:604`: `find.text('route:song-create')` appears. `LT:631`: `find.text('route:package-import')` appears. | ✅ PASS |
| ABA-02 | Empty library: only "Importar" on top; the empty state keeps both actions | `LT:615`: `find.text('Nova música'), findsNothing`. `LT:617-618`: "Cadastrar primeira música" and "Abrir pacote .cantae" are found. | ✅ PASS |
| ABA-03 | "1 música", "3 músicas", "0 músicas"; the number in Geist Mono | `LT:374`: `'1 música'`. `LT:396`: the number's `fontFamily == 'Geist Mono'`. `LT:398`: the words are not mono. `LT:435`: `'0 músicas'`. `LT:416,420`: the count is a live region (T15). | ✅ PASS |
| ABA-04 | Search, filters, count, sort and list scroll together | `LT:243-247`: the search field, the "Todas" filter and the first row all move by the same `moved > 100`. | ✅ PASS |
| ABA-05 | At 320 dp / 200 %, filters and sort wrap, the first row is reachable, no overflow; the sort sits below the count when the two do not fit (decisions table) | `LT:261-270`: `expectTextNotCut` on "Nome (A-Z)" and "Recebidas", `takeException() isNull`, first row on screen. `LT:297`: at 320/200 %, `sort.top >= count.bottom`. `LT:299-301`: at 390/100 %, the sort is on the count's line and to its right. | ✅ PASS (M5 killed) |
| ABA-06 | Loading, empty, filtered-empty and error keep their behavior and texts | `LT:325` (skeleton), `LT:446-447` (empty), `LT:465-480` (filtered-empty), `LT:546-551` (error and retry). `LL:96,112,123,133,143`: the five states pass the matrix. | ✅ PASS |
| ABA-07 | Perfil keeps the §6.13 layout, no overflow across the matrix | `PT:418`: matrix. `PT:432-434`: `expectTextNotCut` on name, naipe and "Editar". `PT:448`: the title is capped like the Biblioteca's (T14, K4 killed). | ✅ PASS |
| ABA-08 | "Salvar perfil" stays in the fixed footer, on screen in every cell | `ET:228-229`: `save.top >= 0` and `save.bottom <= combination.size.height`. `ET:244`: title capped. | ✅ PASS |
| ABA-09 | Criar sala: "Começar a conduzir" in the fixed footer, visible. Entrar em sala: "Entrar como" in the fixed footer; the code field and "Entrar" reachable above the footer and, with the keyboard open, fully above it with no overflow. Song sheet: "Sem música" reachable. | Criar sala: `room_create_screen_test.dart:430-433`, start button inside the screen and not cut. Entrar em sala: `JT:568-570` (footer on screen); `JT:679`, `expectCardVisible` above the footer for 4 sizes × 3 scales × 2 roles; `JT:651-653`, with a 260 dp keyboard, `takeException isNull` and field and "Entrar" between the viewport top and `height - 260` (320/360 × 3 scales × 2 roles, K1 killed); `JT:693`, title capped (K3 killed). Song sheet: `song_choice_sheet_test.dart:161-163`, "Sem música" picked at 320/200 %. | ✅ PASS (wording is now precise: iteration-1 gap closed) |
| ABA-10 | Matrix of 4 sizes × 3 scales × 2 themes, no overflow, the 4 guidelines | `test/helpers/layout_matrix.dart:70-90`, called at `LL:96..143`, `PT:418`, `ET:211`, `room_create_screen_test.dart:411`, `song_choice_sheet_test.dart:127`, `JT:547`. | ✅ PASS |
| ABA-11 | The 7 files have no UI literal and are out of `redesign` | `test/presentation/l10n/ui_literal_guard_test.dart:10-16`: `redesign` lists only the 5 files of `telas-sala`, none of the 7. | ✅ PASS |
| ABA-12 | Texts stay word for word | Checked in iteration 1 (142 literals, 0 missing). The fix round adds no UI text: the title moves reuse `profile`, `profileEditTitle` and `roomJoinTitle`. | ✅ PASS |
| ABA-13 | Filtered-empty sits inside the scroll area; "Limpar busca" clears the field and the filter | `LT:319-322`: "Limpar busca" and "Nada encontrado para "zzzz"" share the search field's `Scrollable`. `LT:511-513`: the field is empty and the list is back. `LT:421`: the message is a live region (T15, K6 killed). | ✅ PASS |
| ABA-14 | Long title at 200 %: at most 2 lines, badges below | `test/presentation/widgets/song_row_test.dart:292`: height `<= 2 * oneLine`. `:297`: each badge's top is `>=` the title's bottom. | ✅ PASS |

**Status**: ✅ 14/14 ACs covered with spec-anchored assertions. No spec-precision gap is open.

---

## Discrimination Sensor

Scratch: a detached `git worktree` at e8e1b54 under the session scratchpad (`verify-abas2/wt`), with `app_database.g.dart` copied in and `flutter pub get` run there. It was removed afterwards with `git worktree remove --force` and `prune`. The real tree's `git status --porcelain` was empty before and after, matching the baseline. No `git stash` was used.

| # | File | Mutation | Tests | Killed? |
| - | ---- | -------- | ----- | ------- |
| M5 | `library_screen.dart:330` | the sort never goes below the count (`if (false && SegmentedControl.stacks(...))`) | LT | ✅ Killed by "320 dp at 200 %: the sort is below the count (ABA-05)" |
| K1 | `room_join_screen.dart:188` | the footer stays while the keyboard is open (`!_named \|\| keyboardOpen` → `!_named`) | JT | ✅ Killed by the 260 dp keyboard test |
| K2 | `room_join_screen.dart:108-109` | `Scrollable.ensureVisible(card, …)` removed | JT | ❌ Survived: equivalent, see below |
| K3 | `room_join_screen.dart:129` | title clamp 1.375 → 2.0 | JT | ✅ Killed by `JT:693` |
| K4 | `profile_screen.dart:42` | title moved back into the body, unclamped | PT | ✅ Killed by `PT:448` |
| K5 | `library_screen.dart:322` | count `liveRegion: false` | LT | ✅ Killed by `LT:416` |
| K6 | `library_screen.dart:430` | "Nada encontrado" `liveRegion: false` | LT | ✅ Killed by `LT:421` |
| K7 | `room_join_screen.dart:102` | `_cardShownOverKeyboard` never reset when the keyboard closes | JT | ❌ Survived: equivalent, see below |

**Equivalence probe for K2/K7.** A scratch-only test ran on base, K2 and K7 at every matrix size and scale. It covers four paths:

- scroll to the field, tap it, then open the keyboard;
- tap a `RoomTile` (focus jumps to the field, §6.8), then open the keyboard;
- the keyboard opening in one step, and in four animated steps;
- a second opening after the keyboard closes.

Base, K2 and K7 gave the same result on every path. The framework's caret-into-view (`EditableText`) already places the field and "Entrar" above the keyboard once the footer hides. So K2 and K7 change no behavior that can be observed, and no stronger test can kill them. The one case the probe broke was the same on base: a second opening at 360×640/100 % while the field is scrolled away and not tapped again. A person cannot reach that case on a device, because reopening the keyboard takes a tap on the field.

**Sensor depth**: lightweight+ (8 mutants on the fix round, M5 included)
**Result**: 6/6 non-equivalent mutants killed, 2 equivalent survivors. PASS ✅

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ⚠️ `room_join_screen.dart:39-44,98-111`: the `_cardKey` / `_cardShownOverKeyboard` / `ensureVisible` block had no observable effect in the probe. Keep it only if a device check shows the keyboard animation needs it; otherwise remove it. Minor. |
| Surgical changes | ✅ Shared `CantaeScaffold`, `CantaeNavBar` and `SegmentedControl` untouched; `title:` is reused as offered. |
| No scope creep | ✅ |
| Matches patterns | ✅ Titles use `CantaeScaffold(title:)`. Entrar em sala copies the scaffold's 1.375 cap, because its title must scroll with the card. |
| Spec-anchored outcome check | ✅ |
| Every test maps to a spec requirement | ✅ The 8 new tests are tagged ABA-03/05/07/08/09/13. |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §3/§7, `test/helpers/layout_matrix.dart` | ✅ |

---

## Edge Cases

- [x] ABA-13: filtered-empty inside the scroll area; "Limpar busca" clears the field and the filter; announced as a live region
- [x] ABA-14: a long title wraps to 2 lines with the badges below

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test`, run in the scratch worktree at e8e1b54.
- **Result**: format OK, analyze reports no issues, layers OK. 2912 passed, 0 failed, 0 skipped.
- **Test count**: 2904 at iteration 1 → 2912 (+8). No test removed or weakened.

---

## Findings outside this diff

- **Pre-existing, not a regression (the same lazy `ListView` is on `develop`):** at 320×640 / 200 %, tapping a `RoomTile` does not focus the code field, because the card has scrolled out of the list's cache and is unmounted, so `requestFocus` lands nowhere. UI_SPEC §6.8 says the tap "põe o foco no campo". Suggest a separate issue: for example, build the card eagerly, or scroll the card into view before calling `requestFocus`.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| ABA-01..14 | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 14/14 ACs matched the spec outcome, 0 spec-precision gaps
**Sensor**: 6/6 non-equivalent mutants killed (M5 now killed); K2 and K7 are equivalent
**Gate**: 2912 passed, 0 failed

**Next steps**: Optional: drop the `ensureVisible` block on Entrar em sala unless a device check shows it is needed. Open an issue for the pre-existing room-tap focus loss at 320 dp / 200 %.
