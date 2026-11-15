"""Build the Agent Chatter clips from profiles/profiles.yaml.

Usage:
  python tools/generate.py               generate missing or changed clips, then write sounds/catalog.json
  python tools/generate.py --check       validate profiles.yaml and sounds/ without network calls (used by CI)
  python tools/generate.py --dry-run     list what would be generated
  python tools/generate.py --profile X   only this profile (repeatable)
  python tools/generate.py --force       regenerate even unchanged clips

A clip is regenerated when its model, voice, style or text changes; the hash of
those four is kept in sounds/catalog.json. A clip file that exists without a
catalog entry is adopted as-is.

Needs: Python 3.10+, PyYAML, ffmpeg and ffprobe on PATH, and an API key for an
endpoint that speaks the OpenAI /audio/speech format (see profiles.yaml, `tts`).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
PROFILES = ROOT / "profiles" / "profiles.yaml"
SOUNDS = ROOT / "sounds"
CATALOG = SOUNDS / "catalog.json"
STATES = ("done", "permission")
ID_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
TRIM = ("silenceremove=start_periods=1:start_threshold=-50dB,areverse,"
        "silenceremove=start_periods=1:start_threshold=-50dB,areverse")


class ConfigError(Exception):
    pass


def load_config() -> dict:
    config = yaml.safe_load(PROFILES.read_text(encoding="utf-8"))
    errors = []
    tts = config.get("tts") or {}
    for key in ("model", "base_url", "api_key_env"):
        if not tts.get(key):
            errors.append(f"tts.{key} is missing")
    languages = config.get("languages") or {}
    if not languages:
        errors.append("languages is empty")
    profiles = config.get("profiles") or {}
    if not profiles:
        errors.append("profiles is empty")
    for pid, profile in profiles.items():
        where = f"profiles.{pid}"
        if not ID_RE.match(pid):
            errors.append(f"{where}: id must be lowercase words joined by hyphens")
        for key in ("name", "tagline"):
            if not profile.get(key):
                errors.append(f"{where}.{key} is missing")
        states = profile.get("states") or {}
        for state in STATES:
            s = states.get(state)
            if not s:
                errors.append(f"{where}.states.{state} is missing")
                continue
            for key in ("voice", "style"):
                if not s.get(key):
                    errors.append(f"{where}.states.{state}.{key} is missing")
            lines = s.get("lines") or {}
            for lang in languages:
                items = lines.get(lang) or []
                if not items:
                    errors.append(f"{where}.states.{state}.lines.{lang} is empty")
                if any(not isinstance(t, str) or not t.strip() for t in items):
                    errors.append(f"{where}.states.{state}.lines.{lang} has an empty or non-text line")
            for lang in lines:
                if lang not in languages:
                    errors.append(f"{where}.states.{state}.lines.{lang}: language not declared in `languages`")
        for state in states:
            if state not in STATES:
                errors.append(f"{where}.states.{state}: unknown state (expected {', '.join(STATES)})")
    if errors:
        raise ConfigError("\n".join(errors))
    return config


def plan(config: dict) -> list[dict]:
    model = config["tts"]["model"]
    jobs = []
    for pid, profile in config["profiles"].items():
        for state in STATES:
            s = profile["states"][state]
            for lang, lines in s["lines"].items():
                for i, text in enumerate(lines, 1):
                    digest = hashlib.sha256(
                        json.dumps([model, s["voice"], s["style"], text], ensure_ascii=False).encode("utf-8")
                    ).hexdigest()[:16]
                    jobs.append({"profile": pid, "state": state, "lang": lang, "index": i,
                                 "voice": s["voice"], "style": s["style"], "text": text,
                                 "file": f"{pid}/{state}-{lang}-{i:02d}.mp3", "hash": digest})
    return jobs


def load_catalog() -> dict:
    if CATALOG.exists():
        return json.loads(CATALOG.read_text(encoding="utf-8"))
    return {"profiles": {}}


def known_hashes(catalog: dict) -> dict[str, str]:
    return {c["file"]: c.get("hash", "") for p in catalog.get("profiles", {}).values() for c in p.get("clips", [])}


def needs_work(job: dict, hashes: dict[str, str], force: bool) -> bool:
    path = SOUNDS / job["file"]
    if force or not path.exists():
        return True
    return job["file"] in hashes and hashes[job["file"]] != job["hash"]


def tool(name: str) -> str:
    found = shutil.which(name)
    if not found:
        raise ConfigError(f"{name} not found on PATH")
    return found


def synthesize(job: dict, tts: dict) -> bytes:
    base = os.environ.get("AGENT_CHATTER_TTS_BASE_URL", tts["base_url"]).rstrip("/")
    key = os.environ.get("AGENT_CHATTER_TTS_API_KEY") or os.environ.get(tts["api_key_env"])
    if not key:
        raise ConfigError(f"set {tts['api_key_env']} or AGENT_CHATTER_TTS_API_KEY")
    body = {"model": tts["model"], "voice": job["voice"], "input": job["style"] + job["text"],
            "response_format": "wav"}
    request = urllib.request.Request(
        f"{base}/audio/speech", data=json.dumps(body).encode("utf-8"),
        headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"})
    last: Exception | None = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=180) as response:
                return response.read()
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError) as error:
            last = error
            time.sleep(2 + attempt * 3)
    raise RuntimeError(f"TTS failed for {job['file']}: {last}")


def encode(wav: bytes, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(suffix=".wav")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(wav)
        subprocess.run([tool("ffmpeg"), "-y", "-loglevel", "error", "-i", tmp, "-af", TRIM,
                        "-codec:a", "libmp3lame", "-q:a", "2", str(target)], check=True)
    finally:
        os.unlink(tmp)


def duration(path: Path) -> float:
    out = subprocess.run([tool("ffprobe"), "-v", "error", "-show_entries", "format=duration",
                          "-of", "default=nw=1:nk=1", str(path)], capture_output=True, text=True, check=True)
    return round(float(out.stdout.strip()), 2)


def write_catalog(config: dict, jobs: list[dict], old: dict) -> None:
    old_secs = {c["file"]: c.get("seconds") for p in old.get("profiles", {}).values() for c in p.get("clips", [])}
    old_hash = known_hashes(old)
    catalog = {"languages": config["languages"], "profiles": {}}
    for pid, profile in config["profiles"].items():
        clips = []
        for job in (j for j in jobs if j["profile"] == pid):
            path = SOUNDS / job["file"]
            seconds = old_secs.get(job["file"]) if old_hash.get(job["file"]) == job["hash"] else None
            clips.append({"file": job["file"], "state": job["state"], "lang": job["lang"],
                          "voice": job["voice"], "text": job["text"], "hash": job["hash"],
                          "seconds": seconds if seconds else duration(path)})
        catalog["profiles"][pid] = {
            "name": profile["name"], "tagline": profile["tagline"],
            "states": {st: {"voice": profile["states"][st]["voice"],
                            "style": profile["states"][st]["style"].strip().rstrip(":")} for st in STATES},
            "clips": clips}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")


def check(config: dict, jobs: list[dict]) -> int:
    catalog = load_catalog()
    hashes = known_hashes(catalog)
    problems = []
    for job in jobs:
        if not (SOUNDS / job["file"]).exists():
            problems.append(f"missing clip: sounds/{job['file']}")
        elif hashes.get(job["file"]) != job["hash"]:
            problems.append(f"out of date: sounds/{job['file']} (text, voice, style or model changed)")
    expected = {j["file"] for j in jobs}
    for path in SOUNDS.glob("*/*.mp3"):
        rel = path.relative_to(SOUNDS).as_posix()
        if rel not in expected:
            problems.append(f"orphan clip: sounds/{rel}")
    for p in problems:
        print(p)
    print(f"{len(config['profiles'])} profiles, {len(jobs)} clips, {len(problems)} problems")
    return 1 if problems else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--profile", action="append", default=[])
    parser.add_argument("--workers", type=int, default=4)
    args = parser.parse_args()

    try:
        config = load_config()
    except ConfigError as error:
        print(f"profiles.yaml is invalid:\n{error}", file=sys.stderr)
        return 2
    unknown = [p for p in args.profile if p not in config["profiles"]]
    if unknown:
        print(f"unknown profile: {', '.join(unknown)}", file=sys.stderr)
        return 2

    jobs = plan(config)
    if args.check:
        return check(config, jobs)

    old = load_catalog()
    hashes = known_hashes(old)
    todo = [j for j in jobs if (not args.profile or j["profile"] in args.profile) and needs_work(j, hashes, args.force)]
    print(f"{len(jobs)} clips defined, {len(todo)} to generate")
    if args.dry_run:
        for job in todo:
            print(f"  {job['file']}  {job['voice']}  {job['text']}")
        return 0

    failures = []

    def run(job: dict) -> str:
        started = time.perf_counter()
        try:
            encode(synthesize(job, config["tts"]), SOUNDS / job["file"])
            return f"ok      {job['file']}  {time.perf_counter() - started:.1f}s"
        except Exception as error:  # report and carry on with the rest
            failures.append(job["file"])
            return f"FAILED  {job['file']}  {error}"

    with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        for line in pool.map(run, todo):
            print(line, flush=True)

    present = [j for j in jobs if (SOUNDS / j["file"]).exists() and j["file"] not in failures]
    write_catalog(config, present, old)
    print(f"catalog: {len(present)} clips in {len(config['profiles'])} profiles; {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
