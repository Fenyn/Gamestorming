using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckMinorMagicSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("elara").Copy();
        var unlocked = progress.Unlocked.ToArray(); int points = progress.Points;
        try
        {
            progress.Unlocked.Add("minor-magic");
            progress.Builds["elara"] = new() { HeroId = "elara", Picks = [new(2, FreeplayOptions.Class, "mobility")] };
            screen.ShowCharacterFeats("elara");
            Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Mobility"));
            Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Change feat"));
            Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Minor Magic"));
            Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Assign"));
            Check("Minor Magic assignment opens its selection before committing", assembly.GetNode<Label>("%DetailSubtitle").Text == "Minor Magic"
                && progress.BuildFor("elara").Picks.Any(pick => pick.Option == "mobility"));
            Check("Minor Magic has four tradition choices", assembly.Left.GetChildren().OfType<AssemblyChoice>().Count() == 4);
            Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Divine"));
            Check("Minor Magic requires two cantrips after changing tradition", assembly.Right.GetChildren().OfType<Button>()
                .Single(row => Caption(row) == "Confirm selection").Disabled);
            Press(assembly.Right.GetChildren().OfType<Button>().First(row => Caption(row).EndsWith("\nSelect")));
            Check("One cantrip cannot commit Minor Magic", assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Confirm selection").Disabled);
            Press(assembly.Right.GetChildren().OfType<Button>().First(row => Caption(row).EndsWith("\nSelect")));
            Check("Two cantrips enable Minor Magic confirmation", !assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Confirm selection").Disabled);
            await Capture("rogue_minor_magic.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Confirm selection"));
            var saved = store.Load().BuildFor("elara");
            Check("Minor Magic saves its feat and two selected cantrips without spending points", saved.Picks.Any(pick => pick.Option == "minor-magic")
                && saved.MinorMagic?.Tradition == SpellcastingTradition.Divine && saved.MinorMagic.Cantrips.Length == 2 && progress.Points == points);
            Check("Minor Magic enables the spellbook tab", assembly.GetNode<Button>("%TabSpellbook").IsVisibleInTree()
                && !assembly.GetNode<Button>("%TabSpellbook").Disabled);
            screen.ShowMinorMagic("elara");
            Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Primal"));
            Press(assembly.GetNode<Button>("%Back"));
            Check("Cancelled Minor Magic edits preserve the saved selection", progress.BuildFor("elara").MinorMagic!.Tradition == SpellcastingTradition.Divine);
        }
        finally
        {
            progress.Builds["elara"] = original; progress.Unlocked.Clear(); progress.Unlocked.UnionWith(unlocked); store.Write(progress);
            screen.ShowCamp();
        }
    }
}
