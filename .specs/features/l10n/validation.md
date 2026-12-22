# L10n Validation

**Date**: 2026-12-22
**Spec**: `.specs/features/l10n/spec.md`
**Diff range**: `4f78304..ff3d073` (iteration 1 covered `4f78304..4c11fc7`; iteration 2 adds fix commit `ff3d073`)
**Verifier**: independent sub-agent (author ≠ verifier)

**Result**: PASS - iteration 2: all 16 requirements have test evidence (L10N-07 Mono retention checked by inspection, now stated in the spec); M7 and M8 now killed, fresh mutant M9 killed; gate green (2709 tests).

Iteration 1 verdict (superseded): FAIL - 2 surviving mutants (L10N-09 zero-line clause, L10N-15 quote edge case). See "Iteration 2" at the end.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | locale is `Locale('pt')`, not `pt_BR` (see spec-precision gap) |
| T2 | ✅ Done | - |
| T3 | ✅ Done | - |
| T4 | ✅ Done | - |
| T5 | ✅ Done | - |
| T6 | ✅ Done | - |
| T7 | ✅ Done | 1 and 2 lines tested; 0 lines not tested |
| T8 | ✅ Done | - |
| T9 | ✅ Done | - |
| T10 | ✅ Done | - |
| T11 | ✅ Done | - |
| T12 | ✅ Done | - |
| T13 | ✅ Done | - |
| T14 | ✅ Done | - |
| T15 | ✅ Done | - |

---

## Spec-Anchored Acceptance Criteria

