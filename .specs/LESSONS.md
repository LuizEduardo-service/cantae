# LESSONS - auto-maintained by scripts/lessons.py

> Machine-owned. Do NOT hand-edit. Changes are overwritten on the next `lessons.py` write.
> Canonical state lives in `.specs/lessons.json`. Edit lessons only via the script.
> promote_threshold=2 distinct features · window_days=45 · quarantine_threshold=2

## Confirmed (load these at Specify/Design)

Corroborated across multiple features. Safe to apply as guidance.

### L-038 - Map each clause of a compound acceptance criterion to its own assertion before marking it covered
- signal: `ac_gap` · recurrence: 3 feature(s) · scope: `tests` · harmful: 0
- features: room-visitor, cantae-package, align-time
- evidence: VIS-34 click, no file:line evidence (tests) (+2 more)
- last seen: 2026-12-24T00:40:50Z

### L-060 - Map each clause of a compound acceptance criterion to its own assertion before marking it covered
- signal: `surviving_mutant` · recurrence: 2 feature(s) · scope: `tests` · harmful: 0
- features: l10n, time-code-field
- evidence: M7 / L10N-09 / test/presentation/screens/song_detail/song_detail_screen_test.dart:567 (tests) (+1 more)
- last seen: 2026-12-23T22:42:00Z

## Candidates (under observation - do NOT load as guidance yet)

Seen once or not yet corroborated. Tracked, not trusted.

### L-003 - When a design doc specifies that one component sends a message another component reacts to, verify both the sender and the receiver exist in production code, not just a unit test that hand-constructs the message for the receiver.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `data/playback` · harmful: 0
- features: file-transfer-and-sync-playback
- evidence: spec.md SYNC-06; lib/data/playback/playback_command_handler.dart:94-103 (data/playback)
- last seen: 2026-11-18T01:28:08Z

### L-004 - When a mid-implementation production bug is fixed (e.g. a race between object construction and the next stream event), add a regression test that reproduces the exact ordering that caused the bug, not just tests that already avoid that ordering.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `data/playback` · harmful: 0
- features: file-transfer-and-sync-playback
- evidence: lib/data/playback/playback_command_broadcaster.dart constructor (currentSnapshot seeding); test/data/playback/playback_command_broadcaster_test.dart (data/playback)
- last seen: 2026-11-18T01:28:09Z

### L-005 - A test asserting a no-op success on an empty/degenerate input does not prove a role-gate rejection; assert on the actual Failure/rejection path the spec describes, even when a structural shortcut also happens to produce the same observable outcome.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `data/transfer` · harmful: 0
- features: file-transfer-and-sync-playback
- evidence: test/data/transfer/song_sync_coordinator_test.dart:379-414 (XFER-09) (data/transfer)
- last seen: 2026-11-18T01:28:10Z

### L-006 - When a spec AC states an exact token/field count, recount the referenced design-doc table before writing it down; a miscounted prose number creates a false discrepancy signal for the Verifier even when the implementation is correct.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation/theme` · harmful: 0
- features: theme-tokens
- evidence: THEME-01 (presentation/theme)
- last seen: 2026-11-19T08:21:43Z

### L-007 - When a design doc gives a size/weight range instead of a single value for a token, the spec AC should say 'within the documented range' explicitly, or pin one exact value, so the Verifier isn't left guessing whether a point value chosen by the implementer is a faithful reading or a silent narrowing.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation/theme` · harmful: 0
- features: theme-tokens
- evidence: THEME-04 (presentation/theme)
- last seen: 2026-11-19T08:21:43Z

### L-008 - When a color-token design doc omits a dark-mode row for a token, reuse the nearest semantically-equivalent token's dark value (not an invented hex) and mark it with a SPEC_DEVIATION comment naming the exact row that's missing, so a future design-doc update can fill the gap deliberately instead of silently diverging further.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation/theme` · harmful: 0
- features: theme-tokens
- evidence: lib/presentation/theme/cantae_colors.dart:112-115 (textDisabled) (presentation/theme)
- last seen: 2026-11-19T08:21:44Z

### L-009 - Two independent tokens missing the same kind of dark-mode row (textDisabled, warningInline) is a signal to flag the gap in DESIGN_SYSTEM.md itself as a follow-up, not just patch each call site with its own SPEC_DEVIATION comment.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation/theme` · harmful: 0
- features: theme-tokens
- evidence: lib/presentation/theme/cantae_colors.dart:123-125 (warningInline) (presentation/theme)
- last seen: 2026-11-19T08:21:45Z

