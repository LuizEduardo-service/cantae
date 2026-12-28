# Quality & Release Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: none (Design skipped: config, CI and test-only changes; no new component or pattern)
**Status**: Ready

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec. Guidelines found: `CLAUDE.md` (Testing Rules), `AGENTS.md` §7, `.github/workflows/ci.yml`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| --- | --- | --- | --- | --- |
| Native config (manifest, AppDelegate) | guard test reading the file (red first) | Fails when `allowBackup="false"` or the iOS exclusion is removed (QR-03) | `test/platform/backup_exclusion_test.dart` | `flutter test <file>` |
| Shared widgets' colors | golden (test font) | Both themes, every naipe and variant (QR-08, QR-09) | `test/presentation/goldens/*_golden_test.dart` | `flutter test <file>` |
| CI workflow, PR template, device script | none | The CI run on the PR is the check (QR-06, QR-07) | - | build gate + CI |

## Gate Check Commands

> Local runs set `TEMP=D:\tmp_cantae_flutter` (drive C: is nearly full).

| Gate Level | When to Use | Command |
| --- | --- | --- |
| Quick | After each task | `flutter test <file>` |
| Build | After each task | `dart format --output=none --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py && flutter test` |

---

## Execution Plan

### Phase 1: Data stays on the phone

```
T1 → T2
```

### Phase 2: PR checklist and CI builds

```
T3 → T4
```

### Phase 3: Goldens

```
T5 → T6
```

---

## Task Breakdown

### T1: Turn off Android system backup

**What**: Add `android:allowBackup="false"` to `<application>` and a guard test that reads the manifest.
**Where**: `android/app/src/main/AndroidManifest.xml`, `test/platform/backup_exclusion_test.dart` (new)
**Depends on**: None
**Reuses**: -
**Requirement**: QR-01, QR-03

**Tools**:

- MCP: Context7 (Android `allowBackup` docs, already read)
- Skill: NONE

**Done when**:

- [x] Guard test red before the manifest change, green after
- [x] Gate check passes: build

**Tests**: guard
**Gate**: build

### T2: Exclude the iOS Documents folder from backup

**What**: At launch, `AppDelegate` marks Documents and each item in it with `isExcludedFromBackup = true`; guard test reads `AppDelegate.swift`; the iOS device script gets the check step and the "old backup stays" note.
**Where**: `ios/Runner/AppDelegate.swift`, `test/platform/backup_exclusion_test.dart`, `docs/device-test-backup-exclusion.md` (new)
**Depends on**: T1
**Reuses**: guard test file from T1
**Requirement**: QR-02, QR-03, QR-04

**Tools**:

- MCP: Context7 (Apple `isExcludedFromBackup` docs, already read)
- Skill: NONE

**Done when**:

- [x] Guard test red before the Swift change, green after
- [x] Device script lists the Ajustes > iCloud > Backup check and the reapply-after-erase case
- [x] Gate check passes: build

**Tests**: guard
**Gate**: build

### T3: Security checklist in every PR

**What**: `.github/pull_request_template.md` in pt-BR with the QR-05 items.
**Where**: `.github/pull_request_template.md` (new)
**Depends on**: None
**Reuses**: PRD §11
**Requirement**: QR-05

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] Template has every item QR-05 names
- [x] Gate check passes: build

**Tests**: none
**Gate**: build

### T4: Build Android and iOS in CI

**What**: Two jobs in `ci.yml`: Android debug APK on Ubuntu, iOS `--no-codesign` on macOS; both run drift codegen first.
**Where**: `.github/workflows/ci.yml`
**Depends on**: T3
**Reuses**: setup steps of the existing quality job
**Requirement**: QR-06, QR-07

**Tools**:

- MCP: NONE
- Skill: flutter-quality-gates

**Done when**:

- [ ] Both jobs pass on the PR's CI run
- [ ] Gate check passes: build

**Tests**: none
**Gate**: build

### T5: Naipe goldens

**What**: Goldens of every naipe and division in every `VoicePartBadge` variant, light and dark, with the test font.
**Where**: `test/presentation/goldens/voice_part_golden_test.dart` (new), `test/presentation/goldens/goldens/` (images)
**Depends on**: None
**Reuses**: `VoicePartBadge`, `AppTheme`
**Requirement**: QR-08, QR-10

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Goldens generated and matching locally and on CI (Linux)
- [ ] Gate check passes: build

**Tests**: golden
**Gate**: build

### T6: Theme component goldens

**What**: Goldens of buttons, banners and status pills, light and dark, with the test font.
**Where**: `test/presentation/goldens/theme_components_golden_test.dart` (new)
**Depends on**: T5
**Reuses**: shared widgets, `AppTheme`
**Requirement**: QR-09, QR-10

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [ ] Goldens generated and matching locally and on CI (Linux)
- [ ] Gate check passes: build

**Tests**: golden
**Gate**: build