| Req | Criterion | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --------- | -------------------- | ----------------------- | ------ |
| L10N-01 | `CantaeApp` declares locale, supportedLocales, delegates | locale pt-BR, supported = [pt-BR], AppLocalizations + GlobalMaterialLocalizations delegates | `test/presentation/l10n/l10n_test.dart:42` - `expect(Localizations.localeOf(context), const Locale('pt'))`; `:47` - `expect(app.supportedLocales, [const Locale('pt')])`; delegates proven by `:43`/`:44`; wiring `lib/main.dart:66-68`; mutant M4 killed | ⚠️ Spec-precision gap: spec says `pt_BR`, code and test use `Locale('pt')` (justified in tasks.md T1, not in spec) |
| L10N-02 | Real app: `AppLocalizations.of` non-null, Material back tooltip pt | instance non-null; `backButtonTooltip == "Voltar"` | `test/presentation/l10n/l10n_test.dart:43` - `expect(AppLocalizations.of(context).appTitle, 'Cantaê')`; `:44` - `expect(MaterialLocalizations.of(context).backButtonTooltip, 'Voltar')` | ✅ PASS |
| L10N-03 | `context.l10n` without delegate gives pt-BR | ARB pt-BR text | `test/presentation/l10n/l10n_access_test.dart:69` - `expect(title, 'Cantaê')` in a bare `MaterialApp`; mutant M2 killed | ✅ PASS |
| L10N-04 | `l10nProvider` gives pt-BR texts | ARB pt-BR text | `test/presentation/l10n/l10n_access_test.dart:75` - `expect(container.read(l10nProvider).appTitle, 'Cantaê')` | ✅ PASS |
| L10N-05 | widgets/formatting/routing and non-redesign screens/notifiers take all UI text from the ARB | no UI literal outside the #14 list | `test/presentation/l10n/ui_literal_guard_test.dart:242` - `expect(offenders, isEmpty, reason: ...)` over every `lib/presentation/**.dart`; mutant M3 killed with `your_data_screen.dart:43` cited | ✅ PASS (guard skips `'''` multi-line strings, documented shortcut at `ui_literal_guard.dart:31`) |
| L10N-06 | migrated texts identical; existing tests unchanged | no expected phrase changed | test diff in range: only `naipe_labels_test.dart:34-51` (added `l10nPtBr` argument, same expected strings) and additions in `song_detail_screen_test.dart:566-595`, `package_conflict_sheet_test.dart:109-125`; full suite 2707 passed; mutant M6 (`Alinhar entradas` text) killed by `song_detail_screen_test.dart:534` | ✅ PASS |
| L10N-07 | variable parts use placeholders; numbers stay in `MonoNumbersText` | placeholder in ARB; Mono kept | placeholders: `lib/l10n/app_pt.arb:439`, `:774`, asserted at `l10n_access_test.dart:81-87`; guard flags interpolated literals `ui_literal_guard_test.dart:161-162`; `MonoNumbersText` lines 2 removed / 2 re-added in the lib diff | ⚠️ Spec-precision gap: "numbers stay in MonoNumbersText" has no l10n-specific assertion; only diff inspection |
| L10N-08 | 1 lyric line | "Sincronizar letra · 1 linha" | `test/presentation/screens/song_detail/song_detail_screen_test.dart:568` + `:592` - `expect(find.text('Sincronizar letra · 1 linha'), findsOneWidget)` | ✅ PASS |
| L10N-09 | ≥ 2 lines plural; 0 lines unchanged | "2 linhas"; 0 → "Sincronizar letra · Letra não sincronizada" | `song_detail_screen_test.dart:569` + `:592` - `'Sincronizar letra · 2 linhas'` ✅; zero clause: **no test** (`grep` for "não sincronizada" in `test/` finds nothing); code path `lib/presentation/screens/song_detail/song_detail_screen.dart:262-263`; mutant M7 survived | ❌ GAP (zero-line clause) |
| L10N-10 | conflict sheet track/line counts from ARB plurals | "1 faixa", "3 faixas" | `test/presentation/screens/package_import/package_conflict_sheet_test.dart:123` - `find.text('1 faixa', findRichText: true)`; `:124` - `'0 linhas'`; `:140-144` - `'2 faixas'`, `'1 linha'`, `'3 faixas'`, `'2 linhas'`; `l10n_access_test.dart:80-88`; mutant M1 killed | ✅ PASS |
| L10N-11 | guard fails on literal in a non-exempt file, citing file and line | failure lists `path:line` | `test/presentation/l10n/ui_literal_guard_test.dart:184` - `expect(findUiLiterals(source).map(...), ['2: Salvar atrasos', '3: Começar'])`; `:240-244` reason `'$path:$literal'`; M3 log shows `lib/presentation/screens/privacy/your_data_screen.dart:43: Não deu para exportar` | ✅ PASS |
| L10N-12 | UI literal = Capital+lower, accent, or two words; ignore imports, `// l10n-ignore`, comments, annotations | each clause | `ui_literal_guard_test.dart:157-160` flags `'Abc'`, `'água'`, `'two words'`; `:168-174` ignores keys/routes/assets/`MB`; `:202-207` skip import, annotation, doc comment, line comment, trailing comment, `l10n-ignore`; `:188-195` nested interpolation (mutant M5 killed) | ✅ PASS |
| L10N-13 | exempt list = only #14 files; each exists | 12 #14 paths, all on disk | list `ui_literal_guard_test.dart:125-138` checked by hand against spec Out of Scope (all 12 are #14 screens/notifiers); existence: `:219-221` self-test + `:245` - `expect(staleEntries(allowed, scan), isEmpty)` on the real tree | ✅ PASS |
| L10N-14 | exempt file with no literal fails | message asks to remove it | `ui_literal_guard_test.dart:224-227` - `contains('no UI literal left')`; message text `ui_literal_guard.dart:114` | ✅ PASS |
| L10N-15 (edge) | quotes/apostrophe/braces render identically | same text as before | static only: `lib/l10n/app_localizations_pt.dart:448` and `:1296` equal the pre-feature strings (`4f78304:lib/presentation/screens/onboarding/onboarding_screen.dart:110`, `4f78304:lib/presentation/screens/history/rehearsal_history_screen.dart:124`); **no test** renders either text; mutant M8 (quotes dropped) survived | ❌ GAP |
| L10N-16 (edge) | technical keys stay out of ARB, `// l10n-ignore` where needed | route/asset/key not flagged; asserts ignored | `ui_literal_guard_test.dart:170-171` ignores `/songs/detail`, asset path; `:207` l10n-ignore line; `lib/presentation/widgets/confirm_sheet.dart:32`, `voice_part_badge.dart:43` marked | ✅ PASS |