### L-010 - When a spec defines exact empty-result copy only for the search-query case, explicitly define the origin/filter-only empty-result copy too, instead of leaving it to a silent fallback.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: library-screen
- evidence: LIB-04 / lib/presentation/screens/library/library_screen.dart:396-397 (presentation)
- last seen: 2026-11-20T01:53:56Z

### L-011 - Give shared scaffold/shell widgets a Material ancestor up front so every screen's bare InkWell-based children work without a per-screen Material wrapper workaround.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: library-screen
- evidence: lib/presentation/widgets/cantae_scaffold.dart:33-75 (worked around in lib/presentation/screens/library/library_screen.dart:37-38) (presentation)
- last seen: 2026-11-20T01:53:57Z

### L-012 - Build a component named in COMPONENTS.md as its own shared widget file as soon as a second screen will plausibly need it, not as a screen-private widget, to avoid future duplication.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: library-screen
- evidence: lib/presentation/screens/library/library_screen.dart (private _ErrorBody, T19 Status note) (presentation)
- last seen: 2026-11-20T01:53:58Z

### L-013 - When a screen has two symmetric footer/row actions wired the same way (e.g. two buttons both calling goNamed), write a navigation-assertion test for each one individually, not just the first — identical wiring does not excuse skipping the test for its sibling.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation/screens` · harmful: 0
- features: song-detail-screen
- evidence: DETAIL-12/DETAIL-13 (presentation/screens)
- last seen: 2026-11-20T17:40:42Z

### L-014 - When a spec requires N identically-shaped rows/actions (e.g. a 4-row 'Preparar' section), test navigation for every row individually, not just one representative row — rendering/presence checks do not substitute for a per-row tap-and-navigate assertion.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation/screens` · harmful: 0
- features: song-detail-screen
- evidence: DETAIL-08/DETAIL-09 (presentation/screens)
- last seen: 2026-11-20T17:40:53Z

### L-015 - When a notifier exposes N status/branch values (e.g. an error-state enum, a confirm/cancel pair), write a screen-level test for every one of them individually — implementing a branch and testing only its sibling or the underlying state transition is not evidence the branch itself renders or navigates correctly.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation/screens` · harmful: 0
- features: track-align-screen
- evidence: ALIGN-19 ConfirmSheet cancel branch; não encontrada screen state (presentation/screens)
- last seen: 2026-11-21T15:56:52Z

### L-016 - A schema migration test must exercise the new constraint on the upgraded database, not only that existing rows survive
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `database` · harmful: 0
- features: lyrics-editor
- evidence: validation.md M14 (lib/infrastructure/database/app_database.dart:35) (database)
- last seen: 2026-11-24T22:58:04Z

### L-017 - Pin every comparison boundary from an acceptance criterion with a test at the exact equal value
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: lyrics-editor
- evidence: validation.md M2 (lib/presentation/providers/lyrics_editor_notifier.dart:336) (presentation)
- last seen: 2026-11-24T22:58:06Z

### L-018 - When a guard applies to several actions, test it on each action, not only the first
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: solo-player
- evidence: validation.md S9 (lib/presentation/providers/solo_player_notifier.dart:293) (presentation)
- last seen: 2026-11-25T00:37:50Z

### L-019 - When adding a new kind of track to a shared mix, specify how it interacts with existing mute and solo rules
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `audio` · harmful: 0
- features: solo-metronome
- evidence: spec.md Assumptions: 'Isolar (S) uma faixa com o metrônomo ligado' (found in T4) (audio)
- last seen: 2026-11-25T01:46:36Z

### L-020 - When a requirement depends on a plugin side effect (releasing a lock, stopping a scan), test the adapter call that triggers it, not only the caller.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `infrastructure` · harmful: 0
- features: room-entry
- evidence: ROOM-50 (infrastructure)
- last seen: 2026-11-27T04:10:06Z

### L-021 - Before specifying UI that exposes session data, grep earlier features' verified requirements and tests for constraints on that data.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: room-entry
- evidence: context.md D7 (NET-01) (spec)
- last seen: 2026-11-27T04:10:07Z

