# Contributing

Thanks for wanting to make your agents chattier. Three kinds of help are most welcome:

1. **New characters.** The fun part. See [docs/create-a-character.md](docs/create-a-character.md).
2. **New languages** for the existing cast.
3. **macOS and Linux reports.** CI installs, switches and uninstalls on Windows, macOS and Linux, but
   sound playback has only been heard on Windows. An issue that says "works on macOS 15 with afplay"
   is a real contribution.

## Ground rules for characters

- **Original only.** No existing characters, catchphrases, real people or imitations of a real voice.
  Parody the type (a tipsy pirate, a cryptic mystic), never a specific film, show or actor. Pull
  requests that cross this line are closed, because they put the whole repo at risk of a takedown.
- **Kind.** Sarcastic is fine. Mean, crude or punching down is not. People leave this running at work.
- **Short and varied.** Five lines per state, about 1 to 3 seconds each, two different voices for the
  two states.
- **Complete.** Every state in every language in `languages:`.

## Before you open a pull request

```powershell
pip install -r requirements.txt
python tools/generate.py --check            # all clips present and matching their lines
python tools/build_player.py                # player/index.html includes your character
python tools/build_images.py                # the README cast card includes your character
pwsh tests/test-install.ps1 -SkipAudio      # install, switch and uninstall still work
Invoke-ScriptAnalyzer -Path . -Recurse      # if you changed a .ps1 file
```

CI runs the same checks on every pull request.

Commit the MP3s together with the YAML that produced them. `--check` fails if they do not match.

## Code changes

- PowerShell scripts run under `Set-StrictMode -Version Latest` and must keep working on PowerShell 7
  on Windows, macOS and Linux.
- `play.ps1` must never throw or block: a sound is never worth a broken Claude Code session.
- The installer must keep its promises: back up `settings.json` first, never touch a setting or hook
  it does not own, stay safe to run twice. `tests/test-install.ps1` checks all of these. Extend it when
  you change the installer.

## Reporting a problem

Open an issue with your OS, `pwsh --version`, which player you have (`ffplay`, `afplay`, ...), and the
output of `pwsh ~/.claude/agent-chatter/chatter.ps1`.
