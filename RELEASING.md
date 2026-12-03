# Release policy

Each project gets a namespaced tag and separate CI job. Every release must provide Rootless (iphoneos-arm64), RootHide (iphoneos-arm64e), checksums and accurate release notes. Never treat build success as runtime validation.

For SnapVela, update control version, CHANGELOG and RELEASE_NOTES; after CI succeeds push a tag matching the package version (e.g. `snapvela-v0.1.0-alpha.3` for `0.1.0~alpha3`). The workflow validates architectures and package version and publishes a prerelease only after both variants and static tests pass.

The explicit one-time main commit `release(snapvela): alpha.2 diagnostic` creates the diagnostic alpha.2 tag/release through Actions; subsequent releases should use namespaced tags. PRs and ordinary main pushes do not have release-write permission.
