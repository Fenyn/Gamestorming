# Townsfolk generator

Rolls random people from parts of the approved ward cast and saves the ones you pick as game sprites with the standing idle.
It needs Python with Pillow and NumPy.

Run from the `ungilded` folder:

    python tools/art/townsfolk/townsfolk.py roll --seed 7 --count 30
    python tools/art/townsfolk/townsfolk.py roll --seed 8 --only women --district market
    python tools/art/townsfolk/townsfolk.py keep 7:4=fishwife 7:19=lamp_boy

- `roll` writes `design/townsfolk/roll_7.png` (numbered) and its recipes beside it. Rolling the same seed again overwrites both.
- `--district` is `lower_ward` or `market`. `--only` is `women`, `men` or `children`.
- `keep` writes `assets/sprites/npcs/folk_<name>/` (8 idle frames, normal pages, `frames.tres`, `sprite.tres`) and `kept/<name>.json`.
  Someone kept is never rolled again. To drop one, delete both.
- A kept person has only the `stand` clip. `MoveAnimation` is also `stand`, so a walker needs a walk drawn first.
- To redraw a kept person with new parts or clips, start from `kept/<name>.json`, which names every part and colour.

## Where things are

- `kit/bodies`, `kit/heads`: cut from the cast by `cut_kit.py`. Two characters a pixel: material and shade.
- `drawn_parts.py`: faces, beards, and the hair and hats the cast doesn't have.
- `colours.py`: every allowed colour, and what each district wears. A sprite with any other colour is refused.

To add a body, add its source sprite and rules to `BODIES` in `cut_kit.py` and run that script. To add hair or a hat, draw it in
`drawn_parts.py`. To add a district, add its clothes to `GROUPS` in `colours.py`.
