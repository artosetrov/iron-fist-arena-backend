# Premium Avatars — prompts (2026-10-14, сетка и v2 — 2026-12-19)

120 премиум-аватаров. 80 от 2026-10-14: по 8 на (раса × пол), по 2 на класс (warrior / rogue / mage / tank), первый в паре — **epic, 400 гемов**, второй — **legendary, 800 гемов**. 40 от 2026-12-19: по одному на класс, sort 13–16, цены от 2500 золота до 800 гемов. Класс выражен только в арте — схема `appearance_skins` не менялась.

- v2 (2026-12-19): `nano_banana_3`, 1:1, 2k; все 120 стоят на общей сетке, пайплайн — `scripts/avatar_grid.py` (раздел ниже).
- v1 (2026-10-14, история): `nano_banana_2_1`, 1:1, 2k, thinking medium; референсы — дефолтный бюст той же расы+пола + дефолт другого пола; bbox-ингест `scripts/ingest_generated_sprite.py <raw> <key> --pt 256`. Для аватаров больше не используется.
- В БД: `image_key = skin_key`, `image_url = NULL` (бандл-first через `CachedAssetImage`). Миграции: `20261014_premium_avatars`, `20261219_avatar_grid_beastfolk`.

## Сетка аватаров и v2 (2026-12-19)

**Что было не так.** Старый ингест (`ingest_generated_sprite.py`) обрезал каждый портрет по своему bbox + 3%. Шляпа, крылья или длинное оружие делали голову маленькой, голая голова — огромной: высота лица гуляла в 2.3 раза (0.105–0.24 кадра). Фиолетовые персонажи частично вырезались вместе с magenta-фоном: дыры до 60% (poodle), 28% (trickster), 17% (soul lich).

**Сетка** (`scripts/avatar_grid.py`), доли квадратного холста 256 pt (768 px @3x):

| Линия | Значение | Как мерить |
|---|---|---|
| `EYE` | 0.375 | зрачки; у черепа — центры глазниц; у зверя — глаза |
| `CHIN` | 0.525 | низ челюсти. Под бородой или маской — челюсть, не борода. У зверя с мордой — нижняя челюсть под глазом, не кончик морды. У черепа с открытым ртом — где была бы закрытая челюсть |
| `CX` | 0.500 | середина черепа (не волос, не шапки) |

Высота лица = 0.150 холста, над черепом ~0.2 на шапки и рога (могут касаться верхнего края). Бюст уходит за нижний край. `MAX_GROW = 0.09`: лицо может вырасти до 9%, чтобы закрыть щель снизу. Сдвиги `dx`/`dy` (±0.06) — только чтобы унести за край прямой срез исходника.

**Пайплайн.** Генерация `nano_banana_3`, 1:1, 2k → вырезка ключа (`key_out` → `unmix_key_haze` → `bleed`) → замер eye/chin/cx на разлинованном листе → `python3 scripts/avatar_grid.py --batch scripts/avatar_grid.json [--only key] --src-root <raw>` → imageset @1x/@2x/@3x. Замеры, job id Higgsfield и сдвиги всех 120 премиум-скинов лежат в `scripts/avatar_grid.json`. **Аватары героев никогда не гоняем через bbox-ингест.**

**Ключ.** Magenta `#FF00FF` по умолчанию; зелёный `#00FF00` для фиолетовых персонажей (star_oracle, iron_maiden, bone_king, hexer, velvet_mask, candle_witch). Остаток ключа после вырезки — 0% у всех 120.

**Шаблон промпта v2.** Image 1 и 2 — референсы стиля и расы (старые премиум-аватары той же расы, уже поставленные на сетку); Image 3 — старый арт того же персонажа (только при перерисовке, если в нём нет дыр от ключа).

```
Images 1 and 2 are STYLE AND RACE REFERENCES[; Image 3 shows this exact character]. Match their art style exactly - the same pen-and-ink linework with watercolour wash, the same thick hand-drawn outlines with varying weight, the same grotesque ugly-funny caricature faces, the same saturated palette and level of detail. Do NOT copy the outfit, face or pose of Images 1 and 2. [Image 3 shows this exact character: keep its face, outfit, colours and props, but redraw it with normal proportions and the framing below.]

ASSET: A half-body character portrait, 3/4 view, of a {gender} {race | anthropomorphic beast-folk}: {DESCRIPTION}. Expressive face full of personality, a {class}-class hero. FRAMING: the whole upper body down to the belt is visible and cut off flat by the bottom edge; the head, from the top of the skull to the chin, takes about one quarter [wide subjects: one fifth] of the image height and sits in the upper half of the image. Normal heroic proportions: the head is not oversized and the body is not undersized. [LEGENDARY line as in v1] Hand-drawn ink and watercolor illustration, pen-and-ink linework with watercolor wash coloring, grotesque caricature, dark fantasy cartoon. Thick hand-drawn outlines. Lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground. Flames, glow and magic are painted as solid opaque ink-and-watercolour shapes, no soft bloom, no transparent wisps, no smoke haze, no light rays. Hats, horns, crowns, wings and weapons stay inside the frame. No cast shadow, no ground plane, no background scene, no pattern, no stripes, no frame, no border. One character only, centred. The ENTIRE background is one flat, uniform, solid {bright magenta colour (#FF00FF) | bright green colour (#00FF00)} edge to edge, with absolutely nothing else in the frame. Not a 3D render, not a photo, no text, letters or logos.
```

**Если персонаж обрезан или слишком крупный** (щель снизу на сетке или прямой срез сбоку): не `outpaint_image` — он пересобирает всю сцену (дорисовал пол, лишние руки и мечи). Работает так: уменьшить сырую генерацию, чтобы лицо было 0.135 кадра, глаза на 0.34, череп по центру, положить на поле цвета ключа (`up/pad_<key>.png`) и попросить nano_banana_3 «дорисовать»:

```
Image 1 is an unfinished illustration. The character is already drawn at the right size and in the right place, but its body, arms, clothes, armour, shield, weapons and props stop at straight edges where the drawing was cut off. Finish the illustration: continue everything past those straight edges so the figure is whole and natural - shoulders, arms, hands, torso, armour and props fully drawn, the whole upper body down to the belt, cut off flat only by the bottom edge of the image. Keep the head, face, expression and everything already drawn exactly as it is, at the same size and in the same position: do not move, enlarge, shrink or redraw the character. [style, lighting, background and no-text lines as in v2]
```

