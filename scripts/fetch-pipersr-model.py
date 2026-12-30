#!/usr/bin/env python3
"""Download only the licensed, pinned PiperSR video weights; no upstream code."""
import hashlib
import json
import pathlib
import sys
import urllib.request

REVISION = "7bc566a63a11ae63f71b90d57f3c4280802ce444"
MODEL = "PiperSR_2x_video_720p.mlpackage"
BASE = f"https://huggingface.co/ToolPiper/PiperSR-2x/resolve/{REVISION}/{MODEL}/"
FILES = {
    "Manifest.json": None,
    "Data/com.apple.CoreML/model.mlmodel": "5db1b32bb9fb02a2feebb724a59b44b53dc2024e45aec1734482b7dd97d1b7a5",
    "Data/com.apple.CoreML/weights/weight.bin": "cadece5739d80dd17aa96ac760455cee5c9318e097057e40c69111d84de68252",
}

def main():
    root = pathlib.Path(sys.argv[1]) / MODEL
    for name, digest in FILES.items():
        target = root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with urllib.request.urlopen(BASE + name, timeout=60) as response:
            data = response.read(2_000_001)
        if not data or len(data) > 2_000_000:
            raise RuntimeError(f"Unexpected size: {name}")
        if digest and hashlib.sha256(data).hexdigest() != digest:
            raise RuntimeError(f"SHA256 mismatch: {name}")
        if name == "Manifest.json":
            manifest = json.loads(data)
            entries = manifest["itemInfoEntries"]
            if {entry["path"] for entry in entries.values()} != {"com.apple.CoreML/model.mlmodel", "com.apple.CoreML/weights"}:
                raise RuntimeError("Unexpected Core ML manifest")
            if entries[manifest["rootModelIdentifier"]]["path"] != "com.apple.CoreML/model.mlmodel":
                raise RuntimeError("Unexpected model root")
        target.write_bytes(data)
        print(name, len(data), hashlib.sha256(data).hexdigest())
    print(root)

if __name__ == "__main__":
    main()