### L-022 - When state messages are deduplicated by revision, test the reconnect path where the same revision is re-sent and must still be applied.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `data/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: REH-49; lib/data/rehearsal_room/playback_applier.dart:54 (data/rehearsal_room)
- last seen: 2026-11-28T21:18:32Z

### L-023 - When tests inject short timings, also assert the production default timing values the spec sets.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `data/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: M11 lib/presentation/providers/active_room_notifier.dart:78; M16 lib/data/rehearsal_room/rehearsal_host.dart:121 (REH-42) (data/rehearsal_room)
- last seen: 2026-11-28T21:18:32Z

### L-024 - For a guard that checks several keys, write one test per key that differs only in that key.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `data/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: M18 lib/data/rehearsal_room/rehearsal_host.dart:513 (REH-67/69) (data/rehearsal_room)
- last seen: 2026-11-28T21:18:32Z

### L-025 - When a spec gives a threshold in two directions, state whether the exact boundary value counts in each direction.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `domain/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: REH-44; test/domain/rehearsal_room/connection_quality_tracker_test.dart:69 (domain/rehearsal_room)
- last seen: 2026-11-28T21:18:33Z

### L-026 - Update the spec wording when the design replaces the mechanism an AC names, so tests can assert the spec text.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `domain/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: REH-18; test/data/rehearsal_room/rehearsal_host_test.dart:516 (domain/rehearsal_room)
- last seen: 2026-11-28T21:18:33Z

### L-027 - For a structural AC such as removing or replacing a class, name the check that proves it in the spec.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `infrastructure/audio` · harmful: 0
- features: rehearsal-room
- evidence: REH-64; lib/infrastructure/audio/background_audio_bootstrap.dart:57 (infrastructure/audio)
- last seen: 2026-11-28T21:18:33Z

### L-028 - Design interfaces must say how a component behaves before the data it depends on is loaded.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `data/rehearsal_room` · harmful: 0
- features: rehearsal-room
- evidence: lib/data/rehearsal_room/playback_applier.dart:43 (data/rehearsal_room)
- last seen: 2026-11-28T21:18:33Z

### L-029 - When UI copy names one item in a summary line, the spec must also give the copy for several items.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: rehearsal-room
- evidence: lib/presentation/providers/master_room_notifier.dart:144 (presentation)
- last seen: 2026-11-28T21:18:33Z

### L-030 - Design sketches should show a monotonic counter as a read-only getter with an increment method, not a writable field.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `domain` · harmful: 0
- features: rehearsal-room
- evidence: lib/domain/rehearsal_room/reconnect_policy.dart:22 (domain)
- last seen: 2026-11-28T21:18:34Z

### L-031 - When a wrapper re-declares a component's default values, forward them only when given or test the defaults at the layer production constructs.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation/providers` · harmful: 0
- features: rehearsal-room
- evidence: M11, M22 lib/presentation/providers/active_room_notifier.dart:78-79 (presentation/providers)
- last seen: 2026-11-29T02:46:52Z

### L-032 - In an async stream listener, check Completer.isCompleted again after every await before completing it.
- signal: `gate_fail` · recurrence: 1 feature(s) · scope: `data/transfer` · harmful: 0
- features: rehearsal-room
- evidence: lib/data/transfer/chunked_file_receiver.dart:204 (G7, validation.md iteration 2) (data/transfer)
- last seen: 2026-11-29T03:07:23Z

### L-033 - When an AC lists several actions that must each cause an effect, test every listed action separately, with timers long enough that background ticks cannot mask a missing call
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rehearsal-room` · harmful: 0
- features: rehearsal-room-controls
- evidence: validation.md M10 rehearsal_host.dart:521 (rehearsal-room)
- last seen: 2026-12-03T01:59:31Z

### L-034 - When a design decision changes a formula or value the spec states, update the spec AC text in the same commit
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: rehearsal-room-controls
- evidence: validation.md G-A CTL-06 vs AD-019 (specs)
- last seen: 2026-12-03T01:59:31Z

### L-035 - List every new failure code in the spec next to the AC that produces it
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: rehearsal-room-controls
- evidence: validation.md G-B room.no-loop room.no-loop-start (specs)
- last seen: 2026-12-03T01:59:32Z

### L-036 - Pin every spec-named timeout default with a test, and add any new timeout to the spec when a fix introduces one
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `timeouts` · harmful: 0
- features: rehearsal-room-controls
- evidence: validation.md G-C/G-D CTL-39 25 s window, 10 s default (timeouts)
- last seen: 2026-12-03T01:59:33Z

### L-037 - When a role reuses a shared playback path, assert every side effect the spec lists for that role, including metronome click, not only track volumes
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rehearsal-room` · harmful: 0
- features: room-visitor
- evidence: validation.md M10, visitor_room_notifier.dart:283 (VIS-34) (rehearsal-room)
- last seen: 2026-12-04T17:30:40Z