Так починены 15: death_duchess, alchemist, bone_valkyrie, inferno_lord, brimstone_matron, abyss_warden, brimstone_brute, hellknight, boar_bulwark, rhino_guard, iron_matron, shieldbearer, stone_mother, crypt_warden, tombguard.

**Без рун и букв.** Руны, которые читаются как латиница, — это текст в PNG. Перерисованы: lich_queen (парящие руны), hellfire_empress (огненное кольцо с рунами), stone_mother (зелёные руны на камне), crypt_warden (руны на щите).

**Что перерисовано.** Все 80 премиум-скинов 2026-10-14 перерисованы в v2 и стоят на сетке (Image 3 = старый арт; у персонажей с дырами от ключа — без старого арта). 6 исходных скинов с CDN (список ниже) пока не на сетке: домен `gqnyozmqbhgzprsftdzp.supabase.co` закрыт для облачной среды, скачать их не удалось.

### Beastfolk: собаки → звери

Раса `dogfolk` в базе и коде не переименована (enum, сохранённые герои, ассеты), но в UI называется **Beastfolk** (`CharacterOrigin.displayName`). Волки и лисы остались, остальные 10 собак перерисованы в других зверей под новыми ключами: слот, rarity, цена и sort те же, владельцы и надетые переезжают в миграции `20261219_avatar_grid_beastfolk`.

| Было | Стало | Имя | Класс | Rarity | Описание |
|---|---|---|---|---|---|
| `dogfolk_f_boxer` | `dogfolk_f_lioness` | Lioness | warrior | epic | a proud lioness-headed gladiator woman with a scarred muzzle and a thick tawny ruff, a bronze shoulder guard, leather straps across the chest, a short curved sword, a fierce confident snarl |
| `dogfolk_f_bastion_matriarch` | `dogfolk_f_ursa_matriarch` | Ursa Matriarch | tank | legendary | a towering she-bear matriarch knight with a broad furry brown bear face and small fierce eyes, heavy bronze plate engraved with gold paw motifs, a huge tower shield with a gilded bear crest, a fur cloak |
| `dogfolk_f_poodle_enchantress` | `dogfolk_f_owl_seer` | Owl Seer | mage | epic | a wise snowy-owl-headed seer woman with huge round amber eyes and a small hooked beak, a white and grey feathered face, a deep blue star-patterned shawl, a crystal pendulum swinging from her clawed hand |
| `dogfolk_f_shepherd_guard` | `dogfolk_f_tortoise_warden` | Tortoise Warden | tank | epic | a stubborn tortoise-headed warden woman with a wrinkled beaked face, a domed shell on her back, a riveted iron gorget, a round iron-rimmed shield, a heavy mace, a slow unshakable stare |
| `dogfolk_m_bulldog` | `dogfolk_m_bull_brute` | Bull Brute | warrior | epic | a massive bull-headed warrior with a brass ring through his nose and one chipped horn, a spiked leather harness, a heavy iron cleaver over the shoulder, an angry snort |
| `dogfolk_m_jackal` | `dogfolk_m_rat_cutpurse` | Rat Cutpurse | rogue | epic | a twitchy rat-headed cutpurse with long whiskers and a crooked yellow-toothed grin, a tattered grey hood, a dagger and a purse of stolen coins, a long pink tail curled over his shoulder |
| `dogfolk_m_shadow_hound` | `dogfolk_m_panther_shade` | Panther Shade | rogue | legendary | a sleek black panther-headed assassin with glowing green eyes, a midnight-blue leather coat with silver buckles, twin curved daggers, a silver earring, a silent predatory smirk |
| `dogfolk_m_beagle_scholar` | `dogfolk_m_toad_shaman` | Toad Shaman | mage | epic | a warty toad-headed shaman with bulging golden eyes and a wide grinning mouth, a necklace of bones and shells, a gnarled staff with a glowing green gem, a moss-green swamp cloak (wide framing: shoulders and both arms fully inside the frame, empty space on both sides) |
| `dogfolk_m_mastiff` | `dogfolk_m_boar_bulwark` | Boar Bulwark | tank | epic | a stocky boar-headed guardian with big curved tusks and a bristly snout, heavy chainmail, a big round wooden shield studded with iron, a stubborn grumpy scowl |
| `dogfolk_m_iron_saint` | `dogfolk_m_croc_warlord` | Croc Warlord | tank | legendary | a colossal crocodile-headed warlord with a long toothy snout and scaly green hide, ornate black-and-gold plate armour, a tower shield shaped like a crocodile skull, a crown of bronze spikes, cold yellow slit eyes |

### 40 новых платных (sort 13–16)

По одному на класс для каждой расы и пола: warrior 13, rogue 14, mage 15, tank 16. Цены: uncommon 2500 🪙, rare 8000 🪙, epic 400 💎, legendary 800 💎. Миграция `20261219_avatar_grid_beastfolk`, картинки в бандле (`image_url = NULL`, `image_key = skin_key`). Выкатывать вместе с билдом, в котором эти imageset'ы.

