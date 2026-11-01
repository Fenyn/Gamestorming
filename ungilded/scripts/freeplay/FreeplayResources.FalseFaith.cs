using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed record FreeplayFalseFaithState(string? Alternate, string? Prayer, string? Focus)
{
    public static FreeplayFalseFaithState Capture(PF2eCharacter hero) => new(FalseFaithRules.ActiveDeityId(hero),
        hero.BuildChoices?.DivinePrayerDeityId, hero.BuildChoices?.DivineFocusDeityId);
    public void Restore(PF2eCharacter hero)
    {
        if (hero.BuildChoices == null) return;
        hero.BuildChoices.FalseFaithDeityId = FalseFaithRules.HasFeature(hero) ? Alternate : null;
        hero.BuildChoices.DivinePrayerDeityId = Prayer != null && ReligiousSymbolRules.PermitsDeity(hero, Prayer) ? Prayer : null;
        hero.BuildChoices.DivineFocusDeityId = Focus != null && ReligiousSymbolRules.PermitsDeity(hero, Focus) ? Focus : null;
    }
}
public sealed partial class FreeplayResources
{
    public FreeplayFalseFaithState? FalseFaith { get; set; }
}
