# How it works

## The pieces

| Piece | Where it lives after install | Job |
|---|---|---|
| `play.ps1` | `~/.claude/agent-chatter/` | Called by the hooks. Picks a clip and plays it. |
| `chatter.ps1` | `~/.claude/agent-chatter/` | Lists the cast and switches character or language. |
| `config.json` | `~/.claude/agent-chatter/` | Your choice: `profile`, `lang`, and optionally `player`. |
| `sounds/` | `~/.claude/agent-chatter/sounds/` | One folder of MP3s per character, plus `catalog.json`. |
| `chatter.md` | `~/.claude/commands/` | The `/chatter` slash command. |
| Two hooks | `~/.claude/settings.json` | Tell Claude Code when to call `play.ps1`. |

## What happens when Claude finishes

1. Claude Code ends its turn and fires the `Stop` event.
2. It runs the hook command `pwsh -NoProfile -File ~/.claude/agent-chatter/play.ps1 -State done`.
   The hook is `async`, so Claude Code does not wait for it.
3. `play.ps1` reads `config.json`. If the profile is `off`, it stops here.
4. If the profile is `random`, it first picks a character at random: from `pool` in `config.json`,
   or from the whole cast when the pool is empty.
5. It lists `sounds/<profile>/done-<lang>-*.mp3` (or `done-*.mp3` for `mix`) and picks one at random.
   `play.ps1 -State done -DryRun` prints the clip it would play, without playing it.
6. If an earlier clip is still playing, it stops it, so sounds never pile up.
7. It starts the player hidden and in the background, saves its process id, and exits.

The permission prompt works the same way, through the `Notification` event with the
`permission_prompt` matcher and `-State permission`.

`play.ps1` catches every error and exits quietly. A missing clip, a missing player or a bad config
means no sound, never a broken Claude Code session.

## The hooks it adds

```json
{
  "hooks": {
    "Stop": [
      { "hooks": [ { "type": "command", "shell": "powershell", "async": true, "timeout": 10,
                     "command": "pwsh -NoProfile -File \"~/.claude/agent-chatter/play.ps1\" -State done" } ] }
    ],
    "Notification": [
      { "matcher": "permission_prompt",
        "hooks": [ { "type": "command", "shell": "powershell", "async": true, "timeout": 10,
                     "command": "pwsh -NoProfile -File \"~/.claude/agent-chatter/play.ps1\" -State permission" } ] }
    ]
  }
}
```

The installer writes the full path to your home folder in place of `~`. It finds its own hooks again by
the text `agent-chatter` + `play.ps1` in the command, which is how a re-install replaces them instead of
adding a second copy, and how uninstall removes only them.

## Choosing a player

`play.ps1` takes the `player` from `config.json` if one is set, otherwise the first of `ffplay`,
`afplay`, `mpg123` and `mpv` on your PATH, otherwise (on Windows) the built-in player.

The built-in player is WPF's `MediaPlayer`, run in a hidden `pwsh` that exits when the clip ends. The
better-known Windows Media Player COM object (`WMPlayer.OCX`) was tried first and rejected: it needs a
Windows message loop to make progress, and in a console script it stays silent while reporting
"transitioning" forever.

## Why pre-recorded clips

Speaking live, with a text-to-speech call on every event, would need an API key and a network call on
every turn, would add a second or more of delay, and would cost money all day long. Pre-recorded clips
play instantly, offline, for free. The variety comes from five lines per state instead.

The clips are recorded with `tools/generate.py` from `profiles/profiles.yaml`. Each clip's hash of
model, voice, direction and text is kept in `sounds/catalog.json`, so the generator re-records only what
changed and `--check` (run in CI) can prove that every clip matches its line.

## The `/chatter` command

`chatter.md` is a Claude Code custom command whose body runs
``!`pwsh -NoProfile -File ~/.claude/agent-chatter/chatter.ps1 $ARGUMENTS` `` and asks Claude to show the
output. The command's `allowed-tools` permits exactly that one script, so switching characters never
prompts for permission. A switch only rewrites `config.json`; the next hook reads it, so no restart is
needed.
