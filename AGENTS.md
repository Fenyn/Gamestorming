# Repository Guidelines

## Applicable instructions

Read root `CLAUDE.md` before working and follow it as if it were this file. Also read the target project's `CLAUDE.md` and `README.md`, for example `ungilded/CLAUDE.md`. Before writing player-facing text or documentation, use `.claude/skills/no-ai-tells/SKILL.md`.

## Project structure

Each game directory is a standalone Godot project with its own `project.godot`. Gameplay code generally lives in `scripts/`, scenes in `scenes/`, assets in `assets/`, and development harnesses in `tools/` or `scenes/dev/`. Shared addons live in `godot-base/`; root `designs/` contains game specifications. Keep changes within the requested project and preserve unrelated work.

## Build and run

Use Godot 4.6 and the project README's executable and commands. C# projects need the .NET-enabled editor and their specified SDK; Ungilded and Delve target .NET 8.

- Open a project's `project.godot` and press F5 to run; F6 runs the open scene.
- Build Ungilded from the repo root with `dotnet build ungilded/Ungilded.sln -c Debug --no-incremental`.
- Ungilded and Delve reference external `F:\dev\Pf2e.Core`; verify that dependency and the project's data-pack setting. Shared engine changes must keep both projects building.

## Code style

Follow `.editorconfig`: UTF-8 without BOM, LF endings, tabs for GDScript, and four spaces for C#. Use explicit GDScript types and snake_case filenames. Autoloads belong in `scripts/autoload/` without `class_name`. Put scene structure and tunables in `.tscn` resources and exported properties. Follow project-specific C# naming and component conventions.

## Testing

Run the target README's tests and relevant development spikes. For example, from the repo root, `godot --headless --path kotodama -s tools/test_core.gd` runs Kotodama's logic checks; substitute your Godot executable. Scene tests that use autoloads must run as scenes. Confirm the documented `TEST RESULT: PASS` or `SPIKE RESULT: PASS` output. For visual changes, run the rendered harness and inspect before/after screenshots. Report checks skipped because local assets or dependencies are missing.

## Commits and pull requests

History uses descriptive subjects such as `UI pass: one theme, critical info only`; no uniform prefix scheme is established. Write a concise subject naming the changed behavior. Keep commits focused. PRs should identify the affected project, explain the behavior change, list validation, and include screenshots for visual changes.
