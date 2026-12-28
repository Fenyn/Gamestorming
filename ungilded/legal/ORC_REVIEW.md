# Pathfinder content review

Status: pending before distribution. The user deferred the full license review for now. This file keeps the local findings and remaining work; it is not a release certification or a complete ORC notice.

## Data used by Ungilded

`scripts/autoload/DataManager.cs` reads `ungilded/pf2e_pack_path` from `project.godot`. On this machine it points to `F:/dev/Pf2e.Core/Data/pf2e-source/packs/pf2e`. An exported build can instead read a `pf2e/` folder beside its executable. `scripts/data/PackLoader.cs` loads conditions, spells, equipment, `pathfinder-monster-core`, and `pathfinder-bestiary`. The first three are loaded through `Pf2e.Core` importers. The two creature packs are loaded by Ungilded.

The local [pack inventory](pack_license_inventory.json) counts the top-level `publication.license` fields in those five pack folders. It was generated with `python tools/legal/audit_pack_licenses.py F:/dev/Pf2e.Core/Data/pf2e-source/packs/pf2e legal/pack_license_inventory.json`, run from the Ungilded directory. The snapshot contains 5,398 ORC records and 2,735 OGL records. All 8,133 counted records have a publication title and license field. The legacy bestiary includes 166 OGL records and one ORC record. The inventory records titles and counts only; it does not copy rules text or inspect nested item publications. Re-run it against the exact packs selected for distribution.

The Foundry PF2E source repository's `README.md` says its Pathfinder content is used under permission between Paizo and Foundry. It identifies Apache 2.0 for its HTML, CSS, and JavaScript, and separately discusses its content and OGL mechanics. Its root `LICENSE` contains Apache 2.0. Neither file grants Ungilded blanket permission to redistribute every pack record under Apache 2.0. The ORC and OGL fields in the JSON are source metadata, not a complete license notice for this game.

`Pf2e.Core/Import/CreatureImporter.cs` maps `system.details.publicNotes` into `EnemyDefinition.Description` and does not retain the record's publication license or title. This creates a route for source lore to appear in game text without its attribution following it. Other imported descriptions and the shipped content set still need review. A single ORC label for the whole data folder would be wrong because the loaded files include OGL records.

## Mitflit art

