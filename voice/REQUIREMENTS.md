# Voice cues: what Backend is asked to make

SpotMe's Apple Watch app will speak during a workout, because Yeshu keeps the watch's vibration off. He hears the
cues in earphones over music, or from the watch speaker outdoors. The files are made once, bundled in the app and
played offline: no API and no server change.

## Voice

- A Google voice (Gemini TTS or Cloud Text-to-Speech Chirp 3 HD, whichever access Yeshu OKs). He heard Apple's
  voice and said it is not good, so it must sound natural.
- A calm, clear running coach: steady pace, a little lift on "Go", easy to hear over music and road noise.
- The same voice, model and style settings for every file.
- Say only the text of the line. No added words, no style instructions read aloud, no beeps or music (the app adds
  its own beep).

## Step 1: samples (he picks one)

Four voices, 2 female and 2 male, at least 2 of them Indian English. One file per voice,
`voice/samples/<voice-name>.m4a`, reading these with a short pause between:

1. "Warm up. Ten minutes, easy."
2. "Run one of six. Go."
3. "Walk. Ninety seconds. Three. Two. One."

## Step 2: every line, in the chosen voice

- One file per entry of the `cues` object in `voice/cues.json` (304; `warmup_plain`, `four` and `five` were added after 7720993, so use the latest): `voice/clips/<key>.m4a`,
  the key exactly as written.
- AAC-LC in `.m4a`, mono, 24 kHz or higher, about 48 kbps.
- Silence trimmed: under 50 ms at the start, under 150 ms at the end.
- The same loudness across files: about -14 LUFS, true peak no higher than -1 dB. Very short words measure badly,
  so match those by ear.
- Lengths: `five`, `four`, `three`, `two`, `one` under 0.8 s each (they play one second apart); run, walk and cool-down lines under
  3 s; `move_…` names under 2.5 s.

## Pronunciation

Change the spelling sent to the voice as needed; keys and file names stay as they are.

| Word | Say it |
|---|---|
| Close-Grip | "close" as in near, not the verb |
| Pallof | PAL-off |
| Bayesian | BAY-zhun |
| Supine | SOO-pine |
| Ski Erg | SKEE-erg |
| Iso-Lateral | EYE-so lateral |
| Tibialis | tib-ee-AL-iss |
| Row (every exercise) | rhymes with "go" |
| E Z Bar | "easy bar", never "ee-zed" |
| metres | METE-erz |

## Handover

- Push to branch `voice-clips` of 2yk/SpotMe: the samples first, then the clips.
- With the clips, `voice/clips/manifest.json`: the voice and model used, and each key with its length in seconds.
- Before handing over: all keys present, no empty or cut-off file, a listen to a spread of them (countdown, a run
  line, the pronunciation words).
- No keys or tokens in git. Anything that costs money is told to Yeshu first.
