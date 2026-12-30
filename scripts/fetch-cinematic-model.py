#!/usr/bin/env python3
"""Download only the pinned, Apache-2.0 Depth Anything V2 Small Core ML model."""
import hashlib
import pathlib
import sys
import urllib.request

REVISION = "cfef6f6f2a70783dedc0bfae40cecbc2052285d3"
BASE = f"https://huggingface.co/apple/coreml-depth-anything-v2-small/resolve/{REVISION}/"
PACKAGE = "DepthAnythingV2SmallF16.mlpackage"
FILES = {
    "Manifest.json": (617, "2883ae290c48fe916dc5ececac03a7d847fa277165a49ef5652fa1d2b9cb55f7"),
    "Data/com.apple.CoreML/model.mlmodel": (399433, "44ac97a3efcfd52113183fb2862ff59cd0368e9ec2e30a90a54980dd11407042"),
    "Data/com.apple.CoreML/weights/weight.bin": (49419072, "fa60d9b6a155734f59029ebb882fd54e549bfaee3539c1a9cbd2cbbab64a0fed"),
}

def valid(path, size, digest):
    if not path.is_file() or path.stat().st_size != size:
        return False
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest() == digest

def main(folder):
    pkg = pathlib.Path(folder) / PACKAGE
    for name, (size, digest) in FILES.items():
        dest = pkg / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not valid(dest, size, digest):
            temp = dest.with_name(dest.name + ".part")
            try:
                with urllib.request.urlopen(BASE + PACKAGE + "/" + name, timeout=90) as response, temp.open("wb") as out:
                    remaining = size
                    while remaining:
                        chunk = response.read(min(1024 * 1024, remaining))
                        if not chunk:
                            raise IOError(f"Truncated model file: {name}")
                        out.write(chunk)
                        remaining -= len(chunk)
                    if response.read(1):
                        raise IOError(f"Unexpected size for {name}")
                if not valid(temp, size, digest):
                    raise IOError(f"Hash mismatch for {name}")
                temp.replace(dest)
            finally:
                temp.unlink(missing_ok=True)
        print(f"Verified {name}: {size} bytes")
    return pkg

if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: fetch-cinematic-model.py OUTPUT_DIR")
    print(main(sys.argv[1]))
