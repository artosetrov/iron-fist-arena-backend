# NPC voice-over

Every line an NPC speaks (`NPCGuideWidget`, `NPCSpeechBubble`, `TutorialQuestBanner`) is
looked up by its text in `Resources/Audio/NPC/npc_voice_manifest.json` and played by
`NPCVoice` (through `AudioManager.playVoice`, which ducks BGM). Text with no recording is silent.

Lookup key = the line lowercased, ASCII letters and digits only. Changing a line's wording
changes its key, so **re-voice any NPC line you edit** (or it goes silent — nothing breaks).

## Adding / changing lines
1. Edit the copy in Swift as usual.
2. `python3 scripts/npc_voice/build_catalog.py` → `catalog.new.json` (diff it against `catalog.json`;
   add the new source to the script if the line lives in a new file).
3. Generate the new lines with Higgsfield TTS (`text2speech_v2`, variant `elevenlabs`) using the
   speaker's `voice` id from `catalog.json`, the `tts` field as the prompt. Rate limit ≈ 4 parallel jobs.
4. Save the mp3s as `<id>.mp3` in a folder, then `python3 scripts/npc_voice/process_audio.py <folder>`.

## A voice has to be heard on the phone
A deep voice can read -16 LUFS and still be silent on an iPhone: the meter counts the hum under 300 Hz, the speaker
does not play it. Caspian as Grotmund was that voice: his speech band lay 19 dB under the line. So before a voice is
cast, record one line and measure it: `ffmpeg -i take.mp3 -af highpass=f=300,highpass=f=300,ebur128 -f null -` against
the same without the high-passes. A few dB apart is a voice; ten and more is a hum.
`check_audio_levels.py` fails a line whose speech band sits more than 13 dB under the whole line. `process_audio.py`
sets every line to -16 LUFS by measurement and, for the speakers in `SPEECH_UNDER_DB`, shelves the lows of a take
that growls deeper than the rest.

## The talk of the city, in two languages
Residents and keepers (`CityTalk`) speak English and Russian. The Russian text is in `CityTalkRussian.swift`, keyed by
the English line; its recording is `<id>_ru.m4a`, under the key `ru:<English key>`. The language is the player's choice in
Settings (`GameLanguage`). After any change to the city's lines run `python3 scripts/npc_voice/city_lines.py`: it names
every line without its Russian or without a recording. These were made with `elevenlabs_v4`, stability 0.35, one take
per speaker and language, cut at the pauses.

The tutorial, the hints, the shop tips and the keepers' remarks in their own shops do the same since 2026-12-29: the
Russian is in `TutorialTalk` (`Tutorial/TutorialRussian.swift`), the shop tips carry both languages themselves
(`MerchantTip`), and `build_catalog.py` lists both. Buttons are named as they stand on the screen, in English. Lines with
a number in them are written in both languages where they are made (guide verdicts, mine, guild, gem shop). Fortuna and
Finch in their old games still speak English only. These takes are `text2speech_v2`, variant `elevenlabs`, one take per line.

The tavern (`TavernTalk`, `TavernSceneLife`, `TavernLore`) speaks the same way, and the same check reads it. Its Russian
stands beside the English in `t("…", "…")`. People say their first line themselves, in the first person (Art, 2026-12-28). The narrator says the first line about every thing,
the hero's trophies and the first line of a page of the Book. **What people mutter to themselves has a voice too** (Art,
2026-12-30: "voice the talk in the tavern"), and so has Grotmund at his counter (`TavernBar.swift`). Left without one on
purpose: the Book's paragraphs after the first line, the receipt, a line with a number in it.