### L-039 - Assert the typography token when the spec names a font for a value, not only the text
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: room-visitor
- evidence: VIS-21 Geist Mono loop times, visitor_room_screen_test.dart:255 (presentation)
- last seen: 2026-12-04T17:30:41Z

### L-040 - Spec a refusal code only where a test can observe it; otherwise specify the unchanged state
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `rehearsal-room` · harmful: 0
- features: room-visitor
- evidence: VIS-42 room.visitor-not-allowed for master-only messages (rehearsal-room)
- last seen: 2026-12-04T17:30:42Z

### L-041 - When a fix defers an action until a later message, test cancelling it before that message, not only its release
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rehearsal-room` · harmful: 0
- features: room-visitor
- evidence: validation.md iteration 2 R3, rehearsal_member.dart cancelAudioRequest (rehearsal-room)
- last seen: 2026-12-04T18:08:34Z

### L-042 - When a fix adds per-connection state, test that it resets on reconnect and on master handover
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `rehearsal-room` · harmful: 0
- features: room-visitor
- evidence: validation.md iteration 2 R4, rehearsal_member.dart:592 _returnToRoom (rehearsal-room)
- last seen: 2026-12-04T18:08:35Z

### L-043 - Test the production startup function that seeds providers, not a test copy of its container setup.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation/startup` · harmful: 0
- features: profile-privacy
- evidence: validation.md M4a lib/main.dart:23 (presentation/startup)
- last seen: 2026-12-07T14:01:49Z

### L-044 - For a structural AC such as removing or replacing a class, name the check that proves it in the spec.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `infrastructure/audio` · harmful: 0
- features: profile-privacy
- evidence: PRF-49 test/infrastructure/files/file_storage_usage_reader_test.dart:17 (infrastructure/audio)
- last seen: 2026-12-07T14:01:49Z

### L-045 - When an AC says a retry ends like another AC, assert that end state after the retry, not only that the retry ran.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: profile-privacy
- evidence: PRF-36 test/presentation/providers/profile_notifier_test.dart:391 (presentation)
- last seen: 2026-12-07T14:01:50Z

### L-046 - When an AC paraphrases user-facing copy, write the exact string in the spec so tests assert spec text.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: profile-privacy
- evidence: PRF-03 PRF-28 test/presentation/screens/privacy/your_data_screen_test.dart:171 (spec)
- last seen: 2026-12-07T14:01:51Z

### L-047 - When a test injects the dependency an AC relies on, also test the production default that dependency falls back to.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `infrastructure` · harmful: 0
- features: profile-privacy
- evidence: validation.md N4 lib/infrastructure/files/file_storage_usage_reader.dart:20 (infrastructure)
- last seen: 2026-12-07T14:25:46Z

