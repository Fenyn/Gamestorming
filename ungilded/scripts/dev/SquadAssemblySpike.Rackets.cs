using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckRacketSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress;
        var original = progress.BuildFor("elara").Copy();
        var unlocked = progress.Unlocked.ToArray(); int points = progress.Points;
        progress.Unlocked.Add("unbalancing-blow");
        progress.Builds["elara"] = new() { HeroId = "elara", Weapon = "rapier", Racket = "thief", Picks = [new(2, FreeplayOptions.Class, "unbalancing-blow")] };
        screen.ShowCharacterFeats("elara"); await Capture("rogue_racket_loadout.png");
        var button = assembly.Left.GetChildren().OfType<Button>().Single(row => Caption(row).StartsWith("Racket\n"));
        Press(button);
        Check("Rogue loadout opens racket selection", assembly.GetNode<Label>("%DetailSubtitle").Text == "Rogue racket");
        Check("Racket menu contains the implemented native rackets", assembly.Left.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title)
            .Order().SequenceEqual(FreeplayRackets.Available.Select(RosterFeats.Name).Order()));
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Ruffian"));
        Check("Racket preview preserves the current assignment", progress.BuildFor("elara").Racket == "thief");
        await Capture("rogue_rackets.png");
        Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Assign racket"));
        Check("Ruffian selection is saved without spending points", progress.BuildFor("elara").Racket == "ruffian" && store.Load().BuildFor("elara").Racket == "ruffian" && progress.Points == points);
        Check("Changing racket removes an incompatible class feat", progress.BuildFor("elara").Picks.All(pick => pick.Option != "unbalancing-blow"));
        Check("Racket selection returns to loadout", assembly.Left.GetChildren().OfType<Button>().Any(row => Caption(row) == "Racket\nRuffian"));
        screen.ShowRacket("elara");
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Mastermind"));
        Check("Mastermind has four knowledge skill choices", assembly.Right.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title)
            .Order().SequenceEqual(FreeplayRackets.KnowledgeSkills.Select(skill => skill.ToString()).Order()));
        Press(assembly.Right.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Occultism"));
        Check("Mastermind preview preserves the assigned racket", progress.BuildFor("elara").Racket == "ruffian");
        await Capture("rogue_mastermind.png");
        Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Assign racket"));
        var mastermind = progress.BuildFor("elara"); var savedMastermind = store.Load().BuildFor("elara");
        Check("Mastermind and its knowledge skill are saved without spending points", mastermind.Racket == "mastermind"
            && mastermind.MastermindSkill == PF2e.Data.Skill.Occultism && savedMastermind.Racket == "mastermind"
            && savedMastermind.MastermindSkill == PF2e.Data.Skill.Occultism && progress.Points == points);
        progress.Builds["elara"] = original; progress.Unlocked.Clear(); progress.Unlocked.UnionWith(unlocked); store.Write(progress);
        screen.ShowCamp();
    }
}
