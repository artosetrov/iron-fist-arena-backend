# The living dungeons (2026-12-24)

Art and sound for `LivingDungeonView`: ten dungeons, each a painted land with ten places, ten rooms and what lies beneath. Prototype: https://claude.ai/artifact/WqBE6QWfVw1qUkNFoHpdPG. Pictures: `nano_banana_3`, music: `elevenlabs_music_v2`, sounds: `mirelo` and `seed_audio_1_5` (Higgsfield). Full prompts are stored with their jobs. In the app: `Assets.xcassets/LivingWorlds/<dungeon-id>`, put there by `scripts/living_worlds_art.py`.

## How a world is made
1. **Places** (`p0` the entrance, `p1`…`p10`): 1:1, 4K, one chunk of land on flat magenta, seen from above at an angle, with an empty floor in the middle for the boss. The style references are two places of the Catacombs; the finished neighbour rides along for the light.
2. **Rooms** (`r1`…`r10`): 9:16, 2K, the same place at eye level, made from its painting, empty where the boss stands.
3. **The land beneath** (`abyss`): 9:16, 4K, one big painting with a creature in it.
4. **Ways**: crops of the ten gaps go to the model as one sheet, ten bridges come back painted into them; the land is cut away again by the difference.
5. **What burns, flows and hangs**: masks painted by the same model over the finished pictures, four on a sheet (red burns, green flows, blue hangs).
6. **Relief**: Depth Anything V2 on every picture, freed from its own slope; slopes and heights ship as a grey sheet (`-d`), the shader lights them.
7. **Creatures** (`life`): one sheet of silhouettes and small sprites on magenta.
8. **Music**: a calm and a tense take in one key and tempo, 60 s, looped by a cross-fade. Sounds of the places: loops of 5 to 10 s. Everything else is the game's own effects.

## What went wrong once
- Magenta smoke turns pink: soft magenta is pulled to grey, lava excepted.
- The model leads a way behind a wall when the wall stands there. That is right: the order of drawing follows it.
- A boss painted without feet cannot stand on the ground: he dissolves into light (Realm of Light 10).
- Lights in white rooms burn out: keep them low, the shader rolls the brightest tones off.
- Never Epidemic Sound: its licence covers videos, not games.

## Jobs
In every row the order is the order of the numbers.

### Training Camp (`training_camp`)

