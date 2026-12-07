# Perfil e privacidade (profile-privacy) Validation

**Date**: 2026-12-07
**Spec**: `.specs/features/profile-privacy/spec.md`
**Diff range**: `7b4d26f..11b819d` (branch `feature/phase-5-profile-privacy`; `7b4d26f` is the spec commit). Iteration 2 reviewed the fixes `917d609` (T28), `40edd67` (T29), `d6b45e4` (T30), `6d3ea67` (T31), `c780bbf` (T32); iteration 3 reviewed `11b819d` (T33, test only).
**Verifier**: independent sub-agent (author ≠ verifier). Read-only on the real tree; the gate and the sensor ran in a scratch worktree (`D:\tmp_cantae_verify_pp`, removed and pruned afterwards; real-tree porcelain matched the empty baseline both times).

**Verdict**: PASS ✅ (iteration 3 of 3). Every gap from iterations 1 and 2 is closed: 51/51 ACs covered, every injected mutant killed, the gate green at `11b819d`.

### Iteration 3 summary

| Iteration 2 gap | Fix | Re-check | Result |
| --- | --- | --- | --- |
| N4: the default runner is never shown to leave the calling isolate (PRF-49) | T33 `test/infrastructure/files/file_storage_usage_reader_test.dart:116-141`: the reader with its default runner, `read()` inside `IOOverrides.runWithIOOverrides`; asserts the four figures `[1000, 300, 700, 60]` (`:138`) and `counter.lookups` empty (`:140`) | N4 again at `11b819d` | ✅ Killed, only by the T33 test |

### Iteration 2 summary

| Iteration 1 gap | Fix | Re-check | Result |
| --- | --- | --- | --- |
| M4a: `main()` seed unguarded | T28 `bootstrapContainer` + `test/main_test.dart:95-121` | M4a again (N1) and "skip the load" (N2) | ✅ both killed |
| PRF-49 no evidence | T29 `run` parameter + `test/infrastructure/files/file_storage_usage_reader_test.dart:91-115` | "bypass the runner" (N3) killed; "default runner stays on the calling isolate" (N4) **survived** | ❌ partial |
| PRF-36 partial | T30 `test/e2e/erase_flow_test.dart:287-356` | "a retry after a failure does not reload/navigate" (N5) | ✅ killed by the new E2E only |
| PRF-37 Mestre only via fake | T31 `test/e2e/erase_flow_test.dart:359-430` | "`_closeRoom` skipped when hosting" (N6) | ✅ killed; only the host test fails, the member test still passes |
| PRF-03, PRF-28 spec precision | T32 exact texts in `spec.md` | spec text equals `onboarding_screen_test.dart:136-137` and `your_data_screen_test.dart:172-173` | ✅ |

---

## Task Completion

| Task | Status | Notes |
| --- | --- | --- |
| T1–T27 | ✅ Done | All 27 marked done in `tasks.md`; Phase 1–6 reviews in `reviews.md`. |
| T28–T32 | ✅ Done | Iteration 1 fix tasks (`917d609`, `40edd67`, `d6b45e4`, `6d3ea67`, `c780bbf`). They only add test lines; the one removal is the old PRF-49 "reviewed, not asserted" comment. |
| T33 | ✅ Done | Iteration 2 fix task (`11b819d`), test only; no `lib/` change. |

---

## Test integrity (changes to existing tests)

`git diff 7b4d26f..HEAD -- test` changes 12 existing files. Removed lines appear only in the three approved files and in fixtures:

- `test/infrastructure/database/app_database_migration_test.dart`: the `_localProfileColumns` set (approved).
- `test/e2e/room_entry_flow_test.dart`: Ana starts with a saved name, and the name-sheet steps are gone (approved).
- `test/presentation/routing/app_router_test.dart`: the `ComingSoonScreen` checks for `profile` are replaced by checks on the real screens (approved).
- `test/fixtures/room_fakes.dart` and `test/fixtures/room_phones.dart`: fixture wiring only, with no assertions.

These files only gain lines; no line is removed: `library_screen_test`, `room_create_screen_test`, `room_join_screen_test`, `confirm_sheet_test`, `track_upload_flow_test`, `local_profile_repository_test`, `main_test`. **No unapproved assertion change.**

---

## Spec-Anchored Acceptance Criteria

