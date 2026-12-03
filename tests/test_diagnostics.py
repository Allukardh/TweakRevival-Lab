"""Synthetic tests of the offline parser; not an iOS test."""
import importlib.util
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("analyze_diagnostics", ROOT / "tools" / "analyze_diagnostics.py")
A = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(A)
START = "SnapVela alpha.3 observation-only iOS=17.3.1\n"

def sample(delegate, action):
    return A.parse(START + f"target delete getter original=0 action={action} delegate={delegate} stack=unavailable\n")

class DiagnosticsTest(unittest.TestCase):
    def test_distinct_synthetic_cases_never_authorize(self):
        # Arbitrary fixture numbers: not Apple's action enum.
        result = A.compare(sample(A.TRASH, 101), sample("PXPhotoKitExpungeAssetActionPerformer", 202))
        self.assertEqual(result["assessment"], "distinct_observations_require_runtime_validation")
        self.assertFalse(result["bypass_authorized"])

    def test_same_context_blocks(self):
        one = sample(A.TRASH, 101)
        result = A.compare(one, one)
        self.assertTrue(result["overlap"])
        self.assertTrue(result["warnings"])
        self.assertFalse(result["bypass_authorized"])

    def test_missing_context_blocks(self):
        result = A.compare(A.parse(START), sample("PXPhotoKitExpungeAssetActionPerformer", 202))
        self.assertTrue(result["warnings"])
        self.assertFalse(result["bypass_authorized"])

    def test_unknown_values_and_privacy(self):
        report = A.parse(START + "target delete getter original=0 action=unknown delegate=unknown stack=unavailable\n"
                         "irrelevant user text must not be echoed\n"
                         "target zoom getter class=PUUserTransformView nativeMax=4.000 stack=unavailable\n")
        self.assertIsNone(report["deletion_observations"][0]["action"])
        self.assertEqual(report["zoom_observations"][0]["native_max"], 4.0)
        self.assertNotIn("irrelevant user text", str(report))

    def test_wrong_ios_and_abi(self):
        report = A.parse("SnapVela alpha.3 observation-only iOS=17.0.3\n"
                         "target delete probe not installed: ABI mismatch\n")
        result = A.compare(report, report)
        self.assertTrue(result["warnings"])
        self.assertFalse(result["bypass_authorized"])

    def test_console_prefix(self):
        report = A.parse("[SnapVela] " + START)
        self.assertEqual(report["ios_versions"], ["17.3.1"])

if __name__ == "__main__":
    unittest.main()