| Picture | Jobs |
|---|---|
| places 0–10 | `da4b08af-ae5a-41d5-a626-40d02467c8bb` `d008d7f9-53c6-45ca-9bda-0fa73fb08078` `34a660e0-d486-4c29-b139-1c97f297e1c3` `af8a0055-3478-45d3-bc14-dec0b24c6525` `efeee8b1-085e-4824-a4f8-6deafade14bf` `0e5dc66e-7317-44a6-ab5b-755d0a8aa42e` `bc4126fc-64f7-4771-9060-139891603837` `de455fda-bbf3-4564-888a-cda7e7c1490a` `0c3051b1-b75b-40fe-9ec4-544167167458` `79fd1fa3-2cfa-4fde-8ccc-278e1cf88d18` `0e2af763-b48e-445d-aaf8-71cae9df4d43` |
| rooms 1–10 | `c4ae0cfe-6d31-44b8-9880-312561ae25cd` `5f724e0f-bb97-4562-b42a-c9caa8ef4f52` `99d18517-b9dc-4409-98b2-bd00cdcbea22` `3c1d4e56-7f33-449d-aaa8-153df906a4ef` `60260853-14fd-42e8-81a4-73e739ebc846` `63ebd3b4-d346-4a7a-b539-938ade38892e` `9e807cf3-05d5-404d-8817-2a314c968237` `d7c2a0fb-9ac4-4072-844d-9e6d8e203251` `f982193f-7acc-4c7a-b853-f0e9a0c49135` `794b1c52-83b2-4435-a298-fbaed9e7e9b2` |
| masks: places, rooms, bosses | `77210a2b-4c39-4b47-a7cb-d864f6bda909` `c922c223-4a6f-4ae6-b76d-4878751f8f86` `d23e1d32-0bb6-49bc-9192-272f47eca874` `f49caf9a-4b79-42b3-a1cd-ad5737b4144c` `62eb36ba-bd72-4a97-bb34-b00821175929` `cc5da20a-85fe-416a-8360-bc6d4633e641` `71b9ecab-cae7-47f5-bb07-be1df6dee2ee` `f4144e4c-f335-4a29-8f32-40d065792b31` `289d2ac9-1cfb-43e5-bc44-ec4db0006ef4` |
| the land beneath | `6349bfbc-fd6a-4884-b86f-8d0e9e2e4f26` |
| the ways, one sheet | `aad19894-eee4-4fb0-9f29-2aef54aacdc5` |
| small creatures, one sheet | `a1513648-2ff8-4582-9680-ca406ae01fb7` |
| sound `chimes` | `5f24f514-c947-4146-a6ad-e2d3453fce6b` |
| sound `creak` | `3efa99fb-c62e-45a6-be8a-cbd5e2c7b684` |
| sound `flies` | `790c4447-8c1b-4cea-9b4d-a12ae8ddde97` |
| sound `skitter` | `02248e89-5acc-4f8c-951c-daeca97bb93f` |
| sound `t_crows` | `9e565810-c08b-4182-81c7-99780a396b8f` |
| sound `t_swamp` | `d066330d-462f-4dcf-b9cf-3aac7b3c3bb4` |
| music, calm | `b7fdcbb1-2928-459d-a981-eb3d2e419ade` |
| music, tense | `04677281-3bf4-41bc-b708-d670e547483b` |

### Desecrated Catacombs (`desecrated_catacombs`)

| Picture | Jobs |
|---|---|
| rooms 1–10 | `a3e5aec4-9c4f-4644-9b5f-bfba86e5c449` `212aa091-d91c-48d7-ba92-1ea045c99d15` `a6c708b0-e7aa-417a-8485-315e7b67bf4d` `70c778b3-3865-4553-b2d0-c1afbf4eb24f` `6d0f1448-28c3-4b7d-ba10-25424338bbb4` `0a536695-0bde-4d71-9952-7658728df137` `bf308521-6be5-45c1-85e5-d30802c3622b` `413e8767-9622-4601-93a1-acf75cb75da7` `29e86c20-780b-44c9-ac51-957600a547da` `66d99c34-4f6e-4547-af69-91ce6736bc07` |
| places, land beneath, masks | the job ids were not written down |

### Volcanic Forge (`volcanic_forge`)

