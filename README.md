# Tenacity 1.3.5 for macOS 27 (arm64)

Stock 1.3.5 (wxWidgets 3.3.1) aborts at startup on macOS 27: `wxNSColorRefData::GetCGColor()` sends `-CGColor` to a `CGColorRef`.
This rebuilds Tenacity 1.3.5 against wxWidgets 3.4.0, which doesn't crash.

    ./build.sh        # Homebrew required, ~30 min; output: $TN_WORK/final/Tenacity.app (default /tmp/tn-build)

`bundle.py` copies the non-system dylibs into `Contents/Frameworks` and rewrites install names.
SoundTouch, portsmf and SBSMS 2.3.0 are built from source (not in Homebrew).