### L-048 - After a flow saves data behind a cached provider, assert the list or detail screen shows the change, not only the database row
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation/providers` · harmful: 0
- features: cantae-package
- evidence: validation.md M11 package_import_notifier.dart:200 (presentation/providers)
- last seen: 2026-12-12T22:45:01Z

### L-049 - Design a versioned decoder to return a failure for a newer format version, since a newer body may not parse into the current model
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `data` · harmful: 0
- features: cantae-package
- evidence: package_manifest_json.dart:58 SPEC_DEVIATION (data)
- last seen: 2026-12-12T22:45:01Z

### L-050 - Assert spec-defined limits as literal values in at least one test instead of deriving test inputs only from the production constant
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: studio
- evidence: validation.md M17/M18 (studio_draft.dart:114-115) (tests)
- last seen: 2026-12-13T19:09:13Z

### L-051 - Test the exact boundary value of every inclusive limit, not only the value just past it
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: studio
- evidence: validation.md M11 (studio_source_importer.dart:108) (tests)
- last seen: 2026-12-13T19:09:14Z

### L-052 - Specify and test what happens to a running background job when the screen that owns it is disposed
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: studio
- evidence: validation.md M20 (studio_notifier.dart:499) (presentation)
- last seen: 2026-12-13T19:09:15Z

### L-053 - Define the outcome of dismissing a confirmation sheet without choosing an option, including system back
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: studio
- evidence: validation.md STU-49 (spec)
- last seen: 2026-12-13T19:09:15Z

### L-054 - Back never-leak privacy criteria with an automated assertion rather than code inspection or construction arguments
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: studio
- evidence: validation.md STU-59, STU-56 (tests)
- last seen: 2026-12-13T19:09:16Z

### L-055 - Give a test that moves hundreds of megabytes a stubbed hash or copy seam and an explicit timeout so it cannot time out under full-suite load
- signal: `gate_fail` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: studio
- evidence: test/data/studio/studio_source_importer_test.dart:194 (validation.md iteration 2, Fix 4) (tests)
- last seen: 2026-12-13T20:22:16Z

### L-056 - Assert a clock-extrapolated playback position within a tolerance window, never as an exact millisecond
- signal: `gate_fail` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: studio
- evidence: test/presentation/providers/segment_preview_player_test.dart:76 (validation.md iteration 2, Fix 5) (tests)
- last seen: 2026-12-13T20:22:17Z

### L-057 - When a helper runs several checks, give each its own self-test whose input passes every other check, so dropping that one check fails a test.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: layout-base
- evidence: test/helpers/layout_matrix.dart:79 (F1, M11) (tests)
- last seen: 2026-12-22T02:23:21Z

### L-058 - Layout tests that claim safe-area behavior must set a non-zero view padding; the default test view has none.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: layout-base
- evidence: test/presentation/widgets/cantae_scaffold_test.dart LAY-04 (M18) (tests)
- last seen: 2026-12-22T02:23:22Z

### L-059 - A fixed-height box clips wrapped text without a layout error; check text cut by comparing the text's needed height with its given height.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: layout-base
- evidence: test/presentation/widgets/buttons_test.dart (T5) (tests)
- last seen: 2026-12-22T02:23:23Z

### L-061 - Back every spec edge case with a test that asserts the rendered value; correct generated code alone does not guard it
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: l10n
- evidence: M8 / L10N-15 / lib/l10n/app_pt.arb:371 (tests)
- last seen: 2026-12-22T12:59:09Z

### L-062 - Write locale requirements as the exact Flutter Locale the app sets; Flutter pt is Brazilian Portuguese and pt_PT is Portugal
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `l10n` · harmful: 0
- features: l10n
- evidence: L10N-01 / test/presentation/l10n/l10n_test.dart:42 (l10n)
- last seen: 2026-12-22T12:59:09Z

### L-063 - Give every pt plural in a gen-l10n ARB an =0 branch; gen-l10n maps =1 to the CLDR one category, which in pt also covers 0
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `l10n` · harmful: 0
- features: l10n
- evidence: tasks.md T13 / test/presentation/l10n/l10n_access_test.dart:80 (l10n)
- last seen: 2026-12-22T12:59:10Z

### L-064 - A guard test must set up the input the guard filters (e.g. an unused device naipe), or the guard never runs and its removal survives
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: naipes
- evidence: M15 add_naipe_sheet.dart:148 (tests)
- last seen: 2026-12-22T16:05:54Z

### L-065 - When the spec fixes an order of rows or sections, assert their positions, not only that each one exists
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: naipes
- evidence: M17 song_detail_screen.dart:223 (tests)
- last seen: 2026-12-22T16:05:54Z

### L-066 - When a list a widget shows can grow (4 to 6 naipes), rerun expectLayoutMatrix on every widget that lays that list out in a fixed Row
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation` · harmful: 0
- features: naipes
- evidence: song_row.dart:94 (ui-reviewer sev 3) (presentation)
- last seen: 2026-12-22T16:05:54Z

### L-067 - When a boundary (room manifest, package import) reuses a domain rule, test each refusal at that boundary too; the rule's own unit tests do not prove the boundary calls it.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `project` · harmful: 0
- features: naipe-divisions
- evidence: validation.md M12 (project)
- last seen: 2026-12-22T20:13:52Z

### L-068 - A behavior that depends on how a screen is mounted (TickerMode from a shell, route stack) needs one test through the real router; a hand-built wrapper in the screen test does not prove the wiring.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `project` · harmful: 0
- features: bottom-nav
- evidence: validation.md (project)
- last seen: 2026-12-23T01:48:21Z

