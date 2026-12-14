#!/usr/bin/env python3
"""Shared inputs and source archives for the release builders."""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import tomllib
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INPUTS = json.loads((ROOT / "packaging/inputs.json").read_text())
CACHE = ROOT / "dist/inputs"
PYTHON_COMMON = ("yt-dlp", "yt-dlp-ejs", "certifi")
PYINSTALLER_COMMON = ("pyinstaller-hooks-contrib", "altgraph", "packaging", "setuptools")
PYINSTALLER_PLATFORM = {"windows": ("pefile", "pywin32-ctypes"), "macos": ("macholib",)}


def version():
    return tomllib.loads((ROOT / "Cargo.toml").read_text())["package"]["version"]


def sha256(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def fetch(key):
    item = INPUTS[key]
    destination = CACHE / input_filename(item)
    CACHE.mkdir(parents=True, exist_ok=True)
    if destination.is_file() and sha256(destination) == item["sha256"]:
        return destination

    with tempfile.TemporaryDirectory(dir=CACHE) as directory:
        temporary = Path(directory) / destination.name
        with urllib.request.urlopen(item["url"], timeout=90) as response, temporary.open("wb") as file:
            shutil.copyfileobj(response, file)
        if sha256(temporary) != item["sha256"]:
            raise ValueError(f"SHA-256 incorrecto: {item['url']}")
        temporary.replace(destination)
    return destination


def input_filename(item):
    return item.get("filename") or item["url"].rsplit("/", 1)[-1]


def verify_local(key, directory):
    item = INPUTS[key]
    path = directory / input_filename(item)
    if sha256(path) != item["sha256"]:
        raise ValueError(f"SHA-256 incorrecto: {path}")
    return path


def snapshot(output, prefix, release_sources=False):
    paths = ("Cargo.toml", "Cargo.lock", "build.rs", "LICENSE", "README.md", "src", "ui",
             "packaging", ".github/workflows/release.yml")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as directory:
        temporary = Path(directory)
        if release_sources:
            config = subprocess.check_output(
                ["cargo", "vendor", "--locked", "--versioned-dirs", "vendor"], cwd=temporary_source(temporary)
            )
            (temporary / "cargo-config.toml").write_bytes(config)
        with tarfile.open(output, "w:gz") as archive:
            for name in paths:
                archive.add(ROOT / name, arcname=f"{prefix}/{name}")
            if release_sources:
                archive.add(temporary / "project/vendor", arcname=f"{prefix}/vendor")
                archive.add(temporary / "cargo-config.toml", arcname=f"{prefix}/.cargo/config.toml")
                for key in ("ffmpeg", "lame", "opus", "cpython", "pyinstaller-src",
                            *(key for key in INPUTS if key.startswith("cpython-")),
                            *(f"{name}-src" for name in PYTHON_COMMON + PYINSTALLER_COMMON
                              + PYINSTALLER_PLATFORM["windows"] + PYINSTALLER_PLATFORM["macos"])):
                    source = fetch(key)
                    archive.add(source, arcname=f"{prefix}/third-party-sources/{source.name}")


def temporary_source(directory):
    project = directory / "project"
    project.mkdir()
    for name in ("Cargo.toml", "Cargo.lock", "build.rs"):
        shutil.copy2(ROOT / name, project / name)
    shutil.copytree(ROOT / "src", project / "src")
    return project


def python_tools(platform, output):
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    packages = PYTHON_COMMON + PYINSTALLER_COMMON + PYINSTALLER_PLATFORM[platform]
    wheels = [fetch(f"{name}-wheel") for name in packages]
    wheels.append(fetch(f"pyinstaller-{platform}"))
    if sys.version_info[:3] != (3, 13, 13):
        raise SystemExit("Usa Python 3.13.13 para compilar el ejecutable de yt-dlp.")

    with tempfile.TemporaryDirectory(dir=output.parent) as directory:
        work = Path(directory)
        subprocess.run([sys.executable, "-m", "venv", str(work / "venv")], check=True)
        python = work / "venv" / ("Scripts/python.exe" if platform == "windows" else "bin/python")
        subprocess.run([python, "-m", "pip", "install", "--no-index", "--no-deps", *wheels], check=True)
        subprocess.run([python, "-m", "pip", "check"], check=True)
        entry = work / "vibedlp_ytdlp.py"
        entry.write_text("import yt_dlp\n\nyt_dlp.main()\n")
        signing = []
        if platform == "macos" and os.environ.get("VIBEDLP_MACOS_SIGN") == "true":
            signing = ["--codesign-identity", os.environ["APPLE_SIGN_IDENTITY"]]
        subprocess.run(
            [python, "-m", "PyInstaller", "--onefile", "--noupx", "--name", "yt-dlp",
             "--collect-submodules", "yt_dlp", "--collect-all", "yt_dlp_ejs", "--exclude-module", "tkinter",
             *signing, "--distpath", output, entry],
            cwd=work, check=True,
        )
        binary = output / ("yt-dlp.exe" if platform == "windows" else "yt-dlp")
        subprocess.run([binary, "--ignore-config", "--version"], check=True)


def notices(output, wheels):
    for key in PYTHON_COMMON:
        wheel = wheels[f"{key}-wheel"]
        with zipfile.ZipFile(wheel) as archive:
            for name in archive.namelist():
                path = Path(name)
                if any(part.endswith(".dist-info") for part in path.parts) and (
                    "licenses" in path.parts or path.name.lower().startswith(("license", "copying", "notice"))
                ) and not name.endswith("/"):
                    destination = output / key / path.name
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    destination.write_bytes(archive.read(name))


def install_flatpak_python(output):
    """Install the locked wheels without pip in the Flatpak build sandbox."""

    library = output / "lib/vibedlp-python"
    library.mkdir(parents=True, exist_ok=True)
    wheels = {
        f"{key}-wheel": verify_local(f"{key}-wheel", CACHE)
        for key in PYTHON_COMMON
    }
    for path in wheels.values():
        with zipfile.ZipFile(path) as wheel:
            wheel.extractall(library)
    launcher = output / "bin/yt-dlp"
    launcher.write_text(
        '#!/bin/sh\nexport PYTHONPATH=/app/lib/vibedlp-python\nexec /usr/bin/python3 -Ps -m yt_dlp "$@"\n'
    )
    launcher.chmod(0o755)
    notices(output / "share/licenses/vibedlp", wheels)


def install_flatpak_node(output):
    source = verify_local("node-linux-x64", CACHE)
    archive_root = source.name.removesuffix(".tar.xz")
    binary = output / "bin/node"
    license_file = output / "share/licenses/vibedlp/node/LICENSE"
    with tarfile.open(source) as archive:
        for member, destination in (("bin/node", binary), ("LICENSE", license_file)):
            destination.parent.mkdir(parents=True, exist_ok=True)
            with (
                archive.extractfile(f"{archive_root}/{member}") as file,
                destination.open("wb") as target,
            ):
                shutil.copyfileobj(file, target)
    binary.chmod(0o755)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("version")
    inputs = commands.add_parser("fetch")
    inputs.add_argument("keys", nargs="+", choices=INPUTS)
    check = commands.add_parser("verify")
    check.add_argument("key", choices=INPUTS)
    source = commands.add_parser("snapshot")
    source.add_argument("output", type=Path)
    source.add_argument("prefix")
    source.add_argument("--release-sources", action="store_true")
    tools = commands.add_parser("python-tools")
    tools.add_argument("platform", choices=PYINSTALLER_PLATFORM)
    tools.add_argument("output", type=Path)
    flatpak = commands.add_parser("flatpak-python")
    flatpak.add_argument("output", type=Path)
    node = commands.add_parser("flatpak-node")
    node.add_argument("output", type=Path)
    licenses = commands.add_parser("notices")
    licenses.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.command == "version":
        print(version())
    elif args.command == "fetch":
        for key in args.keys:
            print(fetch(key))
    elif args.command == "verify":
        print(verify_local(args.key, CACHE))
    elif args.command == "snapshot":
        snapshot(args.output.resolve(), args.prefix, args.release_sources)
    elif args.command == "python-tools":
        python_tools(args.platform, args.output)
    elif args.command == "flatpak-python":
        install_flatpak_python(args.output)
    elif args.command == "flatpak-node":
        install_flatpak_node(args.output)
    else:
        notices(args.output, {f"{key}-wheel": fetch(f"{key}-wheel") for key in PYTHON_COMMON})
        with tarfile.open(fetch("cpython")) as archive:
            (args.output / "CPython.txt").write_bytes(archive.extractfile("Python-3.13.13/LICENSE").read())
        with tarfile.open(fetch("pyinstaller-src")) as archive:
            (args.output / "PyInstaller.txt").write_bytes(archive.extractfile("pyinstaller-6.21.0/COPYING.txt").read())


if __name__ == "__main__":
    main()