| Picture | Jobs |
|---|---|
| places 0–10 | `10193a0d-1ca8-4b34-beb0-54423bc56e19` `bf4b9382-48ba-4d3f-b53d-590c8fe354fb` `3ed217b6-8f5a-4e74-8264-0faecafd62a7` `fce98a37-42bc-4589-a04a-63f9e1841a96` `309cdf43-91e2-41d8-9567-9347bcee7fd3` `1627074e-142d-4bd5-a697-b9599f4fd10f` `fbbf75e6-030e-46f1-ae54-3c66cbf7e27c` `36f80d64-31e7-4d57-9803-a3539bcdbc8b` `24a5e015-b599-402c-aa07-e07b84fac295` `5b1a65bf-17f0-4c90-a9d8-3a2ef5fe7a5f` `d7394ea9-4007-4745-95a1-ed624de3475c` |
| rooms 1–10 | `2d5dd191-a16d-4b7e-a493-d0cd291eb410` `244c6e40-5208-4521-9655-3bdef791a0fe` `54e22b6f-cef2-481b-9f0c-f70033f2a5d2` `e32dc209-1d17-4a9c-bfd7-6b6c7102090a` `954fd919-7bd6-4d16-bb58-55aa3799433c` `ec00ec33-7f41-4e31-bc70-b1df5393d3b9` `daf63414-7e6c-4153-9e8e-ef7b66ac6f83` `ca52ad6f-1445-4060-bb01-d2da295e70e1` `7870f3d4-5502-4254-9c22-d341de587fad` `7fbd0ba7-e8b4-4cef-92a1-fbb11741f072` |
| masks: places, rooms, bosses | `5d500c6f-d0f1-4d89-994e-338c3ef5b487` `6eb20149-daa5-4dcd-b806-f896565e0f69` `17eed607-0e92-4186-b93e-c5347feb719d` `b237551d-3f12-4685-b683-84eeb7b372fa` `116afa02-2201-47d7-a2dd-bf970f30d3cb` `39025afb-2405-4317-a8dc-1b6762dc8880` `5d66181c-cecf-48bf-abd1-cc2fa77905cd` `0a187976-dd15-49da-995b-6e8a6a4c731b` `581d6b35-cb35-4b8c-a7e6-1c06e7a27e70` |
| the land beneath | `e918a0f7-ad16-44bd-83b3-dab4f67429d2` |
| the ways, one sheet | `773fd1bd-1476-4539-b013-20045dc97604` |
| small creatures, one sheet | `161b2696-bc50-4580-b29b-37745b78a0ab` |
| music, calm | `2e14f920-f5e4-41cf-a77c-e03ada1f0826` |
| music, tense | `d0edbd49…` |

### Fungal Grotto (`fungal_grotto`)

| Picture | Jobs |
|---|---|
| places 0–10 | `55487e7b-4280-42f8-91c7-24f97a4237bd` `f833f8c6-26e9-438e-8ec0-d4df97bd6119` `e1dc4109-8f36-448b-8622-5022dfdf389d` `94b85d76-b5eb-4138-8954-de3b09ba84b7` `f089f638-e69f-418f-816b-895f0f29a4f2` `e75eab54-f519-42ef-9be4-482054b71578` `95bf25df-63ea-458e-98e5-523f08004d0b` `6964c2c5-7f62-429a-9374-f1cadcb3f5e6` `b8cf6d6e-70b6-43e3-821a-6f7c330df3d5` `e2a3e297-732f-47f9-89c8-53fddffc6712` `9eb8dc48-a2c6-40d0-a4fc-3f78933943bb` |
| rooms 1–10 | `f3e2ca73-fbac-47c2-abfc-dfc77c8f2481` `3cd283bd-6ca0-4a46-892a-5115a674d7be` `b3418272-6262-40d5-bcec-cc24ad98311e` `929907e2-0e98-41d0-bc08-c0637b8774ee` `bcb82838-420f-48ff-b83c-5312f502675d` `604b5bbe-04c4-452a-b716-2b30f7b76aa5` `9315daad-5049-408e-8d75-a79eb9a5a4f1` `685b8778-d345-40a0-a718-1f19309517a0` `c2675de1-213d-423b-b3d3-6180a6b9302b` `c327419f-3fa5-4c1c-a753-e1eef6e4b3ee` |
| masks: places, rooms, bosses | `ac00a617-75b0-46b4-929b-1c49a0c5f38a` `806423d2-2c74-4e80-aa86-b01710a86526` `29b0b11f-575c-47f7-9772-8f6f880662a4` `b6e529bc-215f-4ba9-9b48-b1d642785976` `f16b9d77-a18b-4061-9626-9bc7a3c272e8` `3aa827f2-a8ff-400f-92b8-b19e511d545b` `7b3a54b9-8f86-4133-8a55-9c0ae17d59c6` `58227bbf-7239-492f-812a-e5125ab8f0a3` `1f0df13c-e447-4a5e-880a-e7bf4a30e71b` |
| the land beneath | `8da45116-8eb4-4c5f-909b-8e64e7e543d7` |
| the ways, one sheet | `de82ddcb-9be4-4868-99b2-48298e34e3b2` |
| small creatures, one sheet | `dccb8171-de98-40d7-be4d-1fdf426a1674` |
| music, calm | `c5c4994d-20f5-4a9e-bf6a-ba577db823d3` |
| music, tense | `052d544a…` |

