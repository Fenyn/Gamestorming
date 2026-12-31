# Ungilded

Story-driven PF2e tactics game. Godot 4.6 C# (.NET 10). This project hosts the opening (Prologue). The spec is `designs/ungilded_opening.md` in the repo root. Build and spike commands are in README.md.

The rules engine is Pf2e.Core at `F:\dev\Pf2e.Core`, shared with Delve. Changes to Pf2e.Core must be additive and must keep Delve building.

The combat layer was copied from Delve on 2026-10-18 and now evolves on its own. Do not edit `delve/` from here.

On-screen text follows the repo rule "A screen is not a narrator" in `G:\Godot\Gamestorming\CLAUDE.md`.

## Before a new system

A new system is one the game does not have yet, or a replacement for one it has: maps, saves, audio, UI, controller support, text and languages, release builds. A room layout, a look, a line, a menu tweak, a bug fix or more content for an existing system is a small change and skips this section.

Take a couple of minutes, before any code:

1. Search the web for how Godot (the version in `project.godot`) and shipped indie games do it now. Start with the Godot docs.
2. Search `scripts/` for a system that already does part of it. Extend that one.
3. Read the `ENGINEERING_TRACKER.md` work queue and the design doc for the area. Look for work that this system changes, and for a decision it needs that nobody has made.
4. Write the result at the top of the system's note in `engineering/` or `design/`, in five lines or fewer: the choice, the source links, what was rejected and why, and the guard that will protect it.
5. Ask Anthony only when the choice changes the game or is costly to undo. Otherwise build it and say what you chose.

## Writing

- Simplified Technical English: short sentences, active voice, one term per concept, no idioms or filler.
- Lead with the result. Omit process narration. No headers for simple answers.

## Composition

- Build objects from small child scenes. A unit token = sprite animator + HP bar + team ring.
- One job per component. The sprite animator knows nothing about characters or HP.
- Inheritance only for shared lifecycle (`OneShotFx`, `SpikeBase`).
- One responsibility per file. Split at ~300 lines or two concerns.
- Extract a shared helper on the second occurrence (`MeshBuffer`, `DamageColors`, `PixelSprite`).
- Per-kind behaviour lives in one data table (`SkillActionCatalog`, `BiomeThemes`), not scattered switches.

## Effects (HD-2D)

- Spell VFX use reusable stock 3D effects from the local EffectBlocks pack, as chosen by the user after the spell VFX lab tests. Preserve the fantasy HD-2D presentation through scale, timing and lighting. Use shared effect families and data-driven spell assignments. Pixel conversion and palette reduction are optional experiments, not the default spell pipeline.
- Existing custom pixel effects remain supported. For new custom pixel effects, use frames drawn by code on a locked palette at the sprites' pixel size, nearest filtering, lit and bloomed by the 3D look. Octopath Traveler and Triangle Strategy are the reference.
- Custom effects are scenes under `scenes/fx/` written by build scripts under `tools/vfx/<effect>/`, with frames under `assets/fx/<effect>/` and a `NOTES.md` round log. Build with the `vfx-studio` skill: rebuild, audit, capture two contact sheets, score, repeat. Stock effects use adapters around the imported pack scenes. No hand edits in the editor.
- Custom pixel layers are `GPUParticles3D` with the VFX Essential shaders in `assets/shaders/vfx/`; a light rides an `AnimationPlayer` named `Anim` with a `play` animation. Stock 3D adapters preserve the pack's meshes, materials, lights and decals, detach demo input scripts, and own playback and cleanup. Every node game code touches is a unique name.
- The `OneShotFx` subclass only starts the scene and frees it after `Lifetime`. The presenter spawns it at the unit's feet and sets the impact height and unit scale before `AddChild`.
- Textures import lossless, no mipmaps, no 3D compression.

## Sprites

- For humanoid walk cycles, follow `design/sprite-style/humanoid-walks.md`. The approved Player reference is `design/player-walk-test/approved/`. Establish hip placement and stride before adding secondary motion; work in an isolated folder until approval.

- The style target is the shipped cast: the Player, the Friend and the 11 creature bases. `design/sprite-style/README.md` measures them, names the style axis by axis, lists every material ramp and gives the brief fields and checks. Read it before drawing or briefing any sprite, and build with the `aseprite-sprite-studio` skill.
- Do not use Paizo or other published Pathfinder art, crops, or image-generated drafts based on that art as imagegen inputs, tracing bases, or appearance targets. Design original sprites from creature facts and use only approved project-owned or permitted references for style. Permission to use PF2e rules data does not grant permission to use the art.
- Licensing work before distribution is recorded in `legal/ORC_REVIEW.md`. The full review is deferred at the user's request.

## Field screens

- Walkable rooms the party moves through between beats are field screens: a `GridMap` painted in the editor, rendered by `TerrainStage`, written and read as text pictures by `tools/world/screens.ps1`. The contract is `engineering/screens.md`; the world plan for the sewer is `design/world/sewer.md`. Build with the `level-design-studio` skill: global plan first, references from the RPG dungeon library, one screen per round with a render beside the references, then the segment.

## Godot

- Structure and tunables in `.tscn` via `[Export]`. No `res://` strings or magic numbers in scripts.
- Resolve nodes with `%UniqueName` or `[Export]`. No string paths, no child type-scans.
- Components signal outward. A child never reaches its parent.
- Factories configure on spawn (`UnitVisual3D.Spawn`). No call-order contracts before `_Ready`.
- Cache shared materials, shaders, scenes. No `static readonly` loads.
- Data records (themes, presets) stay free of Godot types.
- Autoloads expose `Instance`, no `class_name`.
- One collision/mesh sub_resource per node size.

## Lifecycle

- Pf2e.Core globals are claimed and released through `EngineEncounterScope`. No static clears without an owner check.
- `CombatScene.StartEncounter` stays re-entrant. `ResetEncounter` frees everything an encounter made.
- Handlers on persistent nodes are wired once.

## Verify

- Small change: one `dotnet build Ungilded.sln -c Debug` with 0 errors and 0 Ungilded warnings, then one quick look in the game. No test suites, repeat runs or project copies.
- Big change to the combat rules: the Core tests, the host tests and the spikes for the changed area, once, at the end. Commands are in `engineering/build.md`.
- UTF-8, no BOM.

## Guards against repeat mistakes

A structural mistake is one that the design let happen and that can happen again elsewhere: state that a save leaves out, a rule written in two places, a class with several jobs, a file that must not be published. Its fix comes with a guard in the same change. A small change does not need one.

- Use the cheapest guard that would have caught the mistake: first a type or API that makes it impossible, then a static check that reads files, then one host test. Use a Godot spike only when the engine must run.
- Extend an existing guard before you add one:
  - `tests/Ungilded.HostTests/HostScopeStaticGuardTests.cs` scans the scripts for forbidden calls.
  - `tests/Ungilded.HostTests/ComponentStaticGuardTests.cs` finds scene values that no script takes, classes that grow too large, and field components that reach back to the segment.
  - `tools/art/check_public_art.py` finds art that git must not publish.
  - `tools/world/screen_validate.gd` checks the field screens.
  - `tools/ci/run_spikes.ps1` runs the spikes.
- When old code already breaks the rule, list each case with its exact count and a reason, as `HostScopeStaticGuardTests` does. A new case then fails, and the list only gets shorter.
- Show once that the guard fails on the old mistake.
- When no cheap guard fits, suggest a change to the harness (a hook, a skill or a rule in this file) and let Anthony decide.
- Name the guard in the tracker item's evidence, or in the reply when there is no item.
