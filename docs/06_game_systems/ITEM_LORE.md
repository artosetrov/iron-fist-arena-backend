# Item lore: every thing is a page of one story

- **Source:** `scripts/items/src/*.txt` (316 items, EN and RU), `scripts/items/fallen.py` (who died where). Run `python3 scripts/items/build.py`: it checks every link, the lengths and the hidden word, then writes `backend/src/lib/game/item-lore.json` and `fallen-hundred.ts`. After a change of the 66 things or of a card line also run `npx tsx scripts/generate-items-world-migration.ts`.
- **Canon:** the Book (143 entries on the site). `scripts/items/book.json` lists the entry ids a story may link to.
- **What the player sees:** `line` is always on the card (`items.description`). `tale`, the Book entries and the linked things open once the account has found the item (`GET /api/items/lore?catalog_id=`); selling it does not close them (`item_discoveries`). A linked thing the account lacks is told of, not named. A set tells the story of its former owner when all six kinds of piece have been found.
- **The fallen hundred:** ten dungeons, ten bosses each, one dead hero and his thing for every boss. 66 are new, 27 are the old trophies, 7 are legendaries that the shop also sells as copies.
- **Fields:** `origin` (who made it or where it is from), `era`, `thread` (the hidden story it belongs to), `book`, `rel` (links are shown both ways).
- **The hidden word:** the first letters of the English tales of eight Reckoner things, by item level, read LOOK LEFT. The clue is on `glove_inkstained`. Do not reword the first word of those tales.
- **Tone:** dry, short, concrete, cruel, a little funny. No "god" except from the Church. The true name of He Who Remembers is not spoken.
- **Pictures:** the 66 have their own (`Items/fallen_*`, prompts in `docs/08_prompts/FALLEN_HUNDRED_PROMPTS.md`). An app older than them downloads the same picture from `backend/public/items` by `image_url`.
- **Collection:** `GET /api/items/collection` lists every thing by origin; what the account has not found yet has no name and no picture. In the app: Achievements → Collection, and the tale opens from the item card.
- **Languages:** both routes take `lang=ru`; the app sends the language chosen in the Book.
