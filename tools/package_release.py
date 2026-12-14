#!/usr/bin/env python3
"""Assemble the desktop and offline Web downloads from built runtime files."""

import argparse
import io
import json
import tarfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parents[1]
BRANDING = ROOT / "platform/branding"
PACKAGE_DIR = "soluna-playground"
NATIVE = {
    "windows": ("soluna.exe", ("playground.dll",), "Play.cmd"),
    # luamake's dll target always writes `*.so`, even on macOS
    "macos": ("soluna", ("playground.dylib", "playground.so"), "Play.command"),
    "linux": ("soluna", ("playground.so",), "play.sh"),
}

# package name -> path relative to the repository root
LICENSES = (
    ("soluna-playground.txt", "LICENSE"),
    ("soluna.txt", "soluna/LICENSE"),
    ("soluna-vg.txt", "3rd/soluna-vg/LICENSE"),
    ("soluna-svg.txt", "3rd/soluna-svg/LICENSE"),
    ("libtess2.txt", "3rd/soluna-vg/3rd/libtess2/LICENSE.txt"),
    ("nanosvg.txt", "3rd/soluna-svg/3rd/nanosvg/LICENSE.txt"),
    ("NotoSansSC-OFL.txt", "asset/font/NotoSansSC-OFL.txt"),
    ("Ghostscript-Tiger-AGPL-3.0.txt", "asset/svg/tiger-license.txt"),
)


def licenses():
    for name, relative in LICENSES:
        yield ROOT / relative, f"licenses/{name}"


def game_files(include_icon=True):
    """Map relative path -> source path for everything the Lua side loads."""
    files = {}

    def add(relative):
        path = ROOT / relative
        if not path.is_file():
            raise FileNotFoundError(path)
        files[relative] = path

    add("main.game")
    add("icon.lua")
    add("svgasset.lua")
    add("platform/branding/icon.svg")
    add("asset/font.dl")
    add("asset/font/NotoSansSC-Regular.ttf")
    for directory in ("app", "core", "view", "material"):
        for path in sorted((ROOT / directory).rglob("*.lua")):
            files[path.relative_to(ROOT).as_posix()] = path
    for directory in ("asset/icons", "asset/svg"):
        for path in sorted((ROOT / directory).rglob("*.svg")):
            files[path.relative_to(ROOT).as_posix()] = path
    for path in sorted((ROOT / "test/feature").glob("*.lua")):
        if path.name.startswith("test_"):
            continue
        files[path.relative_to(ROOT).as_posix()] = path
    if include_icon:
        add("platform/branding/icon-192.png")
    return files


def require_files(files):
    for path in files.values():
        if not path.is_file():
            raise FileNotFoundError(path)


def desktop(platform, output):
    engine, side_names, launcher = NATIVE[platform]
    files = game_files()
    engine_platform = "msvc" if platform == "windows" else platform
    files[engine] = ROOT / "soluna/bin" / engine_platform / "release" / engine
    for name in side_names:
        side = ROOT / name
        if side.is_file():
            files[name] = side
            break
    else:
        raise FileNotFoundError(ROOT / side_names[0])
    require_files(files)
    if platform == "windows":
        script = (
            "@echo off\r\n"
            'cd /d "%~dp0" || exit /b 1\r\n'
            'soluna.exe main.game "cpath=./?.so;./?.dylib;./?.dll"\r\n'
        )
        with ZipFile(output, "w", ZIP_DEFLATED, compresslevel=3) as archive:
            for name, path in files.items():
                archive.write(path, f"{PACKAGE_DIR}/{name}")
            for path, name in licenses():
                archive.write(path, f"{PACKAGE_DIR}/{name}")
            archive.writestr(f"{PACKAGE_DIR}/{launcher}", script)
    else:
        script = (
            "#!/bin/sh\n"
            'cd "$(dirname "$0")" || exit 1\n'
            'exec ./soluna main.game "cpath=./?.so;./?.dylib;./?.dll" "$@"\n'
        )
        with tarfile.open(output, "w:gz", compresslevel=3) as archive:
            for name, path in files.items():
                archive.add(path, f"{PACKAGE_DIR}/{name}")
            for path, name in licenses():
                archive.add(path, f"{PACKAGE_DIR}/{name}")
            data = script.encode()
            entry = tarfile.TarInfo(f"{PACKAGE_DIR}/{launcher}")
            entry.mode = 0o755
            entry.size = len(data)
            archive.addfile(entry, io.BytesIO(data))


def android_assets(output):
    files = game_files(include_icon=False)
    require_files(files)
    # Soluna reads the game with plain relative paths, so the files sit at the
    # APK root; manifest, DEX and native libraries keep their standard places.
    with ZipFile(output, "a", ZIP_DEFLATED, compresslevel=3) as archive:
        for name, path in files.items():
            archive.write(path, name)
        for path, name in licenses():
            archive.write(path, name)


def android_icon(resources):
    from PIL import Image

    # The adaptive icon layer is 108 dp; keep the artwork inside the 66 dp safe zone.
    directory = resources / "drawable-nodpi"
    directory.mkdir(parents=True, exist_ok=True)
    with Image.open(BRANDING / "icon-512.png") as source:
        foreground = source.resize((192, 192), Image.Resampling.LANCZOS)
    layer = Image.new("RGBA", (324, 324))
    layer.paste(foreground, (66, 66))
    layer.save(directory / "ic_launcher_foreground.png")


def web(site, output):
    manifest = json.loads((site / "play/game/manifest.json").read_text(encoding="utf-8"))
    required = [
        "index.html", "style.css", "_headers",
        "play/index.html", "play/style.css", "play/main.js",
        "play/game/manifest.json",
    ]
    runtime_path = manifest.get("runtimePath", "runtime/")
    required += [f"play/{runtime_path}{name}" for name in manifest["runtime"]]
    required += [f"play/game/{name}" for name in manifest["files"]]
    if not {"main.game", "bin/wasm/playground.wasm"} <= set(manifest["files"]):
        raise ValueError("Web manifest is missing the game entry points")
    for name in required:
        if not (site / name).is_file():
            raise FileNotFoundError(site / name)

    with ZipFile(output, "w", ZIP_DEFLATED, compresslevel=3) as archive:
        for path in sorted(site.rglob("*")):
            if path.is_file():
                archive.write(path, f"site/{path.relative_to(site).as_posix()}")
        for path, name in licenses():
            archive.write(path, name)
        archive.write(ROOT / "platform/web/serve-offline.py", "serve.py")
        archive.writestr("README.txt", """解压后运行 python3 serve.py（Windows 用 py -3 serve.py）。
在支持 WebGPU 的浏览器打开 http://127.0.0.1:8090/play/。
资源全在压缩包里，可以断网使用。

Extract the ZIP, then run python3 serve.py (Windows: py -3 serve.py).
Open http://127.0.0.1:8090/play/ in a browser with WebGPU. Works offline.
""")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="kind", required=True)
    native = subparsers.add_parser("desktop")
    native.add_argument("platform", choices=NATIVE)
    browser = subparsers.add_parser("web")
    browser.add_argument("site", type=Path)
    subparsers.add_parser("android-assets")
    subparsers.add_parser("android-icon")
    for subparser in subparsers.choices.values():
        subparser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    if args.kind == "desktop":
        desktop(args.platform, args.output)
    elif args.kind == "web":
        web(args.site, args.output)
    elif args.kind == "android-assets":
        android_assets(args.output)
    else:
        android_icon(args.output)


if __name__ == "__main__":
    main()