### Scorched Mines (`scorched_mines`)

| Picture | Jobs |
|---|---|
| places 0–10 | `a7501afc-6b8d-4b9c-b56c-afe78edd5461` `f4743439-59cc-4345-a692-33372bb2b0ed` `95679f91-3e79-441e-86b6-75f8a182b62d` `f6f5d11e-880f-4d9d-9310-80ea617df7a9` `dc9a0bda-546a-452e-bbdd-92b87cb6852e` `cf7ed310-ef8f-458e-953c-6d0e2d101951` `985bce97-782e-4c6d-b4de-7dbf82f14650` `0621168c-67f1-4a65-b85c-22c77fa7214e` `a63fb841-d171-485f-ba29-534b3b4bc6ce` `af4341a7-bbf9-4b83-8d56-e98c129a2575` `02101c94-66a8-4b23-927e-0a36fe40177d` |
| rooms 1–10 | `06ceec08-124d-4bb2-ac62-ab5fce0e5f3a` `217320ba-434b-4c5b-b703-1eb24fd41d4a` `fa8e7bb8-94a0-4f5e-9e8d-67a693c80e5b` `0c4849c9-3947-44ab-9088-ffe92853c041` `89442468-55f3-4111-8a85-b7c611a99ec1` `6163b8bf-c2ba-4833-af35-f17c2153dd16` `1c628fb2-ed30-40d0-86a0-be0c144371f3` `c5e7cd48-8ea6-47c7-9b20-6a8c7ece2bfb` `a8352875-f0ef-4a97-ad58-787b3f3d7904` `36bbdd97-4160-461f-94c1-ad86e6530c52` |
| masks: places, rooms, bosses | `eae85d91-b970-47bb-b5ce-8ad543e4c729` `6bdde605-5de2-4a2b-8c98-88fcbf3bde56` `80b3e6f9-2f77-4119-84bd-df8d7796cc9d` `7b42cfae-9c03-4264-9070-acbeb4ac6dea` `3492d268-bf8f-4ebf-b277-0a6e5ecdd7fb` `bc500bb2-592f-4ca9-b775-7e4d46adbebd` `f3a9fc6b-e986-4200-be7a-e679d88b3e9f` `12a783b6-3e7d-46c5-aaf3-959959cf912a` `0f577bf4-5a72-4d43-aa16-534cbfe1d0bf` |
| the land beneath | `c68c7822-12f6-46fc-9b27-9c0e035d3c19` |
| the ways, one sheet | `4f92b8fe-00d8-43a9-8173-f7d2a0be9888` |
| small creatures, one sheet | `a8657d43-37fc-4e9b-ad7d-a2e487b9dd6a` |
| the eye, closed | `b2787414-c536-4ba5-99bd-d39335fd8294` |
| shaft ring 1 | `22cac5b1-3941-4e0d-ad71-f00e9de5ea88` |
| shaft ring 2 | `663334de-00f4-4153-b64b-4bdd7da3320e` |
| music, calm | `77636c4b-abb3-4327-989f-b4f8488b2c7d` |
| music, tense | `8b120b05-4286-4326-85b5-2fb9053169ec` |

### Frozen Abyss (`frozen_abyss`)

