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

