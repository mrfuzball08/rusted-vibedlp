#!/usr/bin/env python3
"""Exercise the packaged command-line tools with a local media server."""

import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import re
import subprocess
import tempfile
from threading import Thread


def run(*args, **kwargs):
    return subprocess.run(args, check=True, timeout=120, **kwargs)


def smoke(tools, ffmpeg_directory):
    suffix = ".exe" if os.name == "nt" else ""
    ffmpeg, ffprobe = (ffmpeg_directory / f"{tool}{suffix}" for tool in ("ffmpeg", "ffprobe"))
    yt_dlp = tools / f"yt-dlp{suffix}"
    encoders = run(ffmpeg, "-hide_banner", "-encoders", capture_output=True, text=True).stdout
    for encoder in ("libmp3lame", "aac", "libopus", "flac"):
        if not re.search(rf"^\s+A\S+\s+{encoder}\s", encoders, re.MULTILINE):
            raise SystemExit(f"FFmpeg no ofrece el codificador {encoder}.")
    run(yt_dlp, "--ignore-config", "--version")

    with tempfile.TemporaryDirectory(prefix="VibeDLP prueba ") as directory:
        work = Path(directory)
        original = work / "original.mp4"
        run(ffmpeg, "-v", "error", "-f", "lavfi", "-i", "color=size=64x64:rate=5",
            "-f", "lavfi", "-i", "sine=frequency=440", "-t", "1", "-c:v", "mpeg4",
            "-c:a", "aac", original)
        destination = work / "Vídeo y música"
        handler = partial(SimpleHTTPRequestHandler, directory=work)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                url = f"http://127.0.0.1:{server.server_port}/{original.name}"
                if os.name == "nt":
                    runtime = run(
                        yt_dlp, "--ignore-config", "--encoding", "utf-8", "--no-js-runtimes",
                        "--js-runtimes", f"node:{tools / 'node.exe'}",
                        "--verbose", "--simulate", url, capture_output=True, encoding="utf-8",
                    )
                    if "[debug] JS runtimes: node-" not in runtime.stderr:
                        raise SystemExit("yt-dlp no detectó el Node.js incluido.\n" + runtime.stderr)
                for options, extension, stream in (
                    (("--extract-audio", "--audio-format", "mp3"), "mp3", "a:0"),
                    (("--remux-video", "mkv"), "mkv", "v:0"),
                ):
                    run(yt_dlp, "--ignore-config", "--ffmpeg-location", ffmpeg, *options,
                        "-o", destination / "%(id)s.%(ext)s", url)
                    target = next(destination.glob(f"*.{extension}"))
                    probe = run(ffprobe, "-v", "error", "-select_streams", stream, "-show_entries",
                                "stream=codec_name", "-of", "csv=p=0", target,
                                capture_output=True, text=True)
                    if not probe.stdout.strip():
                        raise SystemExit(f"FFprobe no encontró una pista en {target}.")
            finally:
                server.shutdown()
                thread.join()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tools", type=Path)
    parser.add_argument("--ffmpeg-directory", type=Path)
    args = parser.parse_args()
    smoke(args.tools.resolve(), (args.ffmpeg_directory or args.tools).resolve())
