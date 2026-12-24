# Room Low Screens Design

**Spec**: `.specs/features/room-low-screens/spec.md`
**Status**: Draft

---

## Architecture Overview

No new layer, no new dependency. Four independent fixes inside existing code:

```mermaid
graph TD
    A[LyricView _ActiveLine] -->|ensureVisible on the line text, after the card| L[Cantor: words in view]
    B[SingerRoomScreen _measureFooter] -->|regular footer scrolls -> measured compact| C[RoomLayout footerFixed: naipe + Silenciar + Reconectar]
    D[MasterRoomScreen] -->|primary + Silenciar -> RoomLayout footerFixed| E[never cut]
    D -->|_TopBlock: warning first, requests last| F[warning in view]
    D -->|refused banner appears -> ensureVisible| G[refused in view]
    H[TcpSessionTransport.send] -->|peer reset while sending = peer closed| I[no unhandled 10054]
    J[NavPill] -->|Center widthFactor 1| K[hugs its label]
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `RoomLayout` `footerFixed` slot | `master_room_screen.dart:806` | Already gives fixed rows their height first; the Mestre starts using it for the primary + "Silenciar" |
| Cantor measured flags (`_collapseNaipe`, `_barOnly`, `_mixFixed`) | `singer_room_screen.dart:55-118` | Same pattern (post-frame measure, reset on `_footerShape` change) for the new `_footerOverflow` flag |
| Cantor compact footer split (`RoomPanelPart.fixed/scrolling`) | `singer_room_screen.dart:205-269` | Reused as is; only the condition that turns it on widens |
| `_handlePeerClosed` | `tcp_session_transport.dart:64` | A send that fails because the peer reset ends the connection the same way a read error does |
| `expectLayoutMatrix`, Geist test fonts | `test/helpers/` | Matrix and worst-case checks |
| `Scrollable.ensureVisible` pair in `_ActiveLine` | `lyric_view.dart:195-202` | Extended with the same pair on the line text |

### Integration Points

| System | Integration Method |
| ------ | ------------------ |
| UI_SPEC §6.9 / §6.10 | Text updates for the Mestre priority and the Cantor exception (RLS-04) |
| COMPONENTS.md `NavPill` | Width rule |

---

## Components

### Cantor: current line words in view (RLS-01..03)

- **Location**: `lib/presentation/widgets/lyric_view.dart` (`_ActiveLine`)
- **Change**: a `GlobalKey` on the line `Text`; after the two card `ensureVisible` calls, the same two calls on the text. When the card fits, the text calls do nothing; when it does not, the words win over the naipe badge.
- **Test**: `expectLineInLyrics` checks `find.text(line)`'s top inside the lyrics viewport; new case "sem rede + metrônomo + naipe" at 320×640, 200%.

### Cantor: controls win at ≤130% too (RLS-05..07)

- **Location**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
- **Change**: new measured flag `_footerOverflow`: after a frame, if the screen is not compact, the member is ready and the regular footer scrolls (`_footer.position.maxScrollExtent > 0`), set it; reset with the other flags when `_footerShape` changes. Compact becomes `_isCompact(context) || _footerOverflow` everywhere the screen decides compact (footer split, `RoomListeningPanel.compact`, `silenceBesidePrimary`, lyrics minimum, header). This is the existing rule "os controles ganham … ou qualquer caso em que não caiba" (UI_SPEC §6.10) applied below 130%.
- **Why not a new layout**: the compact split already keeps the naipe (or choice + "Trocar"), "Silenciar" and "Reconectar agora" fixed; items 4 and 5 happen only because compact was decided by height and scale alone.
- **Interface**: `_isCompact` stays a free function for the static part; the screen passes the combined value down (`compact` parameters already exist on `_Header`/`_Footer` paths that need it).

### Cantor: no-naipe exception (RLS-04)

- **Location**: `docs/design/UI_SPEC.md` §6.10 + a screen test.
- **Change**: document that, before a naipe is chosen, in compact mode the options win and the lyrics area may have no line. Test: 360×640 at 200%, no naipe: every option whole on screen.

### Mestre: primary + "Silenciar" fixed (RLS-08)

- **Location**: `lib/presentation/screens/room_master/master_room_screen.dart` (`_Footer`, build)
- **Change**: split `_Footer` into the scrolling part (refused banner, `MasterRoomControls`, disabled reason) and the fixed part (disabled reason of the primary, "Silenciar", primary). Pass the fixed part as `RoomLayout.footerFixed`; `minFooter` = 0 (the scrolling part keeps today's `rest - minMiddle`). Fixed rows get their height first, so they are never cut.

### Mestre: top block order (RLS-09..11)

- **Change**: `_TopBlock` renders the 25-min warning and "Manter aberta" first, then the requests button. The block already takes at most half the screen and scrolls inside itself, starting at its top, so the warning (priority 2) is in view and the requests button (priority 4) is whole inside the block's scroll when space is short.

### Mestre: refused banner in view (RLS-12)

- **Change**: when "Trecho recusado" appears, a post-frame `Scrollable.ensureVisible` on the banner (keepVisibleAtStart) inside the scrolling footer. The banner already is a live region.
- **Mapping to RLS-09/10**: priority 1 sits in `footerFixed`; priority 2 at the start of the top block; priority 3 is brought into view when it appears; priority 4 is the last thing in the top block and scrolls first. Nothing is clipped: every item is whole in view or inside a scroll area.

### TCP send after the peer reset (RLS-14..16)

- **Location**: `lib/infrastructure/network/tcp_session_transport.dart` (`send`)
- **Hypothesis (to confirm red-first, systematic debugging)**: when the singer leaves, the master's pending `flush()` fails with `SocketException` (10054, connection reset). `send` rethrows it; the call site (`room_session_controller.dart:1007`, sometimes `unawaited`) leaves it unhandled and the test zone fails. It only shows under load because the write must still be in flight when the reset arrives.
- **Change, if confirmed**: in `send`, a `SocketException` on a socket that is still `_sockets[id]` → `_handlePeerClosed(id)` and return normally (the peer is gone; same as a read error at `:58`). Other errors keep propagating.
- **Regression test**: `test/infrastructure/network/tcp_session_transport_test.dart`: two real sockets, the peer `destroy()`s while a large send is in flight; `send` completes without throwing and `closedConnections` emits the id once.
- **Evidence (RLS-16)**: 10 consecutive full-suite runs, log kept in `.specs/features/room-low-screens/stability.log`.

### NavPill hugs its label (RLS-18..21)

- **Location**: `lib/presentation/widgets/nav_pill.dart`
- **Change**: `Center(widthFactor: 1, …)`: the pill sizes to its content (min `_height` square kept). Remove the `IntrinsicWidth` around the Cantor's `NavPill` (`singer_room_screen.dart:232`). The Mestre wraps a `DestructiveButton`, not a `NavPill`; it stays.
- **Test**: `nav_pill_test.dart`: inside a wide parent the pill is narrower than the parent and ≥ 48×48; existing screen matrices stay green.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| -------------- | -------- | ----------- |
| Peer resets while a write is in flight | Treated as peer closed; `closedConnections` emits | Same as a normal "Sair": the master sees the person leave |
| Other socket errors on send | Propagate, as today | Unchanged |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| ------- | -------------------- | ------ | ---------- |
| Cantor footer layout is a chain of measured flags; one more flag can oscillate | `singer_room_screen.dart:74-118` | A flag that toggles back and forth would rebuild every frame | `_footerOverflow` only turns on, and resets only on `_footerShape` change, like the others; a test pumps several frames and checks it stays |
| `_isCompact` is called in many places | `singer_room_screen.dart:205,266,291,305,621,641` | Missing one call site leaves half the screen non-compact | Replace every call with the combined value; grep for `_isCompact(` left only inside the combiner |
| Root cause of the flaky tests is a hypothesis | `tcp_session_transport.dart:83-104` | Fixing the wrong thing | T8 reproduces first; if the reset does not come from `send`, stop and report before changing code |
| NavPill used in 26 places | `nav_pill.dart:47-63` | A screen that relied on a full-width pill would change | Full suite + matrices; grep showed no `Expanded`/stretch around a `NavPill` |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| How the Cantor fixes items 4/5 | Measured compact, not a new layout | Reuses the tested compact split; UI_SPEC already says controls win "em qualquer caso em que não caiba" |
| How the Mestre keeps priority 1 | `RoomLayout.footerFixed` | The slot exists and already gives its rows their height first |
| Peer reset on send | Same path as a read error (`_handlePeerClosed`) | One meaning for "peer gone"; no new error type crosses the domain |
