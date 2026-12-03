# SnapVela research — 2026-12-03

## Evidence from historical and iOS 17 headers

- [iOS 16.5 SDK PhotosUI symbol stub](https://github.com/theos/sdks/blob/0222fd5413cf4b9af096f37b4621afa2688572f7/iPhoneOS16.5.sdk/System/Library/Frameworks/PhotosUI.framework/PhotosUI.tbd) includes the older `PUDeletePhotosActionController` and `PUUserTransformView`.
- [MTACS iOS 17.0.3 header dump README](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/README.md) identifies the source OS. This is a third-party class dump, not Apple's public API or proof of 17.3.1 runtime behavior.
- [PXPhotoKitDeletePhotosActionController (PhotosUICore)](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitDeletePhotosActionController.h): BOOL-compatible C++ bool getter `shouldSkipDeleteConfirmation`; scalar `action` (long long); `delegate`; native perform/confirmation lifecycle. This suggests a native control point for the feature, rather than invoking UIKit callbacks. **Action enum semantics are not established; never force true for every action.**
- [PUUserTransformView (PhotosUIPrivate)](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUIPrivate.framework/PUUserTransformView.h): double getter `_preferredMaximumZoomScale`, matching setter and internal zoom-state update methods. A class-specific getter may be preferable to global scroll view modifications, but the full-screen viewer context must be identified (the class is reused elsewhere, including wallpaper editing).

The difference in class/framework names between historical sources and the iOS 17 dump is a **plausible explanation** for the reported failure of the old tweak's delete feature. The following binary inspection corroborates the hypothesis; selector/class strings alone are not proof of the exact runtime call graph.

## New independent public tweaks

On 2026-11-24/25, iTweakerDev posted free SkipPhotosDelConfirm and PhotosInfiniteZoom 1.0.0 packages, claiming iOS 14–18 or 15–18 depending on distribution:
- https://itweakerdev.yourepo.com/pack/skipphotosdelconfirm
- https://itweakerdev.yourepo.com/pack/skipphotosdelconfirm1
- https://itweakerdev.yourepo.com/pack/photosinfinitezoom
- https://itweakerdev.yourepo.com/pack/photosinfinitezoom1

No source or device verification of RootHide support and recoverable deletion was established. These are independent alternatives, not code dependencies.

## Alpha.3 probe strategy

1. Runtime-check class and method encodings before any hook. If absent or incompatible, skip that probe. Try discovery at Photos startup and later modal/zoom events.
2. Observe the original deletion getter return, its numeric action and delegate class (read-only signature-checked getters), and class-only stack symbols. Preserve original value.
3. Observe the original zoom getter value, native scroll context and class-only stack symbols. Preserve original value.
4. Correlate results with the **normal deletion**, permanent-deletion and viewer test contexts, without confirming destructive actions. If action/selector is shared, find additional positive context evidence before enabling a bypass. No guessed numeric enum.
5. Once verified, implement two independent narrowly scoped opt-in features and test on disposable media. Keep permanent delete confirmation intact. Do not alter PhotoKit data directly.

All evidence is recorded as references, not copied third-party code.

## Original Snail package: static symbol inspection (2026-12-03)

Inspected [third-party mirror at immutable commit](https://github.com/Lengran1992/repo/blob/721488eb4c397d73f663fcae4b33861060fb282e/debs/com.snail.photoskipdelandinfinitezoom.rootless_0.0.1_iphoneos-arm64.deb); it identifies itself as Snail's `com.snail.photoskipdelandinfinitezoom.rootless` 0.0.1. This is a mirrored package, not an independently authenticated official release.

- Size: 4,372 bytes.
- Git blob SHA-1: `a9c3aa0545ee9a2f56b360904c75f93a486ce20c`.
- SHA-256: `d50ceeae5f544208de2db2e8c971c3abd78fe964a2ddf7fad10366ea672d15d2`.
- Payload: one fat Mach-O dylib (armv7, arm64, arm64e), Photos-only filter.
- Inspection with `dpkg-deb -I`, `dpkg-deb -x`, `file` and `strings -a` revealed `PUDeletePhotosActionController`, `shouldSkipDeleteConfirmation`, `PUUserTransformView`, `_setPreferredMaximumZoomScale:`, and `MSHookMessageEx`. No third-party executable was run, no binary or implementation is included in this repo.

This materially strengthens the class migration hypothesis and identifies the zoom **setter** as an alternative to the getter already probed in alpha.3. Runtime testing is still required.

## Native performer separation in the iOS 17.0.3 dump

All are in PhotosUICore. Each destructive performer below has a distinct class, even though multiple classes share a base and a generic confirmation controller.

| Class | Evidence / interpretation |
| --- | --- |
| [PXPhotoKitTrashAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitTrashAssetActionPerformer.h) | Subclass of destructive performer, declares `destructivePhotosAction`. Candidate for recoverable trash. |
| [PXPhotoKitTrashNoConfirmAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitTrashNoConfirmAssetActionPerformer.h) | Subclass of Trash performer, declares `shouldSkipUserConfirmation` and `destructivePhotosAction`. Native no-confirm trash variant exists; numeric values and behavior not proven. |
| [PXPhotoKitDeleteAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitDeleteAssetActionPerformer.h) | Separate destructive performer. Treat as ambiguous, not automatically safe. |
| [PXPhotoKitExpungeAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitExpungeAssetActionPerformer.h) | Separate destructive performer; never bypass. |
| [PXPhotoKitRemoveAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitRemoveAssetActionPerformer.h) | Distinct asset action performer; do not bypass. |
| [PXPhotoKitAssetActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitAssetActionPerformer.h) | Declares `shouldSkipUserConfirmation`; generic base unsuitable for unscoped override. |
| [PXPhotoKitDestructiveActionPerformer](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitDestructiveActionPerformer.h) | Conforms to deletion controller delegate protocol, suggesting the delegate is a useful discriminator. |

**Design rule:** prefer a verified native trash-only path. Do not infer that a class name or a numeric action alone proves recoverability. Require actual labeled iOS 17.3.1 observations and real disposable-media recovery validation. Unknown, delete, expunge, remove and shared contexts remain native. The first on-device test must preserve all confirmations.

## Offline comparison helper

`tools/analyze_diagnostics.py` summarizes alpha.3's technical event format and compares labeled normal versus permanent-delete sessions. It recognizes class names and numeric action/delegate tuples, warns on overlapping contexts or missing probes, and never asserts that a bypass is safe. The tests use synthetic logs only.
