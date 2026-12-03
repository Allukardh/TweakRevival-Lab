# START_HERE — TweakRevival-Lab

## Standing requirements
- Public collection of independent original tweaks; do not redistribute other developers' binaries or source without license.
- Every published version includes both Rootless (iphoneos-arm64) and RootHide (iphoneos-arm64e) packages from CI.
- Prefer autonomous research, implementation and CI fixes; request the maintainer's device interaction only when evidence cannot be collected remotely. Do not claim that CI proves runtime behavior.

## Current project: SnapVela
Target iPhone 15 Pro Max, iOS 17.3.1, Relaxin + RootHide. Goal: remove redundant normal deletion confirmation, while preserving Recently Deleted, and independently extend full-screen photo zoom. Never skip permanent deletion.

Prior evidence: Snail's PhotoSkipDelAndInfiniteZoom rootless zoom worked; skip-delete did not. Alpha.1 compiled and was released on 2026-10-20, but was not tested on the target device. Its text-driven deletion detection is insufficient. Alpha.2 and alpha.3 are observation-only. Alpha.3 adds targeted probes and is the intended device investigation build. [Alpha.3 release](https://github.com/Allukardh/TweakRevival-Lab/releases/tag/snapvela-v0.1.0-alpha.3) published both packages and SHA-256 manifest; [CI 47105634495](https://github.com/Allukardh/TweakRevival-Lab/actions/runs/47105634495) passed. Alpha.2 built both packages but release job hit HTTP 403; do not rerun obsolete alpha.2.

New public reference: iTweakerDev's SkipPhotosDelConfirm 1.0.0, published 2026-11-24, claims iOS 14–18 or 15–18 depending on listing: https://itweakerdev.yourepo.com/pack/skipphotosdelconfirm and https://itweakerdev.yourepo.com/pack/skipphotosdelconfirm1 . No source, RootHide compatibility or recovery behavior verified. It is not our implementation.

## Targeted evidence
See [RESEARCH.md](tweaks/SnapVela/RESEARCH.md) for iOS 17.0.3 private header evidence and the candidate methods. Alpha.3 observes only the original getter returns after checking their ABI; it cannot change a deletion or zoom.

## Next action
Offline inspection of the Snail mirror confirmed selector/class strings for the old PU deletion controller and the zoom setter. Native iOS 17.0.3 headers separate Trash, TrashNoConfirm, Delete and Expunge performers. See RESEARCH.md for exact links and hashes. No enum mapping is asserted.

**Next actual dependency: device evidence.** Install alpha.3 RootHide on the target phone, then collect separate `normal.log` and `permanent.log` sessions (cancel prompts) using the procedure in [SnapVela README](tweaks/SnapVela/README.md). Use `python3 tools/analyze_diagnostics.py --normal normal.log --permanent permanent.log` to compare observations. Analyze actual class/selector evidence and context before implementing a targeted hook. Verify actual zoom class/delegate before modifying the zoom limit. Update issues #1 and #2 and the [validation matrix](tweaks/SnapVela/VALIDATION.md). Do not activate alpha.1 on valuable media.

## CI
See [RELEASING.md](RELEASING.md). Retain both schemes, separate artifacts, version/architecture assertions and prerelease labeling.
