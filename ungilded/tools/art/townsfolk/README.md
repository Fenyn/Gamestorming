# Townsfolk generator

Rolls random people from parts of the approved ward cast and saves the ones you pick as game sprites with the standing idle.
It needs Python with Pillow and NumPy.

Run from the `ungilded` folder:

    python tools/art/townsfolk/townsfolk.py roll --seed 7 --count 30
    python tools/art/townsfolk/townsfolk.py roll --seed 7 --type smith --vibe grim --want hair=grey beard=full,long
    python tools/art/townsfolk/townsfolk.py parts
    python tools/art/townsfolk/townsfolk.py keep 7:4=fishwife smith_grim_7:2=old_smith

- `roll` writes a numbered sheet and its recipes to `design/townsfolk`: `roll_7.png`, or `roll_smith_grim_7.png` with a type and a vibe.
  Rolling the same seed, type and vibe again overwrites both, so keep the people you want first.
- `parts` writes `design/townsfolk/parts.png`: every body, head, face and beard with its name.
- `keep` writes `assets/sprites/npcs/folk_<name>/` (8 idle frames, normal pages, `frames.tres`, `sprite.tres`) and `kept/<name>.json`.
  The part before the colon is the sheet, the number after it is the person. To drop someone, delete both.
- A body and head pair that someone kept already has is never rolled again.
- A kept person has only the `stand` clip. `MoveAnimation` is also `stand`, so a walker needs a walk drawn first.
- To redraw a kept person with new parts or clips, start from `kept/<name>.json`, which names every part and colour.

## Getting the person you need

1. Write down four things: job, age, build, and the one feature a player should remember.
2. Pick the closest `--type`. `design/townsfolk/types.png` shows eight of each.
3. Add `--vibe` for the mood of the scene.
4. Add `--want` for the feature, and for anything the story fixes. Leave the rest to chance.
5. Roll 30 and look. If nobody fits, change the seed first, then the choices.
6. Compare your pick with the people who stand near them. Neighbours should differ in body, headwear and main colour.

| Type | Gives |
|---|---|
| `beggar` | ragged, thin or bent, grey and brown |
| `labourer` | dock, yard or foundry hand |
| `smith` | strong, leather apron, no brimmed hat |
| `cook` | kitchen, bakery or tavern, pale apron |
| `washerwoman` | tucked skirt or shawl, covered hair |
| `trader` | stallholder, bright clothes, well fed |
| `well_off` | neat, the richest colours in the kit |
| `farmer` | straw hat, scarf or cap, earth colours |
| `elder` | anyone old |
| `widow` | woman in dark mourning clothes |
| `shady` | hood or wide hat, dark clothes |
| `urchin` | street child in worn colours |

| Vibe | Cloth colours |
|---|---|
| `poor` | greys and browns, worn wool |
| `cheerful` | warm bright cloth and white linen |
| `grim` | dark and cold |
| `respectable` | clean linen over deep colours |

A type that names its own colours keeps them, and the vibe colours everything else.

### Choices for --want

Write `key=value`, or `key=value,value` to allow several. A `--want` replaces what the type says about that key.
A wrong value prints the right ones.

| Key | Values |
|---|---|
| `kind` | `woman` `man` `child` |
| `age` | `child` `young` `adult` `old` |
| `build` | `slim` `stout` `strong` `stooped` |
| `headwear` | `hat` `cap` `hood` `scarf` `coif` `none` |
| `body` `head` `face` `beard` | names from `parts.png` |
| `skin` | `fair` `ruddy` `tanned` `brown` `dark` |
| `hair` | `brown` `light_brown` `black` `fair` `auburn` `grey` `white` |
| `height` | `-2` `-1` `0` `1`, in pixels |
| `top` `sleeves` `apron` `skirt` `trousers` `scarf` `hat` `socks` `shoes` `belt` `trim` | a cloth name from `colours.py` |

A garment colour only rolls bodies that have the garment: `skirt=blue` never gives a man.
Old people have grey or white hair. Brown and dark skin never get fair, auburn or light brown hair.

`--district` sets the everyday clothes: `lower_ward` is worn and earthy, `market` is brighter. `--only` is `women`, `men` or `children`.

### Examples

| Need | Options |
|---|---|
| Kind old baker | `--type cook --vibe cheerful --want kind=woman age=old build=stout` |
| Retired foundry man | `--type smith --want age=old beard=full,long` |
| Thug in an alley | `--type shady --vibe grim --want build=strong` |
| Informer in a tavern | `--type shady --want build=slim face=hawk` |
| Merchant's wife | `--type well_off --want kind=woman top=teal` |
| Two sisters | `--want body=aproned_maid hair=auburn skin=fair age=young,adult`, then keep two |
| Market crowd | `--district market --count 30` |

The Friend has red hair, so avoid `hair=auburn` for people who stand near him.

### What it can't make

Nobles, priests, guards, robes, armour, weapons, held items and poses other than standing. Those need a drawn sprite.
Named story characters do too, because a player may meet a townsperson with the same body.

## Where things are

- `characters.py`: the types, the vibes, and what `build` and `headwear` mean. To add a type, add an entry to `TYPES`.
- `kit/bodies`, `kit/heads`: cut from the cast by `cut_kit.py`. Two characters a pixel: material and shade.
- `drawn_parts.py`: faces, beards, and the hair and hats the cast doesn't have.
- `colours.py`: every allowed colour, and what each district wears. A sprite with any other colour is refused.

To add a body, add its source sprite and rules to `BODIES` in `cut_kit.py` and run that script. To add hair or a hat, draw it in
`drawn_parts.py`. To add a district, add its clothes to `GROUPS` in `colours.py`. After adding a body or head, list it in
`characters.py` under its build or headwear and in the types that should wear it.
