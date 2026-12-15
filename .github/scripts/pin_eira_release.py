"""Generate the build hook's release manifest from built Eira binaries."""

import argparse
import hashlib
import json
from pathlib import Path
import re


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("revision")
    parser.add_argument("asset_directory", type=Path)
    parser.add_argument("manifest", type=Path)
    args = parser.parse_args()

    if not re.fullmatch(r"native-v[0-9]+\.[0-9]+\.[0-9]+", args.tag):
        parser.error("Expected a tag such as native-v0.1.0.")
    if not re.fullmatch(r"[0-9a-f]{40}", args.revision):
        parser.error("Expected a full Eira commit SHA.")

    hashes = {}
    for name in (
        "eira_ffi.dll",
        "libeira_ffi-linux-x86_64.so",
        "libeira_ffi-linux-aarch64.so",
        "libeira_ffi-arm64-v8a.so",
        "libeira_ffi-armeabi-v7a.so",
        "libeira_ffi-x86_64.so",
    ):
        with (args.asset_directory / name).open("rb") as binary:
            hashes[name] = hashlib.file_digest(binary, "sha256").hexdigest()

    manifest = {"releaseTag": args.tag, "revision": args.revision, "sha256": hashes}
    if args.manifest.exists():
        current = json.loads(args.manifest.read_text(encoding="utf-8"))
        if current["releaseTag"] == args.tag and current != manifest:
            parser.error("The pinned tag has different hashes. Publish a new Eira tag.")

    args.manifest.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
