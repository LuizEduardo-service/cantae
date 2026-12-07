# profile-privacy Reviews

## Phase 1: Domain (T1, T2)

**Diff:** `e90aa7c..8c05ed2` (`lib/domain/entities/local_profile.dart`, `lib/domain/profile/profile_rules.dart`, `test/domain/profile/profile_rules_test.dart`)
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green (re-run after T3 because the first run overlapped an in-progress T3 edit).

**Verdict:** no Must or Should findings.

| Severity | Finding | Action |
| --- | --- | --- |
| Nit | `checkPhoto` accepts a 0-byte file. The spec only bounds type and the 10 MB ceiling; an empty image just fails to decode and `ProfileAvatar` falls back to the initial (PRF-50). | None. |
| Nit | `onboarded` does not trim. Every write path validates with `validateDisplayName` first, which trims and refuses blanks. | None. |
| Note | `roomIdentity` returns hidden when no name is saved, so a room never receives an empty or null name. The fallback sheet decides before that in presentation. | None. |

## Phase 2: Data and infrastructure (T3–T7)

**Diff:** `17e9825..1b7a4c8`, fix in `c476b04`, `b9d1b69` and `1144626` (format)
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green before the fix and after `b9d1b69` (2067 tests). The first post-fix run timed out on the new regression test (200 separate inserts on a file database took over 30 s under load); `b9d1b69` seeds one row, which is still red without `VACUUM`.

**Verdict:** one Should finding, fixed. The rest are nits.

| Severity | Finding | Action |
| --- | --- | --- |
| Should (security, RNF-SEC-09) | The eraser deleted every row but left their text in the database file's free pages, so an erased name or lyric could be read back from `cantae.sqlite`. | Fixed in `c476b04`: `VACUUM` after the delete. Regression test `erased text does not stay readable in the database file` was red first. |
| Note | The v7 step runs on `from == 6`, not `from < 7`: a database older than v6 gets the new columns from the v6 `createTable`, which uses the current table definition, so a second `addColumn` would fail. Covered by the v5 → v6 test (exact column set) and the new v6 → v7 test. | None. |
| Nit | `FileStorageUsageReader` fails the whole read if a temp file disappears between the listing and its size. The screen then shows "Não deu para calcular o espaço." and the erase stays available (PRF-48). | None. |
| Nit | A copy that fails halfway (disk full) can leave a partial `photo-<id>` file that no profile points to. "Apagar tudo" removes it. | None. |
| Nit | `saveProfile` stores `Naipe.custom` as text when given it; `load()` reads it back as none. The UI grid only offers the four voice parts. | None. |


## Phase 3: Shared widgets (T8–T11)

**Diff:** `ebea908..2265dac`, fixes in `8f47d8f` and `e96d66e`
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green before the fixes (2099 tests). After the fixes the four widget test files pass (34 tests); the full suite runs again in the Phase 4 gate.

**Verdict:** two Should findings, fixed. The rest are nits.

| Severity | Finding | Action |
| --- | --- | --- |
| Should (performance) | `ProfileAvatar` decoded the photo at full size. A 10 MB photo is about 12 MP, roughly 48 MB of pixels for a 44 dp circle. | Fixed in `8f47d8f`: `cacheWidth` at the circle's width in device pixels. Regression test was red first. |
| Should (accessibility, AGENTS.md) | `ChoiceTile` animated its border for 150 ms even with "reduzir movimento" on. `CantaeSwitch` already respected it. | Fixed in `e96d66e`: zero duration when animations are disabled. Regression test was red first. |
| Nit | `cacheWidth` alone sizes by width. A wide landscape photo decodes shorter than the circle and `BoxFit.cover` scales it up slightly. | None; still sharp enough at 44–72 dp. |
| Nit | A HEIC photo the platform cannot decode shows the initial (error builder). The spec accepts HEIC; Android decodes it from API 28. | None; the fallback is the PRF-50 behavior. |
| Note | The real-image test hung the test binding on Windows, so the photo test drives the `Image`'s frame and error builders directly. | None. |
| Nit | `SegmentedControl` (existing) keeps a literal shadow color and ignores reduce motion. Outside this feature. | None; candidate for a later cleanup. |

## Phase 4: State and routing (T12–T14)

**Diff:** `439dcfe..e84dcb0` (T12 `d559076`, T13 `7674c95`, T14 `e84dcb0`), fix in `dc71e11`
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green before the fix (2136 tests) and after it (2137).
**Approved test change:** `room_entry_flow_test.dart` seeds "Ana" in the database and no longer expects the name sheet (user, 2026-12-07; noted under T13).

**Verdict:** one Should finding, fixed. The rest are nits.

