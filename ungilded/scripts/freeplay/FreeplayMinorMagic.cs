using System;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public sealed record FreeplayMinorMagicChoice(SpellcastingTradition Tradition, string[] Cantrips)
{
    public FreeplayMinorMagicChoice Copy() => new(Tradition, Cantrips.ToArray());
}

public static class FreeplayMinorMagic
{
    public static readonly SpellcastingTradition[] Traditions = [SpellcastingTradition.Arcane, SpellcastingTradition.Divine,
        SpellcastingTradition.Occult, SpellcastingTradition.Primal];
    public static SpellCastAction[] Pool(SpellcastingTradition tradition) => FreeplaySpellbook.Catalog()
        .Where(spell => MinorMagicFeature.IsEligible(spell, tradition)).ToArray();
    public static MinorMagicSelection Selection(FreeplayMinorMagicChoice choice)
    {
        var pool = Pool(choice.Tradition);
        return new() { Tradition = choice.Tradition, Cantrips = choice.Cantrips
            .Select(id => pool.FirstOrDefault(spell => spell.SpellId == FreeplaySpellbook.NormalizeCantripId(id)) is { } spell
                ? id == spell.SpellId ? spell : Ungilded.Data.UtilityCantrips.Get(id) : null).ToArray()! };
    }
    public static bool IsValid(FreeplayMinorMagicChoice choice) => choice?.Cantrips?.Length == 2
        && Traditions.Contains(choice.Tradition) && MinorMagicFeature.IsValid(Selection(choice));
    public static FreeplayMinorMagicChoice Default(SpellcastingTradition tradition = SpellcastingTradition.Arcane)
        => new(tradition, Pool(tradition).Take(2).Select(spell => spell.SpellId).ToArray());
    public static void Apply(PF2eCharacter hero, FreeplayBuild build)
    {
        foreach (var feature in hero.Features.ActiveFeatures.OfType<MinorMagicFeature>())
            if (!feature.SelectCantrips(hero, Selection(build.MinorMagic ?? Default())))
                throw new InvalidOperationException("Invalid Minor Magic selection.");
    }
}
