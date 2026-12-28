using System.Linq;
using System.Text.Json;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericDomains()
    {
        foreach (string domain in ClericDomainCatalog.Ids)
        {
            string id = "domain-initiate-" + domain; var option = FreeplayOptions.Find(id);
            var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, id)] };
            var actor = PresetCharacters.BuildFreeplay(build, 6);
            Check($"{domain} domain grants its native focus spell through normal feat replay", actor.Features.ActiveFeatures.OfType<DomainInitiateFeature>().Count() == 1
                && actor.Spellcasting.LeveledSpells.Count(s => s.Spell.IsFocusSpell) == 1 && actor.Spellcasting.MaxFocusPoints == 1);
            Check($"{domain} domain remains locked and its card shows the granted focus spell", !FreeplayOptions.StarterUnlocks.Contains(id)
                && ActionDetails.ForOption(option).Any(card => card.Id == ClericDomainCatalog.Create(domain).InitialSpell.SpellId));
        }
        var multiple = new FreeplayBuild { HeroId = "tharr", Picks = ClericDomainCatalog.Ids.Select((id, index) =>
            new FreeplayPick(new[] { 1, 2, 4, 6 }[index], FreeplayOptions.Class, "domain-initiate-" + id)).ToList() };
        var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(multiple))!;
        var all = PresetCharacters.BuildFreeplay(saved, 6);
        Check("Repeated Domain Initiate selections survive JSON and grant four spells with a three-point pool", all.Features.ActiveFeatures.OfType<DomainInitiateFeature>().Count() == 4
            && all.Spellcasting.LeveledSpells.Count(s => s.Spell.IsFocusSpell) == 4 && all.Spellcasting.MaxFocusPoints == 3);
        var progress = new FreeplayProgress { RespecAllowed = true, StartingLevel = 2, Party = ["tharr", "player", "arkus", "elara"] };
        var session = new FreeplaySession(progress, Rules); session.Start(9553); session.Run.Drafts.Clear();
        session.Run.Drafts.Add(new() { HeroId = "tharr", Level = 2, Slot = FreeplayOptions.Class, Options = ["domain-initiate-healing"] });
        Check("A locked domain can be selected from a run draft", session.Choose("domain-initiate-healing")
            && session.Heroes.Single(h => h.Id == "tharr").Spellcasting.LeveledSpells.Any(s => s.SpellId == "healers-blessing"));
        var cleric = session.Heroes.Single(h => h.Id == "tharr"); cleric.Spellcasting.ConsumeFocusPoint();
        session.Run.Current = new(9554, FreeplayNodeKind.Retraining, 2, "forest", "iron"); session.Run.CurrentResolved = true;
        Check("Retraining replaces a domain spell without restoring spent focus", session.Retrain("tharr", "domain-initiate-fire")
            && session.Heroes.Single(h => h.Id == "tharr").Spellcasting is { CurrentFocusPoints: 0, MaxFocusPoints: 1 } casting
            && casting.LeveledSpells.Any(s => s.SpellId == "fire-ray") && casting.LeveledSpells.All(s => s.SpellId != "healers-blessing"));
    }
}
