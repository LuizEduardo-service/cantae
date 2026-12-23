# Telas da sala (redesenho) Specification

Issue #14 (part 2 of 2). Stage 5 of epic #16. The other part is `telas-abas`, built in parallel.

## Problem Statement

On the Sala do Mestre and the Tela do Cantor everything sits in one scrolling list.
- **Mestre:** the master's own naipe and mix and "Silenciar" sit at the end of the list. "Encerrar" sits beside "Iniciar para todos" in the footer, where a slip ends the room.
- **Cantor:** "Seu naipe" scrolls away with the lyrics, and the current lyric line is not the largest text.

The preview (https://claude.ai/artifact/HRMDQdZP8HQV8ainyRZfFq) and UI_SPEC §6.9/§6.10 fix the rehearsal controls in a bottom panel and let only the people list or the lyrics scroll. Five files still carry 73 UI texts outside the ARB.

## Goals

- [ ] Rehearsal controls at one tap, without scrolling, on 320×640 to 600×960, with 8 people in the room.
- [ ] Every UI text of the two room screens and their notifiers comes from `lib/l10n/app_pt.arb`.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Biblioteca, Perfil, Criar/Entrar sala, song choice sheet | Feature `telas-abas`, in parallel. |
| Tela do Visitante redesign | Not in #14; it must keep working if it uses shared room widgets. |
| New room behavior | Layout and text source only; every state of §6.9/§6.10 keeps its logic. |
| `CantaeScaffold`, `CantaeNavBar` changes | Shared with `telas-abas`; if one is needed, stop and report. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| DEC-1: the Mestre's own naipe, mix and "Silenciar" | "Silenciar" / "Voltar o áudio" in the fixed panel; "Seu naipe", the mix and the metronome row in the scrolling area, after the people list or the lyrics | Mute at one tap (AGENTS §3); the panel stays small at 640 height | y (user, 2026-12-23) |
| DEC-2: split of #14 | Two features, in parallel | Size; independent files | y (user, 2026-12-23) |
| "Encerrar" | Top line, left (UI_SPEC §6.9, already decided in #14) | Destructive action far from the frequent one | y |
| Mestre top line | Left "Encerrar"; right "Sala 4827" (code in Geist Mono). With requests, "N pedidos para entrar" is a full-width button on its own line just below, opening the requests sheet | Preview (approved); room for both at 320 dp and 200 % | n (agent default) |
| Cantor's fixed panel | "Seu naipe" (`NaipeSelector`, ≥ 56 dp), the mix, the metronome row when on, "Silenciar"; and "Reconectar agora" / the rejoin-failed pair as today | §6.10, preview | n (agent default) |
| Compact height | Below 700 dp of height, the Cantor's lyrics show one previous line and the panel uses smaller gaps | §6.10 "Telas baixas" | n (agent default) |
| ARB key names | Prefixed `masterRoom…`, `singerRoom…`, `roomLoop…` | Keeps the parallel feature's keys apart at merge | n (agent default) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Sala do Mestre ⭐ MVP

**User Story**: As the Mestre, I want to start, pause and mute without scrolling, and never end the room by mistake.

**Acceptance Criteria**:

1. SAL-01: The Mestre's top line SHALL show "Encerrar" on the left and "Sala 4827" on the right; while there are requests, a full-width "N pedidos para entrar" button SHALL show just below it and open the requests sheet; the footer SHALL NOT show "Encerrar".
2. SAL-02: The fixed footer SHALL show, top to bottom: the 25-min warning and "Manter aberta" when due; "Trecho recusado" when due; with a song, `MasterRoomControls`; "Silenciar" / "Voltar o áudio"; and the primary "Iniciar para todos" / "Pausar para todos" / "Continuar para todos", with its disabled reason above it.
3. SAL-03: Only the area between the top line and the footer SHALL scroll. It holds the song header, the summary, the loop progress, "Trocar música", the banners, "Pessoas / Letra", the list or the lyrics, and then "Seu naipe", the mix and the metronome row.
4. SAL-04: WHILE 8 people are in the room, the primary action and "Silenciar" SHALL be fully visible without scrolling at 320×640, 360×640, 390×844 and 600×960 at 100 % and 130 %.
5. SAL-05: WHEN "Encerrar" or system back is used THEN the existing ConfirmSheet "Encerrar a sala?" SHALL show, as today.

### P1: Tela do Cantor ⭐ MVP

**User Story**: As a singer, I want my naipe, my mix and mute always under my thumb, and the current line large.

**Acceptance Criteria**:

1. SAL-06: The Cantor's fixed footer SHALL show "Seu naipe" (`NaipeSelector`, each option ≥ 56 dp tall), the mix, the metronome row when the room metronome is on, and "Silenciar" / "Voltar o áudio"; with no network, "Reconectar agora"; after the return failed, "Sair" and "Pedir para entrar de novo" as today.
2. SAL-07: Only the lyrics area SHALL scroll; the top line, the song header and the progress SHALL stay above it.
3. SAL-08: The current lyric line SHALL use the largest lyric style, and "Próxima é sua" SHALL show above the line it announces.
4. SAL-09: WHILE the screen height is below 700 dp, the lyrics SHALL show one previous line, and the current line SHALL stay fully visible as the song advances.
5. SAL-10: The naipe, the mix and "Silenciar" SHALL be fully visible without scrolling at 320×640, 360×640, 390×844 and 600×960 at 100 % and 130 %.

### P1: Verification and texts ⭐ MVP

**Acceptance Criteria**:

1. SAL-11: Both screens SHALL pass `expectLayoutMatrix` at the four sizes, at 100 %, 130 % and 200 %, in light and dark, with no overflow and the four `meetsGuideline` checks. At 200 %, a footer taller than the screen allows SHALL scroll inside itself rather than overflow.
2. SAL-12: `master_room_screen.dart`, `singer_room_screen.dart`, `master_room_notifier.dart`, `singer_room_notifier.dart` and `master_loop_control.dart` SHALL have no UI literal, and SHALL be removed from the guard's `redesign` list.
3. SAL-13: Every text SHALL stay the same word for word after moving to the ARB; notifiers read it with `ref.read(l10nProvider)`.

## Edge Cases

- SAL-14: Every state listed in §6.9 "Estados implementados" and §6.10 "Estados implementados" SHALL still render with its current texts and actions (existing tests stay green).
- SAL-15: The Tela do Visitante SHALL keep working with any shared room widget moved or changed by this feature.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| SAL-01 | P1: Mestre | T8 | Pending |
| SAL-02 | P1: Mestre | T8 | Pending |
| SAL-03 | P1: Mestre | T8 | Pending |
| SAL-04 | P1: Mestre | T8 | Pending |
| SAL-05 | P1: Mestre | T8 | Pending |
| SAL-06 | P1: Cantor | T6, T9 | Pending |
| SAL-07 | P1: Cantor | T9 | Pending |
| SAL-08 | P1: Cantor | T9 | Pending |
| SAL-09 | P1: Cantor | T7, T9 | Pending |
| SAL-10 | P1: Cantor | T9 | Pending |
| SAL-11 | P1: Verificação | T8, T9 | Pending |
| SAL-12 | P1: Verificação | T1-T5 | Pending |
| SAL-13 | P1: Verificação | T1-T5 | Pending |
| SAL-14 | Edge | T8, T9 | Pending |
| SAL-15 | Edge | T8 | Pending |

**Coverage:** 15 total, 15 mapped to tasks.

Implicit dimensions: state-transition integrity → SAL-05, SAL-14; concurrency (position ticks) → SAL-09 must keep rebuilds scoped to the lyrics, as today; persistence, external calls, auth N/A because the feature changes layout and text source only.

---

## Success Criteria

- [ ] `ui-reviewer` with no severity 3 or 4 finding on both screens.
- [ ] Full suite, analyze, format and layer check green.
