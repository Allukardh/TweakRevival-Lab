# AppSync Unified — RootHide build

This lab entry builds the RootHide-specific AppSync Unified fork for the maintainer's
iPhone 15 Pro Max on iOS 17.3.1.

## Source and provenance

- Upstream fork: https://github.com/ElliotCHEN37/AppSync-Roothide
- Pinned source commit: `89ac60929047cd6efe679e69adc036aa501adde7`
- Original project license: GNU GPL v3 (see the upstream `LICENSE`).
- The source is included as a Git submodule at `vendor/AppSync-Roothide`; it is not
  rewritten or represented as an original lab tweak.

## Build

The dedicated GitHub Actions workflow installs RootHide's Theos fork and builds
only the RootHide package:

```sh
cd vendor/AppSync-Roothide
make clean
make package THEOS_PACKAGE_SCHEME=roothide FINALPACKAGE=1
```

Expected package: `ai.akemi.appsyncunified_116.0_iphoneos-arm64e.deb`.

The workflow validates package identifier, version, architecture and the presence
of both AppSync dynamic libraries, then publishes the DEB as a downloadable
GitHub Actions artifact.

## Scope and validation

This is a reproducible build of the pinned upstream RootHide fork, not a newly
written tweak. CI compilation and package inspection do not prove runtime
compatibility. The package metadata declares support through iOS 18.2; iOS 17.3.1
is within that declared range. Install only after reviewing the generated package
and its dependency/conflict metadata on the target jailbreak.