### L-069 - When a screen's back target changes, update the back pill's label in the same change: the label names the destination.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `project` · harmful: 0
- features: bottom-nav
- evidence: ui-reviewer (project)
- last seen: 2026-12-23T01:48:21Z

### L-070 - When a layout falls back by available width, assert where the moved element lands, not only that nothing overflows or cuts
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation/layout` · harmful: 0
- features: telas-abas
- evidence: M5 library_screen.dart:324 (presentation/layout)
- last seen: 2026-12-23T12:46:48Z

### L-071 - When one acceptance criterion covers several screens, check its placement claim against each screen's UI_SPEC section before approval
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: telas-abas
- evidence: ABA-09 vs UI_SPEC §6.8 (specs)
- last seen: 2026-12-23T12:46:48Z

### L-072 - Every screen-size breakpoint gets a test that renders just below and just above it and asserts a value that differs.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `presentation/screens` · harmful: 0
- features: telas-sala
- evidence: M15 lib/presentation/screens/room_singer/singer_room_screen.dart:182 (presentation/screens) (+1 more)
- last seen: 2026-12-23T14:31:07Z

### L-073 - When a Goal promises no scrolling for a group of controls, each AC must name every control in that group.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: telas-sala
- evidence: SAL-04 vs Goal; validation.md gap 2 (specs)
- last seen: 2026-12-23T12:57:13Z

### L-074 - Fully visible ACs for text must state the longest content they hold, or tests pick content that always fits.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: telas-sala
- evidence: SAL-09 singer_room_screen_test.dart:914 (specs)
- last seen: 2026-12-23T12:57:13Z

### L-075 - Fits-on-screen tests use the tallest state the AC allows, such as optional rows turned on.
- signal: `spec_deviation` · recurrence: 1 feature(s) · scope: `presentation/screens` · harmful: 0
- features: telas-sala
- evidence: SAL-10 singer_room_screen_test.dart:946 (presentation/screens)
- last seen: 2026-12-23T12:57:13Z

### L-076 - When an AC holds at every scale of the layout matrix, run its fit assertion at every scale, 200 % included, not only at 100 % and 130 %.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: telas-sala
- evidence: validation.md mutant F (master_room_screen.dart:752), SAL-09 (tests)
- last seen: 2026-12-23T14:31:07Z

### L-077 - When a change adds a layout branch, test every state that enters it, including the empty or not-yet-chosen state, not only the states the existing loops use
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: telas-sala
- evidence: validation.md iteration 3 mutant M19 (singer_room_screen.dart:181) (tests)
- last seen: 2026-12-23T15:47:46Z

### L-078 - When a rule moves a widget between a fixed and a scrolling region, assert which region holds it, not only that the controls still fit
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: telas-sala
- evidence: validation.md iteration 3 mutant M10 (singer_room_screen.dart:272) (tests)
- last seen: 2026-12-23T15:47:47Z

### L-079 - When a fix turns a test case into an exempt case, re-run the mutants that case used to kill and add a new killing case
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: telas-sala
- evidence: validation.md iteration 4: N9 singer_room_screen.dart:315, N10 master_room_screen.dart:935 (tests)
- last seen: 2026-12-23T17:53:37Z

### L-080 - To test an input filter that refuses invalid characters, use input whose valid characters differ from the current ones, so refusing and stripping give different results
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: time-code-field
- evidence: M03 lib/presentation/widgets/time_code_field.dart:215 (tests)
- last seen: 2026-12-23T21:01:25Z

### L-081 - When an AC says invalid input is refused, state whether mixed valid-and-invalid input is refused whole or filtered
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: time-code-field
- evidence: TCF-06 (spec)
- last seen: 2026-12-23T21:01:25Z

### L-082 - When a guard exists on several code paths, give each path a test whose input changes the outcome if that path's guard is removed
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: time-code-field
- evidence: M03b lib/presentation/widgets/time_code_field.dart:277 (tests)
- last seen: 2026-12-23T22:42:00Z

### L-083 - Do not infer a parent's refusal from an unchanged value; a clamp to the current value looks the same, so have the parent report accept/refuse explicitly
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation/widgets` · harmful: 0
- features: time-code-field
- evidence: TCF-18 lib/presentation/widgets/time_code_field.dart:126 (presentation/widgets)
- last seen: 2026-12-23T23:15:15Z