**Status**: ❌ Gaps present (L10N-09 zero clause, L10N-15); ⚠️ 2 spec-precision gaps (L10N-01 locale value, L10N-07 Mono retention)

---

## Discrimination Sensor

Run in a scratch `git worktree` at `4c11fc7` (untracked drift `app_database.g.dart` copied in); each mutant reverted with `git checkout -- .` in the worktree; worktree removed afterwards.

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| M1 | `lib/l10n/app_pt.arb:774` | removed `=0{0 linhas}` from `lineCount`, `flutter gen-l10n` | l10n, package_import | ✅ Killed (`l10n_access_test` x2, `package_conflict_sheet_test` "1 faixa": got "1 linha" for 0) |
| M2 | `lib/l10n/l10n.dart:15` | `?? l10nPtBr` → `!` | l10n, privacy | ✅ Killed (`l10n_access_test` + 17 your_data tests) |
| M3 | `lib/presentation/screens/privacy/your_data_screen.dart:43` | `context.l10n.personalExportFailed` → `'Não deu para exportar'` | l10n | ✅ Killed (guard, cites `:43`) |
| M4 | `lib/main.dart:66-68` | removed `locale`, `supportedLocales`, `localizationsDelegates` | l10n | ✅ Killed (`l10n_test`) |
| M5 | `test/presentation/l10n/ui_literal_guard.dart:93` | strings inside `${...}` no longer collected | l10n | ✅ Killed (`finds literals nested in an interpolation`) |
| M6 | `lib/l10n/app_pt.arb:437` | `Alinhar entradas` → `Alinhar as entradas` | song_detail | ✅ Killed (`song_detail_screen_test.dart:534`) |
| M7 | `lib/l10n/app_pt.arb:438` | `syncLyricsNone` → `Sincronizar letra · 0 linhas` | song_detail, l10n | ❌ Survived → Fix 1 |
| M8 | `lib/l10n/app_pt.arb:371` | dropped the `"` around `Cantor sem nome` | onboarding, l10n | ❌ Survived → Fix 2 |

**Sensor depth**: lightweight+ (8 targeted mutants)
Iteration 1 sensor outcome: 6/8 killed (superseded by iteration 2: M7, M8 killed)

