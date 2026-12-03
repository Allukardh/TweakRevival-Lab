#!/usr/bin/env python3
"""Offline SnapVela alpha.3 diagnostic comparison; never authorizes bypass."""
import argparse
import json
import pathlib
import re
import sys

DELETE = re.compile(r"^target delete getter original=([01]) action=(-?\d+|unknown) delegate=([A-Za-z0-9_.$]+|unknown) stack=")
ZOOM = re.compile(r"^target zoom getter class=([A-Za-z0-9_.$]+) nativeMax=(-?\d+(?:\.\d+)?) stack=")
START = re.compile(r"^SnapVela alpha\.3 observation-only iOS=([0-9.]+)$")
TRASH = "PXPhotoKitTrashAssetActionPerformer"
NO_CONFIRM = "PXPhotoKitTrashNoConfirmAssetActionPerformer"
MAX_BYTES = 128 * 1024

def parse(text):
    """Summarize only structured technical fields; do not echo raw lines."""
    rows = set()
    zoom = set()
    versions = set()
    installed = set()
    mismatch = set()
    for raw in text.splitlines():
        line = raw.strip()
        if "[SnapVela] " in line:
            line = line.split("[SnapVela] ", 1)[1].strip()
        if m := DELETE.match(line):
            rows.add((m[1] == "1", int(m[2]) if m[2] != "unknown" else None, m[3]))
        elif m := ZOOM.match(line):
            zoom.add((m[1], float(m[2])))
        elif m := START.match(line):
            versions.add(m[1])
        elif line.startswith("target delete probe installed"):
            installed.add("delete")
        elif line.startswith("target zoom probe installed"):
            installed.add("zoom")
        elif line.startswith("target delete probe not installed: ABI mismatch"):
            mismatch.add("delete")
        elif line.startswith("target zoom probe not installed: ABI mismatch"):
            mismatch.add("zoom")
    return {
        "ios_versions": sorted(versions),
        "installed_probes": sorted(installed),
        "abi_mismatches": sorted(mismatch),
        "deletion_observations": [
            {"native_skip": b, "action": a, "delegate": d}
            for b, a, d in sorted(rows, key=lambda t: (t[2], str(t[1]), t[0]))
        ],
        "zoom_observations": [
            {"class": c, "native_max": v} for c, v in sorted(zoom)
        ],
    }

def compare(normal, permanent):
    """Fail closed on missing/overlapping evidence; never emit allowlists."""
    def pairs(report):
        return {(x["action"], x["delegate"]) for x in report["deletion_observations"]
                if x["action"] is not None and x["delegate"] not in ("unknown", "none")}
    n, p = pairs(normal), pairs(permanent)
    overlap = n & p
    warnings = []
    if not n or not p:
        warnings.append("missing comparable getter events in one or both sessions")
    if normal["ios_versions"] != ["17.3.1"] or permanent["ios_versions"] != ["17.3.1"]:
        warnings.append("both sessions must independently identify target iOS 17.3.1")
    if overlap:
        warnings.append("normal and permanent sessions share action/delegate pairs")
    if n and not any(d in (TRASH, NO_CONFIRM) for _, d in n):
        warnings.append("normal session does not identify an exact native trash delegate")
    if any(d in (TRASH, NO_CONFIRM) for _, d in p):
        warnings.append("permanent session also reports a native trash delegate")
    if any(report["abi_mismatches"] for report in (normal, permanent)):
        warnings.append("one or more private probes reported an ABI mismatch")
    return {
        "normal": normal,
        "permanent": permanent,
        "overlap": [{"action": a, "delegate": d} for a, d in sorted(overlap)],
        "warnings": warnings,
        "assessment": "incomplete_or_conflicting_evidence" if warnings else "distinct_observations_require_runtime_validation",
        "bypass_authorized": False,
    }

def load(path):
    with pathlib.Path(path).open("rb") as handle:
        data = handle.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise ValueError("diagnostic input exceeds alpha.3 local file limit")
    return parse(data.decode("utf-8", errors="replace"))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--normal", required=True, help="normal-delete session log")
    p.add_argument("--permanent", required=True, help="permanent-delete session log")
    args = p.parse_args()
    try:
        report = compare(load(args.normal), load(args.permanent))
    except (OSError, ValueError) as exc:
        print("Cannot read diagnostic files: " + str(exc), file=sys.stderr)
        return 2
    print(json.dumps(report, indent=2))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