| skin_key | Имя | Класс | Rarity | Цена | Описание |
|---|---|---|---|---|---|
| `human_m_pit_champion` | Pit Champion | warrior | rare | 8000 🪙 | a battered arena champion with a cauliflower ear and a missing tooth, a lion-mane helmet pushed back on his head, a net and a trident over his shoulder, a leather arm guard, a cocky grin |
| `human_m_highwayman` | Highwayman | rogue | uncommon | 2500 🪙 | a dashing highwayman with a tricorne hat and a black eye-mask, a long red coat with brass buttons, a flintlock pistol raised beside his face, a smug crooked smile |
| `human_m_storm_magus` | Storm Magus | mage | legendary | 800 💎 | a fierce storm magus with wild white hair standing on end, a deep blue robe with silver lightning embroidery, a lightning-forked staff, painted lightning arcs crackling between his fingers, glowing white eyes |
| `human_m_gate_warden` | Gate Warden | tank | epic | 400 💎 | a broad grizzled city gate warden with a bushy grey moustache, a dented barbute helmet, a halberd and a big heater shield with a tower emblem, a stern unimpressed frown |
| `human_f_blade_dancer` | Blade Dancer | warrior | epic | 400 💎 | a lithe blade dancer with a tight black braid and kohl-lined eyes, a crimson silk sash over a light mail shirt, two curved scimitars crossed in front of her chest, a fierce focused smile |
| `human_f_velvet_mask` | Velvet Mask | rogue | legendary | 800 💎 | a cunning noble spy with a silver half-mask and powdered curls, a high-collared plum velvet coat with gold embroidery, a stiletto hidden in a lace cuff, a knowing smirk |
| `human_f_herbalist` | Herbalist | mage | uncommon | 2500 🪙 | a cheerful herbalist with rosy freckled cheeks and wild curly red hair, a straw hat stuffed with dried herbs, a mortar and pestle, a satchel of bottles and roots |
| `human_f_bell_warden` | Bell Warden | tank | rare | 8000 🪙 | a stout temple bell warden with a shaved head and a stern face, bronze plate armour engraved with bells, a big bronze bell carried as a shield, a heavy hammer |
| `orc_m_gutripper` | Gutripper | warrior | uncommon | 2500 🪙 | a scarred one-eyed orc raider with a rusty eye patch, a jagged saw-toothed sword, a patchwork leather vest, a gap-toothed snarl |
| `orc_m_trapper` | Trapper | rogue | rare | 8000 🪙 | a crafty orc trapper with a wolf-skull cap, iron traps and snares hanging from his belt, a short hand axe, a fur-lined vest, a sly squint |
| `orc_m_spore_shaman` | Spore Shaman | mage | epic | 400 💎 | a hunched orc spore shaman with glowing mushrooms growing on his shoulders, a mossy hood, a staff of twisted roots, spore puffs painted as solid round shapes, half-closed dreamy eyes |
| `orc_m_iron_khan` | Iron Khan | tank | legendary | 800 💎 | a massive orc khan in layered black iron lamellar armour with gold rivets, a fur-trimmed horned helmet open at the face, a huge spiked round shield, a long braided topknot, a commanding scowl |
| `orc_f_tusk_reaver` | Tusk Reaver | warrior | rare | 8000 🪙 | a ferocious orc reaver woman with gold-capped tusks and thick war braids, bone-plated armour, a heavy two-handed flail over her shoulder, a battle roar |
| `orc_f_shadow_tusk` | Shadow Tusk | rogue | epic | 400 💎 | a lean orc assassin woman with a black hood and dark eye paint, a curved poisoned knife, dark leather armour with many pouches, a predatory grin |
| `orc_f_storm_mother` | Storm Mother | mage | legendary | 800 💎 | an elder orc storm mother with long white braids and lightning-blue eyes, a cloak of thunderbird feathers, a drum of hide and bone, painted lightning crackling around her raised hand |
| `orc_f_cauldron_guard` | Cauldron Guard | tank | uncommon | 2500 🪙 | a burly orc cook-guard woman with a cooking-pot helmet, a giant iron ladle as a mace, a battered frying pan as a shield, a greasy apron over chainmail, a grumpy scowl |
| `skeleton_m_dread_champion` | Dread Champion | warrior | legendary | 800 💎 | a skeleton champion in black and crimson lacquered plate armour with a fan-shaped crest, a long curved greatsword, red flame in his eye sockets, a tattered crimson banner on his back |
| `skeleton_m_gravedigger` | Gravedigger | rogue | uncommon | 2500 🪙 | a skeleton gravedigger with a battered top hat, a shovel over his shoulder, a small lantern, stolen grave rings on his finger bones, a toothy grin |
| `skeleton_m_bone_alchemist` | Bone Alchemist | mage | rare | 8000 🪙 | a skeleton alchemist with a cracked monocle in one eye socket, a stained leather coat, bubbling vials tucked in his ribcage, a glowing green flask in his bony hand |
| `skeleton_m_barrow_knight` | Barrow Knight | tank | epic | 400 💎 | a heavy armoured skeleton barrow-knight in moss-covered bronze plate, a round burial shield, a rusted great helm open at the face, pale green eye lights |
| `skeleton_f_bone_reaver` | Bone Reaver | warrior | uncommon | 2500 🪙 | a skeleton warrior woman with a tattered red scarf and a dented round helm, a notched bearded axe, rusty mail, blue eye lights |
| `skeleton_f_masquerade` | Masquerade | rogue | epic | 400 💎 | a skeleton rogue woman in a faded emerald ball gown, a jewelled masquerade mask over her skull, a dagger hidden in a lace fan, golden eye lights, a sly tilted head |
| `skeleton_f_candle_witch` | Candle Witch | mage | rare | 8000 🪙 | a skeleton witch with melted candles stuck on her wide-brimmed hat, a moth-eaten violet cloak, a grimoire chained to her wrist, small candle flames painted as solid shapes |
| `skeleton_f_ossuary_saint` | Ossuary Saint | tank | legendary | 800 💎 | a skeleton paladin woman in gilded bone-white plate decorated with carved skulls, a tower shield shaped like a cathedral window, a halo-shaped crest of bones, calm blue eye flames |
| `demon_m_chain_reaver` | Chain Reaver | warrior | rare | 8000 🪙 | a muscular dark-red demon with curling ram horns, hooked chains wrapped around his arms, a spiked iron gauntlet, a scarred chest harness, a savage grin |
| `demon_m_soul_broker` | Soul Broker | rogue | legendary | 800 💎 | a slick grey-skinned demon broker with slicked-back black hair between small horns, a fine black-and-gold coat, a contract scroll and a quill, a glowing soul-gem ring, a charming toothy smile |
| `demon_m_ember_acolyte` | Ember Acolyte | mage | uncommon | 2500 🪙 | a young orange-skinned demon acolyte with stubby horns, a singed red hood, a small iron censer with painted flame shapes, a nervous excited grin |
| `demon_m_furnace_guard` | Furnace Guard | tank | epic | 400 💎 | a huge soot-black demon guard with a furnace grate in his chestplate glowing orange, thick curved horns, a heavy iron door carried as a shield, a stony scowl |
| `demon_f_ashen_valkyrie` | Ashen Valkyrie | warrior | legendary | 800 💎 | a pale ash-skinned demon warrior woman with black feathered wings folded behind her, curved horns with silver rings, obsidian armour with red cracks, a long spear with a burning tip |
| `demon_f_cutthroat` | Cutthroat | rogue | uncommon | 2500 🪙 | a scrappy grey-skinned demon cutthroat woman with a chipped horn, a red bandana, two serrated knives, a mischievous smirk |
| `demon_f_blood_oracle` | Blood Oracle | mage | epic | 400 💎 | a crimson demon oracle woman with a third eye on her forehead, long black hair with gold beads, a dark red robe with golden runes, a floating bowl of blood painted as solid shapes |
| `demon_f_brass_bulwark` | Brass Bulwark | tank | rare | 8000 🪙 | a broad demon guardian woman with copper skin and short thick horns, brass plate armour with rivets, a big brass shield shaped like a demon face, a stern jaw |
| `dogfolk_m_bear_berserker` | Bear Berserker | warrior | legendary | 800 💎 | a huge brown bear-headed berserker with a scarred snout, a horned iron helm, a fur cloak, a massive double-bladed axe, a roaring open mouth |
| `dogfolk_m_raccoon_bandit` | Raccoon Bandit | rogue | uncommon | 2500 🪙 | a sly raccoon-headed bandit with a natural black eye-mask, a tattered grey cloak, a sack of loot over his shoulder, a lock-pick between his teeth |
| `dogfolk_m_ram_druid` | Ram Druid | mage | rare | 8000 🪙 | a ram-headed druid with big curled horns hung with charms, a mossy green robe, a staff of living wood sprouting leaves, calm wise eyes |
| `dogfolk_m_rhino_guard` | Rhino Guard | tank | epic | 400 💎 | a hulking rhinoceros-headed guard with a great horn on his snout and grey armoured hide, heavy iron pauldrons, a tower shield, a calm unbreakable stare (: shoulders and both arms fully inside the frame, empty space on both sides) |
| `dogfolk_f_croc_huntress` | Croc Huntress | warrior | rare | 8000 🪙 | a fierce crocodile-headed huntress woman with a long toothy snout and green scaly hide, bone-and-leather armour, a barbed spear, swamp reeds tied in her harness, yellow slit eyes |
| `dogfolk_f_tigress_blade` | Tigress Blade | rogue | legendary | 800 💎 | an elegant tigress-headed duelist woman with bold black stripes, a crimson silk coat with gold trim, a slim curved sword, golden eyes, a sharp fanged smile |
| `dogfolk_f_hare_witch` | Hare Witch | mage | uncommon | 2500 🪙 | a twitchy hare-headed witch woman with long floppy ears hanging down, a patched green shawl, a crooked wand with a carrot charm, big nervous eyes |
| `dogfolk_f_badger_shieldmaiden` | Badger Shieldmaiden | tank | epic | 400 💎 | a stocky badger-headed shieldmaiden with a black-and-white striped face, a dented iron helm, a big round shield, a short war-pick, a stubborn frown |

