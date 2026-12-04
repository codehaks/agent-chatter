# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/),
and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Roadmap

- More moments: a subagent finished (`SubagentStop`), Claude has been idle (`idle_prompt`).
- Tested support for macOS and Linux.
- More languages.

## [0.2.0] - 2026-12-04

First public release.

### Added

- Random mode: `/chatter random` picks a different character for each sound, from the whole cast or
  from the ones you name (`/chatter random khaleh-jan goal-machine`). The moment and language stay right.
- `play.ps1 -DryRun` prints the clip it would play.
- `tools/build_images.py` draws the README banner, cast card and `/chatter` terminal from the catalog;
  CI checks they are current.

### Changed

- New installs default to English instead of mixing languages, and so does the browser player.
- README rewritten for the public launch, with the new images and light and dark player screenshots.

## [0.1.0] - 2026-11-15

### Added

- Nine characters, each in English and Farsi, five lines per moment (180 clips): Default, Drama Llama,
  Captain Sarcasm, Khaleh Jan, Goal Machine, Captain Saltbeard, Master Oom, Dr. Actually, Unit B-33P.
- Two moments: Claude finished its turn (`Stop`) and Claude needs approval (`permission_prompt`).
- `install.ps1` and `uninstall.ps1`: merge and remove the hooks without touching other settings,
  with a backup first and `-WhatIf` support.
- `/chatter` slash command to list, switch, preview and silence the cast.
- Automatic player choice: `ffplay`, `afplay`, `mpg123`, `mpv`, or a built-in Windows player.
- `tools/generate.py`: records characters from `profiles/profiles.yaml`, re-records only what changed.
- Browser player for listening to the whole cast before installing.
- End-to-end install test and CI.