Real tree `git status --porcelain` before = empty; after worktree removal = empty (identical).

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ (one extension, one provider, one guard helper) |
| Surgical changes | ✅ |
| No scope creep | ✅ (#14 screens untouched, only listed in `redesign`) |
| Matches patterns | ✅ (Riverpod provider, gen-l10n standard layout) |
| Spec-anchored outcome check (asserted values match spec) | ⚠️ L10N-01 asserts `pt` where spec says `pt_BR` |
| Per-layer Coverage Expectation met | ❌ L10N-09 zero clause and L10N-15 untested |
| Every test maps to a spec requirement - no unclaimed tests | ✅ (each new test names its L10N id) |
| Documented guidelines followed: `CLAUDE.md` Testing Rules, `AGENTS.md` §3/§7 | ✅ |

Note: notifier helpers without `ref` read `l10nPtBr` directly (`solo_player_notifier.dart:30-35`, `rehearsal_history_notifier.dart:11`, `file_size_format.dart:6`); documented as a shortcut at `lib/l10n/l10n.dart:20`. Acceptable with one language.

---

## Edge Cases

- [ ] L10N-15 quotes/apostrophe/braces: output is correct (generated `app_localizations_pt.dart:448`, `:1296`) but no test guards it (M8 survived). No ARB text uses `'` or literal braces today.
- [x] L10N-16 technical keys: handled and tested.

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test`
- **Outcome**: format exit 0; `flutter analyze` "No issues found!" (real tree); check_layers OK; `flutter test` 2707 passed, 0 failed, 0 skipped (scratch worktree at HEAD)
- **Test count before feature**: not re-measured (tasks.md records 2701 after T4)
- **Test count after feature**: 2707
- **Delta**: test diff in range is +411 / -8 lines; the 8 deleted lines are `naipe_labels_test` call-signature updates with the same expected strings; no test removed
- **Skipped tests**: none
- **Failures**: none

---

## Fix Plans

### Fix 1: zero-line label of Song detail untested (L10N-09)

- **Root cause**: T7 tested 1 and 2 lines only; the "no lyrics" branch (`song_detail_screen.dart:262-263`, ARB `syncLyricsNone`) has no assertion.
- **Fix task**: in `test/presentation/screens/song_detail/song_detail_screen_test.dart`, extend the `(count, text)` table at `:567` with `(0, 'Sincronizar letra · Letra não sincronizada')`. Done when M7 is killed.
- **Priority**: Minor

### Fix 2: quoted texts not asserted (L10N-15)

- **Root cause**: no test renders an ARB message containing `"` (or `'`/braces).
- **Fix task**: in `test/presentation/l10n/l10n_access_test.dart`, assert `l10nPtBr.onboardingRoomsHint` contains `'"Cantor sem nome"'` and `l10nPtBr.historyDeleteSongBody('Ave Maria')` equals `'Os ensaios de "Ave Maria" vão sumir. Isso não pode ser desfeito.'`. Done when M8 is killed.
- **Priority**: Minor

### Fix 3 (spec text, optional): L10N-01 locale value

- Update spec L10N-01 / assumptions to say `Locale('pt')` (Flutter's Brazilian Portuguese), matching `l10n_test.dart:42`.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| L10N-01 | Pending | ✅ Verified (⚠️ spec says pt_BR) |
| L10N-02 | Pending | ✅ Verified |
| L10N-03 | Pending | ✅ Verified |
| L10N-04 | Pending | ✅ Verified |
| L10N-05 | Pending | ✅ Verified |
| L10N-06 | Pending | ✅ Verified |
| L10N-07 | Pending | ✅ Verified (⚠️ Mono retention by inspection) |
| L10N-08 | Pending | ✅ Verified |
| L10N-09 | Pending | ❌ Needs Fix (zero clause) |
| L10N-10 | Pending | ✅ Verified |
| L10N-11 | Pending | ✅ Verified |
| L10N-12 | Pending | ✅ Verified |
| L10N-13 | Pending | ✅ Verified |
| L10N-14 | Pending | ✅ Verified |
| L10N-15 | Pending | ❌ Needs Fix |
| L10N-16 | Pending | ✅ Verified |

---

## Summary

**Overall**: ❌ Not Ready (two small test-only fixes)

**Spec-anchored check**: 12/16 matched spec outcome; 2 gaps (L10N-09 zero clause, L10N-15); 2 spec-precision gaps (L10N-01, L10N-07)
**Sensor**: 6/8 mutations killed
**Gate**: 2707 passed, 0 failed

**What works**: app wiring and Material pt texts, `context.l10n` fallback, `l10nProvider`, the literal guard (kills hardcoded text and nested-interpolation regressions with file:line), every plural including the `=0` trap, migrated texts unchanged.

**Issues found**: Fix 1 and Fix 2 above, both one test each.

**Next steps**: route Fix 1 and Fix 2 to an implementer, then re-verify.

---

## Iteration 2 (re-verification of fix commit `ff3d073`)

**Diff range**: `4f78304..ff3d073`. Fix commit touches only `.specs/features/l10n/spec.md`, `test/presentation/l10n/l10n_access_test.dart` (+13), `test/presentation/screens/song_detail/song_detail_screen_test.dart` (+2/-1). No source change.

### Gap closure

| Gap (iteration 1) | Evidence now | Status |
| ----------------- | ------------ | ------ |
| L10N-09 zero-line clause | `test/presentation/screens/song_detail/song_detail_screen_test.dart:568` adds `(0, 'Sincronizar letra · Letra não sincronizada')` to the table; asserted at `:594` - `expect(find.text(text), findsOneWidget)` with an empty `lyrics` list (`:580-583`, loop runs 0 times) | ✅ PASS |
| L10N-15 quotes in ARB texts | `test/presentation/l10n/l10n_access_test.dart:42-52` - `expect(l10nPtBr.onboardingRoomsHint, 'Desligado, o Mestre vê "Cantor sem nome" quando você pede ...')` (`:44`) and `expect(l10nPtBr.historyDeleteSongBody('Ave Maria'), 'Os ensaios de "Ave Maria" vão sumir. ...')` (`:49`); full-string equality, so both the quotes and the placeholder are pinned | ✅ PASS |
| L10N-01 spec precision | `.specs/features/l10n/spec.md:54` now says `Locale('pt')` (Flutter's pt-BR; Portugal is `pt_PT`), matching `test/presentation/l10n/l10n_test.dart:42` and `:47` | ✅ Resolved |
| L10N-07 spec precision | `.specs/features/l10n/spec.md:73` now states Mono retention is checked by diff and ui-reviewer, with no dedicated test. Placeholder half stays covered (`l10n_access_test.dart` plural/placeholder asserts, guard `ui_literal_guard_test.dart:161-162`). Accepted: the spec now names the check method explicitly | ✅ Resolved (by declared inspection) |

### Discrimination Sensor (iteration 2)

Scratch `git worktree add <scratchpad>/wt HEAD` at `ff3d073`, untracked `lib/infrastructure/database/app_database.g.dart` copied in, `flutter pub get`, ARB mutated then `flutter gen-l10n`, reverted with `git checkout -- .` between mutants. Tests: `flutter test test/presentation/l10n test/presentation/screens/song_detail` (baseline 76/76 passed).

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| M7 (re-run) | `lib/l10n/app_pt.arb:438` | `syncLyricsNone` → `Sincronizar letra · 0 linhas` | ✅ Killed - `0 lyric line(s) read "Sincronizar letra · Letra não sincronizada"` (75 pass, 1 fail) |
| M8 (re-run) | `lib/l10n/app_pt.arb:371` | dropped `\"` around `Cantor sem nome` in `onboardingRoomsHint` | ✅ Killed - `texts with quotes read word for word` (75 pass, 1 fail) |
| M9 (fresh) | `lib/l10n/app_pt.arb:797` | dropped `\"` around `{song}` in `historyDeleteSongBody` (exercises the second, placeholder-bearing assertion at `l10n_access_test.dart:49`, not reached by M8) | ✅ Killed - `texts with quotes read word for word` (75 pass, 1 fail) |

**Sensor**: 3/3 killed. Cumulative over both iterations: 9/9 behavior mutants killed by the current tests (M1-M6 unaffected by a test-only commit).

Isolation: real tree `git status --porcelain` before = ` M .specs/LESSONS.md`, ` M .specs/lessons.json`, `?? .specs/features/l10n/validation.md`; after `git worktree remove --force` + `prune` = identical (`diff` empty). `git worktree list` shows only the main tree.

### Gate Check (iteration 2, real tree)

- **Command**: `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test`
- **Outcome**: exit 0. Format: 509 files, 0 changed. Analyze: "No issues found!". check_layers: OK. `flutter test`: 2709 passed, 0 failed, 0 skipped.
- **Delta vs iteration 1**: +2 tests (zero-line row, quotes test); none removed, no expected phrase changed.

### Code Quality (fix commit)

Test-only plus spec text; each new test names its requirement id (`l10n_access_test.dart:41`, `song_detail_screen_test.dart:566`). Reuses the existing `(count, text)` table instead of a new test. No unclaimed tests.

### Requirement Traceability Update (iteration 2)

| Requirement | Iteration 1 | Iteration 2 |
| ----------- | ----------- | ----------- |
| L10N-01 | ✅ Verified (⚠️ spec said pt_BR) | ✅ Verified |
| L10N-07 | ✅ Verified (⚠️ Mono by inspection) | ✅ Verified (inspection declared in spec) |
| L10N-09 | ❌ Needs Fix | ✅ Verified |
| L10N-15 | ❌ Needs Fix | ✅ Verified |
| all others | ✅ Verified | ✅ Verified |

### Summary (iteration 2)

**Overall**: ✅ Ready. 16/16 requirements covered with `file:line` evidence; 0 spec-precision gaps open; sensor 3/3 killed; gate 2709 passed.
