using System.Linq;
using PF2e.Core;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;

namespace Ungilded.Freeplay;

public static class FreeplayFaithSelections
{
    public static bool RequiresChoice(string id) => id is "syncretism" or "splinter-faith";

    public static void Apply(FreeplayBuild target, FreeplayBuild choice)
    {
        target.Alignment = choice.Alignment;
        target.SyncreticDeity = choice.SyncreticDeity;
        target.SyncreticDomain = choice.SyncreticDomain;
        target.SplinterDomains = choice.SplinterDomains.ToList();
        target.SplinterRetrained = choice.SplinterRetrained;
    }

    public static CharacterFeature Feature(FreeplayOption option, PF2eCharacter hero, int? selectedLevel = null,
        bool? retraining = null) => option.Id == "splinter-faith"
        ? new SplinterFaithFeature(hero.BuildChoices.SplinterDomains, selectedLevel,
            retraining ?? hero.BuildChoices.FaithRetrainingAllowed)
        : option.Factory();

    public static void Configure(PF2eCharacter hero, FreeplayBuild build, bool retraining)
    {
        hero.BuildChoices.LegacyAlignment = FreeplayFaith.Alignment(build);
        hero.BuildChoices.SecondaryDeity = FreeplayFaith.SecondaryDeity(build);
        hero.BuildChoices.SyncreticDomain = FreeplayFaith.SecondaryDomain(build);
        hero.BuildChoices.SplinterDomains = FreeplayFaith.SelectedDomains(build).ToList();
        hero.BuildChoices.FaithRetrainingAllowed = retraining;
    }
}