| Picture | Jobs |
|---|---|
| places 0–10 | `b053a456-2499-44ed-b775-d0e0962513e1` `d5bedf4e-a28a-42db-ae64-3f49709c09af` `fbf96452-b880-4d37-8f54-a4c31fbd524c` `d7934e16-4595-4e89-96fd-6a1842470cae` `9e0621ae-73ec-48da-855c-9ec945c9c07b` `b4db187b-5423-4773-8749-d76ce6ee7ad3` `0895792e-c171-481a-bbee-703502f3dd63` `f4f6ee09-fb78-41e1-ae65-b5e025d505eb` `1f57e87b-de95-455e-a70d-e002fe31bd6d` `e8ab43d4-595c-465c-8bd4-657be9aa24d1` `5921dbc2-7484-4479-8b6d-5feabebd4673` |
| rooms 1–10 | `092246ed-b3de-4fe8-8c3f-12d6b16503fc` `7183b72c-42b0-4c96-bb47-b77aad19ceec` `494dfaaa-47a1-4b41-bc66-2aca13266c42` `5267fb62-4600-4d79-a001-52a8f3be58b7` `d3ee9480-a895-4eee-93a1-e92ac7257b5f` `2c3658e6-9269-4cb5-ab5d-e1d1c9fe5db6` `d29a9d0a-c41b-4a00-9dfd-904811908fc1` `fe1e7176-023e-4275-a965-894f2457a4c3` `e896ad22-3567-4268-8d78-a259017ea041` `2df6bf29-655d-408a-87ff-b3d41371c312` |
| masks: places, rooms, bosses | `654397d6-9c72-47f5-8a20-defad927f7d4` `1907d5b0-c6b0-4889-a649-69d6a8773f14` `cf8bce59-cc18-4415-b4b4-eab7c41ca64d` `5ac507d7-32fd-49ad-a070-09380510aa81` `74d47fee-4a31-48f8-8f76-d32a69247ec5` `73f691ab-9bc6-4eca-bcd0-ff6ba81f706c` `5aee1447-52ed-46eb-9320-39b2267a7083` `8a8fe0d8-eab3-4bbb-9ee5-caab53451cf9` `cef07a9b-4309-4036-888a-bce79e4b5c84` |
| the land beneath | `9fa58fdc-cfa8-405b-8eb1-8f807e3cf1bf` |
| the ways, one sheet | `8d9f27b8-b922-46fa-860a-57b4e9ae9dfb` |
| small creatures, one sheet | `dca27628-b0ff-4f45-9613-1cbc806904be` |
| sound `fog` | `4c240a6d-dc82-491d-841d-9f3d20d331e9` |
| sound `hail` | `108846b6-35a7-4ca8-b061-d50444069b3a` |
| ice | `976590b4-8156-434d-959f-69c6d012d41d` |
| leviathan | `dbcb0182-545d-4469-927b-d8c0e689dbca` |
| sound `pack` | `30fd89ca-0453-4af5-8a72-1a7f9187b0d1` |
| sound `whale` | `8c246af0-568d-4658-8f0f-76551e12f406` |
| music, calm | `3ca165fa-3ca7-4f3b-a4e6-20781cabfc5e` |
| music, tense | `9f2b1914-5c3d-4873-86aa-2fc08419881d` |

### Realm of Light (`realm_of_light`)