### L-084 - When an AC says a stream subscription is cancelled on dispose, assert the source stream has no listener (or a late event is harmless) after dispose, not only that the notifier is disposed.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: align-time
- evidence: M10 lib/presentation/providers/track_align_notifier.dart:344 (tests)
- last seen: 2026-12-24T00:40:50Z

### L-085 - Name the exact theme token in an AC instead of a vague tone like 'um tom apagado do tema', and assert it in both themes.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `spec` · harmful: 0
- features: align-time
- evidence: ALT-14 (spec)
- last seen: 2026-12-24T00:40:50Z

### L-086 - A redraw AC for a CustomPainter needs newPainter.shouldRepaint(oldPainter) asserted; calling paint() on the new painter by hand never proves the render object repaints.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `test/presentation/widgets` · harmful: 0
- features: align-time
- evidence: F1 track_align_row.dart:371 / ALT-16 (test/presentation/widgets)
- last seen: 2026-12-24T01:15:58Z

### L-087 - Every spec edge case gets its own test, even when the current code satisfies it by doing nothing.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: mute-listen
- evidence: validation.md M14; spec Edge Cases (all muted, loop silent) (tests)
- last seen: 2026-12-24T12:31:13Z

### L-088 - A test fake records every call that could break the asserted outcome, not only the calls the code makes today.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: mute-listen
- evidence: validation.md M15 (track_align_notifier_test.dart:47 pause no-op) (tests)
- last seen: 2026-12-24T12:41:25Z

### L-089 - Assert a control named by an acceptance criterion unconditionally, in a state that renders it, never behind an if-present guard
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `presentation-tests` · harmful: 0
- features: room-low-screens
- evidence: singer_room_screen_test.dart:1487 (RLS-06) (presentation-tests)
- last seen: 2026-12-24T16:31:50Z

### L-090 - Count a mutant as killed only when an assertion fails, not when pumpAndSettle times out from a mutant-induced setState loop
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `widget-tests` · harmful: 0
- features: room-low-screens
- evidence: validation.md N5/N5b; singer_room_screen_test.dart:1471-1472,1589-1590 (widget-tests)
- last seen: 2026-12-24T17:32:28Z

### L-091 - Run dart format --set-exit-if-changed before every commit, including one-line test edits; the build gate and CI reject unformatted files.
- signal: `gate_fail` · recurrence: 1 feature(s) · scope: `test` · harmful: 0
- features: layout-matrix-coverage
- evidence: test/presentation/screens/studio/studio_screen_test.dart:202 (test)
- last seen: 2026-12-28T14:28:56Z

### L-092 - When a requirement says check the title in every state, assert the page title in each state's matrix test, not only in the state with the most content.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `presentation-tests` · harmful: 0
- features: layout-matrix-coverage
- evidence: LMX-20 (rehearsal_history_screen_test.dart:389, visitor_room_screen_test.dart:577,599) (presentation-tests)
- last seen: 2026-12-28T14:28:57Z

### L-093 - Write edge-case requirements that apply to many screens with the list of screens they cover, so each one gets its own assertion.
- signal: `spec_precision_gap` · recurrence: 1 feature(s) · scope: `specs` · harmful: 0
- features: layout-matrix-coverage
- evidence: LMX-25 (specs)
- last seen: 2026-12-28T14:28:58Z

### L-094 - When a trigger ORs several sources, write one test per source so dropping any one fails
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: layout-matrix-coverage
- evidence: solo_player_screen.dart:461 M9 (tests)
- last seen: 2026-12-28T15:47:16Z

### L-095 - When code takes a coarse step then a fine one, test a case where the coarse step alone falls short
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `tests` · harmful: 0
- features: layout-matrix-coverage
- evidence: solo_player_screen.dart:465-468 M10 (tests)
- last seen: 2026-12-28T15:47:17Z

### L-096 - A source-reading guard test must assert the exact construct that carries the behavior (e.g. the loop header), not just that a related API name appears somewhere in the file.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `test/platform` · harmful: 0
- features: quality-release
- evidence: M4b ios/Runner/AppDelegate.swift:25 (test/platform)
- last seen: 2026-12-28T20:05:22Z

## Quarantined (failed when applied - ignore)

A confirmed lesson that recurred alongside failure. Kept for the maintainer to review.

_none_
