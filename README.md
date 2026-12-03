# TweakRevival-Lab

Public clean-room lab for fixing and modernizing iOS jailbreak tweaks. [START_HERE](START_HERE.md) records current project state and development rules.

## Projects

**[SnapVela](tweaks/SnapVela/)** — original tweak for recoverable photo deletion confirmation and extended zoom in Photos. Alpha.3 is the targeted diagnostic-only build; alpha.1 is superseded for testing. No functional compatibility claim yet.

## Release policy

Every tweak release requires independent Rootless and RootHide .deb files, architecture/version checks and CI. SnapVela uses namespaced `snapvela-v*` tags to avoid version collisions with future projects. Experimental releases are not stable releases. See [RELEASING.md](RELEASING.md).

## License

MIT for original source. No third-party binary or unlicensed source included.
