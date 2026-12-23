# Class scenes behind hero cards (2026-12-22)

Art: "фон в карточке героя … просто скучное свечение, хочу классные классовые бекграунды … сделай чтобы круто было".

`Assets.xcassets/ClassScenes/class-scene-<class>`: one painted room per class, drawn in the hero halls' style. Exported as JPEG 390×693 / 780×1387 / 1170×2080 from 1530×2720 masters. Shown by `HeroClassScene` (`Views/Components/HeroCardFace.swift`) behind the hero select gate card, the arena deck card and the duel stage card. A hall the hero wears (`HeroHall.worn`) replaces it.

Model: Higgsfield `nano_banana_3`, 9:16, 2k, thinking high. Anchors: `hall-barracks` (media `010d5973-bac8-4400-9bdd-b19d3fdc32ee`) and `hall-war-chamber` (media `e2c1d51a-73d1-4e19-a1b7-99705e7106fb`).

| Class (shown as) | Asset | Scene | Accent | Job |
|---|---|---|---|---|
| warrior (Warrior) | `class-scene-warrior` | War forge: anvil, hearth, weapon racks, crimson banners, training dummy | crimson, hearth orange | `01993255-1e76-4b5e-b49c-90ffd1708ba5` |
| rogue (Assassin) | `class-scene-rogue` | Night alley: timber arch, green lanterns, daggers in a post, crescent moon | venom green | `354ab75e-c71b-476f-a1be-771568ba7679` |
| mage (Warlock) | `class-scene-mage` | Tower sanctum: bookshelves, summoning circle, crystal orbs, arched window | arcane purple | `f16f4512-7466-482e-9cc8-fa4c5befa9e0` |
| tank (Guardian) | `class-scene-tank` | Fortress gatehouse: portcullis, tower shields, blue banners, braziers | steel blue | `05bfabbc-6de7-4525-9052-f4cbcab0f5a1` |

Every prompt: "Pen and ink illustration of <scene> seen straight on: <props>, bold black ink outlines on every element, colored with <base tones> with <accent> accents, the middle of the picture is an open empty floor and plain back wall, nothing in the centre, room for a figure to stand there, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, full-frame background scene, no characters, no people, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, same drawing style, line weight and palette as the two reference rooms, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles".

The middle stays empty because the hero's bust covers it. The class colour is a code light over the room (screen blend, 0.28).