| Picture | Jobs |
|---|---|
| places 0–10 | `6160801d-149e-4761-a811-c794713ee535` `5e6f27c3-6612-4c3a-b300-b3202879ae2b` `6b14e591-11ef-45e0-9031-b555341118a2` `852f0ab3-6940-4b0b-ae1e-3e945189df9f` `2455765d-7320-421c-ad7d-0809db362ba6` `fffb8658-ffd3-40ae-95d9-63a915ace220` `983368e8-1824-4b68-8656-fd2b653cea9f` `0e405be5-2a7d-49c1-a1c2-765502293059` `ce77a927-d440-4b54-93fe-a1536e70f568` `7706d990-e19e-49d1-ad2d-a9180dd5cfe7` `d0ee13e5-81fd-4a93-ac68-771c20022b32` |
| rooms 1–10 | `e22d6a2c-18d8-43c4-88f2-a203caf3195d` `5f62a87b-184e-4991-ab14-35440d530019` `651d53f9-75b2-4629-8a70-5fd6a6bfa169` `5a12ddbe-8dda-445e-b662-e0256a118d7f` `38edf5f6-b4a4-4939-9f26-770870a64093` `306bc313-fbbe-413f-a5fe-55f5f7e1d82a` `03beef3f-ec94-4148-993c-adcc7fbfd10d` `468a1482-cd9d-4303-afc6-3ba81fc766e5` `912c5529-c42d-4622-9bbf-100cba920a48` `e23a0dc2-b25d-44aa-8167-055bb9c4d730` |
| masks: places, rooms, bosses | `b0ec4faf-6817-45c3-a3c3-e3b9eb746970` `53e049d0-780b-4447-be4b-a3481809a857` `c69df350-3274-4aa1-a262-de3b16688115` `9b05bed1-07bf-47e3-a504-364d1cc170f0` `fce8dd40-7b8a-4fa5-b091-a20e9a9697e0` `31aa3326-c739-47d9-a133-3ddca56bc2d5` `6d618e51-fa97-4955-b772-06a6b2f2162d` `84c402b9-e673-4fff-bb9f-0bef22de55e3` `716e9333-8be2-4a47-a3fd-da830403f87e` |
| the land beneath | `ec093ff5-34c4-4850-b328-dae3e2b0884c` |
| the ways, one sheet | `bcc9d01f-f6c1-47eb-bed8-73984d866ba3` |
| small creatures, one sheet | `f8db3b16-a86f-4807-9c5e-ff250f2554c0` |
| sound `burn` | `c8b31b56-e270-44c3-9daa-e10744ef9fdf` |
| the mask, open | `93bc767f-33f1-418a-b6ea-b31cda3339fd` |
| sound `loom` | `dfa62a9b-3b65-4c82-aa0d-cf181f6044b2` |
| sound `shine` | `89dd2dcf-3ec0-4fbc-a0f9-7c98d341af58` |
| sound `wings` | `a6abf73d-e851-4b97-b8fe-842b066bc42a` |
| music, calm | `1b6584ab…` |
| music, tense | `60dcb657…` |

### Shadow Realm (`shadow_realm`)

| Picture | Jobs |
|---|---|
| places 0–10 | `2f96089a-886f-4510-b963-21c2fd364d67` `85f20994-56db-485d-9733-0bd29a4fd6c1` `419fa55e-db33-44ae-9413-072e39725df1` `982d5d21-50fc-4d47-ad74-db2d5aef351d` `33a807b9-5daa-4f91-a7d4-65c486381615` `fd87bcc3-9a1e-44da-87e2-b3c237fc8b5d` `cc5f77c8-538e-49a4-9524-addc96d02985` `24a67a7a-418e-4677-98b9-df7094626bb4` `95706444-34a9-4bff-8ecf-191eb23fb725` `276a1442-7077-4aa4-8c13-47a0983261b2` `63204854-6fb7-49a5-91bf-343848770362` |
| rooms 1–10 | `c7782c91-9b06-4282-9c0b-42a82d68cd48` `7e1ab950-491c-4700-b4ae-49ddc62c7762` `5cd1d09d-fb73-428f-b2ec-60fdd1d506ed` `0587d7b1-81be-408e-b56e-f965ec17e6c5` `b2726f9a-c13e-461a-9bf1-3d480c4b9090` `365be567-4bb1-494f-9e95-3adf5e49b0a0` `a383c4cf-9fb8-4007-afc2-6f953fed6dca` `9d42f903-8d14-432f-b768-8cceb0095e06` `358aabee-fa19-4409-8d60-16e1033d230a` `1c351611-5e7d-4685-bba6-1fa293cf8331` |
| masks: places, rooms, bosses | `28207936-bbd6-4a0a-ba1b-636ad2f79cd9` `2a08b842-84e9-40cf-ab42-2f55a72d3131` `698a1578-50a3-4876-99f8-ccc77c143016` `6786bed6-c418-4719-9398-cba71c2fbcf9` `20948576-142f-4c0f-bd4f-e15a09b862c5` `c5144d51-3158-44ee-bdbb-8b406b3abd9d` `ca05ee70-8958-42f5-8999-0d46a641f413` `10369fc4-780a-4e5d-a636-b498e41e7a55` `f010405e-0978-46ca-8dd1-0a44190422fc` |
| the land beneath | `b73b6158-0c31-4157-9009-d9364f7d6e21` |
| the ways, one sheet | `ef40d013-3c43-46b3-9f0e-40f4b81c5c02` |
| small creatures, one sheet | `55cf0291-83c7-490d-a152-78a7f310c8ab` |
| sound `box` | `66905867-f302-4f90-8489-65c887f1c456` |
| sound `hunt` | `7405efc2-e810-4fc0-a79f-c7be6c66fa85` |
| theatre masks | `c1d658cc-8d8b-4b30-bc9b-80d128af1397` |
| sound `void` | `89194050-fc2c-4653-8d93-a03a4681cfb9` |
| music, calm | `66fd9a5f-30ad-473c-96a1-7dc8107f2b61` |
| music, tense | `cb57ebc6-d319-4a1f-921b-dadb8cb647e0` |

