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
| Cantor at 640 dp before choosing a naipe | The footer shows the naipe options first; "Silenciar" may need the footer to scroll. Once a naipe is chosen, everything is at one tap | Choosing the naipe is the next step; the lyrics keep their minimum | y (user, 2026-12-23) |
| Cantor at 640 dp and 200 % | The controls win: naipe choice and "Silenciar" fixed and whole; progress shows only the bar (times read by the screen reader); the lyrics take the rest, scroll inside and keep the top of the current line in view | Rehearsal actions at one tap (AGENTS §3) | y (user, 2026-12-23) |
| ARB key names | Prefixed `masterRoom…`, `singerRoom…`, `roomLoop…` | Keeps the parallel feature's keys apart at merge | n (agent default) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Sala do Mestre ⭐ MVP

**User Story**: As the Mestre, I want to start, pause and mute without scrolling, and never end the room by mistake.

**Acceptance Criteria**:

1. SAL-01: The Mestre's top line SHALL show "Encerrar" on the left and "Sala 4827" on the right; while there are requests, a full-width "N pedidos para entrar" button SHALL show just below it and open the requests sheet; the footer SHALL NOT show "Encerrar".
2. SAL-02: The 25-min warning and "Manter aberta" SHALL sit fixed below the top line (with the requests button), whole at every size and scale, out of the footer scroll. The fixed footer SHALL show, top to bottom: "Trecho recusado" when due; with a song, `MasterRoomControls`; "Silenciar" / "Voltar o áudio"; and the primary "Iniciar para todos" / "Pausar para todos" / "Continuar para todos", with its disabled reason above it.
3. SAL-03: Only the area between the top line and the footer SHALL scroll. It holds the song header, the summary, the loop progress, "Trocar música", the banners, "Pessoas / Letra", the list or the lyrics, and then "Seu naipe", the mix and the metronome row.
4. SAL-04: WHILE 8 people are in the room, the loop and metronome row (`MasterRoomControls`, with its disabled reasons), the primary action and "Silenciar" SHALL be fully visible without scrolling at 320×640, 360×640, 390×844 and 600×960 at 100 % and 130 % (measured with the real Geist font), and the primary action and "Silenciar" SHALL be at least 56 dp tall. WHILE the screen height is below 700 dp, "Silenciar" SHALL sit beside the primary action.
5. SAL-05: WHEN "Encerrar" or system back is used THEN the existing ConfirmSheet "Encerrar a sala?" SHALL show, as today.

### P1: Tela do Cantor ⭐ MVP

**User Story**: As a singer, I want my naipe, my mix and mute always under my thumb, and the current line large.

**Acceptance Criteria**:

1. SAL-06: The Cantor's fixed footer SHALL show "Seu naipe" (`NaipeSelector`, each option ≥ 56 dp tall), the mix, the metronome row when the room metronome is on, and "Silenciar" / "Voltar o áudio"; with no network, "Reconectar agora"; after the return failed, "Sair" and "Pedir para entrar de novo" as today.
2. SAL-07: Only the lyrics area SHALL scroll; the top line, the song header and the progress SHALL stay above it.
3. SAL-08: The current lyric line SHALL use the largest lyric style, and "Próxima é sua" SHALL show above the line it announces.
4. SAL-09: The current line SHALL fit whole in the lyrics area at every size and scale of the matrix as the song advances (real lyrics, 100 %, 130 % and 200 %): the lyrics area keeps the measured card height of the song's tallest line at the lyrics width, and the footer gives way first, scrolling inside itself past that, except for the naipe choice and "Silenciar" when the space is short (SAL-10: the controls win). Past 130 % the song name and the master line SHALL scroll with the lyrics, only the progress fixed. WHILE the screen height is below 700 dp or the text is past 130 % (compact mode), the lyrics SHALL show one previous line in a tighter card, the song name SHALL use `listTitle`, the progress times SHALL sit on the bar's line (up to 130 %), and the footer SHALL hide the "Seu naipe" label, put the mix first and the naipe just above "Silenciar" and the primary, and put "Silenciar" on the metronome row's line (up to 130 %) or beside "Reconectar agora". After a choice, the naipe options SHALL stay on one line (one tap to change, FUNDAMENTOS M1) unless they do not fit one line, or, measured, open they make the fixed footer rows themselves scroll; only then the choice + "Trocar" shows. Where the open options leave the lyrics area shorter than the current-line card, the one-tap change wins and the card's top stays in view. A footer that scrolls SHALL show a scrollbar; "Trocar" SHALL bring the options into view; with no naipe chosen the options SHALL show first, offline too.
5. SAL-10: With a chosen naipe, with the metronome on and with no network, the naipe, the mix and "Silenciar" (and the metronome row, "Reconectar agora") SHALL be fully visible without scrolling, at one tap, at 320×640, 360×640, 390×844 and 600×960 at 100 % and 130 % (measured with the real Geist font); with no naipe chosen yet, the naipe options SHALL be fully visible, and on screens of 700 dp or taller the mix and "Silenciar" too. At 200 % on screens of 700 dp or taller, the naipe choice and "Silenciar" (and "Reconectar agora") SHALL be whole; the mix may need the footer to scroll. WHEN the space is short (640 dp at 200 %, or any case where they do not fit), the controls SHALL win: the naipe choice (chosen + "Trocar", or the options) and "Silenciar" (and "Reconectar agora") SHALL be whole and at one tap, their height given first; then the mix SHALL get one whole `MixSlider` before the lyrics minimum (in the fixed rows if even that does not fit), so every control is reachable: whole in view, or inside a scroll area at least 48 dp tall, at every size of the matrix at 100 %, 130 % and 200 %; the progress SHALL keep only the bar, its semantics still reading the position and the duration; the lyrics area SHALL take what is left, scroll inside itself and keep the top of the current line in view.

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
| SAL-01 | P1: Mestre | T8 | Done |
| SAL-02 | P1: Mestre | T8, T17 | Done |
| SAL-03 | P1: Mestre | T8 | Done |
| SAL-04 | P1: Mestre | T8, T11, T13, T19 | Done |
| SAL-05 | P1: Mestre | T8 | Done |
| SAL-06 | P1: Cantor | T6, T9, T10, T12 | Done |
| SAL-07 | P1: Cantor | T9 | Done |
| SAL-08 | P1: Cantor | T9 | Done |
| SAL-09 | P1: Cantor | T7, T9, T14, T19, T21, T24, T26 | Done |
| SAL-10 | P1: Cantor | T9, T11, T12, T14, T15, T18, T19, T21, T22, T23, T24 | Done |
| SAL-11 | P1: Verificação | T8, T9, T13, T14 | Done |
| SAL-12 | P1: Verificação | T1-T5 | Done |
| SAL-13 | P1: Verificação | T1-T5 | Done |
| SAL-14 | Edge | T8, T9 | Done |
| SAL-15 | Edge | T8 | Done |

**Coverage:** 15 total, 15 mapped to tasks.

Implicit dimensions: state-transition integrity → SAL-05, SAL-14; concurrency (position ticks) → SAL-09 must keep rebuilds scoped to the lyrics, as today; persistence, external calls, auth N/A because the feature changes layout and text source only.

---

## Success Criteria

- [ ] `ui-reviewer` with no severity 3 or 4 finding on both screens.
- [ ] Full suite, analyze, format and layer check green.
