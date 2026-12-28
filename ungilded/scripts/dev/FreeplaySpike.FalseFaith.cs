using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Data;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private async Task CheckFalseFaithAsync()
    {
        var build = new FreeplayBuild { HeroId = "tharr", Deity = "droskar", Weapon = "light-hammer",
            Picks = [new(2, FreeplayOptions.Class, "false-faith")] };
        using var session = new FreeplaySession(new() { Run = new() { Level = 2,
            Party = [build, new() { HeroId = "player" }], Current = new(1, FreeplayNodeKind.Camp, 0, "forest", ""), CurrentResolved = true } }, Rules);
        var cleric = session.Heroes.Single(h => h.Id == "tharr"); int hours = session.Run.Hours;
        Check("Starting wooden religious symbols have separate physical deity affiliations", FreeplaySymbols.Deities.All(deity =>
            FreeplaySymbols.Find(cleric, deity.DefinitionId)?.ReligiousSymbolDeityId == deity.DefinitionId));
        Check("Foreign prayers cannot be selected before False Faith's hour of prayer", !session.SelectDivinePresentation("tharr", "thessora", true, true));
        Check("False Faith spends one expedition hour and equips the selected deity's owned symbol", session.UseFalseFaith("tharr", "thessora")
            && session.Run.Hours == hours + 1 && FalseFaithRules.ActiveDeityId(cleric) == "thessora"
            && ReligiousSymbolRules.DeityId(cleric.Appendages.OffHand?.HeldItem) == "thessora");
        var target = session.Heroes.Single(h => h.Id == "player"); target.Health.HasVoidHealing = true; target.Health.SetCurrentHP(5);
        PF2e.Data.SpellContext? resolved = null; session.Exploration.Events.SpellResolved += e => resolved = e.Context;
        session.Exploration.Random.EnqueueDie(3);
        var harm = PresetSpells.Get("harm")!;
        var outcome = await session.Exploration.Lifetime.RunAsync(() => harm.ExecuteWithResultAsync(cleric, target));
        Check("Hosted Harm casting uses the chosen symbol and prayer while Droskar supplies its power",
            outcome == ActionExecutionResult.Completed && target.Health.CurrentHP == 8
            && resolved?.DivineInvocation is { AnsweringDeityId: "droskar", SymbolDeityId: "thessora", InvokedDeityId: "thessora", PrayerIntercepted: true });
        Check("Droskar's own symbol remains usable without replacing the alternate deity", session.SelectDivinePresentation("tharr", "droskar", true, true)
            && FalseFaithRules.ActiveDeityId(cleric) == "thessora" && session.Run.Hours == hours + 1);
        session.SelectDivinePresentation("tharr", "thessora", true, true); session.Capture();
        using var restored = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(session.Progress))!, Rules);
        var saved = restored.Heroes.Single(h => h.Id == "tharr");
        Check("False Faith permission, physical symbol affiliation and spoken prayers survive save/reload", FalseFaithRules.ActiveDeityId(saved) == "thessora"
            && saved.BuildChoices.DivinePrayerDeityId == "thessora" && saved.BuildChoices.DivineFocusDeityId == "thessora"
            && ReligiousSymbolRules.DeityId(saved.Appendages.OffHand?.HeldItem) == "thessora");
        Check("Choosing another alternate requires another full hour and disables the old foreign symbol", restored.UseFalseFaith("tharr", "aveline")
            && restored.Run.Hours == hours + 2 && !ReligiousSymbolRules.CanUse(saved, FreeplaySymbols.Find(saved, "thessora")));
        restored.Run.Drafts.Add(new() { HeroId = "tharr", Level = 4, Slot = FreeplayOptions.Class });
        Check("Unresolved level choices block False Faith without advancing time", !restored.UseFalseFaith("tharr", "thessora") && restored.Run.Hours == hours + 2);
        var outfitted = build.Copy(); outfitted.OffHand = FreeplaySymbols.SelectionId;
        var starting = PresetCharacters.BuildFreeplay(outfitted, 2);
        Check("The assembly off-hand menu can equip the worshipped deity's starting symbol", ReligiousSymbolRules.DeityId(starting.Appendages.OffHand?.HeldItem) == "droskar");
    }
}
