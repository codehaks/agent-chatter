<h1 align="center">Agent Chatter</h1>

<p align="center"><strong>Your coding agents finally say something.</strong></p>

<p align="center">
A cast of voiced characters for <a href="https://docs.claude.com/en/docs/claude-code">Claude Code</a>.
When Claude finishes a task, a pirate cheers. When it needs your approval, your auntie calls you from the kitchen.
</p>

<p align="center">
<a href="https://codehaks.github.io/agent-chatter/player/">Listen to the cast</a> ·
<a href="#install">Install</a> ·
<a href="#the-cast">The cast</a> ·
<a href="docs/create-a-character.md">Make your own character</a>
</p>

<p align="center"><img src="docs/images/player.png" alt="The Agent Chatter player: nine character tabs, with English and Farsi clips side by side" width="720"></p>

---

## Why

You start Claude Code on a task, switch to another window, and forget about it. Ten minutes later you find
it has been waiting for a "yes" the whole time. Or it finished long ago.

Agent Chatter plays a short spoken line at the two moments that need you:

| Moment | Claude Code event | Example (Captain Saltbeard) |
|---|---|---|
| Claude finished its turn | `Stop` | "Arr! The deed be done!" |
| Claude is waiting for your approval | `Notification` (`permission_prompt`) | "All hands! The captain needs ye!" |

Two different voices, so you know which one it is before the sentence ends. Five lines per moment, picked
at random, so it stays fun on the fiftieth time.

## The cast

Nine characters, each in English and Farsi. 180 clips in all, 1 to 9 seconds each.
[Hear them all in the browser](https://codehaks.github.io/agent-chatter/player/) before you install.

| Character | Id | Personality | Done | Needs approval |
|---|---|---|---|---|
| **Default** | `default` | Plain and polite. The one you can leave on in an open-plan office. | "Done! Take a look." | "Hey! I need your OK." |
| **Drama Llama** | `drama-llama` | Every finished task is an epic movie trailer. | "Against all odds... it is done." | "Commander! Your orders are required!" |
| **Captain Sarcasm** | `captain-sarcasm` | Deeply unimpressed by everything, including you. | "Oh look, I finished. Shocking." | "Sorry to interrupt your coffee... I need you." |
| **Khaleh Jan** | `khaleh-jan` | Your loving auntie. Proud of you, worried you haven't eaten. | "Done! Now go eat something." | "Come here a second, my love!" |
| **Goal Machine** | `goal-machine` | A football commentator who has lost all control. | "GOOOAL! It's done!" | "VAR check! Waiting for your call!" |
| **Captain Saltbeard** | `captain-saltbeard` | A tipsy pirate who treats every merge like buried treasure. | "Shiver me timbers... it actually worked!" | "Ye must decide, matey, or walk the plank!" |
| **Master Oom** | `master-oom` | An ancient space mystic who has seen ten thousand builds. | "Balance has returned to the code." | "I sense... hesitation. Decide." |
| **Dr. Actually** | `dr-actually` | A genius physicist who is never wrong, and makes sure you know it. | "Technically, I finished four seconds ago." | "Statistically, approving this is the rational choice." |
| **Unit B-33P** | `unit-b33p` | An overly cheerful robot butler with a joy subroutine it cannot turn off. | "Task status: complete. Joy levels rising." | "Error four oh one: approval not found." |

Every line, with the voice and the direction it was recorded with, is in
[`profiles/profiles.yaml`](profiles/profiles.yaml).

## Install

**You need:** [Claude Code](https://docs.claude.com/en/docs/claude-code) and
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

It leaves every other setting and hook alone. You can run it again to update: it does not add the hooks
twice, and it keeps your chosen character unless you pass `-Character` or `-Lang`.

If no sound plays at the end of your next prompt, open `/hooks` once in Claude Code (it reloads the
settings) or restart it.

### Audio player

Agent Chatter uses the first player it finds:

| Player | Platform | Notes |
|---|---|---|
| `ffplay` (part of [FFmpeg](https://ffmpeg.org/)) | any | Recommended. Starts fastest. |
| `afplay` | macOS | Built in. |
| `mpg123`, `mpv` | Linux | Install one with your package manager. |
| Built-in | Windows | Uses WPF's media player. Nothing to install. |

To pick one yourself: `./install.ps1 -Player mpv` (a command name or a full path), or `-Player none` for
silence.

### Platform support

| Platform | Status |
|---|---|
| Windows 11, PowerShell 7 | Tested: install, re-install, switch, uninstall, `ffplay` and the built-in player |
| macOS, Linux | Should work (the scripts are cross-platform PowerShell); not yet tested. Reports welcome. |

## Use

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

## Uninstall

```powershell
./uninstall.ps1 -WhatIf   # see what it will remove
./uninstall.ps1
```

It removes the two hooks (after another backup), the `/chatter` command and `~/.claude/agent-chatter/`.
Nothing else changes.

## Make your own character

A character is a few lines of YAML: a name, a voice and a direction for each moment, and five lines per
language. Then `python tools/generate.py` records only what is new. The full guide, with tips on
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

## How it works

Claude Code runs [hooks](https://docs.claude.com/en/docs/claude-code/hooks): shell commands tied to
events in a session. Agent Chatter adds two of them. Each one starts `play.ps1`, which reads your
character and language from `config.json`, picks a random matching clip and starts the player in the
background. The hook returns in a few milliseconds and is marked `async`, so Claude never waits for the
sound. Details, including why the clips are pre-recorded instead of spoken live, are in
[docs/how-it-works.md](docs/how-it-works.md).

## FAQ

**Can I have Jack Sparrow, Yoda or Sheldon?**
Not in this repo. Those characters, their catchphrases and the actors' voices belong to their studios
and actors, and a public project that uses them gets taken down. Captain Saltbeard, Master Oom and
Dr. Actually are original characters in the same spirit. What you record for yourself, locally, is up
to you.

**Does it slow Claude Code down?**
No. The hooks run in the background (`async`), and the script returns before the clip starts.

**Does it send anything anywhere?**
No. Playing clips is fully offline. Only `tools/generate.py`, which you run yourself to record new
lines, calls a text-to-speech service.

**Can I add more moments, like "a subagent finished"?**
Not yet: see the roadmap in [CHANGELOG.md](CHANGELOG.md). The scripts are built so a new moment is a
new state name plus one more hook.

## Contributing

New characters, more languages and macOS/Linux test reports are all welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

- Code: [MIT](LICENSE)
- Audio clips: [CC0 1.0](LICENSE-AUDIO.md) (public domain, reuse them anywhere)

The clips were generated with Google's Gemini text-to-speech voices. Agent Chatter is a fan project and
is not affiliated with Anthropic or Google.