### Стартовый Knight (2026-12-22)

`human_m_knight` — бесплатный скин по умолчанию для всех людей-мужчин. На CDN под этим ключом с 2026-03-21 лежал остроносый старик в шляпе с посохом (тот же, что `hero_portrait_14`). Теперь портрет в бандле: клиент берёт бандл раньше CDN, база и CDN не менялись. Job `1f73c649-ca4f-451a-92c9-23396c74e23d`, шаблон v2, референсы sellsword и gate_warden. Описание: a sturdy household knight with a strong square jaw, short stubble, thick dark eyebrows and one small scar through the eyebrow, an open-faced steel bascinet helmet with the visor pushed up, plain battered steel plate armour with visible rivets and a mail collar, a faded blue cloth surcoat, both gauntlets resting on the pommel of a simple longsword; a plain common look, no gold, no ornaments. Остальные 9 — ниже.

### Остальные стартовые скины (2026-12-24)

Art: «первые аватарки разных размеров, у одного просто голова, у другого маленький со всем туловищем». 9 бесплатных скинов по умолчанию перерисованы по шаблону v2 (Image 3 = старый арт) и стоят на сетке в бандле, клиент берёт бандл раньше CDN; база и CDN не менялись. Job id и замеры — `scripts/avatar_grid.json`.

| skin_key | Исходник (Image 3) |
|---|---|
| `human_f_archer` | `User/Hero/image 218.png` (совпал с CDN по md5) |
| `orc_m_berserker` | скриншот экрана Appearance от Арта (первая перерисовка взяла чужого орка, исправлено) |
| `orc_f_huntress` | `User/Hero/image 224.png` — то же |
| `skeleton_m_bone_warrior` | `User/Hero/image 280.png` (md5), зелёный ключ |
| `skeleton_f_banshee` | `User/Hero/image 253.png` (md5) |
| `demon_m_fiend` | скриншот экрана создания героя: файла в репо нет |
| `demon_f_demoness` | `User/Hero/image 239.png` (md5) |
| `dogfolk_m_alpha` | `User/Hero/image 247.png` (md5) |
| `dogfolk_f_feral` | `User/Hero/image 248.png` (md5) |

Все, кроме `skeleton_m_bone_warrior`, прошли «дорисовку» (лицо 0.135, глаза 0.34). Подбородок у пса и лисы замерен по низу открытой пасти, у демона чуть выше настоящего: по строгому правилу звери выходили заметно крупнее людей, а Fiend мельче.
### 24 платных скина sort 2–4 (2026-12-24)

Исходники нашлись в `User/Hero` по md5 против `storage.objects`. Рисовались за один проход: старый арт (256 px) заранее уменьшен и поставлен на поле ключа так, чтобы лицо было 0.135, а глаза на 0.34, и дан как Image 3 с просьбой «перерисуй чётко, голову оставь того же размера и на том же месте, тело продолжи до бёдер». В сетку попали 21 из 24, трём (howler, swift_paw, brute) понадобилась дорисовка низа. Подбородок в `avatar_grid.json` у части скинов сдвинут на 5–15%, чтобы головы были одного размера на вид: у длинных лиц строгий замер давал маленький череп.

