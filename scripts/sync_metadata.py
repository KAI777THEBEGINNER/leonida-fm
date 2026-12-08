#!/usr/bin/env python3
"""One-time offline metadata & logo sync for GTA VI local radio archive.

Reads upstream metadata from a local clone of ShrikarT/gta-radio-player
(or optionally fetches it with --fetch), pairs the 24 music + talk stations
with the local .m4a files in `GTA VI 电台/`, normalizes logos to 256x256
transparent PNGs, and writes `GTA VI 电台/metadata/manifest.json`.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

from PIL import Image

DEFAULT_UPSTREAM_DIR = Path("/tmp/gta-radio-upstream")
DEFAULT_LIBRARY_DIR = Path(__file__).resolve().parent.parent / "GTA VI 电台"
UPSTREAM_REPO_URL = "https://github.com/ShrikarT/gta-radio-player.git"

# Canonical 24 stations matching 电台索引.html order (22 music + 2 talk).
CANONICAL_STATIONS: list[tuple[str, str, str, str]] = [
    ("flash-fm", "Flash FM", "music", "Flash FM.m4a"),
    ("cocoteo-fm", "Cocoteo FM", "music", "Cocoteo FM.m4a"),
    ("dirty-south-classics", "Dirty South Classics", "music", "Dirty South Classics.m4a"),
    ("back-country-radio", "Back Country Radio", "music", "Back Country Radio.m4a"),
    ("afrobank-fm", "AfroBank FM", "music", "AfroBank FM.m4a"),
    ("the-chamber-106-6", "The Chamber 106.6", "music", "The Chamber 106.6.m4a"),
    ("vice-city-fm", "Vice City FM", "music", "Vice City FM.m4a"),
    ("v-rock", "V-Rock", "music", "V-Rock.m4a"),
    ("emotion-98-3", "Emotion 98.3", "music", "Emotion 98.3.m4a"),
    ("vcrr", "VCRR", "music", "VCRR.m4a"),
    ("honey-fm", "Honey FM", "music", "Honey FM.m4a"),
    ("stockyard-fm", "Stockyard FM", "music", "Stockyard FM.m4a"),
    ("worldwide-fm", "Worldwide FM", "music", "Worldwide FM.m4a"),
    ("circoloco-records-radio", "CircoLoco Records Radio", "music", "CircoLoco Records Radio.m4a"),
    ("kaleidoscope-fm", "Kaleidoscope FM", "music", "Kaleidoscope FM.m4a"),
    ("radio-la-ola", "Radio La Ola", "music", "Radio La Ola.m4a"),
    ("radio-on-u", "Radio On-U", "music", "Radio On-U.m4a"),
    ("gloriana-blues-radio", "Gloriana Blues Radio", "music", "Gloriana Blues Radio.m4a"),
    ("leonida-jazz-radio", "Leonida Jazz Radio", "music", "Leonida Jazz Radio.m4a"),
    ("symphony-fm", "Symphony FM", "music", "Symphony FM.m4a"),
    ("the-vault-radio", "The Vault Radio", "music", "The Vault Radio.m4a"),
    ("the-sniper-of-la-perle", "The Sniper of La Perle", "music", "The Sniper of La Perle.m4a"),
    ("wktt", "WKTT", "talk", "WKTT.m4a"),
    ("the-wipe", "The Wipe", "talk", "The Wipe.m4a"),
]

EXCLUDED_PODCAST_FILES = [
    "Drunk Kings.m4a",
    "Final Act.m4a",
    "Fuck, Marry, Murder.m4a",
    "The Safe Trap.m4a",
    "Vice City True Stories.m4a",
]


def probe_duration(audio_path: Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "quiet",
            "-print_format",
            "json",
            "-show_format",
            str(audio_path),
        ],
        text=True,
    )
    fmt = json.loads(out)["format"]
    return round(float(fmt["duration"]), 3)


def parse_hosts_from_guide(guide_ts: Path) -> dict[str, str]:
    text = guide_ts.read_text(encoding="utf-8")
    match = re.search(
        r"export const HOSTS:\s*Record<string,\s*string>\s*=\s*\{(?P<body>.*?)\};",
        text,
        re.DOTALL,
    )
    if not match:
        raise RuntimeError(f"Could not locate HOSTS map in {guide_ts}")
    body = match.group("body")

    hosts: dict[str, str] = {}
    # Match `'vi/station-id': '...'` or `"..."` cleanly (entries are single-quoted or double-quoted strings).
    entry_re = re.compile(
        r"""['"](vi/[a-z0-9-]+)['"]\s*:\s*('(?:\\'|[^'])*'|"(?:\\"|[^"])*")"""
    )
    for key, quoted_val in entry_re.findall(body):
        val = quoted_val[1:-1].replace("\\'", "'").replace('\\"', '"')
        hosts[key] = val
    return hosts


