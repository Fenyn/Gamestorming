using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Summoning.Extra;
using PF2e.Spellcasting.Sustain;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>Starts to load a summoned creature's sprite before the creature arrives, so the board does not stop for it.</summary>
internal static class SummonArt
{
    /// <summary>The kind whose sprite a controlled creature wears. A graveknight's phantom mount looks as the spell's does.</summary>
    internal static string? KindOf(ICharacter creature)
        => PF2e.Companions.CompanionRules.For(creature)?.Profile.KindId is { } kind ? kind == PhantomMountAction.KindId ? MarvelousMountBehavior.KindId : kind : null;

    /// <summary>The creature a player picked.</summary>
    internal static void Request(SummonCandidate candidate)
    {
        if (SummonCreatures.Resolve(candidate) is { } definition) Request(candidate.Name, definition.StatBlock.CreatureSize);
    }

    /// <summary>The creature a cast calls without a pick: the one its spell always makes, or Core's default for an AI's summon.</summary>
    internal static void RequestFor(BattleEvent cast, bool picked)
    {
        if (cast.Type != BattleEventType.SpellCast || cast.Source == null
            || cast.Extra?.TryGetValue(SpellCastKeys.Spell, out var action) != true || action is not LastingSpellCastAction spell) return;
        if (spell.Behavior is IllusoryCreatureBehavior) Request(IllusoryCreatureBehavior.KindId, CreatureSize.Medium);
        else if (spell.Behavior is MarvelousMountBehavior) Request(MarvelousMountBehavior.KindId, CreatureSize.Large);
        else if (spell.Behavior is GhostlyCarrierBehavior) Request("ghostly-carrier", CreatureSize.Tiny);
        else if (!picked && spell.Behavior is SummonSpellBehavior summon
            && SummonSelection.DefaultCreature(summon.Request(cast.Source, spell).Options) is { } candidate) Request(candidate);
    }

    private static void Request(string name, CreatureSize size) => EnemySpriteMap.Request(EnemySpriteMap.FolderForCreature(name, size));
}
