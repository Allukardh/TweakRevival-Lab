# AppSync Unified — RootHide build validation

The `appsync-roothide` branch builds the pinned RootHide fork without modifying upstream source.

## Validation gates

1. Confirm the GitHub-hosted macOS runner is Apple Silicon (`arm64`).
2. Build with RootHide Theos and `THEOS_PACKAGE_SCHEME=roothide`.
3. Inspect the generated Debian package metadata rather than assuming its architecture filename.
4. Confirm the package contains the AppSync Unified installation and FrontBoard components.
5. Publish the `.deb` as the `AppSync-Unified-RootHide-iOS17` workflow artifact only after all checks pass.

A successful CI build validates packaging, not runtime behavior on a device. Device installation should remain a separate, deliberate step.