def split_artist_title(raw_title: str) -> tuple[str | None, str]:
    sep = " \u2014 "
    if sep in raw_title:
        artist, title = raw_title.split(sep, 1)
        return artist.strip() or None, title.strip()
    return None, raw_title.strip()


def build_tracks(raw_tracks: list[dict[str, Any]], category: str) -> list[dict[str, Any]]:
    if category == "talk":
        return []
    ordered = sorted(raw_tracks, key=lambda item: float(item["t"]))
    tracks: list[dict[str, Any]] = []
    for idx, item in enumerate(ordered):
        raw_title = str(item.get("title", "")).strip()
        if not raw_title:
            continue
        start = float(item["t"])
        end = float(ordered[idx + 1]["t"]) if idx + 1 < len(ordered) else None
        artist, title = split_artist_title(raw_title)
        entry: dict[str, Any] = {
            "start": start,
            "end": end,
            "title": title,
            "artist": artist,
        }
        tracks.append(entry)
    return tracks


def normalize_logo(source_path: Path, dest_path: Path, canvas_size: int = 256, inner_size: int = 232) -> None:
    dest_path.parent.mkdir(parents=True, exist_ok=True)
    temp_png: Path | None = None
    src = source_path

    if source_path.suffix.lower() == ".svg":
        temp_png = dest_path.with_suffix(".tmp.png")
        subprocess.run(
            ["rsvg-convert", "-w", "512", "-h", "512", "-o", str(temp_png), str(source_path)],
            check=True,
        )
        src = temp_png

    try:
        with Image.open(src) as im:
            rgba = im.convert("RGBA")
            bbox = rgba.getbbox()
            if bbox:
                rgba = rgba.crop(bbox)
            w, h = rgba.size
            scale = min(inner_size / max(w, 1), inner_size / max(h, 1))
            new_w = max(1, int(round(w * scale)))
            new_h = max(1, int(round(h * scale)))
            resized = rgba.resize((new_w, new_h), Image.Resampling.LANCZOS)

            canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
            offset_x = (canvas_size - new_w) // 2
            offset_y = (canvas_size - new_h) // 2
            canvas.paste(resized, (offset_x, offset_y), resized)
            canvas.save(dest_path, format="PNG", optimize=True)
    finally:
        if temp_png and temp_png.exists():
            temp_png.unlink()


def find_logo_source(upstream_dir: Path, station_id: str) -> Path | None:
    logo_dir = upstream_dir / "public" / "logos" / "vi"
    for ext in (".png", ".webp", ".svg", ".jpg", ".jpeg"):
        candidate = logo_dir / f"{station_id}{ext}"
        if candidate.exists():
            return candidate
    return None


def sync_loadscreens(upstream_dir: Path, metadata_dir: Path) -> list[str]:
    src_dir = upstream_dir / "public" / "loadscreens" / "vi"
    if not src_dir.exists():
        raise RuntimeError(f"Missing upstream loadscreens directory: {src_dir}")
    dest_dir = metadata_dir / "loadscreens"
    dest_dir.mkdir(parents=True, exist_ok=True)

    # Full-HD slides are named `01.webp` .. `39.webp` (skip -m, -soft, -glow, -haze variants).
    pattern = re.compile(r"^\d{2}\.webp$")
    sources = sorted(p for p in src_dir.iterdir() if p.is_file() and pattern.match(p.name))
    if not sources:
        raise RuntimeError(f"No numbered NN.webp loadscreens found in {src_dir}")

    rel_paths: list[str] = []
    for src in sources:
        dest = dest_dir / src.name
        shutil.copy2(src, dest)
        with Image.open(dest) as check_im:
            check_im.verify()
        rel_paths.append(f"loadscreens/{src.name}")
    return rel_paths


