---
name: flutter-ui-ux
description: Use when building or reviewing a Flutter screen or widget tree — layout, responsiveness, text scaling, navigation bar, spacing, animation, or accessibility — especially before marking UI work in Phase 5 (library, song editor, master room, singer player, lyrics, themes) as done.
---

# Flutter UI/UX Quality

## Overview

Prevents "prototype-looking" widget trees: titles broken mid-word, actions pushed off screen at large font sizes, inconsistent spacing, missing semantics, animations that drop frames. Mobile-first for Android 8.0+/iOS 14+ phones, but **every screen adapts to the available width and to the system font size** — never to a device type.

Project sources of truth win over this skill: `docs/design/DESIGN_SYSTEM.md` (tokens), `UI_GUIDELINES.md` (rules), `COMPONENTS.md`, `UI_SPEC.md`. Visual values come from the project tokens (`CantaeColors`, `CantaeTypography`, `CantaeSpacing`, `CantaeRadii`), never literals and never raw `Theme.of(context).textTheme` sizes.

## External references behind these rules

| Rule | Source |
|---|---|
| Layout by window width (`MediaQuery.sizeOf`, `LayoutBuilder`), not device type or orientation; don't lock orientation | Flutter docs, *Adaptive and responsive design — best practices* |
| Width classes: compact < 600 dp, medium 600–839, expanded 840–1199 | Material 3 window size classes (developer.android.com) |
| Navigation bar for 3–5 top-level destinations of equal importance, compact width | Material 3 / Android *Navigation bar* |
| Tab bar = navigation, never actions; always labels; keep visible; never hide/disable a tab | Apple HIG *Tab bars* |
| Text must enlarge to 200%; layouts adapt (stack, fewer columns), minimal truncation | Apple HIG *Typography / Accessibility*; Android 14 nonlinear font scaling (up to 200%) |
| Touch target 48×48 dp (Android) / 44×44 pt (iOS) | Android accessibility guide; Apple HIG *Accessibility* |
| Contrast 4.5:1 for text < 18 pt; 3:1 for ≥ 18 pt or bold | WCAG AA as quoted by Android and Apple guides |

## Responsive layout

- Decide layout from **available width**: `MediaQuery.sizeOf(context)` for the window, `LayoutBuilder` for a component's own space. Never branch on `Platform`, device model or `Orientation`.
- Compact (< 600 dp) is the design target (reference 390×844; must still work at **320 dp** wide). At ≥ 600 dp, cap content width (centered column) instead of stretching rows edge to edge; navigation bar becomes a rail only if the UI spec says so.
- In a `Row`, any text that can grow (names, titles, labels in pt-BR) is inside `Expanded`/`Flexible` with `maxLines` + `overflow: TextOverflow.ellipsis` — or the row reflows (see below). A fixed-size sibling (avatar, button) must never be pushed off screen.
- **A large title never shares a row with actions.** Put top actions (back pill, "Importar", avatar) in their own row and the title below it, full width. A single word wrapping mid-word ("Bibliote/ca") is a defect.
- No horizontal scrolling of a whole screen; only content that is naturally 2-D (waveform, timeline) may scroll sideways.
- When the keyboard opens, the focused field stays visible: the screen shell honors `MediaQuery.viewInsetsOf(context).bottom`.

## Text scaling (system font size)

- Never override the user's choice with `TextScaler.linear(...)` or `textScaleFactor`; that also kills Android 14's nonlinear curve.
- Body, labels, buttons, lyrics: **no clamp**. Only display-size tokens (`display`, `monoLarge`, `titleHub` and similar ≥ 28) may be capped, with `MediaQuery.withClampedTextScaling(maxScaleFactor: …)` scoped to that widget, and the cap recorded in `DESIGN_SYSTEM.md`.
- At large sizes, **reflow instead of truncate**: switch side-by-side rows to stacked (`Wrap`, or `Column` below a width threshold measured with `LayoutBuilder`), reduce columns, let labels use as many lines as needed. Truncate only where the full text is one tap away.
- Fixed heights are for icons and touch targets only; containers holding text size to their content. Line height scales with the text (use `height:` in the token, not fixed pixel padding to fake it).
- Icons that carry meaning scale with the text (e.g. `MediaQuery.textScalerOf(context).scale(base)`).
- Counts and plurals come from localization (`1 música`, `2 músicas`), never `'$n músicas'`.

