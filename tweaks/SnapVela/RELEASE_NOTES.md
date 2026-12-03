# SnapVela 0.1.0-alpha.2 — diagnostic-only

This **supersedes alpha.1 for testing**. Both Rootless and RootHide builds are provided. Neither build skips confirmation or changes zoom in this release.

- Removed the text-based automatic delete handler from alpha.1; its safety and compatibility were not established.
- Added local, size-limited diagnostics for modal presenters, alert action shapes, Photos runtime class/selector names, and zoom view hierarchy.
- Diagnostics enabled by default; no changes to settings needed for the first test.
- Logs contain technical metadata only (no photos, alert text, filenames, album names, or network upload).
- Old alpha.1 preference flags cannot activate any deletion or zoom behavior.

[Device test and log retrieval](https://github.com/Allukardh/TweakRevival-Lab/tree/main/tweaks/SnapVela) · [Validation matrix](https://github.com/Allukardh/TweakRevival-Lab/blob/main/tweaks/SnapVela/VALIDATION.md)

This is a diagnostic prerelease, not an operational fix. iOS 17.3.1 device testing remains pending.
