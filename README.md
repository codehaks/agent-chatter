<p align="center">
  <img src="docs/images/banner.svg" alt="Agent Chatter: speech bubbles from the cast, such as 'Arr! The deed be done!' and 'Error four oh one: approval not found.'" width="100%">
</p>

<p align="center">
  <a href="https://github.com/codehaks/agent-chatter/actions/workflows/ci.yml"><img src="https://github.com/codehaks/agent-chatter/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Claude%20Code-hooks-8d9bff" alt="Claude Code hooks">
  <img src="https://img.shields.io/badge/PowerShell-7-5391FE" alt="PowerShell 7">
  <img src="https://img.shields.io/badge/clips-180%20%C2%B7%20EN%20%2B%20FA-5cc497" alt="180 clips, English and Farsi">
  <a href="LICENSE"><img src="https://img.shields.io/badge/code-MIT-blue" alt="Code: MIT"></a>
  <a href="LICENSE-AUDIO.md"><img src="https://img.shields.io/badge/audio-CC0-lightgrey" alt="Audio: CC0"></a>
</p>

<p align="center">
A cast of voiced characters for <a href="https://code.claude.com/docs/en/overview">Claude Code</a>.<br>
When Claude finishes a task, a pirate cheers. When it needs your approval, your auntie calls you from the kitchen.
</p>

<p align="center">
  <a href="https://codehaks.github.io/agent-chatter/player/"><b>▶ Listen to the cast</b></a> ·
  <a href="#install">Install</a> ·
  <a href="#the-cast">The cast</a> ·
  <a href="#use">Use</a> ·
  <a href="docs/create-a-character.md">Make your own character</a>
</p>

---

## Why

You start Claude Code on a task, switch to another window, and forget about it. Ten minutes later you
find it has been waiting for a "yes" the whole time. Or it finished long ago.

Agent Chatter plays a short spoken line at the two moments that need you:

| Moment | Claude Code event | Captain Saltbeard says |
|---|---|---|
| Claude finished its turn | `Stop` | *"Arr! The deed be done!"* |
| Claude is waiting for your approval | `Notification` (`permission_prompt`) | *"All hands! The captain needs ye!"* |

Each moment has its own voice, so you know which one it is before the sentence ends. Each has five
lines, picked at random, so it is still fun the fiftieth time.

## The cast

Nine original characters, each in **English and Farsi**: 180 clips of 1 to 9 seconds.

<p align="center">
  <img src="docs/images/cast.svg" alt="The nine characters, each with one 'done' line and one 'needs approval' line" width="100%">
</p>

### Hear them before you install