def main() -> int:
    parser = argparse.ArgumentParser(description="Sync GTA VI metadata and logos for offline native player.")
    parser.add_argument("--upstream-dir", type=Path, default=DEFAULT_UPSTREAM_DIR)
    parser.add_argument("--library-dir", type=Path, default=DEFAULT_LIBRARY_DIR)
    parser.add_argument("--fetch", action="store_true", help="Clone or update upstream repo before syncing.")
    args = parser.parse_args()

    upstream_dir: Path = args.upstream_dir
    library_dir: Path = args.library_dir

    if args.fetch:
        if upstream_dir.exists():
            shutil.rmtree(upstream_dir)
        subprocess.run(
            ["git", "clone", "--depth", "1", UPSTREAM_REPO_URL, str(upstream_dir)],
            check=True,
        )

    if not upstream_dir.exists():
        print(f"ERROR: upstream directory missing: {upstream_dir}", file=sys.stderr)
        return 1
    if not library_dir.exists():
        print(f"ERROR: library directory missing: {library_dir}", file=sys.stderr)
        return 1

    stations_json = json.loads((upstream_dir / "src" / "data" / "stations.json").read_text(encoding="utf-8"))
    tracklists_json = json.loads((upstream_dir / "src" / "data" / "tracklists.json").read_text(encoding="utf-8"))
    hosts_map = parse_hosts_from_guide(upstream_dir / "src" / "seo" / "guide.ts")

    vi_game = next((g for g in stations_json["games"] if g["id"] == "vi"), None)
    if not vi_game:
        print("ERROR: GTA VI ('vi') game entry missing in stations.json", file=sys.stderr)
        return 1
    upstream_by_id: dict[str, dict[str, Any]] = {s["id"]: s for s in vi_game["stations"]}

    metadata_dir = library_dir / "metadata"
    logos_dir = metadata_dir / "logos"
    metadata_dir.mkdir(parents=True, exist_ok=True)
    logos_dir.mkdir(parents=True, exist_ok=True)

    stations_out: list[dict[str, Any]] = []
    max_diff = 0.0
    large_diffs: list[tuple[str, float]] = []
    logo_count = 0

    print(f"{'Station':26s} | {'Cat':5s} | {'Local(s)':>9s} | {'Up(s)':>6s} | {'Diff':>7s} | {'Tracks':>6s} | {'Logo':4s}")
    print("-" * 82)

    for station_id, name, category, audio_file in CANONICAL_STATIONS:
        audio_path = library_dir / audio_file
        if not audio_path.exists():
            print(f"ERROR: missing expected audio file: {audio_path}", file=sys.stderr)
            return 1

        up_station = upstream_by_id.get(station_id)
        if not up_station:
            print(f"ERROR: missing upstream station entry: {station_id}", file=sys.stderr)
            return 1

        local_duration = probe_duration(audio_path)
        up_duration = float(up_station["duration"])
        diff = local_duration - up_duration
        max_diff = max(max_diff, abs(diff))
        if abs(diff) > 5.0:
            large_diffs.append((station_id, diff))

        skips = [
            {"start": float(pair[0]), "end": float(pair[1])}
            for pair in up_station.get("skip", [])
        ]

        raw_tracks = tracklists_json.get(f"vi/{station_id}", {}).get("tracks", [])
        tracks = build_tracks(raw_tracks, category)

        logo_rel: str | None = None
        logo_src = find_logo_source(upstream_dir, station_id)
        if logo_src:
            logo_rel = f"logos/{station_id}.png"
            normalize_logo(logo_src, metadata_dir / logo_rel)
            logo_count += 1

        hosts = hosts_map.get(f"vi/{station_id}")

        stations_out.append(
            {
                "id": station_id,
                "name": name,
                "category": category,
                "audioFile": audio_file,
                "logoFile": logo_rel,
                "duration": local_duration,
                "hosts": hosts,
                "genre": None,
                "skips": skips,
                "tracks": tracks,
            }
        )

        print(
            f"{name:26s} | {category:5s} | {local_duration:9.3f} | {up_duration:6.0f} | {diff:+7.3f} | {len(tracks):6d} | {'yes' if logo_rel else 'no':4s}"
        )

    if len(large_diffs) > 5:
        print(f"ERROR: >5 stations differ by >5s from upstream: {large_diffs}", file=sys.stderr)
        return 1

    loadscreens_out = sync_loadscreens(upstream_dir, metadata_dir)

    manifest = {
        "schemaVersion": 1,
        "syncedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "sourceRepo": "https://github.com/ShrikarT/gta-radio-player",
        "clockEpochSeconds": 0,
        "loadscreens": loadscreens_out,
        "stations": stations_out,
    }

    manifest_path = metadata_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # Verification checks
    assert len(stations_out) == 24, f"Expected 24 stations, got {len(stations_out)}"
    assert sum(1 for s in stations_out if s["category"] == "music") == 22
    assert sum(1 for s in stations_out if s["category"] == "talk") == 2
    assert len(loadscreens_out) == 39, f"Expected 39 loadscreens, got {len(loadscreens_out)}"

    for podcast_file in EXCLUDED_PODCAST_FILES:
        p = library_dir / podcast_file
        assert p.exists(), f"Excluded podcast file should still exist untouched: {p}"

    for s in stations_out:
        assert (library_dir / s["audioFile"]).exists()
        if s["logoFile"]:
            lp = metadata_dir / s["logoFile"]
            assert lp.exists()
            with Image.open(lp) as check_im:
                check_im.verify()

    for rel in loadscreens_out:
        assert (metadata_dir / rel).exists()

    print("-" * 82)
    print(f"Manifest written: {manifest_path}")
    print(f"Stations: {len(stations_out)} (22 music, 2 talk) | Logos: {logo_count} | Loadscreens: {len(loadscreens_out)} | Max duration diff: {max_diff:.3f}s")
    print(f"Excluded podcasts verified untouched on disk: {len(EXCLUDED_PODCAST_FILES)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
