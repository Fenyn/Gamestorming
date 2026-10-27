# Action identity and conversion policy

This policy closes the last R06 item. Cooldown keys, use-limit keys, feature checks, AI checks and host catalog routing use one stable action identity. A display name never selects gameplay behavior.

## Canonical ID

The canonical ID is lowercase ASCII letters and digits in words joined by single hyphens, for example `tumble-through` or `recall-knowledge`. `PF2e.Actions.ActionIdentity.Normalize` converts any accepted form to it. It drops apostrophes and turns every other run of non-alphanumeric characters into one hyphen. So `Scoundrel's Surprise` becomes `scoundrels-surprise`, `decipher_writing` becomes `decipher-writing` and `Quick Draw (throw)` becomes `quick-draw-throw`.

`ActionIdentity.Of(action)` resolves the identity of an action in this order:

1. `BaseAction.ActionId`, when set.
2. `SpellAction.SpellId`, for a spell with no `ActionId`.
3. The legacy type table in `ActionIdentity.cs`, for Core action types whose constructors do not set `ActionId` (Stride, Shove, Tumble Through, Sudden Charge and others). The table walks base types, so a subclass gets its base type's ID.
4. The normalized display name. This is a compatibility fallback for content that has no ID yet. `ActionIdentity.TryGetStableId` returns false in this case.

Each legacy table value equals the normalized default display name of its type. The table did not change any existing key.

## Members

- `BaseAction.CooldownKey` is the canonical ID. `CanPerform` and `CommitCost` use it for use limits. Inspiring Marshal Stance uses it for its lockout.
- `ActionIdentity.Is(action, id)` and `ActionIdentity.IsAny(action, ids)` compare identities. Feature handlers, `ActionBucket`, `ClassAction.Restriction` and `WayfarerFeature` use them.
- `AbilityCooldownTracker` normalizes every key it receives. A legacy snake_case key, the canonical ID and a display name of the same words name one entry.
- `SpecialAbilityPlanNode` and `GrapplingPlanNode` read cooldowns through `PlanCooldowns.IsOnCooldown`, which uses `CooldownKey`.

## Legacy snake_case IDs

`BaseAction.AbilityId` is obsolete. It returns the snake_case form of `CooldownKey` (`tumble_through`). It is no longer derived from the display name. Callers that pass it to the cooldown tracker reach the same entry as `CooldownKey`.

The snake_case constants in `ActionIds` (`decipher_writing`, `identify_magic`) stay. `ActionIdentity.Is` accepts them because it normalizes both sides. New constants in `ActionIds` use the canonical form.

String keys that are not action identities keep working without change because the tracker normalizes them. Examples are `drain_bonded_item`, `quickened_casting`, `medic_dedication_immunity_bypass` and the `StringParam` of action chain cooldown preconditions.

## Host catalog IDs

Ungilded catalog IDs (`SkillActionDefinition.Id`) are canonical IDs. `SkillActionDefinition.CreateAction` writes the catalog ID into `ActionId`, so a catalog action's cooldown key is its catalog ID.

A catalog entry for a Core type that has no `ActionId` must use the same ID as the Core legacy table. `action_catalog_spike` checks this. An entry may use a different ID only when it implements different content with a Core type. It must then be on the `HostIdOverrides` list in `ActionCatalogSpike.Identity.cs`. The only override is `quick-vial`, which implements Quick Vial with `QuickAlchemyAction`.

## How long compatibility lasts

- The tracker accepts snake_case keys and display-name keys permanently. The cost is one string check per call.
- `AbilityId` stays until Delve stops using it. Delve is paused and its `SkillActions.cs` reads it, so Delve shows one CS0618 warning. Remove `AbilityId` when Delve is resumed and migrated.
- A legacy table entry stays until its type sets `ActionId` in its constructor. Remove the entry in the same change.
- The display-name fallback stays until every action type has a stable ID. A new action type must set `ActionId`. Do not add new legacy table entries for new types.

## What a display-name change may never affect

A change to `ActionName` must not change any of these for an action that has a stable ID:

- Cooldown, lockout, per-encounter and per-day use counts.
- Feature handler bonuses and penalties (Cooperative Nature, Intimidating Prowess, Rainfall Orc, Rock Dwarf, Seer Elf, the Swashbuckler bonus).
- AI plan choice: the cooldown filter in the special ability and grappling plan nodes, and the Tumble Through slot in `ActionBucket`.
- Host catalog routing, owned-action lookup, target previews, action detail cards and the finisher and rage restrictions in `ClassAction`.

Cooldown state is not saved, so the key change needs no save migration.

## Tests

- Core: `Pf2e.Core.Tests/Rules/ActionIdentityTests.cs` renames actions and checks use limits, cooldowns, feature handlers and both plan nodes. It also checks the conversions and the legacy keys.
- Host: `action_catalog_spike` checks the cooldown key of every catalog action after a rename, the agreement between catalog IDs and Core legacy IDs, a snake_case use key on a renamed action, action detail IDs and the finisher lock on a renamed Shove.
