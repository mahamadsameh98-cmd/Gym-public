#!/usr/bin/env python3
"""Fetch the Montserrat files the app bundles.

The repo holds source only: no font binaries in git, and no runtime download
either, because the type has to render offline on a phone with no network. So
the four files are fetched once, from a pinned upstream commit, by this script,
and `flutter pub get` / `flutter build` then find them where pubspec.yaml says.

Run from the repo root before the first pub get:

    python3 tool/fetch_fonts.py

CI runs the same command before `flutter pub get`. Each file is checked against
a pinned SHA-256, so a changed upstream cannot change the build silently.

Montserrat is licensed under the SIL Open Font License 1.1; the licence text is
committed at assets/fonts/OFL.txt.
"""

from __future__ import annotations

import hashlib
import sys
import time
import urllib.request
from pathlib import Path

# Pinned: JulietaUla/Montserrat at this commit, not "master".
COMMIT = "555facfb2a18c72c3c0380f0d9c0f060453a9058"
BASE = f"https://raw.githubusercontent.com/JulietaUla/Montserrat/{COMMIT}/fonts/ttf"

FILES = {
    "Montserrat-Regular.ttf": "3e8abe50c44c82e2242e97d1ec8c0d385c4890cdc50447bcdb8605c81a38cfb2",
    "Montserrat-Medium.ttf": "dae47428bb041f9716604e0e07b5b0c8585b3bdd8183362f75c69fe7bb3cfaf4",
    "Montserrat-SemiBold.ttf": "b4e1563393d73fdff491a869441245aef31add2ec03d9c97a6dae4de07c52fd0",
    "Montserrat-Bold.ttf": "bc6e854971cea46b463be6f9eef4d9cd52f51cfc1fc0dd90c9d3e6483dc0ec61",
}

OUT = Path("assets/fonts")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def fetch(url: str) -> bytes:
    """Fetch one file, retrying the transient failures GitHub raw throws.

    A shared runner can be told 503 "Backend.max_conn reached" for a moment,
    and that is not a reason to fail a build: three tries with a short wait
    either get the bytes or say plainly that they could not.
    """
    last = "no attempt"
    for attempt in range(1, 4):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                return response.read()
        except Exception as error:  # noqa: BLE001 - retried, then reported
            last = f"{error}"
            print(f"  attempt {attempt} failed: {last}", file=sys.stderr)
            if attempt < 3:
                time.sleep(5 * attempt)
    raise RuntimeError(last)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, expected in FILES.items():
        target = OUT / name
        if target.exists() and sha256(target) == expected:
            print(f"{name}: already there")
            continue
        url = f"{BASE}/{name}"
        print(f"{name}: fetching")
        try:
            data = fetch(url)
        except Exception as error:  # noqa: BLE001 - report and stop, never guess
            print(f"  failed: {error}", file=sys.stderr)
            return 1
        actual = hashlib.sha256(data).hexdigest()
        if actual != expected:
            print(
                f"  checksum mismatch for {name}: expected {expected}, got {actual}",
                file=sys.stderr,
            )
            return 1
        target.write_bytes(data)
        print(f"  ok {len(data)} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