### P1: Primeiro uso

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-01 | No name → step 1, 3 bars, "Passo 1 de 3", not the Biblioteca | `test/e2e/profile_flow_test.dart:66-68` – `find.text('Passo 1 de 3')`, `OnboardingScreen` found, `LibraryScreen` findsNothing; `test/presentation/screens/onboarding/onboarding_screen_test.dart:128-133` – 3 `barKey`s; `test/presentation/routing/profile_redirect_test.dart:20` – `redirectFor(_unnamed, loc) == '/onboarding'` | ✅ |
| PRF-02 | Name saved → Biblioteca, no onboarding | `test/e2e/profile_flow_test.dart:120-121`; `test/presentation/routing/profile_redirect_test.dart:40,44` | ✅ |
| PRF-03 | "Tudo fica neste aparelho", the exact body sentence now in the spec, "Continuar" | `test/presentation/screens/onboarding/onboarding_screen_test.dart:134-141` – exact title and body text, one `PrimaryButton` "Continuar" | ✅ (spec text pinned in T32) |
| PRF-04 | "Passo 2 de 3", title, avatar with initial, "Escolher foto (opcional)", "Nome de exibição", 2×2 grid none selected, "Voltar"/"Continuar" | `test/presentation/screens/onboarding/onboarding_screen_test.dart:152-162`; `test/presentation/screens/profile/profile_form_test.dart:117-133` (2×2, none selected), `:142` (avatar takes the name); `test/presentation/widgets/profile_avatar_test.dart:35` (initial) | ✅ |
| PRF-05 | Blank/space-only → "Continuar" disabled + "Digite seu nome para continuar." | `test/presentation/screens/onboarding/onboarding_screen_test.dart:171-181` | ✅ |
| PRF-06 | Max 40 chars; paste keeps first 40 | `test/presentation/screens/profile/profile_form_test.dart:166` – `name.text == 'a' * 40` | ✅ |
| PRF-07 | "Voltar" on step 2 → step 1, input kept | `test/presentation/screens/onboarding/onboarding_screen_test.dart:193-204`, `:235-240` (system back) | ✅ |
| PRF-08 | "Passo 3 de 3", "Nas salas", switch on, "Voltar"/"Começar" | `test/presentation/screens/onboarding/onboarding_screen_test.dart:213-220` | ✅ |
| PRF-09 | "Começar" saves name, naipe (or none) and switch → Biblioteca | `test/presentation/screens/onboarding/onboarding_screen_test.dart:256-260`, `:269-272`; `test/e2e/profile_flow_test.dart:90-93` (real drift row) | ✅ |
| PRF-10 | Save fails → stays on step 3 + toast "Não deu para salvar. Tente de novo." | `test/presentation/screens/onboarding/onboarding_screen_test.dart:284-287` | ✅ |
| PRF-11 | Reopen → Biblioteca with saved name | `test/e2e/profile_flow_test.dart:120-128` | ✅ |

### P1: Perfil e Preferências

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-12 | Avatar tap → Perfil with "‹ Biblioteca" | `test/presentation/screens/library/library_screen_test.dart:373-379`; `test/presentation/screens/profile/profile_screen_test.dart:135-139`; `test/e2e/profile_flow_test.dart:101-102` | ✅ |
| PRF-13 | Card: avatar, name, naipe or "Sem naipe padrão", "Editar" | `test/presentation/screens/profile/profile_screen_test.dart:148-154` | ✅ |
| PRF-14 | Edit prefilled, step 2 rules, primary "Salvar perfil" | `test/presentation/screens/profile/profile_edit_screen_test.dart:86-94`, `:104-105` | ✅ |
| PRF-15 | Saved values on the card + toast "Perfil salvo." | `test/presentation/screens/profile/profile_edit_screen_test.dart:127-132` | ✅ |
| PRF-16 | Claro/Escuro/Sistema, saved (default Sistema), help sentence | `test/presentation/screens/profile/profile_screen_test.dart:194-197`, `:205-206` | ✅ |
| PRF-17 | Applies at once + the 3 exact toasts | `test/presentation/screens/profile/profile_screen_test.dart:225-229` (Claro/Escuro loop), `:241-242` (Sistema); `test/e2e/profile_flow_test.dart:107-109` (whole app dark) | ✅ |
| PRF-18 | Reopen uses the last theme | `test/e2e/profile_flow_test.dart:122` – first frame `Brightness.dark` on a light phone; `test/main_test.dart:49`; `test/main_test.dart:118-120` – through `bootstrapContainer` over a real drift DB: no onboarding, Biblioteca, `Brightness.dark` on the first frame | ✅ |
| PRF-19 | "Nas salas, mostrar" + "Meu nome" with saved value | `test/presentation/screens/profile/profile_screen_test.dart:265-268` | ✅ |
| PRF-20 | Switch saves + "Meu nome visível nas salas." / "Meu nome oculto nas salas." | `test/presentation/screens/profile/profile_screen_test.dart:277-284` | ✅ |
| PRF-21 | "Privacidade e exclusão" row with MB in Geist Mono → Seus dados | `test/presentation/screens/profile/profile_screen_test.dart:304-320` | ✅ |
| PRF-22 | Read fails → "Não deu para abrir seu perfil." + "Tentar de novo" | `test/presentation/screens/profile/profile_screen_test.dart:343-350`; `test/presentation/providers/profile_notifier_test.dart:164` | ✅ |

