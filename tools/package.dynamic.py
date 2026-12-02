"""Builds the sideload zip. Only files the Roku uses go in the package."""
import hashlib
import os
import re
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXCLUDED_IMAGES = (".svg", ".gif")
LOGO_FOLDER = os.path.join(ROOT, "images", "logos")
LOGO_IDS = sorted(os.path.splitext(name)[0] for name in os.listdir(LOGO_FOLDER)
                  if name.lower().endswith(".png")) if os.path.isdir(LOGO_FOLDER) else []
# Preserve the original 19-channel half-icon test selection across lineup changes.
HALF_LOGO_IDS = {
    "come-on-down", "daily-dread", "fallout-shelter", "graveyard-shift",
    "happy-trees", "homeroom", "kersplat", "late-nite-local", "library-card",
    "meddling-kids", "open-mic", "ovatv", "radio-active-tv", "robot-roll-call",
    "rubber-hose", "signpost", "syndicate", "unpaid-programming", "waku-waku",
}
# First 19 current lineup channels by dial order for a bundled-vs-fallback test.
MIXED_LOGO_IDS = {
    "holiday-spirit", "saturday-morning", "primetime", "syndicate",
    "late-nite-local", "happy-trees", "computer-chronicles", "open-mic",
    "library-card", "nature-preserve", "unpaid-programming", "radio-active-tv",
    "orange-soda", "latchkey-tv", "kersplat", "final-frontier",
    "rocket-punch", "ovatv", "toonertia",
}


def version():
    manifest = open(os.path.join(ROOT, "manifest"), encoding="utf-8").read()
    major = re.search(r"major_version=(\d+)", manifest).group(1)
    minor = re.search(r"minor_version=(\d+)", manifest).group(1)
    build = re.search(r"build_version=(\d+)", manifest)
    patch = int(build.group(1)) if build else 0
    # Keep the established 1.x names (1.0 rather than 1.0.0), and use the
    # full semantic version for the 2.0 major release and later.
    if patch > 0 or int(major) >= 2:
        return f"{major}.{minor}.{patch}"
    return f"{major}.{minor}"


def package_files(logo_mode="none"):
    yield "manifest"
    for folder in ("source", "components", "images"):
        for directory, _, names in sorted(os.walk(os.path.join(ROOT, folder))):
            for name in sorted(names):
                path = os.path.join(directory, name)
                relative = os.path.relpath(path, ROOT).replace(os.sep, "/")
                if relative.startswith("images/logos/") and name.lower().endswith(".png"):
                    logo_id = os.path.splitext(name)[0]
                    if logo_mode == "none" or (logo_mode == "half" and logo_id not in HALF_LOGO_IDS) or (logo_mode == "mixed" and logo_id not in MIXED_LOGO_IDS):
                        continue
                if not name.lower().endswith(EXCLUDED_IMAGES):
                    yield relative


def write_checksum(path):
    digest = hashlib.sha256(open(path, "rb").read()).hexdigest()
    with open(path + ".sha256", "w", encoding="ascii", newline="\n") as sidecar:
        sidecar.write(f"{digest}  {os.path.basename(path)}\n")
    return digest


def main(mode="none"):
    if mode not in {"none", "half", "mixed"}:
        raise SystemExit("usage: package.dynamic.py [none|half|mixed]")
    os.makedirs(os.path.join(ROOT, "releases"), exist_ok=True)
    suffix = {"none": "no-icons-test", "half": "half-icons-test", "mixed": "mixed-icons-test"}[mode]
    output = os.path.join(ROOT, "releases", f"spelunkr-tv-guide-v{version()}-{suffix}-roku.zip")
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in package_files(mode):
            archive.write(os.path.join(ROOT, path), path)
    with zipfile.ZipFile(output) as archive:
        assert archive.testzip() is None
    digest = write_checksum(output)
    print(output, os.path.getsize(output), "bytes")
    print("SHA256", digest)
    return output


if __name__ == "__main__":
    import sys
    main(sys.argv[1] if len(sys.argv) > 1 else "none")
