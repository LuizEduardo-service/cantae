# Telas das abas (redesenho) Specification

Issue #14 (part 1 of 2) and the rest of #8. Stage 5 of epic #16. The other part is `telas-sala` (Cantor and Mestre), built in parallel.

## Problem Statement

The approved preview (https://claude.ai/artifact/HRMDQdZP8HQV8ainyRZfFq) and UI_SPEC §6.2, §6.7, §6.8 and §6.13 describe the Biblioteca, Perfil, Criar sala and Entrar em sala as they should look at any phone size and font scale. The code still differs. On the Biblioteca:
- the search, the filters and the sort stay fixed above the list, so at 320 dp and 200 % they take the whole height;
- the count says "1 músicas";
- there is no "Nova música" once the library has songs.

Seven of these files still carry 168 UI texts outside the ARB; the l10n guard allowed them until this redesign.

## Goals

- [ ] Biblioteca, Perfil, Editar perfil, Criar sala and Entrar em sala follow the preview and UI_SPEC, with no overflow from 320 to 600 dp and from 100 % to 200 % font, in both themes.
- [ ] Every UI text of these screens comes from `lib/l10n/app_pt.arb`.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Cantor and Mestre screens, room notifiers | Feature `telas-sala`, in parallel. |
| Ensaiar tab | Done in `bottom-nav`. |
| Backup local and "Importar e exportar" rows in the Perfil | UI_SPEC §6.13: they arrive with screens 6.14/6.15 (Backup is not built). |
| New shared components | Only the ones in COMPONENTS.md; a missing one is reported, not invented. |
| `CantaeScaffold`, `CantaeNavBar` changes | Shared with `telas-sala`; if one is needed, stop and report. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| DEC-1: "Nova música" with songs in the library | NavPill "Nova música" on the top line, beside "Importar"; on a narrow screen or large font the two wrap | Always visible, no scroll | y (user, 2026-12-23) |
| DEC-2: split of #14 | Two features, in parallel: `telas-abas` and `telas-sala` | Size; independent files | y (user, 2026-12-23) |
| "Nova música" on the empty Biblioteca | Not shown on top: the empty state's "Cadastrar primeira música" is the action there | One way to the same action per screen | n (agent default) |
| What scrolls on the Biblioteca | Search, filters, count, sort and the list scroll together as one area | At 320 dp / 200 % a fixed header leaves no room for the list (#8 comment) | n (agent default) |
| Sort control | Keeps the two options (Nome (A–Z), Último ensaio), on its own line below the count when they don't fit side by side | Same behavior, layout only | n (agent default) |
| ARB key names | Prefixed by screen (`library…`, `profile…`, `roomCreate…`, `roomJoin…`, `songChoice…`) | Keeps the parallel feature's keys apart at merge | n (agent default) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Biblioteca ⭐ MVP

**User Story**: As a singer, I want to find and add songs on any phone and at any font size.

**Acceptance Criteria**:

1. ABA-01: WHILE the library has at least one song, the top line SHALL show the NavPills "Nova música" and "Importar"; "Nova música" SHALL open Nova música (§6.4) and "Importar" the package import.
2. ABA-02: WHILE the library is empty, the top line SHALL show only "Importar" and the empty state SHALL keep "Cadastrar primeira música" and "Abrir pacote .cantae" (§6.2b).
3. ABA-03: The count SHALL use the localized plural: "1 música", "3 músicas" and "0 músicas" (filtered to nothing), with the number in Geist Mono.
4. ABA-04: The search field, the filters, the count, the sort and the song list SHALL scroll together as one area under the title.
5. ABA-05: WHILE the screen is 320 dp wide at 200 % font, the filters and the sort SHALL wrap instead of cutting, and the first song row SHALL be reachable by scrolling, with no overflow.
6. ABA-06: The loading, empty, filtered-empty and error states (§6.2, §6.2b) SHALL keep their current behavior and texts.

### P1: Perfil and Editar perfil ⭐ MVP

**Acceptance Criteria**:

1. ABA-07: The Perfil SHALL keep the layout of §6.13 (card with avatar, name, naipe and "Editar"; Aparência with help text; "Nas salas, mostrar"; "Seus dados"), with no overflow across the matrix (ABA-10).
2. ABA-08: Editar perfil (§6.13b) SHALL keep "Salvar perfil" in the fixed footer, visible without scrolling across the matrix.

### P1: Criar sala and Entrar em sala ⭐ MVP

**Acceptance Criteria**:

1. ABA-09: Criar sala (§6.7), Entrar em sala (§6.8) and the song choice sheet SHALL keep their behavior across the matrix: on Criar sala, "Começar a conduzir" SHALL stay in the fixed footer, visible without scrolling; on Entrar em sala, "Entrar como" SHALL stay in the fixed footer and the code field and "Entrar" (in the code card, §6.8) SHALL be reachable above the footer, and WHILE the keyboard is open they SHALL be fully visible above it with no overflow; on the song choice sheet, "Sem música" SHALL be reachable.

### P1: Verification and texts ⭐ MVP

**Acceptance Criteria**:

1. ABA-10: Each screen of this feature SHALL pass `expectLayoutMatrix` at 320×640, 360×640, 390×844 and 600×960, at 100 %, 130 % and 200 %, in light and dark, with no overflow and the four `meetsGuideline` checks.
2. ABA-11: The files `library_screen.dart`, `profile_screen.dart`, `profile_edit_screen.dart`, `profile_form.dart`, `room_create_screen.dart`, `song_choice_sheet.dart` and `room_join_screen.dart` SHALL have no UI literal, and SHALL be removed from the guard's `redesign` list in `ui_literal_guard_test.dart`.
3. ABA-12: Every text shown SHALL stay the same word for word after moving to the ARB, except ABA-03's plural and the new "Nova música" label.

## Edge Cases

- ABA-13: IF the search filters the list to nothing THEN "Nada encontrado para "…"" and "Limpar busca" SHALL show inside the scrolling area, and "Limpar busca" SHALL clear the field and the filter (regression #11).
- ABA-14: WHEN a song's title is long at 200 % THEN it SHALL wrap to at most 2 lines and its naipe badges SHALL move below the title.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| ABA-01 | P1: Biblioteca | T2, T11 | Done |
| ABA-02 | P1: Biblioteca | T2 | Done |
| ABA-03 | P1: Biblioteca | T1 | Done |
| ABA-04 | P1: Biblioteca | T3, T11 | Done |
| ABA-05 | P1: Biblioteca | T3 | Done |
| ABA-06 | P1: Biblioteca | T1, T3 | Done |
| ABA-07 | P1: Perfil | T6 | Done |
| ABA-08 | P1: Perfil | T7 | Done |
| ABA-09 | P1: Salas | T8, T9, T10 | Done |
| ABA-10 | P1: Verificação | T3, T6..T10 | Done |
| ABA-11 | P1: Verificação | T1, T5..T10 | Done |
| ABA-12 | P1: Verificação | T1, T5..T10 | Done |
| ABA-13 | Edge | T3 | Done |
| ABA-14 | Edge | T4 | Done |

**Coverage:** 14 total, 14 mapped to tasks.

Implicit dimensions: state-transition integrity → ABA-06, ABA-13; persistence, external calls, auth, concurrency N/A because the feature changes layout and text source only.

---

## Success Criteria

- [ ] `ui-reviewer` with no severity 3 or 4 finding on the five screens.
- [ ] Full suite, analyze, format and layer check green.
