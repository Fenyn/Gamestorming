using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Spellcasting.Exploration;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private async Task CheckExplorationSpellsAsync()
    {
        var progress = new FreeplayProgress { StartingLevel = 3, Party = ["flick", "fenwick", "elara", "tharr"] };
        var session = new FreeplaySession(progress, Rules); session.PrepareBuilds();
        var flick = progress.BuildFor("flick");
        var draft = PresetCharacters.BuildFreeplay(flick, progress.StartingLevel);
        int slot = Enumerable.Range(0, FreeplaySpellbook.Assigned(draft, 0).Count)
            .FirstOrDefault(i => FreeplaySpellbook.CanAssign(draft, 0, i, "detect-magic"), -1);
        Check("The spellbook offers Detect Magic as a cantrip", slot >= 0 && FreeplaySpellbook.Assign(flick, draft, 0, slot, "detect-magic"));
        session.Start(4242);
        var caster = session.Heroes.FirstOrDefault(h => session.ExplorationOptions(h.Id).Any(o => o.SpellId == "detect-magic"));
        Check("A freeplay caster has Detect Magic on the map", caster != null);
        if (caster == null) return;

        var result = await session.CastExplorationAsync(caster.Id, "detect-magic");
        Check("Detect Magic casts on the map", result.Outcome == PF2e.Actions.ActionExecutionResult.Completed);
        var record = session.ExplorationRecords.FirstOrDefault(r => r.SpellId == "detect-magic");
        Check("Detect Magic leaves a next-node record with its reveal grant", record is { Duration: ExplorationDurationKind.NextNode }
            && record.Has(ExplorationGrantKind.RevealMagic));
        Check("Casting advances the run clock by the cast time", session.Run.ExplorationSeconds == (int)result.TimeSpent.TotalSeconds % 60
            && result.TimeSpent > System.TimeSpan.Zero);

        var json = new JsonSerializerOptions { IncludeFields = true };
        var saved = JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(progress, json), json)!;
        var restored = new FreeplaySession(saved, Rules);
        var kept = restored.ExplorationRecords.FirstOrDefault(r => r.SpellId == "detect-magic");
        Check("The Detect Magic record survives a save round trip", kept != null && kept.CasterId == caster.Id
            && kept.Has(ExplorationGrantKind.RevealMagic) && ReferenceEquals(kept.Caster, restored.Heroes.First(h => h.Id == caster.Id)));

        var node = restored.Run.Frontier[0];
        Check("Travel applies Detect Magic at the node", restored.Travel(node.Id)
            && restored.Notice.Contains(FreeplayExplorationGrants.HasMagic(node.Kind) ? "Detect Magic: magic here" : "Detect Magic: no magic"));
        Check("The next-node record ends on arrival", restored.ExplorationRecords.All(r => r.SpellId != "detect-magic"));
        Check("Spells cannot be cast at an unresolved node", restored.ExplorationOptions(caster.Id).Count == 0);
    }
}