## Navigation bar (bottom)

- Only for **3–5 top-level destinations** of equal importance. Each item = icon + **always-visible pt-BR label** (one word when possible). Selected state shows more than color (filled icon / indicator + label weight).
- Navigation only: actions ("Criar sala", "Importar") stay in the screen's footer or top row, never as a tab.
- Visible on every top-level screen; hidden inside self-contained flows that behave like modals (inside a room, Studio, onboarding). Never disable or hide a tab: an empty section explains why.
- Each tab keeps its own navigation stack and scroll position: `StatefulShellRoute.indexedStack` (see `flutter-routing`). Re-tapping the active tab pops to its root.
- It must survive 200% text: labels may wrap to 2 lines or the bar grows; it never clips. Use Flutter's `NavigationBar` themed with project tokens rather than a hand-built row.
- It sits above the bottom safe area, and the screen's fixed footer (if any) sits above it — never two stacked primary actions.

## Touch targets and accessibility

- Interactive elements ≥ **48×48 dp** (Android) — 44 is the absolute iOS minimum, not the goal. Visual size can be smaller; the hit area cannot.
- Every icon-only control has a semantic label; selectors expose role and state (tab, radio, switch, selected, checked).
- Color is never the only signal (muted track = icon + text change; naipe = color + letter/name).
- Contrast AA in **both** themes, including disabled/secondary text and text over tinted surfaces.
- Respect "reduce motion" (`MediaQuery.disableAnimationsOf`).

## Animation (60fps target)

- Drive animations with `AnimationController` + `Tween`/`AnimatedBuilder`, or implicit widgets for simple state transitions — never `setState` of a large subtree every frame.
- Anything synced to playback position (lyrics highlight, loop markers, track time) listens to the position stream and repaints only the affected widget (`ValueListenableBuilder`/narrow `Consumer`).
- Prefer `const` constructors for static subtrees — see `flutter-widget-performance`.

## Verification (widget tests)

For every new or changed screen, in addition to state/action tests:

```dart
// Run the main state at these combinations; expect no overflow and no clipped actions.
const sizes = [Size(320, 640), Size(390, 844), Size(600, 960)];
const scales = [1.0, 1.3, 2.0];

await tester.binding.setSurfaceSize(size);
await tester.pumpWidget(
  MediaQuery(
    data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
    child: app,
  ),
);
expect(tester.takeException(), isNull); // RenderFlex overflow fails here

final handle = tester.ensureSemantics();
await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
await expectLater(tester, meetsGuideline(textContrastGuideline));
handle.dispose();
```

Widget tests use a linear scaler; Android 14's nonlinear curve is only seen on a device — check 200% there before release.

## Common Mistakes

| Mistake | Fix |
|---|---|
| Large title and action pills in the same `Row` (title wraps mid-word, avatar clipped) | Actions row on top, title on its own full-width line |
| `Text` in a `Row` without `Expanded`/`Flexible` | Wrap it; set `maxLines`/`overflow` or reflow the row |
| Testing only at 1.0 (or 1.3) text scale | Test 1.0, 1.3 and 2.0 at 320 and 390 dp wide |
| `TextScaler.linear(x)` / `textScaleFactor` to "fix" overflow | Fix the layout; clamp only display tokens, scoped |
| Hardcoded `Colors.grey` / hex / `fontSize:` in widgets | Project tokens (`CantaeColors`, `CantaeTypography`) |
| `'$count músicas'` | Localized plural |
| Bottom bar item that triggers an action | Actions go in the footer/top row; tabs only navigate |
| Bottom bar shown inside a room or the Studio | Hide it in modal-like flows |
| `GestureDetector` icon with no semantic label | `Semantics`/`tooltip`, or `IconButton` with `tooltip:` |
| Full-screen `setState` on every audio position tick | Scope the listener to the smallest widget |
| Fixed `height:` on a container holding text | Let it size to content; fix only icon/target sizes |

**Before marking UI work done:** run the `ui-reviewer` agent; it scores the screen with the metrics in `docs/design/FUNDAMENTOS_UX.md` (taps to task, KLM time, thumb-zone position, choice load, accessibility guidelines) and Nielsen severities.

**REQUIRED BACKGROUND:** `flutter-widget-performance` for rebuild/const discipline; `flutter-routing` for the navigation bar shell.
