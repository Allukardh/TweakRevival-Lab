# SnapVela validation matrix

Target: iPhone 15 Pro Max / iOS 17.3.1 / Relaxin + RootHide. No device tests of SnapVela are confirmed as of 2026-12-03.

| Phase | Check | Status |
| --- | --- | --- |
| alpha.1 | Rootless and RootHide compile/package | CI passed, no device verification |
| alpha.2 | Both package architectures | Pending new CI |
| alpha.2 | Install / process injection | Untested |
| alpha.2 | Normal single-photo delete alert, cancel | Untested |
| alpha.2 | Multiple photos, video delete alerts, cancel | Untested |
| alpha.2 | Recently Deleted permanent-delete alert, cancel | Untested |
| alpha.2 | Capture presenter class and action shape | Untested |
| alpha.2 | Capture loaded Photos runtime class/selector names | Untested |
| alpha.2 | Pinch zoom: identify viewer scroll class/delegate | Untested |
| alpha.2 | Native zoom and deletion behavior unchanged | Untested |
| alpha.2 | Local log creation and retrieval | Untested |
| alpha.2 | Uninstall / injection disabled | Untested |
| future | Exact, verified normal deletion path | Blocked by device evidence |
| future | Recoverable deletion and iCloud sync validation | Blocked |
| future | Independently verified zoom modification | Blocked |

No behavior-changing code in alpha.2. Preserve confirmation in Recently Deleted, shared albums and unknown contexts. Future active builds require positive context identification rather than text-only heuristics. Never infer a verified feature from successful compilation.