### Clockwork Citadel (`clockwork_citadel`)

| Picture | Jobs |
|---|---|
| places 0–10 | `98f6ba68-b02b-49e9-96fc-0bb5237a186b` `afa5a810-d97d-4ed3-b7e7-8b4ae8c55120` `020d84f7-5ee7-4ce6-a242-3f6035b7c3ef` `8fd85699-757c-4cab-baaa-c4e1e9b0202b` `d892bef1-72ad-41ee-9c3f-17bd7636d482` `5db450dc-fc56-4b8f-a45e-4659afb02a45` `5a06d5a7-580b-4cb5-850a-069a5e5a3c40` `0313c552-2740-47ce-a11b-dcd175ab4d39` `9f9e4956-c3cb-4903-b307-0d1087d39e8f` `18aca432-dda0-4b03-b849-9638942f9a99` `0904111d-9709-4bdb-a34f-a6dca46fb5a0` |
| rooms 1–10 | `74a33f05-75ff-4412-bd0b-022ff03102d1` `0954be0d-3032-4729-b6c2-5eaf6d49d356` `15986de2-6e75-43d0-82e8-07197d06d28e` `b5f03278-2b51-4ec0-8214-387b5aab41d9` `7eb7352d-6e40-4e03-ba96-1f0a64dae927` `fd850a86-0a04-480a-8025-6ae6601f9b3c` `9fed4960-672c-4d4c-902b-5b586d90b19d` `e2cfb323-5122-475e-8f44-597066806b3f` `e2d75470-2680-4e36-9f55-26ab250b26af` `af7a0293-e01f-4af3-89e5-ff928151028e` |
| masks: places, rooms, bosses | `c0c0f13f-42a1-4871-b722-f9798906a7ba` `2ca29330-7a87-4de2-a8db-595c35916d2e` `14e5e163-52ae-4968-b544-21e57f1e12b2` `d08356d2-5e2a-47da-9275-e014c97bdcc6` `f7d02941-28f2-4d55-a4d2-6b490f1d3d21` `83b62d32-4f37-4f3d-9039-4a4a711e504d` `ce13d3b5-ef85-443c-827b-107c3f9ab72a` `85a88f6c-ff41-459d-a482-484294dc892d` `c9b220b2-b611-4346-9350-9dd28b293edc` |
| the land beneath | `0af2e08f-8b94-448d-87ca-6d20712145f5` |
| small creatures, one sheet | `5a447970-191c-442a-8727-b8640ee1c555` |
| gears | `d0fee256-ef6a-402e-9d06-fec2b463344b` |
| clock hand | `9a811ad6-bbae-44bf-bb92-ef664c1eb67f` |
| sound `midnight` | `4a0e3a96-c114-48f2-a38d-10d632545513` |
| sound `tesla` | `f37b9046-43a5-452b-8a41-17b4c3939ab2` |
| sound `turn` | `7430d7e2-a1ca-45e6-960f-7cf6f42f218f` |
| sound `works` | `2ce96e08-6073-4b14-ba16-87fa23fc4ee3` |
| music, calm | `d0721852-d487-4f05-be10-bb7ad4569358` |
| music, tense | `37d5bb2e-7c73-42c8-976a-2cc9ce03005d` |