### P1: Nome nas salas

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-23 | On → saved name sent, no name sheet | `test/presentation/screens/room_join/room_join_screen_test.dart:195` – `'start:Ana'`; `test/presentation/screens/room_create/room_create_screen_test.dart:177` | ✅ |
| PRF-24 | Off → Mestre sees "Cantor sem nome" | `test/e2e/hidden_name_flow_test.dart:198`, `:209`, `:218-221` (wire has "Cantor sem nome", no "Ana Souza"); `test/presentation/screens/room_join/room_join_screen_test.dart:204` | ✅ |
| PRF-25 | Off as creator → "Sala de Mestre sem nome" | `test/e2e/hidden_name_flow_test.dart:179`, `:186`, `:222`; `test/presentation/screens/room_create/room_create_screen_test.dart:187` | ✅ |
| PRF-26 | Photo never sent | `test/e2e/hidden_name_flow_test.dart:223-225` – no "photo", no PNG signature, no photo bytes on Ana's wire | ✅ (the fake photo port never reads the file; the protocol has no photo field) |

### P1: Apagar tudo deste aparelho

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-27 | "‹ Perfil", "Seus dados", tonal destructive action, no green primary | `test/presentation/screens/privacy/your_data_screen_test.dart:108-112` | ✅ |
| PRF-28 | 1st confirmation "Apagar tudo deste aparelho?", consequence, "Cancelar"/"Continuar" | `test/presentation/screens/privacy/your_data_screen_test.dart:170-178` | ✅ (spec text pinned in T32) |
| PRF-29 | "Última confirmação", list, "Digite APAGAR", "Apagar definitivamente" | `test/presentation/screens/privacy/your_data_screen_test.dart:188-200` – exact six-item list | ✅ |
| PRF-30 | Disabled unless exactly "APAGAR" | `test/presentation/screens/privacy/your_data_screen_test.dart:208-215` – `apagar`, ` APAGAR`, `APAGA` disabled | ✅ |
| PRF-31 | Cancel/close at either step erases nothing | `test/presentation/screens/privacy/your_data_screen_test.dart:225-227`, `:238-240`, `:250-256` – `_eraser.calls == 0` | ✅ |
| PRF-32 | Every row, tracks folder, photo, temp gone | `test/e2e/erase_flow_test.dart:177-181` (only the new `local_profile` row is left, `library/` and `profile/` gone, temp empty); `test/infrastructure/files/local_data_eraser_impl_test.dart:104-108`, `:178` (VACUUM: erased text not in the file) | ✅ |
| PRF-33 | Step 1, no back navigation | `test/e2e/erase_flow_test.dart:157-166` – `router.canPop() == false`, `goNamed('your-data')` lands on the onboarding | ✅ |
| PRF-34 | New device id + empty Biblioteca after onboarding | `test/e2e/erase_flow_test.dart:186-192` | ✅ |
| PRF-35 | Toast "Não deu para apagar tudo. Tente de novo." + action kept | `test/presentation/screens/privacy/your_data_screen_test.dart:294-297` | ✅ |
| PRF-36 | Retry erases what is left **and ends as PRF-33** | `test/infrastructure/files/local_data_eraser_impl_test.dart:142-149` (the second run finishes); `test/presentation/providers/profile_notifier_test.dart:391-392`; `test/e2e/erase_flow_test.dart:336-350` – first erase: exact toast, still on `YourDataScreen`, `library/` left; retry: "Passo 1 de 3", `canPop() == false`, `library/` gone, 0 songs | ✅ |
| PRF-37 | Leave the room (or end it as Mestre) before erasing | `test/e2e/erase_flow_test.dart:267-269` (member: `roomOpenAtErase == false`, Marina sees no one); `test/e2e/erase_flow_test.dart:422-425` (Mestre: `roomOpenAtErase == false`, Marina's `endedText == 'O Mestre encerrou a sala.'`) | ✅ |
| PRF-38 | "Apagando…" + taps ignored | `test/presentation/screens/privacy/your_data_screen_test.dart:270-280`; `test/presentation/providers/profile_notifier_test.dart:420-423` | ✅ |

### P2: Foto, naipe, espaço

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-39 | Valid image copied to the app folder and shown | `test/infrastructure/files/file_picker_profile_photo_files_test.dart:90-96`; `test/presentation/screens/profile/profile_form_test.dart:176-180` | ✅ |
| PRF-40 | Not JPG/PNG/HEIC or > 10 MB → photo kept + exact toast | `test/domain/profile/profile_rules_test.dart:37`, `:49-53`; `test/infrastructure/files/file_picker_profile_photo_files_test.dart:103-111`; `test/presentation/screens/profile/profile_form_test.dart:191-196` | ✅ |
| PRF-41 | Cancel keeps the photo, no toast | `test/presentation/screens/profile/profile_form_test.dart:206-208`; `test/infrastructure/files/file_picker_profile_photo_files_test.dart:63` | ✅ |
| PRF-42 | "Remover foto" deletes the file and shows the initial | `test/presentation/screens/profile/profile_form_test.dart:232-235`; `test/presentation/screens/profile/profile_edit_screen_test.dart:156-157` | ✅ |
| PRF-43 | Photo swap deletes the old file | `test/presentation/screens/profile/profile_edit_screen_test.dart:144-145`; `test/presentation/providers/profile_notifier_test.dart:258` | ✅ |
| PRF-44 | Single selection; tapping again clears it | `test/presentation/screens/profile/profile_form_test.dart:264-283`; `test/presentation/widgets/choice_tile_test.dart:121` | ✅ |
| PRF-45 | Card shows color + naipe name | `test/presentation/screens/profile/profile_screen_test.dart:162-168` | ✅ |
| PRF-46 | Total MB with 1 decimal (Mono), StorageBar, 4-category legend in MB | `test/presentation/screens/privacy/your_data_screen_test.dart:135-146` ("12,7 MB", Mono, 4 segments); `test/presentation/widgets/storage_bar_test.dart:49-61`; `test/infrastructure/files/file_storage_usage_reader_test.dart:61-65` | ✅ |
| PRF-47 | "Calculando…", erase available | `test/presentation/screens/privacy/your_data_screen_test.dart:122-124` | ✅ |
| PRF-48 | "Não deu para calcular o espaço.", erase available | `test/presentation/screens/privacy/your_data_screen_test.dart:157-159`; `test/infrastructure/files/file_storage_usage_reader_test.dart:89` | ✅ |
| PRF-49 | Measured off the UI thread | `test/infrastructure/files/file_storage_usage_reader_test.dart:138-140` – with the production default runner, no `File`/`Directory` lookup under `docs` reaches the calling isolate's `IOOverrides` and the figures are right; `:107-114` – the walk goes through the runner once per read | ✅ |

### Edge cases

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PRF-50 | Missing photo file → initial, no error | `test/presentation/screens/profile/profile_screen_test.dart:176-185`; `test/presentation/widgets/profile_avatar_test.dart:80` | ✅ |
| PRF-51 | Light + dark, 130 % at 360 dp, ≥ 44 dp, switch/segments/grid semantics with state | `test/presentation/screens/onboarding/onboarding_screen_test.dart:312-339`; `test/presentation/screens/privacy/your_data_screen_test.dart:312-338`; `test/presentation/screens/profile/profile_screen_test.dart:359-370` (segments `isSelected`, switch `isToggled`), `:378-406`; `test/presentation/screens/profile/profile_edit_screen_test.dart:183-199`; `test/presentation/widgets/choice_tile_test.dart:133-143` (radio + checked); `test/presentation/widgets/cantae_switch_test.dart:81-100` | ✅ |

Space-only name (PRF-05), a pasted name over 40 characters (PRF-06) and a missing photo (PRF-50) are each covered above.

**Status**: ✅ 51/51 ACs covered. No spec-precision gaps.

---

## Discrimination Sensor

Sensor depth: P0, expanded (16 manual mutations), because the feature erases data and protects privacy. One mutant at a time in the scratch, with the listed tests.

| # | File | Mutation | Tests run | Killed? |
| --- | --- | --- | --- | --- |
| M1 | `lib/presentation/routing/app_router.dart:159` | `redirectFor` lets a profile with no name through (`return null`) | profile_redirect, profile_flow E2E | ✅ Killed |
| M2 | `lib/presentation/providers/profile_notifier.dart:153` | erase skips `_closeRoom()` | profile_notifier, erase_flow E2E | ✅ Killed |
| M3 | `lib/presentation/screens/room/room_display_name.dart:11` | hidden → real name | room_create, room_join, hidden_name E2E | ✅ Killed |
| M4a | `lib/main.dart:23` | `main()` does not seed `initialProfileProvider` | main_test, profile_flow E2E | ❌ **Survived** |
| M4b | `lib/presentation/providers/profile_notifier.dart:36` | notifier ignores the initial profile (`initial: null`) | main_test, profile_flow E2E | ✅ Killed |
| M5 | `lib/infrastructure/files/local_data_eraser_impl.dart:49` | eraser skips `rehearsal_logs` | eraser_impl, erase_flow E2E | ✅ Killed |
| M6 | `lib/infrastructure/files/local_data_eraser_impl.dart:68` | eraser skips `<docs>/profile` | eraser_impl, erase_flow E2E | ✅ Killed |
| M7 | `lib/infrastructure/files/local_data_eraser_impl.dart:57` | no `VACUUM` | eraser_impl, erase_flow E2E | ✅ Killed (only by the VACUUM regression test) |
| M8 | `lib/presentation/screens/privacy/your_data_screen.dart:54` | "APAGAR" matched case-insensitively | your_data_screen, erase_flow E2E | ✅ Killed |
| M9 | `lib/domain/profile/profile_rules.dart:19` | accepts 10 MB + 1 byte | profile_rules, photo_files | ✅ Killed |
| M10 | `lib/domain/profile/profile_rules.dart:9` | accepts `.gif` | profile_rules, photo_files | ✅ Killed |
| M11 | `lib/presentation/providers/profile_notifier.dart` (`setTheme`) | no rollback on a failed save | profile_notifier, profile_screen | ✅ Killed |
| M12 | `lib/presentation/providers/profile_notifier.dart` (`saveEdit`) | old photo not deleted | profile_notifier, profile_edit_screen | ✅ Killed |
| M13 | `lib/presentation/screens/onboarding/onboarding_screen.dart:155` | "Continuar" enabled for a spaces-only name | onboarding_screen, profile_flow E2E | ✅ Killed |
| M14 | `lib/infrastructure/files/file_storage_usage_reader.dart:48` | usage reader drops the temp folder | usage_reader, erase_flow E2E | ✅ Killed |
| M15 | `lib/domain/entities/local_profile.dart:26` | `showNameInRooms` defaults to false | profile_rules, repo, onboarding, room_create, room_join | ✅ Killed (only by `profile_rules_test`) |

Iteration 1 table above, at `62a1155`. Iteration 2, at `c780bbf`, one mutant at a time:

| # | File | Mutation | Tests run | Killed? |
| --- | --- | --- | --- | --- |
| N1 (M4a again) | `lib/main.dart` (`bootstrapContainer`) | no `initialProfileProvider` override | main_test | ✅ Killed (`test/main_test.dart:95-121`) |
| N2 | `lib/main.dart` (`bootstrapContainer`) | the profile is never loaded before `runApp` | main_test | ✅ Killed |
| N3 | `lib/infrastructure/files/file_storage_usage_reader.dart:33` | the walk bypasses the runner (`_measure` called directly) | usage_reader | ✅ Killed |
| N4 | `lib/infrastructure/files/file_storage_usage_reader.dart:20` | default runner `(w) async => w()` (on the calling isolate) instead of `Isolate.run` | usage_reader, erase_flow E2E | ❌ **Survived** |
| N5 | `lib/presentation/providers/profile_notifier.dart` (`_erase`) | after one failure, a later success returns without reload, so nothing navigates | erase_flow E2E, profile_notifier, your_data_screen | ✅ Killed (only by the T30 E2E) |
| N6 | `lib/presentation/providers/profile_notifier.dart:30` | `closeRoom` skipped when the active room's role is host | erase_flow E2E | ✅ Killed (only the T31 host test fails) |

No killed mutant came from a compile error. Isolation: the real tree's `git status --porcelain` was empty before and after each iteration; the worktree was removed with `--force` and pruned.

**Result**: iteration 2 5/6 killed (N4 survived); iteration 3: N4 killed – cumulative 21/22 injections killed, every distinct fault now killed. PASS ✅

---

## Code Quality

| Principle | Status |
| --- | --- |
| Minimum code / surgical / no scope creep | ✅ Matches design (AD-021); `ConfirmSheet.caseSensitive` is the only shared-widget extension, and COMPONENTS.md documents it |
| Matches patterns | ✅ Ports in domain, implementations in infrastructure; `check_layers` OK |
| Spec-anchored outcome check | ✅ PRF-03 and PRF-28 now assert texts written in the spec |
| Per-layer coverage (domain 1:1; E2E happy + edge + error) | ✅ The production default runner is asserted (T33) |
| Fix commits stay minimal | ✅ `bootstrapContainer` and the `run` parameter are the only production changes; `main()` keeps its behavior |
| Every test maps to a spec requirement | ✅ Test headers list failure modes keyed to PRF ids |
| Documented guidelines | CLAUDE.md (testing rules, failure-first headers present), AGENTS.md §7 |

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py`, run once per iteration in the scratch.
- **Iteration 3 (HEAD `11b819d`)**: analyze "No issues found!"; format 420 files, 0 changed; `flutter test`: **2221 passed, 0 failed, 0 skipped**; `check_layers`: OK. All exits were 0.
- **Iteration 2 (HEAD `c780bbf`)**: analyze "No issues found!"; format 420 files, 0 changed; `flutter test`: **2220 passed, 0 failed, 0 skipped**; `check_layers`: OK. All exits were 0.
- **Iteration 1 (HEAD `62a1155`)**: 2216 passed, same clean analyze, format and layers.
- **Test count before feature**: not re-measured. `reviews.md` records 2067 after Phase 2 and 2216 at Phase 6. The count did not fall: no test file was deleted in the range.
- **Failures**: none.

---

## Ranked gaps → fix tasks

None open. Closed across the loop:

- **Iteration 1:** the `main()` seed (T28), PRF-49 evidence (T29), the PRF-36 retry (T30), the PRF-37 Mestre case (T31), and the PRF-03/28 texts (T32).
- **Iteration 2:** the production default runner (N4, T33).

Non-blocking notes from iteration 1 still stand:
- PRF-26: the fake photo port never reads the file. The wire check guards the name, the PNG header and the photo bytes, and the protocol has no photo field.
- M7 (VACUUM) and M15 (the `showNameInRooms` default) are each killed by a single test.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| --- | --- | --- |
| PRF-01..PRF-51 | Implemented | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready (iteration 3 of 3)

- **Spec-anchored check**: 51/51 ACs matched the spec outcome. No spec-precision gaps.
- **Sensor**: iteration 1 15/16, iteration 2 5/6, iteration 3 1/1. All 21 distinct faults are killed at `11b819d`.
- **Gate**: 2221 passed.

**What works**:
- Onboarding, Perfil, and the theme on the first frame through the real startup function.
- The hidden name on the wire, end to end.
- The erase:
  - two confirmations and case-sensitive "APAGAR";
  - all rows, folders and temp files gone, with VACUUM;
  - a new device id and no back navigation;
  - retry after a partial failure;
  - the room closed first, for both member and Mestre.
- Photo bounds.
- Space measured off the UI isolate by default.

**Next steps**: none for validation. The feature is done.
