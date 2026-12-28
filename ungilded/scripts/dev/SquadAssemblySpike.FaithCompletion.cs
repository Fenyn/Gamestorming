using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckFaithCompletionSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("tharr").Copy();
        try
        {
            progress.Unlocked.UnionWith(["splinter-faith"]);
            progress.Builds["tharr"] = new()
            {
                HeroId = "tharr", Deity = "aveline", Doctrine = "cloistered-cleric", DoctrineDomain = "healing",
                SplinterRetrained = true,
                Picks = [new(2, FreeplayOptions.Class, "splinter-faith")],
            };
            screen.ShowFaith("tharr");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Splinter domains"));
            assembly.Left.GetChildren().OfType<CheckButton>().Single(button => button.Text == "Truth").ButtonPressed = false;
            Check("Splinter Faith cannot confirm fewer than four domains",
                assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Confirm selection").Disabled);
            assembly.Left.GetChildren().OfType<CheckButton>().Single(button => button.Text == "Protection").ButtonPressed = true;
            Check("The Splinter Faith domain preview nests its executable reaction",
                Descendants<GrantedDetailPanel>(assembly.Right).Any(panel => panel.Card.Detail?.Id == "protectors-sacrifice"));
            await Capture("cleric_splinter_configuration.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Confirm selection"));
            var saved = store.Load().BuildFor("tharr"); var hero = PresetCharacters.BuildFreeplay(saved, progress.StartingLevel);
            Check("Splinter Faith saves its four selected domains and retraining context",
                saved.SplinterDomains.Count == 4 && saved.SplinterDomains.Contains("protection") && !saved.SplinterDomains.Contains("truth")
                && saved.SplinterRetrained && DeityDomainRules.Primary(hero).Any(domain => domain.DefinitionId == "protection"));
        }
        finally { progress.Builds["tharr"] = original; store.Write(progress); screen.ShowFaith("tharr"); }
    }
}