The [browser player](https://codehaks.github.io/agent-chatter/player/) plays every clip, simulates both
moments, and shows the exact `/chatter` command for the character you like.

<p align="center">
  <a href="https://codehaks.github.io/agent-chatter/player/">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/images/player-dark.png">
      <img src="docs/images/player.png" alt="The Agent Chatter player: character cards on top, then each line in English and Farsi with a play button" width="720">
    </picture>
  </a>
</p>

Every line, with the voice and the direction it was recorded with, is in
[`profiles/profiles.yaml`](profiles/profiles.yaml).

## Install

**You need:** [Claude Code](https://code.claude.com/docs/en/overview) and
[PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) (`pwsh`).

```powershell
git clone https://github.com/codehaks/agent-chatter.git
cd agent-chatter
./install.ps1 -WhatIf                                   # see what it will change
./install.ps1 -Character captain-saltbeard -Lang en     # do it
```

The installer:

1. copies the scripts and clips to `~/.claude/agent-chatter/`,
2. adds the `/chatter` command to `~/.claude/commands/`,
3. merges two hooks into `~/.claude/settings.json`, after saving a timestamped backup next to it.

It leaves every other setting and hook alone. Run it again to update: it does not add the hooks twice,
and it keeps your chosen character unless you pass `-Character` or `-Lang`.

If no sound plays at the end of your next prompt, open `/hooks` once in Claude Code (it reloads the
settings) or restart it.

<details>
<summary><b>Audio player and platform support</b></summary>

Agent Chatter uses the first player it finds:

| Player | Platform | Notes |
|---|---|---|
| `ffplay` (part of [FFmpeg](https://ffmpeg.org/)) | any | Recommended. Starts fastest. |
| `afplay` | macOS | Built in. |
| `mpg123`, `mpv` | Linux | Install one with your package manager. |
| Built-in | Windows | Uses WPF's media player. Nothing to install. |

To pick one yourself: `./install.ps1 -Player mpv` (a command name or a full path), or `-Player none`
for silence.

| Platform | Status |
|---|---|
| Windows 11 | Tested by hand: install, re-install, switch, uninstall, sound through `ffplay` and the built-in player. |
| macOS, Linux | Install, switch and uninstall pass in CI on every push. Nobody has reported hearing the sound yet: [tell us](https://github.com/codehaks/agent-chatter/issues/new?template=bug-report.yml) if it works for you. |

</details>

## Use

<p align="center">
  <img src="docs/images/terminal.svg" alt="Running /chatter random with three characters, then /chatter, which lists the cast with the three marked" width="100%">
</p>

Inside Claude Code:

| Command | What it does |
|---|---|
| `/chatter` | Lists the cast and marks the active character |
| `/chatter master-oom` | Switches character, keeps the language |
| `/chatter khaleh-jan fa` | Switches character and language: `en`, `fa` or `mix` |
| `/chatter random` | A different character each time, from the whole cast |
| `/chatter random master-oom unit-b33p` | A different character each time, only from the ones you name (add `en`, `fa` or `mix` anywhere) |
| `/chatter preview` | Plays both moments of the active character |
| `/chatter off` | Silence |

The change takes effect on the next sound. No restart needed.

In random mode the moment is always right ("done" or "needs approval") and only the character changes.
One catch: you lose the "I know which moment it is from the voice" cue, because each character has its
own pair of voices. Pick two or three characters you know well to keep it.

Outside Claude Code, the same script works from any terminal:

```powershell
pwsh ~/.claude/agent-chatter/chatter.ps1 goal-machine mix
```

## How it works

Claude Code runs [hooks](https://code.claude.com/docs/en/hooks): shell commands tied to events in a
session. Agent Chatter adds two of them.

```mermaid
sequenceDiagram
    autonumber
    participant CC as Claude Code
    participant Hook as Hook (async)
    participant Play as play.ps1
    participant You as Your speakers
    CC->>Hook: Stop, or Notification (permission_prompt)
    Hook->>Play: pwsh play.ps1 -State done (or permission)
    Note over Hook,CC: async: Claude never waits
    Play->>Play: read config.json, pick a random clip
    Play-->>You: start the player in the background, then exit
    You-->>You: "GOOOAL! It's done!"
```

`play.ps1` reads your character and language from `config.json`, picks a random matching clip and
starts the player hidden in the background. If the previous clip is still playing it stops it first,
so sounds never pile up, and it catches every error: a missing clip means silence, never a broken
session. Details, including why the clips are pre-recorded instead of spoken live, are in
[docs/how-it-works.md](docs/how-it-works.md).

## Make your own character

A character is a few lines of YAML: a name, a voice and a direction for each moment, and five lines
per language. Then `python tools/generate.py` records only what is new. The full guide, with tips on
writing lines that sound good, is in [docs/create-a-character.md](docs/create-a-character.md).

```yaml
grumpy-wizard:
  name: Grumpy Wizard
  tagline: Has been casting spells since before your framework existed.
  states:
    done:
      voice: Algenib
      style: "Say this like an old, grumpy but secretly pleased wizard: "
      lines:
        en: ["It is done. Don't make me do it again.", ...]
```

Recording needs an API key for a text-to-speech service that offers Google's Gemini voices. Playing
the clips needs nothing.

## Uninstall

```powershell
./uninstall.ps1 -WhatIf   # see what it will remove
./uninstall.ps1
```

It removes the two hooks (after another backup), the `/chatter` command and `~/.claude/agent-chatter/`.
Nothing else changes.

## FAQ

<details>
<summary><b>Can I have Jack Sparrow, Yoda or Sheldon?</b></summary>

Not in this repo. Those characters, their catchphrases and the actors' voices belong to their studios
and actors, and a public project that uses them gets taken down. Captain Saltbeard, Master Oom and
Dr. Actually are original characters in the same spirit. What you record for yourself, locally, is up
to you.
</details>

<details>
<summary><b>Does it slow Claude Code down?</b></summary>

No. The hooks run in the background (`async`), and the script returns before the clip starts.
</details>

<details>
<summary><b>Does it send anything anywhere?</b></summary>

No. Playing clips is fully offline. Only `tools/generate.py`, which you run yourself to record new
lines, calls a text-to-speech service.
</details>

<details>
<summary><b>Can I add more moments, like "a subagent finished"?</b></summary>

Not yet: see the roadmap in [CHANGELOG.md](CHANGELOG.md). The scripts are built so a new moment is a
new state name plus one more hook.
</details>

## Contributing

New characters, more languages and macOS/Linux reports are all welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md), and use the
[new character](https://github.com/codehaks/agent-chatter/issues/new?template=new-character.yml)
issue form to pitch one before you record it.

## License

- Code: [MIT](LICENSE)
- Audio clips: [CC0 1.0](LICENSE-AUDIO.md) (public domain, reuse them anywhere)

The clips were generated with Google's Gemini text-to-speech voices. Agent Chatter is a fan project and
is not affiliated with Anthropic or Google.