`pathfinder-monster-core/mitflit.json` says `Pathfinder Monster Core`, `ORC`, and `remaster: true` in its publication metadata. That field concerns the game record. It does not license Paizo's published illustration. [Paizo's license page](https://paizo.com/licenses) identifies art and maps as Reserved Material. The [final ORC license](https://downloads.paizo.com/ORC_LicenseFINAL.pdf), sections I.h and III, addresses reserved material and notices. Use that final PDF (TX9-307-067); the similarly named `ORC_License_FINAL.pdf` download contains interim placeholder text.

`design/mitflit/rejected-published-reference/SOURCES.md` records a third-party hosted copy of a published Mitflit illustration, a local crop, and an image generation prompt that used that picture as an anatomy reference. The image's author and reuse terms are not documented. The source picture, crop, and illustration-dependent generated drafts are isolated in `rejected-published-reference/` and are not approved game art. `.gitignore` excludes `ungilded/design`, and `design/mitflit/.gdignore` prevents Godot from importing the design folder. No runtime scene, script, or asset reference to the mitflit design files was found in this review.

The replacement draft is in `design/mitflit/original-r01/`. Its `SOURCE.md` records the exact generation prompt and the shipped goblin, Player, and Friend body sprite PNGs used as style and scale references. It says no published Pathfinder illustration or earlier Mitflit generation was supplied to that call. This is provenance for the new draft, not a legal guarantee. Review its final silhouette, face, clothing, and pose against the published art before accepting it. Record the final art's sources in sprite credits when it enters `assets/`. Check applicable sprite pack terms for the reference use; inference from a reference image and model training are distinct uses.

## Before distribution

1. Fix the content set for the build, including any sibling `pf2e/` folder. Re-run the inventory on that exact set and review its publication titles and licenses. Separate OGL material from an ORC-only release plan; Paizo's [license page](https://paizo.com/licenses) says OGL material cannot simply be converted to ORC.
2. Trace every retained Pathfinder rule or description to its source publication. Review copied lore in `EnemyDefinition.Description`, spells, equipment, conditions, and player-facing text. Keep only content for which the chosen license and attribution path is established.
3. Prepare the applicable ORC license text and notice, with the source publications and required attribution, from the verified retained content. Handle any retained OGL content under its own terms. Review Paizo's reserved material and trademark terms separately. Do not issue a blanket ORC notice based on the JSON counts.
4. Confirm licenses for the other shipped assets listed in `assets/sprites/CREDITS.md` and `assets/fonts/CREDITS.md`. Those files currently flag Golden Skull textures, the medieval backdrops, and Alagard font terms for confirmation. Ensure the credits and relevant license files are present in the distributed build; `ungilded/assets` is ignored by Git unless files are force-added.
5. Exclude the published Mitflit image, its crop, and illustration-dependent drafts from the build. Approve and credit an independently designed final sprite before adding a runtime reference.

## Update, 2026-12-27: tester build content and draft notice

These counts are for the `pf2e/` folder of tester build 0.1.2 (`G:\ug_tester_build\Ungilded\pf2e`), whose files match the source packs byte for byte. They replace the inventory above for the tester build, which ships no spell files and leaves out equipment types the importer drops.

| Folder | Entries | ORC | OGL |
| --- | --- | --- | --- |
| class-features | 841 | 705 | 136 |
| conditions | 43 | 43 | 0 |
| equipment | 1,292 | 875 | 417 |
| feats | 5,975 | 4,133 | 1,842 |
| pathfinder-bestiary | 167 | 1 | 166 |
| pathfinder-monster-core | 492 | 492 | 0 |
| Total | 8,810 | 6,249 | 2,561 |

Items nested in the creature files carry their own field: 6,215 ORC and 2,826 OGL. Of these, 2,198 ORC and 1,274 OGL items name no book.

`Pf2e.Core` compiles in the rules text of 366 spells: 304 ORC, and 62 OGL from Pathfinder Rage of Elements.

The `README.md` of the data source says its Pathfinder content is "used with permission granted by the license agreement between Paizo. Inc and Foundry Gaming LLC". That permission names Foundry only. No permission for Ungilded was found.

`legal/PATHFINDER_NOTICE.txt` is a draft notice for the private test build. Still open in it:

- Copyright lines for the titles listed under "Not settled" in that file.
- Entries whose licence mark differs from the licence of their book.
- The nested items that name no book.
- The copyright holder's name for Ungilded.
- A check of the copyright lines against the books. They come from the Archives of Nethys licence page.

## Update, 2026-12-27 (later): OGL content out of the game

Anthony asked for the OGL content to go and ORC content to take its place. The game now loads and offers ORC entries only.

- `scripts/data/OpenContent.cs` holds the rule and the lists of removed feats (39) and spells (69). `PackLoader` and `FeatLookup` skip entries that are not ORC. An OGL item inside an ORC creature becomes the ORC item of the same name, or is left out.
- `tools/release/tester_build.py` applies the same rule to the files it copies. A dry run gives 6,249 entries and 6,192 nested items, all ORC. Of the nested items, 2,198 name no book.
- 36 OGL creatures left Freeplay. ORC versions of 18 of them were already in the game. The other 18 have none yet.
- Creature lore from the packs is no longer loaded or shipped.
- The Magus and the Summoner (Sera and Hilde) are hidden, because both classes are OGL. The Elemental instinct is out. The School of Magical Technologies is ORC, but five of its spells are OGL, so it is hidden.
- `legal/PATHFINDER_NOTICE.txt` now follows the filtered data. Tester builds up to 0.1.3 still hold the older content.

Still to do:

1. Take the OGL code and rules text out of `Pf2e.Core`. The program still contains them, so the notice keeps its OGL part. The draft in `G:\ug_orc\work\core` builds, and Delve builds against it. About 40 Core test files and the Ungilded code for the removed classes and feats still need work.
2. Paizo names. Done on 2026-12-27, with ids unchanged: three wizard schools, the five Rooted Wisdom branches, Spirit Axes, and the names in the text of Behold the Weave, Sacred Beasts, Summon Lesser Servitor, the longbow, the Caligni Skulker poison and the Forked Bipod. Anthony may still change them. `tools/SpellGen/OwnNames.cs` in the `Pf2e.Core` checkout keeps them when spell files are generated again. Left: Shroud of the Mantis (no screen shows it yet, planned name Shroud of the Quiet Blade), "Droskar" in the False Faith code that the game no longer offers, the book names under each school in Freeplay, and the names in gear and feat text in the `pf2e` folder, such as Klar and Razor Disc.
3. Gods. Added on 2026-12-28 in `scripts/data/PresetDeities.Lesser.cs`, with mechanics from Lost Omens Divine Mysteries: Castavel, Jorrimund, Ruvene, Thessora, Nevarine, Emmerin and Haldrim can be picked beside Aveline. Nethys and Droskar are out. Twelve domains were added the same day for them, all with ORC spells from Pathfinder Player Core: Air, Creation, Death, Family, Freedom, Indulgence, Might, Nature, Secrecy, Travel, Water and Wealth. Left: Cities and Fate. Their first spells do nothing in a fight, so the game does not offer them.
4. Trim the dev spikes that name removed content. `squad_assembly_spike` stops at the Elemental instinct.
5. Settle the open points at the end of `legal/PATHFINDER_NOTICE.txt`.