## What heroes shout
A duel has voices of its own since 2026-12-30: ten throats, a man and a woman of each race, 28 to 31 lines each, in both
languages. The words are in `HeroShouts.swift`; everything about the recordings is one script, `hero_shouts.py`: it writes the
requests, cuts the takes at their words, measures them, gives a race its throat and lists the files in
`hero_shouts_manifest.json`, beside the NPCs' manifest. The key is the voice's name before the English line ("orcf In half! And
in half again!"). Run without arguments it names every line that has no recording, is too long, or shows in Russian who is a
man and who a woman, and every recording nobody says; CI runs it so.

**The first set was thrown away** (Art, the same day: "boring, too positive, too soft"). It was as loud as this one and every
word was clear, and it sounded glad. So the hate is measured now: a model of emotion says how pleasant a voice is, 0…1
(`moods`). The old set had 0.37 on the average. What brought it down, one thing after another:
- the direction names a feeling and a throat, not a trade: "furious, hoarse, spitting the words";
- the words in CAPITALS, a turn of `dialogue` for each line, stability 0 (0.3 smooths the rage away);
- every line said two ways, a weak one up to four, and the least pleasant one kept whose words a speech model understands;
- the throats: everybody overdriven, with a growl under the voice. A woman keeps her pitch and has less of the growl: lowered
  like the men she was heard as one of them. The she-demon is the exception, she has somebody else's voice under her own.
Seed Audio refused such words as violent; `elevenlabs_v4` says them.

This set: 146 lines, 584 recordings (12 MB), -16 LUFS, peaks under -1 dBFS, 1.3 to 3.8 seconds; 405 credits. 32 of them are
the very recordings of the trial Art said yes to. The other 552 have 0.17 on the average (Russian 0.18, English 0.15), and the
speech model gets back 85 % of the letters and more of all but two: «Рёбра в труху!» of both orcs. A line whose words
themselves are glad ("Scream louder! I like it!") stays near 0.4 however it is said: the model hears words too. Where the
throat drowns the words, half of it is used (`throat`, `much`): six recordings. The gender model hears a woman in about nine
of ten lines of the women; in two of three Russian lines of the orc woman it hears a man, and in the she-demon nearly always.

## Cast (Higgsfield preset voices)
**Check who is speaking.** Names mislead: before giving anybody a new voice, listen to it or run a gender model over a
take (`audeering/wav2vec2-large-robust-6-ft-age-gender`). Pitch alone does not tell.

**One voice, one character** (Art, 2026-12-25): never give a voice below to anyone else. Vlad is the intro film's narrator.

Each speaker also has a face: `Assets.xcassets/NPC/npc-<speaker>` (waist-up, 256 pt) and `npc-<speaker>-face` (round avatars). `NPCVoice.speaker(for:)` reads the speaker from the recording name, so any recorded line shows the portrait of whoever voices it — a new speaker needs both a voice and a portrait (`docs/08_prompts/NPC_PORTRAITS_PROMPTS.md`).

| speaker | NPC | voice |
|---|---|---|
| tavern | Tavern Keeper Grotmund, tutorial guide | Holden (2026-12-26, picked by Claude on measurements: low, dry, even). Caspian could not be heard on a phone (Art: «скелета вообще не слышно»); Bram was too cheerful |
| arena | Arena Master | Gideon |
| merchant | Merchant | Knox (Art's pick 2026-12-25) |
| sage | Sage | Alistair |
| healer | Healer | Imogen |
| medic | Field Medic | Tamsin |
| smith | Blacksmith | Reid |
| dungeon | Gretta, the gate guard | Opal in the tavern (2026-12-28, picked by Claude: old, low, even; the gender model hears a woman). Since 2026-12-29 the old Dungeon Guide hints are hers too |
| mine | Mine Foreman | Barrett |
| herald | Herald | Harrison |
| chronicler | Chronicler | Fraser |
| finch | Finch (Shell game) | Callum |
| fortuna | Lady Fortuna | Vesper |
| scavenger | The Scavenger (Black Market keeper) | Archie |
| narrator | says what the hero sees: the `line` of the painted things and the skies, the tavern's things | Fraser, the Book's narrator |
| digger | Mort the Gravedigger | Alden |
| knight | Sir Osric the Legless | Desmond |
| doctor | Doctor Vran, the corpse cart | Ian |
| cultist | the Night Feeder | Cillian, two semitones down |
| butcher | the Butcher | Bob, five semitones down (Onyx is a woman: Art heard it, 2026-12-26) |
| thief | the Thief | Benji (Remy is a woman too) |
| rat | the Rat | nobody: it squeaks (Art, 2026-12-30). Its lines are the takes of `scripts/sfx/rat_squeak.py` |
| skeleton | Leaky, on the tavern's balcony | Emmett, with an echo of an empty chest |
| orc | Sleepless, beside him | Ken, three semitones down |
| wolf | Mangy, beside them | Jake, four semitones down |
| smoker | the Smoker by the far room, who does not drink | Alexey |

The four on the balcony have no portraits: they speak only in the bubble over the hall (`NPCRemark`), never in a talk.

The heroes' shouts (2026-12-30, picked by Claude on measurements: the sex a listener hears after the throat, how much hate
there is in the voice, how clear the Russian is; Ginger, Onyx and Raina sound like men when they shout, Roxie could not be made
to hate): human Callan and Marisol, orc Orion and Zelda, skeleton Arthur and Mabel, demon Alexey and Sloane, beastfolk Bram and
Skye.

Taken as well, by those who so far speak only in the Book (`scripts/lore_voice/cast.json`): King Rothgar = Sterling.
The keepers of the trials (2026-12-26, the same way): Bragg = Brooks, Verath = Julian, Pyrox = Marcus, Mycora = Soraya,
Magroth = Landon, Iskarn = John, Gyrrax = Mark, Lumenar = Miles, Ulghara = Helena, Malachar = Jasper,
He Who Remembers = Xavier, five semitones down.
