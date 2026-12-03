"""Static diagnostic contracts; no device behavior claims."""
import pathlib
import plistlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
DIR = ROOT / "tweaks" / "SnapVela"
SOURCE = (DIR / "Tweak.xm").read_text()
WORKFLOW = (ROOT / ".github" / "workflows" / "build.yml").read_text()

class Contract(unittest.TestCase):
    def test_observation_only(self):
        for term in ("deleteAssets:", "performChanges:", "originalHandler(", "objc_setAssociatedObject",
                     "SkipConfirmation\"", "ExtendedZoom", "actionWithTitle:"):
            self.assertNotIn(term, SOURCE)
        self.assertIn("%orig(controller, animated, completion);", SOURCE)
        self.assertIn("%orig(scale);", SOURCE)
        self.assertIn("%orig(scale, animated);", SOURCE)

    def test_targeted_probes_preserve_native_returns(self):
        self.assertIn("bool original = %orig;", SOURCE)
        self.assertIn("double original = %orig;", SOURCE)
        self.assertEqual(SOURCE.count("return original;"), 2)
        self.assertIn('SVMethodMatches(cls, sel_registerName("shouldSkipDeleteConfirmation"), "B", 2, NULL)', SOURCE)
        self.assertIn('SVMethodMatches(cls, sel_registerName("_preferredMaximumZoomScale"), "d", 2, NULL)', SOURCE)
        self.assertNotIn("setShouldSkipDeleteConfirmation:", SOURCE)

    def test_no_user_text_or_network(self):
        for term in ("alert.title", "alert.message", "a.title", "NSURLSession", "UIImageJPEGRepresentation"):
            self.assertNotIn(term, SOURCE)

    def test_log_bounds_and_filter(self):
        self.assertIn("128 * 1024", SOURCE)
        self.assertIn("SVEventLimit = 256", SOURCE)
        self.assertIn("com.apple.mobileslideshow", SOURCE)
        self.assertIn("com.apple.mobileslideshow", (DIR / "SnapVela.plist").read_text())

    def test_preference_defaults(self):
        with (DIR / "settings.example.plist").open("rb") as f:
            self.assertEqual(plistlib.load(f), {"DiagnosticsEnabled": True})

    def test_release_requires_two_variants(self):
        self.assertIn("scheme: [rootless, roothide]", WORKFLOW)
        self.assertIn("needs: [contract, build]", WORKFLOW)
        self.assertIn("iphoneos-arm64e", WORKFLOW)
        self.assertIn("iphoneos-arm64", WORKFLOW)
        self.assertIn("sha256sum", WORKFLOW)

if __name__ == "__main__":
    unittest.main()
