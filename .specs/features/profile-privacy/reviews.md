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