### Infernal Throne (`infernal_throne`)

| Picture | Jobs |
|---|---|
| places 0–10 | `229e1a2d-3908-4fe7-af5e-c021a8084164` `d00d87ab-4958-41b9-aa84-c44d9d3c23f3` `30c5244a-3aec-45aa-8403-ab1bfb41b7d9` `f561eb86-48c9-4999-9030-ae0efc020390` `a1d0ebc5-3050-4880-a1d3-134b74889016` `b5751c38-e179-4224-9e2a-014204569a55` `dbf2d9af-31a9-43cb-926b-a2e71108548e` `56e6015e-774a-4568-9633-376ae3d9b94e` `bc07ca8e-250f-4366-9784-c457a9def1bb` `94b6478d-20fe-4987-8ec9-7aa074ba736e` `0031ffb6-b7ac-486a-a070-aedc3397a841` |
| rooms 1–10 | `3cbf5277-6084-47a4-a50d-923dce1e7ea5` `692c4893-4506-4b0d-b871-40ee94c1ddc5` `76197022-7821-48b3-b875-bb2e2f9b92b9` `12169f98-9689-4b96-9de9-176ba2654f87` `329209b3-6907-48e2-97af-7231309efa9c` `ada7394a-ba47-4470-a65d-8a4ca7487aa7` `4c799290-e1f5-456b-bd07-ff9900206b6f` `66f0a1c8-a3d2-4b5e-bc95-64f14e4e247d` `89afc8d2-7d6f-4c9f-acb7-e4a8d062d672` `000f49fe-f954-4433-9160-2a203eccd2bc` |
| masks: places, rooms, bosses | `9197cd89-a8fd-43c7-bc51-f38e6bae6d6b` `3eb9891f-dd4b-4c27-9f54-90dfa354647f` `ce66d2d4-d144-48f6-83a4-60d555bb6d95` `60b81c9f-40a8-40eb-84ac-c63ff5bbbf54` `a598bafc-ce91-4cef-bc2e-94b01603a997` `28f23bd0-823f-4924-a27e-417b050108e5` `04c89e2d-830d-48a9-afb6-2feb319ddf35` `bbe16f47-b575-45e4-8149-64a89d488901` `9839c0c0-dba8-4013-973d-441aaef61fb7` |
| the land beneath | `99aa72f3-0e64-4c0b-982a-b5926da095a9` |
| the ways, one sheet | `ea2fea6f-95ce-4ea2-a8a7-57efc3c3a787` |
| small creatures, one sheet | `83957640-2062-4679-a7e9-bfb1e02ddd2b` |
| sound `grip` | `55a862bd-9dc7-4e81-99c7-378dc345bbb7` |
| sound `hell` | `11e436ab-81c3-4c87-b199-592fb44db0f5` |
| sound `hound` | `14f961f0-d611-4231-ba63-aaf5b0a88b37` |
| imps | `286b7bc5-9eda-45ce-ad1f-73d062bf4b76` |
| first sketch | `32217850-4130-431f-b8bf-7ba4b5830a2e` |

## The torch and the hidden things (2026-12-25)

`lw-shared-light`, cut by `scripts/living_light_sheet.py` from two Higgsfield sheets (nano_banana_3, 16:9, 2k):

- `a5038693-984b-4b6c-8f3a-ef1db8c43bcc`, magenta key: an unlit iron-basket torch and four flames painted in pale grey ink, so that the code can give them each dungeon's own colour.
- `3ec53900-0094-4182-833f-97119221d919`, green key: scattered coins, a torn purse, an amethyst, a note with a broken seal, a tied journal.

Where a thing lies (`finds` in `worlds/<id>.json`, `[u, v]` in the place's painting) was read off the data sheets (flat, dry, a few steps from the boss) and checked by eye on all hundred paintings.