**Шесть скинов без исходника** (`demon_f_succubus`, `human_f_priestess`, `human_f_sorceress`, `human_m_paladin`, `orc_m_warchief`, `skeleton_m_death_knight`) нарисованы заново 2026-12-24 по имени и редкости, см. раздел в конце. Старый арт с CDN не видели, поэтому лица другие.

### Боты

NPC-боты арены — именной ростер на скинах слотов 5–12 (`backend/src/lib/game/bot-roster.ts`, #116). Ростер оставляет старые ключи 10 перерисованных собак: в сторовых билдах до 2026-12-19 есть только их арт, а билды с этого PR показывают по старому ключу нового зверя (`GameDataCache.renamedSkins`). 150 засеянных ботов в БД носили `warlord`/`barbarian`/`sorceress`/`huntress` (ни один не совпадал со скином, клиент брал случайный портрет из пула). Миграция `20261219_avatar_grid_beastfolk` даёт каждому скин его расы, пола и класса из ростера (без 10 перерисованных собак), сид — тоже.

---

## Шаблон промпта (v1, 2026-10-14)

```
Images 1 and 2 are STYLE AND RACE REFERENCES: match their art style exactly — the same pen-and-ink linework with watercolour wash, the same thick hand-drawn outlines with varying weight, the same grotesque ugly-funny caricature proportions, the same saturated palette and level of detail, and the same race anatomy. Do NOT copy their outfit, pose or composition.

ASSET: A half-body character portrait (head, shoulders and chest, cut off at mid-torso), 3/4 view, of a {male|female} {race word}: {DESCRIPTION}. Expressive face full of personality, a {class}-class hero. [legendary: This is a LEGENDARY premium look: the most ornate, prestigious and detailed outfit, with rich gold or precious accents and a striking silhouette.] Hand-drawn ink and watercolor illustration, pen-and-ink linework with watercolor wash coloring, grotesque caricature, dark fantasy cartoon. Thick hand-drawn outlines. Flames, glow and magic are painted as solid opaque ink-and-watercolour shapes, no soft bloom, no transparent wisps, no smoke haze, no light rays. No cast shadow, no ground plane, no background scene, no pattern, no stripes, no frame, no border. One character only, centred, the bust filling about 85% of the frame, cut off flat at the bottom edge at mid-torso. The ENTIRE background is one flat, uniform, solid bright magenta colour (#FF00FF) edge to edge, with absolutely nothing else in the frame. Not a 3D render, not a photo, no text, letters or logos.
```

## Список v1 (2026-10-14)

10 собачьих строк ниже заменены зверями 2026-12-19 (таблица «Beastfolk» выше); остальные 70 перерисованы в v2 под теми же ключами.

| skin_key | Имя | Класс | Rarity | Цена | Описание |
|---|---|---|---|---|---|
| `human_m_sellsword` | Sellsword | warrior | epic | 400 💎 | a scarred mercenary with a broken nose and a crooked grin, a greatsword strapped across his back, a stained red gambeson with mismatched pauldrons, coin pouches on a bandolier |
| `human_m_crusader` | Crusader | warrior | legendary | 800 💎 | a fanatical crusader with a burning-eyed stare and a shaved head, gilded plate armour with a red tabard bearing a sun sigil, a flaming sword hilt over the shoulder, prayer scrolls nailed to the pauldrons |
| `human_m_cutpurse` | Cutpurse | rogue | epic | 400 💎 | a shifty pickpocket with a thin moustache and darting eyes, a dark hood thrown back, a dozen stolen rings on his fingers, a dagger twirling in one hand, lock-picks tucked behind his ear |
| `human_m_nightblade` | Nightblade | rogue | legendary | 800 💎 | a cold master assassin with a black half-mask and one white scarred eye, a midnight-blue leather coat with silver buckles, twin curved daggers crossed on the chest, a raven perched on his shoulder |
| `human_m_alchemist` | Alchemist | mage | epic | 400 💎 | a frazzled alchemist with singed eyebrows and huge goggles pushed up on his forehead, a leather apron full of bubbling vials, one green potion smoking in his hand, soot on his face |
| `human_m_archmage` | Archmage | mage | legendary | 800 💎 | an ancient archmage with an enormous braided white beard and a tall star-embroidered hat, deep violet robes with gold trim, a floating spellbook beside him and a crackling blue orb in his palm |
| `human_m_shieldbearer` | Shieldbearer | tank | epic | 400 💎 | a stocky veteran shieldbearer with a thick ginger beard, a dented kite shield bigger than his torso, a chainmail coif and a squashed nose, a calm stubborn expression |
| `human_m_bastion_lord` | Bastion Lord | tank | legendary | 800 💎 | a massive lord commander in white-and-gold full plate, a lion-crested great helm tucked under one arm revealing a square-jawed face, a tower shield emblazoned with a golden lion, a fur-lined cape |
| `human_f_shieldmaiden` | Shieldmaiden | warrior | epic | 400 💎 | a fierce shieldmaiden with a blonde braid and freckles, a round wooden shield painted with a wolf, a bronze-scaled hauberk, a bearded axe over her shoulder, a gap-toothed battle grin |
| `human_f_valkyrie` | Valkyrie | warrior | legendary | 800 💎 | a radiant valkyrie with a winged silver helm and long platinum braids, polished silver armour with gold filigree, white feathered wings folded behind her, a spear with a glowing tip |
| `human_f_duelist` | Duelist | rogue | epic | 400 💎 | a smug duelist with a feathered tricorne and a beauty mark, a slashed crimson doublet with puffed sleeves, a rapier raised in salute, one eyebrow cocked arrogantly |
| `human_f_shadow_queen` | Shadow Queen | rogue | legendary | 800 💎 | the queen of thieves with a black lace veil and a sly red-lipped smile, a hooded cloak of night-black velvet, jewelled daggers on her belt, a crown of thin silver thorns |
| `human_f_hedge_witch` | Hedge Witch | mage | epic | 400 💎 | a scruffy hedge witch with frizzy grey-streaked hair full of twigs, a patched green shawl, a frog sitting on her shoulder, a gnarled wand dripping green sparks |
| `human_f_star_oracle` | Star Oracle | mage | legendary | 800 💎 | a mysterious star oracle with closed glowing eyes and silver star tattoos on her face, flowing midnight robes with constellations, a crystal ball floating above her hands, a circlet of moonstone |
| `human_f_iron_matron` | Iron Matron | tank | epic | 400 💎 | a broad formidable iron matron with rosy cheeks and a stern frown, a dented steel breastplate, a huge round shield and a mace, grey hair pinned in a tight bun |
| `human_f_templar_saint` | Templar Saint | tank | legendary | 800 💎 | a serene templar saint in heavy gold-edged white plate with a halo-shaped crest, a tower shield with a holy rose emblem, a short white veil under the helm, an unshakable calm gaze |
| `orc_m_ironjaw` | Ironjaw | warrior | epic | 400 💎 | a green-skinned orc brawler with a riveted iron jaw replacing his lower teeth, a scarred bald head, spiked leather harness, a huge cleaver on his shoulder |
| `orc_m_bloodlord` | Bloodlord | warrior | legendary | 800 💎 | a towering orc warlord with red war paint across his eyes, a crown of tusks and bones, blackened iron armour with skull pauldrons, a massive double-headed axe, a cloak of wolf fur |
| `orc_m_sneak` | Sneak | rogue | epic | 400 💎 | a scrawny sly orc sneak with huge ears and a toothy smirk, a ragged hood, a curved knife between his teeth, bags of stolen loot hanging from his belt |
| `orc_m_venomfang` | Venomfang | rogue | legendary | 800 💎 | a lean orc assassin with green-black camo paint, a snake coiled around his neck, poison-dripping twin daggers, a mask of a snake skull over the brow, yellow slit eyes |
| `orc_m_fire_shaman` | Fire Shaman | mage | epic | 400 💎 | a wild-eyed orc fire shaman with a mane of braided dreadlocks, a necklace of boar teeth, a gnarled wooden staff crowned with a painted orange flame shape, ember-orange war paint |
| `orc_m_storm_seer` | Storm Seer | mage | legendary | 800 💎 | an elder orc storm seer with milky lightning-lit eyes, a tall antlered headdress, a cloak of black feathers, lightning crackling between his outstretched clawed fingers |
| `orc_m_boulder` | Boulder | tank | epic | 400 💎 | an enormous fat orc with a tiny head on huge shoulders, a slab of stone strapped to his chest as armour, a log for a club, a dopey satisfied grin |
| `orc_m_warwall` | Warwall | tank | legendary | 800 💎 | a gigantic orc juggernaut in layered black iron plates covered in spikes, a tower shield made from a gate, a horned helm with glowing red eye-slits, chains wrapped around his arms |
| `orc_f_axe_mother` | Axe Mother | warrior | epic | 400 💎 | a muscular green-skinned orc woman with braided black hair and tusks, a fur-lined leather vest, two hand axes, a battle-scarred grin |
| `orc_f_war_queen` | War Queen | warrior | legendary | 800 💎 | a regal orc war queen with a crown of iron spikes and red war paint, black iron armour with gold rings, a long glaive, braids decorated with trophy rings |
| `orc_f_scout` | Scout | rogue | epic | 400 💎 | a wiry orc scout with a shaved undercut and nose ring, green paint stripes, a short bow on her back, a hooded cloak of leaves |
| `orc_f_widowmaker` | Widowmaker | rogue | legendary | 800 💎 | a deadly orc assassin with a black spider tattoo across her face, a black leather corset, poisoned throwing knives along a bandolier, a cold smirk with one broken tusk |
| `orc_f_bone_caller` | Bone Caller | mage | epic | 400 💎 | an orc bone caller with a skull mask pushed up on her forehead, beaded braids, a bone rattle in her hand, green spirit-smoke curling around her fingers |
| `orc_f_blood_witch` | Blood Witch | mage | legendary | 800 💎 | a terrifying orc blood witch with red-glowing eyes and blood-red runes on her skin, a cloak of crow feathers, a floating ritual dagger, a crown of small skulls |
| `orc_f_ironhide` | Ironhide | tank | epic | 400 💎 | a huge orc woman with a flat-topped iron helmet and thick arms, a battered round iron shield, a chain shirt, a determined underbite |
| `orc_f_stone_mother` | Stone Mother | tank | legendary | 800 💎 | a colossal orc matriarch in armour of carved stone slabs covered in glowing green runes, a monolith shield, a headdress of stone horns, an ancient patient stare |
| `skeleton_m_grave_knight` | Grave Knight | warrior | epic | 400 💎 | an undead skeleton warrior with a cracked skull and glowing blue eye sockets, rusted plate armour with a torn black tabard, a notched longsword resting on his shoulder |
| `skeleton_m_bone_king` | Bone King | warrior | legendary | 800 💎 | a regal skeleton king with a jagged iron crown and violet flame in his eye sockets, ornate black-and-gold armour, a royal fur cape, a giant bone greatsword |
| `skeleton_m_grinner` | Grinner | rogue | epic | 400 💎 | a lanky skeleton thief with a permanent wide grin and one gold tooth, a tattered hood, daggers tucked between his ribs, a stolen pocket watch dangling from his jaw |
| `skeleton_m_phantom_blade` | Phantom Blade | rogue | legendary | 800 💎 | a skeletal assassin wrapped in shadowy ghost-cloth, green ghost-fire eyes, spectral daggers, a cowl of mist, chains with hooks wrapped around his arms |
| `skeleton_m_necromancer` | Necromancer | mage | epic | 400 💎 | a skeleton necromancer in a moth-eaten black robe with a high collar, a staff topped with a smaller skull, green flames in his eye sockets, a tome chained to his belt |
| `skeleton_m_soul_lich` | Soul Lich | mage | legendary | 800 💎 | a powerful skeleton lich with a crown of black crystals, a phylactery glowing violet in his ribcage, ornate purple robes, ghostly souls swirling around his raised hand |
| `skeleton_m_tombguard` | Tombguard | tank | epic | 400 💎 | a stocky skeleton guardian in heavy bronze tomb armour with a round burial shield, a helmet with cheek guards, dull orange eye lights |
| `skeleton_m_dread_bulwark` | Dread Bulwark | tank | legendary | 800 💎 | a massive armoured skeleton in black spiked plate with a tower shield made from a coffin lid, a horned helm, green soul-fire leaking from every gap |
| `skeleton_f_bone_valkyrie` | Bone Valkyrie | warrior | epic | 400 💎 | a skeleton warrior woman with a winged iron helm and long ghostly white hair, rusted scale armour, a spear, blue glowing eye sockets |
| `skeleton_f_death_duchess` | Death Duchess | warrior | legendary | 800 💎 | a regal skeleton duchess in black lace and gilded armour, a tall bone tiara, a long black veil, an elegant rapier, crimson flame in her eye sockets |
| `skeleton_f_ghostthief` | Ghost Thief | rogue | epic | 400 💎 | a sneaky skeleton thief girl with a ragged hood and a tattered scarf, a bag of stolen jewels, spectral blue wisps around her bony hands |
| `skeleton_f_widow_wraith` | Widow Wraith | rogue | legendary | 800 💎 | a skeletal assassin in a black mourning gown, a wide-brimmed veiled hat, a poisoned hatpin, a bouquet of dead roses, violet eye flames |
| `skeleton_f_grave_witch` | Grave Witch | mage | epic | 400 💎 | a skeleton witch with a crooked pointed hat full of cobwebs, a lantern with a trapped soul, a tattered purple shawl, green sparks at her fingertips |
| `skeleton_f_lich_queen` | Lich Queen | mage | legendary | 800 💎 | a terrifying skeleton lich queen with a crown of ice crystals, a long flowing pale-blue robe, frost runes orbiting her, a staff of frozen bone, cold blue eye flames |
| `skeleton_f_crypt_warden` | Crypt Warden | tank | epic | 400 💎 | a sturdy skeleton warden woman in bronze tomb armour with a large round shield, a crested helm, a lantern on her belt |
| `skeleton_f_iron_maiden` | Iron Maiden | tank | legendary | 800 💎 | a skeleton in heavy black plate shaped like a gothic iron maiden, a spiked tower shield, a horned visor, violet soul-fire leaking from the seams |
| `demon_m_pit_brawler` | Pit Brawler | warrior | epic | 400 💎 | a red-skinned horned demon brawler with a broken horn, chains wrapped around his fists, a spiked leather harness, a nasty fanged grin |
| `demon_m_hellknight` | Hellknight | warrior | legendary | 800 💎 | a demon knight in black hellforged armour with glowing orange cracks, huge curling horns through the helm, a flaming greatsword, a cape of embers |
| `demon_m_imp_thief` | Imp Thief | rogue | epic | 400 💎 | a small mischievous orange demon thief with big ears and a forked tail, a stolen golden goblet in one hand, a tiny hooded cloak, a toothy grin |
| `demon_m_shadow_fiend` | Shadow Fiend | rogue | legendary | 800 💎 | a sleek dark-purple demon assassin with glowing white eyes, swept-back horns, a hood of living shadow, twin black daggers with violet edges |
| `demon_m_hexer` | Hexer | mage | epic | 400 💎 | a crimson demon hexer with a goatee and long curved horns, a tattered red robe with occult symbols, a cursed doll in one hand, purple hex-fire in the other |
| `demon_m_inferno_lord` | Inferno Lord | mage | legendary | 800 💎 | a mighty demon sorcerer with a crown of fire between his horns, black and gold robes, molten-gold eyes, a floating sphere of hellfire, smouldering wings |
| `demon_m_brimstone_brute` | Brimstone Brute | tank | epic | 400 💎 | a hulking demon with a rocky brimstone hide, small eyes under heavy horns, a huge iron shield with a demon face, steam rising from his shoulders |
| `demon_m_abyss_warden` | Abyss Warden | tank | legendary | 800 💎 | a colossal demon warden in black obsidian armour with lava between the plates, a gate-sized shield, four horns, chains of hellfire around his arms |
| `demon_f_fury` | Fury | warrior | epic | 400 💎 | a fierce red demon woman with a wild black mane and short horns, a spiked leather armour, a flaming whip, a snarling fanged grin |
| `demon_f_hellblade_queen` | Hellblade Queen | warrior | legendary | 800 💎 | a regal demon queen warrior in black-gold armour, long elegant horns with gold rings, a curved flaming sword, bat wings folded behind her, burning eyes |
| `demon_f_trickster` | Trickster | rogue | epic | 400 💎 | a playful purple demon trickster with a jester's collar and small horns, a deck of burning cards, a forked tail holding a dagger, a mischievous grin |
| `demon_f_night_temptress` | Night Temptress | rogue | legendary | 800 💎 | a dangerous demon assassin with dark violet skin, a hooded cloak of shadows, glowing pink eyes, poisoned stiletto blades, a sly smile |
| `demon_f_cinder_witch` | Cinder Witch | mage | epic | 400 💎 | a demon witch with ash-grey skin and red horns, smouldering hair, a robe of charred cloth, a small cauldron of fire floating beside her |
| `demon_f_hellfire_empress` | Hellfire Empress | mage | legendary | 800 💎 | a majestic demon empress with a crown of molten gold between tall horns, an ornate high-collared black and gold robe with flame-shaped trim, eyes of white fire, a ring of painted fire runes floating above her raised hand |
| `demon_f_brimstone_matron` | Brimstone Matron | tank | epic | 400 💎 | a big burly demon woman with a rocky hide and thick horns, a heavy iron shield, a chain shirt, a stubborn scowl |
| `demon_f_obsidian_aegis` | Obsidian Aegis | tank | legendary | 800 💎 | a towering demon guardian woman in obsidian plate with glowing lava seams, a shield shaped like a demon face, a horned crown-helm, unshakable |
| `dogfolk_m_bulldog` | Bulldog | warrior | epic | 400 💎 | an anthropomorphic bulldog warrior with a wide jowly face, a spiked collar, a dented iron breastplate, a short heavy sword, a stubborn underbite |
| `dogfolk_m_wolf_lord` | Wolf Lord | warrior | legendary | 800 💎 | a regal grey wolf-headed warlord with a scarred muzzle, silver armour with wolf motifs, a fur cloak, a long war-axe, piercing golden eyes |
| `dogfolk_m_jackal` | Jackal | rogue | epic | 400 💎 | a sly jackal-headed thief with huge ears and a sneaky grin, a sand-coloured hood, a curved dagger, gold coins jingling on his belt |
| `dogfolk_m_shadow_hound` | Shadow Hound | rogue | legendary | 800 💎 | a black doberman-headed assassin with glowing red eyes, a black leather coat, twin daggers, a spiked collar with a silver tag, a cold stare |
| `dogfolk_m_beagle_scholar` | Beagle Scholar | mage | epic | 400 💎 | a floppy-eared beagle-headed scholar with round spectacles, a stack of books under one arm, a blue robe, a small magic spark on his paw |
| `dogfolk_m_moon_seer` | Moon Seer | mage | legendary | 800 💎 | a mystical white husky-headed seer with glowing ice-blue eyes, a moon-crest headdress, a silver robe, a crescent moon staff with floating runes |
| `dogfolk_m_mastiff` | Mastiff | tank | epic | 400 💎 | a gigantic mastiff-headed guard with drooping jowls, heavy chainmail, a big wooden tower shield, a drooling calm expression |
| `dogfolk_m_iron_saint` | Iron Saint | tank | legendary | 800 💎 | a massive saint-bernard-headed paladin in steel plate, a barrel on his chest, a huge shield with a paw emblem, a kind but immovable expression |
| `dogfolk_f_boxer` | Boxer | warrior | epic | 400 💎 | a fierce boxer-dog-headed fighter woman with wrapped paws, a leather vest, a scar over one eye, a confident toothy grin |
| `dogfolk_f_silver_alpha` | Silver Alpha | warrior | legendary | 800 💎 | a majestic silver wolf-headed warrior woman in ornate silver armour, a crescent-blade glaive, a white fur mantle, fierce golden eyes |
| `dogfolk_f_fox_thief` | Fox Thief | rogue | epic | 400 💎 | a sly fox-headed thief woman with a bushy tail curled forward, a green hood, a stolen necklace in her paw, a smug grin |
| `dogfolk_f_night_huntress` | Night Huntress | rogue | legendary | 800 💎 | a sleek black wolf-headed huntress with violet eyes, a dark leather hood, a crossbow, a necklace of fangs, a silent predatory stare |
| `dogfolk_f_poodle_enchantress` | Poodle Enchantress | mage | epic | 400 💎 | a fancy poodle-headed enchantress with a pink pompadour, a frilly violet robe, a jewelled wand with pink sparks, a snooty expression |
| `dogfolk_f_spirit_fox` | Spirit Fox | mage | legendary | 800 💎 | a mystical white fox-headed mage with three flame-tipped tails, blue spirit fire floating around her, a red and white shrine robe, golden eyes |
| `dogfolk_f_shepherd_guard` | Shepherd Guard | tank | epic | 400 💎 | a sturdy german-shepherd-headed guard woman in chainmail, a big round shield, a helmet with ear holes, an alert loyal expression |
| `dogfolk_f_bastion_matriarch` | Bastion Matriarch | tank | legendary | 800 💎 | a towering great-dane-headed matriarch knight in heavy bronze plate, a tower shield with a hound crest, a fur cloak, a regal protective gaze |

## Брак / перегенерации

- `orc_m_fire_shaman` — 1-я генерация failed (вероятно фильтр на «smoking pipes»), переписан без трубок.
- `demon_f_hellfire_empress` — failed на «gown of flame», переписан на «black and gold robe with flame-shaped trim».
- `dogfolk_f_shepherd_guard` — 1 failed, повтор с перефразировкой прошёл.
- `dogfolk_m_moon_seer` — руны на 1-й версии читались как латинские буквы (iRKS), перегенерирован с кристаллами вместо рун.
- Остаточный magenta: 0 предупреждений по всем 80.

## Второй проход: один размер головы (2026-12-24)

Линия глаз и подбородка ещё не даёт одинаковой головы, а у части v2-скинов глаза и подбородок на сырой генерации были замерены с ошибкой (у Imp Thief глаза стояли на 0.55 холста, предметы и тело обрезало). На общем листе разброс голов доходил до 1.7 раза. Перемерены все 154 скина, исправлены 95:

- масштаб задаёт **ширина лица или черепа без волос, ушей и рогов: около 0.25 холста** (звери с мордой — до 0.29), глаза на 0.375, голова по центру;
- число `chin` в `avatar_grid.json` теперь у многих скинов — рычаг масштаба (`chin − eye = 307 / масштаб`), а не точный подбородок;
- 14 скинов, которым после уменьшения не хватило тела или обрубило щит, дорисованы (job id обновлены).

**Правило:** новый скин принимать только на общем листе рядом с соседями, а не по линиям сетки.

## Крупная копия 1440 px (2026-12-24)

Арт: на экране Appearance герой пиксельный. Сцена рисует его шириной до 503 pt (≈1440 px на 3x), а в `PremiumAvatars` 768 px.

- `PremiumAvatarsLarge/<skin_key>-large.dataset` — та же картинка по той же сетке, 1440 px, WebP q80. Пишет её тот же `scripts/avatar_grid.py` вместе с обычной; `--large-only` пишет только её.
- В коде — `LargeHeroPortrait.swift`. Берётся сама, если портрет рисуется крупнее 768 px больше чем на 10%; маленькие аватарки её не декодируют.
- **Правило:** исходник новой генерации — 2k; скин без крупной копии на сцене будет мыльным.

## Последние шесть старых скинов (2026-12-24)

Арт с CDN недоступен, файлов в репо нет, скриншотов нет: персонажи придуманы заново. На момент перерисовки их никто не носил. С ними все скины до слота 12 лежат в бандле, на сетке и с крупной копией.

| Ключ | Персонаж |
|---|---|
| `demon_f_succubus` | надменная красная демоница в закрытом чёрно-красном мундире, перепончатые крылья, замок-сердце на цепи, связка ключей |
| `human_f_priestess` | суровая жрица в кремовом капюшоне, золотой диск-солнце, масляная лампа |
| `human_f_sorceress` | рыжая чародейка с белой прядью, бирюзовая мантия, ледяное пламя в руке |
| `human_m_paladin` | самоуверенный блондин с усами, помятые латы, синий табард с солнцем, молот |
| `orc_m_warchief` | старый вождь: седой хвост и борода, слепой глаз, золотой клык, медвежий мех, знамя, булава |
| `skeleton_m_death_knight` | череп в вороном шлеме с обломанными шипами, иней на тёмных латах, двуручник |
