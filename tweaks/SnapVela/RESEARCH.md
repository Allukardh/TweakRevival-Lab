# SnapVela research — 2026-12-03

## Evidence from historical and iOS 17 headers

- [iOS 16.5 SDK PhotosUI symbol stub](https://github.com/theos/sdks/blob/0222fd5413cf4b9af096f37b4621afa2688572f7/iPhoneOS16.5.sdk/System/Library/Frameworks/PhotosUI.framework/PhotosUI.tbd) includes the older `PUDeletePhotosActionController` and `PUUserTransformView`.
- [MTACS iOS 17.0.3 header dump README](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/README.md) identifies the source OS. This is a third-party class dump, not Apple's public API or proof of 17.3.1 runtime behavior.
- [PXPhotoKitDeletePhotosActionController (PhotosUICore)](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUICore.framework/PXPhotoKitDeletePhotosActionController.h): BOOL-compatible C++ bool getter `shouldSkipDeleteConfirmation`; scalar `action` (long long); `delegate`; native perform/confirmation lifecycle. This suggests a native control point for the feature, rather than invoking UIKit callbacks. **Action enum semantics are not established; never force true for every action.**
- [PUUserTransformView (PhotosUIPrivate)](https://github.com/MTACS/iOS-17-Runtime-Headers/blob/d1d960dfaa4107765dd7fcf891e4967c0930d5fd/PrivateFrameworks/PhotosUIPrivate.framework/PUUserTransformView.h): double getter `_preferredMaximumZoomScale`, matching setter and internal zoom-state update methods. A class-specific getter may be preferable to global scroll view modifications, but the full-screen viewer context must be identified (the class is reused elsewhere, including wallpaper editing).

The difference in class/framework names between historical sources and the iOS 17 dump is a **plausible explanation** for the reported failure of the old tweak's delete feature. It does not establish which method that tweak hooked.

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
