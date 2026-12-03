# SnapVela 0.1.0-alpha.3 — targeted diagnostic-only

This supersedes alpha.1/alpha.2 for device investigation. Both Rootless and RootHide builds are provided. **Neither confirmation nor zoom is changed.**

- Based on publicly available iOS 17.0.3 runtime headers, add ABI-checked observation of the original `PXPhotoKitDeletePhotosActionController.shouldSkipDeleteConfirmation` and `PUUserTransformView._preferredMaximumZoomScale` returns.
- For the deletion getter, record the numeric action and delegate class if their read-only getter signatures match. No action is invoked or modified.
- Preserve all alpha.2 privacy and log-size restrictions; no photo data, user text or networking.
- Missing class or ABI mismatch leaves the original path intact.
- No preference changes are needed for initial diagnostics.

[Research evidence](https://github.com/Allukardh/TweakRevival-Lab/blob/main/tweaks/SnapVela/RESEARCH.md) · [Device test](https://github.com/Allukardh/TweakRevival-Lab/tree/main/tweaks/SnapVela) · [Validation matrix](https://github.com/Allukardh/TweakRevival-Lab/blob/main/tweaks/SnapVela/VALIDATION.md)

CI verifies compilation and packaging only. The target iOS 17.3.1 behavior is not yet verified.
