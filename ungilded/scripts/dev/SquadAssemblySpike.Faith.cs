using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckFaithSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("tharr").Copy(); int level = progress.StartingLevel;
        var previousRun = progress.Run; var unlocked = progress.Unlocked.ToArray(); int points = progress.Points;
        try
        {
            progress.StartingLevel = 6; progress.Unlocked.Add("versatile-font"); progress.Unlocked.Add("command-undead");
            progress.Builds["tharr"] = new() { HeroId = "tharr", Deity = "thessora", Font = DivineFontType.Harm,
                Picks = [new(2, FreeplayOptions.Class, "versatile-font")] };
            screen.ShowCharacterFeats("tharr");
            Press(assembly.Left.GetChildren().OfType<Button>().Single(button => Caption(button).StartsWith("Faith and font\n")));
            Check("The Cleric loadout opens its deity picker", assembly.Left.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title)
                .SequenceEqual(FreeplayFaith.Available.Select(FreeplayFaith.Name)));
            SelectChoice(assembly.Right, "Harmful font"); SelectChoice(assembly.Right, "Neutral evil");
            SelectChoice(assembly.Right, "Heal 2 / Harm 3");
            Check("Faith previews preserve the saved preparation until assigned", progress.BuildFor("tharr").HealingFontSlots == null);
            await Capture("cleric_faith.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign faith"));
            var saved = store.Load().BuildFor("tharr");
            Check("Faith assignment saves the font split without spending points", saved.Deity == "thessora" && saved.Font == DivineFontType.Harm
                && saved.HealingFontSlots == 2 && saved.LegacyEvilAligned && progress.Points == points);
            screen.ShowDoctrine("tharr"); SelectChoice(assembly.Left, "Cloistered Cleric");
            Check("Thessora doctrine choices use its four supported domains", assembly.Right.GetChildren().OfType<AssemblyChoice>()
                .Select(row => row.Title).Order().SequenceEqual(new[] { "Destruction", "Knowledge", "Magic", "Protection" }));
            SelectChoice(assembly.Right, "Protection");
            Check("Thessora doctrine preview frames the granted focus reaction", Descendants<GrantedDetailPanel>(assembly.Right)
                .Single().Card.Detail?.Id == "protectors-sacrifice");
            await Capture("cleric_thessora_doctrine.png");
            await CheckFaithCompletionSelection(screen, assembly, store);
            progress.Run = FreeplayRun.Start(progress, 9772); screen.ShowFaith("tharr"); SelectChoice(assembly.Left, "Aveline");
            var assign = assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign faith");
            Check("An active run disables faith assignment", assign.Disabled);
            Press(assign); Check("Forced faith callbacks cannot reconfigure an active run", progress.BuildFor("tharr").Deity == "thessora");
        }
        finally
        {
            progress.StartingLevel = level; progress.Run = previousRun; progress.Builds["tharr"] = original;
            progress.Unlocked.Clear(); progress.Unlocked.UnionWith(unlocked); store.Write(progress); screen.ShowCamp();
        }
    }
}
