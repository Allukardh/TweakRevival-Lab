# SnapVela — alpha.3 (targeted diagnostic-only)

SnapVela is an original Photos-only tweak for Rootless and RootHide. The goal remains rapid **recoverable** deletion and extended photo zoom, independently configurable.

## Important change from alpha.1

Alpha.1 could invoke an original UIAlertAction handler based on localized button text. A text blacklist cannot prove that a deletion is recoverable, and calling the handler without presenting the controller can break lifecycle assumptions. **Alpha.2/alpha.3 remove all behavior-changing code.** Even if an old preference enables SkipConfirmation, no automatic action is possible. Zoom is also observation-only. This is intentional until we identify the actual iOS 17.3.1 code path.

## Targeted research

See [RESEARCH.md](RESEARCH.md) for iOS 17.0.3 runtime headers, the candidate classes, known ABI and limits of the evidence. Alpha.3 probes getters only, preserves every original return, and fails closed on missing classes or signatures. A numeric action code is evidence to investigate, not permission to bypass a confirmation.

## Test on iOS 17.3.1 (RootHide)

1. Uninstall/disable other Photos tweaks during the test, including the old Snail zoom tweak. Back up important media. Install the matching alpha.3 package, not alpha.1.
2. Close Photos completely and reopen. Diagnostics are enabled by default. No preference changes required.
3. Open a disposable photo, pinch to maximum zoom, then tap delete and **cancel** the confirmation. Retrieve the log as described below and save a copy named `normal.log`.
4. Close Photos completely and reopen to begin a new diagnostic session. Open Recently Deleted, select a disposable image already there, open its permanent-delete confirmation and **cancel**. Never delete permanent media for diagnosis. Save this log separately as `permanent.log`. If you cannot enter Recently Deleted without authentication, skip this step and report it.
5. Before force-closing Photos after each session, retrieve `Library/Caches/SnapVela/SnapVela-diagnostics.log` in the Photos app's data directory. Search for the exact filename using Filza or use the shell command below. If the file cannot be created, use the device console and filter for `[SnapVela]`.
6. Share `normal.log` and `permanent.log` in the development chat. Review them before publishing to a public issue. If desired, repeat in separate sessions for multi-selection, video and shared-album contexts. Separate logs matter because the logger deduplicates repeated events and resets on process start.

Example from a device shell (SSH or local terminal with suitable permissions):

```sh
find /var/mobile/Containers/Data/Application /var/mobile/Library/Caches -name SnapVela-diagnostics.log -type f 2>/dev/null
```

Then use Filza to copy the returned file or `cat` the quoted path. The log resets when the Photos process starts; collect it **before** restarting Photos. Photos may use a different data path on some configurations, so the console is the fallback. Alpha.3 also records the native skip-confirmation getter's original return, numeric action and delegate class if its ABI matches, and the native PUUserTransformView maximum-zoom getter. It never changes either return. No raw alert titles/messages, photos, filenames, album names or raw stack addresses are recorded. Metadata includes class names, method selectors, numeric action styles and zoom values. Logs stay local; there is no network code.

The app may use a presentation path not intercepted here, or omit symbols. No event is not proof that a feature is absent. See [VALIDATION.md](VALIDATION.md).

## Disable/rollback

Set DiagnosticsEnabled=false in /var/mobile/Library/Preferences/com.allukardh.snapvela.plist and restart Photos if that preference is accessible to the process; otherwise disable injection/uninstall in the package manager. Remove the cached diagnostic file if desired. No album contents are modified by the tweak.

## Build

    make clean package THEOS_PACKAGE_SCHEME=rootless
    make clean package THEOS_PACKAGE_SCHEME=roothide

Use https://github.com/roothide/theos for the dual build. Each release includes both independent .deb packages; see [RELEASING.md](../../RELEASING.md).

### Offline comparison (developer machine)

```sh
python3 tools/analyze_diagnostics.py --normal normal.log --permanent permanent.log
```

The helper does not modify the phone, and synthetic test results are not device evidence.
