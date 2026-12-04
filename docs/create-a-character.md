# Make your own character

A character lives in [`profiles/profiles.yaml`](../profiles/profiles.yaml). Add one, run the generator,
and only your new lines are recorded. Everything else is reused.

## 1. Write the character

```yaml
profiles:
  grumpy-wizard:                      # id: lowercase words joined by hyphens; used in /chatter
    name: Grumpy Wizard               # shown in /chatter and the player
    tagline: Has been casting spells since before your framework existed.
    states:
      done:                           # Claude finished its turn
        voice: Algenib
        style: "Say this like an old, grumpy but secretly pleased wizard: "
        lines:
          en:
            - It is done. Don't make me do it again.
            - The spell is cast. Mostly.
            - Finished. In my day this took a week.
            - Done. Now leave me to my scrolls.
            - Behold. It works. Do not touch it.
          fa:
            - تموم شد. دیگه ازم نخواه.
            - ...
      permission:                     # Claude is waiting for your approval
        voice: Charon
        style: "Grumble this impatiently, like an old wizard who has been kept waiting: "
        lines:
          en:
            - You there! A decision is required.
            - ...
          fa:
            - ...
```

Every character needs both states, and every language listed under `languages:` at the top of the file.
`python tools/generate.py --check` tells you exactly what is missing.

## 2. Pick voices

Gemini offers 30 voices. Google describes each in one word:

| Feel | Voices |
|---|---|
| Energetic | Puck (upbeat), Fenrir (excitable), Sadachbia (lively), Laomedeia (upbeat), Zephyr (bright), Autonoe (bright), Leda (youthful) |
| Calm or warm | Sulafat (warm), Achird (friendly), Vindemiatrix (gentle), Achernar (soft), Aoede (breezy), Callirrhoe and Umbriel (easy-going) |
| Firm or urgent | Kore, Orus and Alnilam (firm), Pulcherrima (forward) |
| Character | Algenib (gravelly), Enceladus (breathy), Gacrux (mature), Zubenelgenubi (casual) |
| Neutral | Charon, Rasalgethi and Sadaltager (informative), Iapetus and Erinome (clear), Algieba and Despina (smooth), Schedar (even) |

Google does not label the voices male or female. Listen in
[Google AI Studio](https://aistudio.google.com/generate-speech) before you choose.

**Use two different voices for the two states.** That is what lets you tell "done" from "needs you"
without listening to the words.

## 3. Write lines that sound good

- **Short.** One breath: about 1 to 3 seconds. A notification that talks for ten seconds gets turned off.
- **Write how it is said.** `GOOOAL!`, `Arr!`, an ellipsis for a dramatic pause (`Victory... is yours.`).
  Capitals add emphasis.
- **The direction does the acting.** `style` is sent in front of every line and shapes the delivery; it
  is not read aloud. Describe a person and a situation ("like a football commentator after a
  last-minute winning goal"), not just an adjective.
- **Five lines per state.** One is picked at random, so variety is what keeps a character fun.
- **Keep it original.** No characters, catchphrases or voices you do not own. Parody the type, not the
  person: a tipsy pirate, not a specific film pirate.

## 4. Record

You need Python 3.10+, `pip install -r requirements.txt`, [FFmpeg](https://ffmpeg.org/) on your PATH,
and an API key for a text-to-speech endpoint that speaks the OpenAI `/audio/speech` format and serves
Gemini voices. The repo is set up for [GapGPT](https://gapgpt.app/); to use another endpoint, set
`AGENT_CHATTER_TTS_BASE_URL` and `AGENT_CHATTER_TTS_API_KEY`.

```powershell
$env:GAPGPT_API_KEY = '...'
python tools/generate.py --dry-run                 # what would be recorded
python tools/generate.py --profile grumpy-wizard   # record it
python tools/generate.py --check                   # everything present and up to date?
python tools/build_player.py                       # refresh the browser player
python tools/build_images.py                       # refresh the README cast card
```

The generator records a line again only when its text, voice, direction or model changes, so you can
edit freely. It trims the silence at both ends of every clip and saves it as MP3 in
`sounds/<id>/<state>-<lang>-NN.mp3`.

Check a few clips before you commit. If one is suspiciously long, the model may have read the direction
aloud. Rephrase the direction and run the generator again.

## 5. Try it, then share it

```powershell
./install.ps1 -Character grumpy-wizard
```

Then `/chatter preview` in Claude Code. Happy with it? Open a pull request:
[CONTRIBUTING.md](../CONTRIBUTING.md) has the checklist.

## Add a language

Add it under `languages:` (for example `de: German`), then add a `de:` list to every state of every
character. `--check` lists what is missing. The player shows a new column automatically and right-aligns
right-to-left languages (Farsi, Arabic, Hebrew, Urdu). `/chatter <id> de` works once the clips exist.
