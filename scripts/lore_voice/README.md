# The Book, read aloud

"Listen" on a page of the Book, in the game (`LoreVoice.swift`) and on hexboundapp.com/wiki.

The text of a page is the same for every player, so it is voiced **once, ahead of time**, and
served as a file. The app never calls a speech service: no key in the client, no wait for a
first listener, no bill that grows with traffic.

- Audio: `assets/v3/wiki/voice/<lang>/<hash>-<take>.m4a` in `artosetrov/hexbound-landing`, next to the book.
- `assets/v3/wiki/voice.json`: `{lang: {hash: {file, seconds}}}`.
- `hash` = first 16 hex of SHA-256 of the page as read: title, lead, paragraphs, quote, joined with `\n`,
  links stripped. **Edit a page and its Listen button goes away** until it is voiced again; an old
  recording can never read a text that has changed. Three places compute it and must agree:
  `spoken` here, `LoreVoice.spoken` in iOS, `spoken` in `wiki.html`.

## Voicing pages
1. `python3 scripts/lore_voice/lore_voice.py plan ../hexbound-landing --max-level 1`: list and price.
2. `… jobs …` prints the requests for Higgsfield `generate_audio_batch` (12 at a time). `prompt` is the hash.
3. Download each take, then `… add ../hexbound-landing <hash> take.mp3`.
4. `… prune ../hexbound-landing` after the book was rewritten.

The whole Book but the beasts was read again on 2026-12-29 with `text2speech_v2` (variant `elevenlabs`): about 0.0032
credits a character against 0.005, but one voice a take. So a page with a quote is two takes, joined by
`join_takes.py`, which also gives the owner the tone he has in the game; then `add` as usual.

## Cast
`cast.json`. The narrator is the Chronicler's voice (Fraser): it is his book, in English and in Russian. A quote is read by its
owner, with the voice he has in the game (`scripts/npc_voice/README.md`: one voice, one character).
Owners without a voice yet are read by the narrator; `plan` names them.
