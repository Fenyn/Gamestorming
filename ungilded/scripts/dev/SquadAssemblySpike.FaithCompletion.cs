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
            progress.Unlocked.UnionWith(["syncretism", "splinter-faith", "false-faith"]);
            screen.ShowFaith("tharr"); SelectChoice(assembly.Left, "Droskar");
            Check("Droskar exposes only its harmful font and evil follower alignments",
                assembly.Right.GetChildren().OfType<AssemblyChoice>().Any(row => row.Title == "Harmful font")
                && !assembly.Right.GetChildren().OfType<AssemblyChoice>().Any(row => row.Title == "Healing font")
                && new[] { "Lawful evil", "Neutral evil", "Chaotic evil" }.All(title => assembly.Right.GetChildren().OfType<AssemblyChoice>().Any(row => row.Title == title)));
            await Capture("cleric_droskar_faith.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign faith"));
            var saved = store.Load().BuildFor("tharr");
            Check("Assigning Droskar saves its harmful font and compatible alignment", saved.Deity == "droskar"
                && saved.Font == DivineFontType.Harm && FreeplayFaith.Alignment(saved) == LegacyAlignment.NeutralEvil);
            screen.ShowDoctrine("tharr"); SelectChoice(assembly.Left, "Cloistered Cleric"); SelectChoice(assembly.Right, "Trickery");
            Check("The Droskar doctrine preview nests its executable focus reaction",
                Descendants<GrantedDetailPanel>(assembly.Right).Any(panel => panel.Card.Detail?.Id == "sudden-shift"));
            var shift = Descendants<GrantedDetailPanel>(assembly.Right).Single(panel => panel.Card.Detail?.Id == "sudden-shift").Card.Detail!;
            Check("A self-only focus reaction displays self range and target", new[] { "Range", "Targets" }
                .All(label => shift.Fields.Any(field => field.Label == label && field.Value == "Self")));
            await Capture("cleric_droskar_doctrine.png");

            progress.Builds["tharr"] = new()
            {
                HeroId = "tharr", Deity = "aveline", Alignment = LegacyAlignment.NeutralGood,
                Doctrine = "cloistered-cleric", DoctrineDomain = "healing",
                Picks = [new(2, FreeplayOptions.Class, "syncretism")],
            };
            screen.ShowFaith("tharr");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Secondary deity"));
            SelectChoice(assembly.Left, "Thessora"); SelectChoice(assembly.Right, "Magic");
            Check("Syncretism frames the selected secondary domain spell separately",
                Descendants<GrantedDetailPanel>(assembly.Right).Any(panel => panel.Card.Detail?.Id == "magics-vessel"));
            await Capture("cleric_syncretism_configuration.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Confirm selection"));
            saved = store.Load().BuildFor("tharr");
            var hero = PresetCharacters.BuildFreeplay(saved, progress.StartingLevel);
            Check("Syncretism selection saves its secondary deity and domain without replacing the primary",
                saved.Deity == "aveline" && saved.SyncreticDeity == "thessora" && saved.SyncreticDomain == "magic"
                && hero.BuildChoices.Deity.DefinitionId == "aveline" && hero.Features.ActiveFeatures.OfType<SyncretismFeature>().Any()
                && hero.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "magics-vessel"));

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
            saved = store.Load().BuildFor("tharr"); hero = PresetCharacters.BuildFreeplay(saved, progress.StartingLevel);
            Check("Splinter Faith saves its four selected domains and retraining context",
                saved.SplinterDomains.Count == 4 && saved.SplinterDomains.Contains("protection") && !saved.SplinterDomains.Contains("truth")
                && saved.SplinterRetrained && DeityDomainRules.Primary(hero).Any(domain => domain.DefinitionId == "protection"));
        }
        finally { progress.Builds["tharr"] = original; store.Write(progress); screen.ShowFaith("tharr"); }
    }
}