| Severity | Finding | Action |
| --- | --- | --- |
| Should (data lifecycle, PRF-37) | `eraseEverything` awaited the room close unguarded. An error while leaving (a dropped socket) made the erase throw before erasing anything, and the screen would get an exception instead of a result. | Fixed in `dc71e11`: a close error is ignored and the erase runs. Regression test was red first (`SocketException: gone`). |
| Nit | If the reload after a successful erase fails to read, the state becomes an error, nothing redirects and the person stays on Seus dados. A second erase is idempotent and reloads again. | None; a read failure right after an erase is unlikely. |
| Nit | Two quick theme taps where the first save fails roll the state back to the snapshot the first tap took, until the second save lands and sets the saved value. | None; saves are local and failures rare. |
| Nit | A photo stored during the onboarding stays on disk if "Começar" then fails to save; "Apagar tudo" removes it. | None. |
| Note | `room_phones.dart` seeds each phone's device id as its saved name. Rooms receive names passed in, so it never appears on screen. | None. |
| Note | `rehearsal_member_visitor_test` (VIS-36) failed once in a full run and passed 3 times alone. It doesn't use the profile or the router: a timing flake under load. | None in this feature. |
| Note | The router re-runs its redirect from a counter that `profileProvider` bumps, rather than a `Listenable` on the notifier (design said "exposes Listenable"). Same effect, no new type. | None. |

## Phase 5: Screens (T15–T21)

**Diff:** `f3a748e..c9db6b0` (T15 `228519e`, T16 `9aa7005`, T17 `5bf4cdf`, T18 `271eb37`, T19 `5997241`, T20 `c88f4e3`, T21 `c9db6b0`), fix in `e334a9d`
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green before the fix (2211 tests). After the fix the onboarding tests pass (12); the full suite runs again in the Phase 6 gate.
**Blocker:** the `onboarding`, `profile`, `profile-edit` and `your-data` routes still show their placeholders. Wiring the real screens changes assertions in `test/presentation/routing/app_router_test.dart` (`find.text('Primeiro uso')` ×5, the `ComingSoonScreen` checks for `profile`, `profile-edit` and `your-data`). That needs the user's OK.

**Verdict:** one Should finding, fixed. The rest are nits.

| Severity | Finding | Action |
| --- | --- | --- |
| Should (platform pattern, UI_GUIDELINES §1) | On onboarding steps 2 and 3 the Android back gesture closed the app and lost the typed name. | Fixed in `e334a9d`: back steps back like "Voltar"; only step 1 leaves. Regression test was red first. |
| Nit | A photo picked in Editar perfil and then left without saving stays on disk; no profile points to it. "Apagar tudo" removes it. | None. |
| Nit | The fallback name sheet sends the typed name even with "Meu nome" off. The sheet itself says the Mestre sees that name, and after the onboarding it never opens. | None. |
| Nit | The four naipe tiles break "Contralto" mid-word at 360 dp with 130 % font. Nothing is cut or overflows. | None. |
| Nit | Editar perfil shows "Carregando seu perfil…" forever if the profile is in an error state. It is only reached from Perfil's loaded state. | None. |
| Note | `ConfirmSheet` gained `caseSensitive` (default off) so PRF-30's exact "APAGAR" does not change the existing case-insensitive test; it also scrolls and clears the keyboard. COMPONENTS.md updated. | None. |
| Note | Screens never decode a real image in tests: the fake photo port resolves to a missing path. | None. |

## Phase 6: Flows and docs (T22–T26)

**Diff:** `1c436d3..e453399` (T22 `62d226a`, T23 `99bfb92`, T24 `f57ca35`, T25 `f43600c`, T26 `e453399`), format fix in `7470f08`
**Build gate:** analyze clean, format clean, `check_layers` OK, full suite green (2216 tests). The E2Es exposed no product bug.

**Verdict:** no Must or Should findings.

| Severity | Finding | Action |
| --- | --- | --- |
| Nit | T24's "no photo bytes on the wire" can only fail if a photo goes out by name or header: the fake photo port never reads the file, because decoding a real image hangs the test binding on Windows. The protocol has no photo field; the check guards the name, the PNG header and the request text. | None. |
| Nit | T23's active-room run covers a member leaving. The master case (end the room) is covered only by the notifier unit test (`closeRoom` before `eraseAll`). | None. |
| Note | T24 drives Bruno's room from his screen, so its futures live in the test zone: `approve` and `end` are fired without `runAsync` and pumped. Awaiting them inside `runAsync` deadlocks. | None. |
| Note | `T24` was committed unformatted; `7470f08` formats it. | Fixed. |
| Note | The T25 gate reused the 2216-test run: only docs changed after it. Analyze, format and layers ran again. | None. |
