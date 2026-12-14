#!/usr/bin/env python3
"""Assemble the static Web build: shell + wasm runtime + game files + manifest."""

import argparse
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import package_release

SHELL_FILES = ("index.html", "style.css", "main.js", "_headers")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "platform/web/dist")
    parser.add_argument("--runtime-dir", type=Path, default=None)
    parser.add_argument("--wasm", type=Path, default=ROOT / "bin/wasm/playground.wasm")
    args = parser.parse_args()

    runtime_dir = args.runtime_dir
    if runtime_dir is None:
        env = os.environ.get("SOLUNA_RUNTIME_DIR")
        runtime_dir = Path(env) if env else ROOT / "soluna/bin/emcc/release"
    if not runtime_dir.is_dir():
        raise FileNotFoundError(f"missing runtime dir: {runtime_dir}")
    if not args.wasm.is_file():
        raise FileNotFoundError(f"missing side module: {args.wasm}")

    out = args.out.resolve()
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)

    for name in SHELL_FILES:
        shutil.copy2(ROOT / "platform/web" / name, out / name)
    shutil.copy2(package_release.BRANDING / "icon.svg", out / "icon.svg")
    shutil.copy2(package_release.BRANDING / "icon-192.png", out / "icon-192.png")

    runtime_files = sorted(path for path in runtime_dir.iterdir() if path.is_file() and path.suffix != ".map")
    runtime_names = [path.name for path in runtime_files]
    for required in ("soluna.js", "soluna.wasm"):
        if required not in runtime_names:
            raise FileNotFoundError(f"missing runtime file: {runtime_dir / required}")

    digest = hashlib.sha256()
    for path in runtime_files:
        digest.update(path.name.encode() + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    runtime_path = f"runtime/{digest.hexdigest()[:24]}/"
    runtime_out = out / runtime_path
    runtime_out.mkdir(parents=True)
    for path in runtime_files:
        shutil.copy2(path, runtime_out / path.name)

    game_out = out / "game"
    game_out.mkdir()
    files = package_release.game_files(include_icon=False)
    files["bin/wasm/playground.wasm"] = args.wasm
    for relative, source in sorted(files.items()):
        dest = game_out / relative
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, dest)

    manifest = {
        "runtimePath": runtime_path,
        "runtime": runtime_names,
        "files": sorted(files.keys()),
    }
    (game_out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"web build: {len(runtime_names)} runtime file(s), {len(files)} game file(s) -> {out}")


if __name__ == "__main__":
    main()
