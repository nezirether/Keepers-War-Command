#!/usr/bin/env python3
"""Build and verify the public clean-slate KWC owner-test ZIP."""
import argparse
import hashlib
import os
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADDON = ROOT / "KeepersWarCommand"
TOC = ADDON / "KeepersWarCommand.toc"
ALLOWED = {".lua", ".toc", ".xml", ".tga"}


def read_manifest():
    meta = {}
    files = []
    for raw in TOC.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            if line.startswith("##"):
                key, _, value = line[2:].partition(":")
                meta[key.strip()] = value.strip()
            continue
        relative = Path(line.replace("\\", "/"))
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError(f"Unsafe TOC path: {line}")
        if relative.suffix.lower() not in ALLOWED:
            raise ValueError(f"Unsupported TOC file type: {line}")
        source = ADDON / relative
        if not source.is_file():
            raise ValueError(f"TOC file missing: {line}")
        files.append((relative.as_posix(), source.read_bytes()))
    if meta.get("Interface") != "16001":
        raise ValueError(f"Expected Interface 16001, got {meta.get('Interface')}")
    if meta.get("SavedVariables") != "KWCNextDB":
        raise ValueError("Expected clean-slate SavedVariables KWCNextDB")
    if not re.fullmatch(r"\d+\.\d+\.\d+-dev", meta.get("Version", "")):
        raise ValueError(f"Unexpected development version: {meta.get('Version')}")
    if not files:
        raise ValueError("TOC has no addon files")
    return meta, [(TOC.name, TOC.read_bytes()), *files]


def build(output):
    meta, files = read_manifest()
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for relative, content in files:
            info = zipfile.ZipInfo(
                f"KeepersWarCommand/{relative}",
                date_time=(2026, 12, 8, 0, 0, 0),
            )
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, content)
    with zipfile.ZipFile(output) as archive:
        bad = archive.testzip()
        expected = {f"KeepersWarCommand/{name}" for name, _ in files}
        actual = set(archive.namelist())
        if bad:
            raise ValueError(f"ZIP CRC failed: {bad}")
        if actual != expected:
            raise ValueError("Archive contents do not exactly match the TOC")
        for name, content in files:
            if archive.read(f"KeepersWarCommand/{name}") != content:
                raise ValueError(f"Archive payload mismatch: {name}")
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    print(f"KWC {meta['Version']} owner-test package: {output}")
    print(f"files={len(files)} bytes={output.stat().st_size} sha256={digest}")
    print("TOC coverage, single-folder layout, payload identity, and ZIP CRC: PASS")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    meta, _ = read_manifest()
    output = args.output or ROOT / "dist" / f"KWC-{meta['Version']}-public-owner-test.zip"
    return build(output if output.is_absolute() else ROOT / output)


if __name__ == "__main__":
    raise SystemExit(main())
