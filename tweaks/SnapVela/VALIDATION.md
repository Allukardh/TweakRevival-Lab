# SnapVela validation matrix

Target: iPhone 15 Pro Max / iOS 17.3.1 / Relaxin + RootHide. No device tests of SnapVela are confirmed as of 2026-12-03.

| Phase | Check | Status |
| --- | --- | --- |
| alpha.1 | Rootless and RootHide compile/package | CI passed, no device verification |
| alpha.2 | Both package architectures | CI passed; publication failed with HTTP 403; superseded |
| alpha.3 | Both package architectures and prerelease | [CI passed](https://github.com/Allukardh/TweakRevival-Lab/actions/runs/47105634495); both assets and SHA-256 manifest published |
| alpha.3 | Install / process injection | Untested |
| alpha.3 | Normal single-photo delete alert, cancel | Untested |
| alpha.3 | Multiple photos, video delete alerts, cancel | Untested |
| alpha.3 | Recently Deleted permanent-delete alert, cancel | Untested |
| alpha.3 | Capture presenter class and action shape | Untested |
| alpha.3 | Capture loaded Photos runtime class/selector names | Untested |
| alpha.3 | Private deletion getter ABI and original return/action/delegate | Untested |
| alpha.3 | Native zoom getter ABI and original limit | Untested |
| alpha.3 | Pinch zoom: identify viewer scroll class/delegate | Untested |
| alpha.3 | Native zoom and deletion behavior unchanged | Untested |
| alpha.3 | Local log creation and retrieval | Untested |
| alpha.3 | Uninstall / injection disabled | Untested |
| future | Exact, verified normal deletion path | Blocked by device evidence |
| future | Recoverable deletion and iCloud sync validation | Blocked |
| future | Independently verified zoom modification | Blocked |

No behavior-changing code in alpha.3. Preserve confirmation in Recently Deleted, shared albums and unknown contexts. Future active builds require positive context identification rather than text-only heuristics. Never infer a verified feature from successful compilation.

Use separate `normal.log` and `permanent.log` captures (cancel prompts), plus separate optional shared/video/batch sessions. Compare delegate class and native action together; an overlap or missing data blocks enabling skip-delete. Distinct observations are not, by themselves, proof of safety.
