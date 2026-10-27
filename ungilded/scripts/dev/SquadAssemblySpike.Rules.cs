using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckOptionRules(FreeplayDirector screen, SquadAssembly ui)
    {
        CheckActionMetadata();
        screen.ShowUnlocks();
        var dodge = ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Nimble Dodge");
        Press(dodge);
        string rules = FreeplayOptions.Find("nimble-dodge").Description;
        var dodgeCard = Descendants<Ungilded.UI.ActionDetailCard>(ui.Right).Single(c => c.Detail?.Id == "nimble-dodge");
        Check("Nimble Dodge detail shows its reaction rules", Field(dodgeCard.Detail!, "Effect").Contains("+2 circumstance AC")
            && Field(dodgeCard.Detail!, "Effect").Contains("triggering attack") && dodge.TooltipText == rules);
        await WaitSeconds(.25f);
        var dodgeFields = Descendants<Label>(dodgeCard.GetNode<Control>("%ActionFields")).Where(label => label.Visible).ToArray();
        Check("Nimble Dodge rules wrap within the detail column", dodgeFields.Any(label => label.GetLineCount() > 1)
            && dodgeFields.All(label => label.Size.X <= ui.Right.Size.X + 1));
        await Capture("squad_nimble_dodge.png");

        Press(ui.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Free archetypes"));
        Press(ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Bastion Dedication"));
        Check("archetype detail explains its granted reaction", Descendants<Label>(ui.Right)
            .Any(label => label.Text.Contains("use a reaction to Raise a Shield") && label.Text.Contains("AC bonus")));

        Press(ui.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "General feats"));
        Press(ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Fleet"));
        Check("general feat detail shows its numeric effect", Descendants<Label>(ui.Right)
            .Any(label => label.Text.Contains("Speed increases by 5 feet")));
        var card = Descendants<Ungilded.UI.ActionDetailCard>(ui.Right).Single(c => c.Detail?.Id == "fleet");
        var original = card.Detail!;
        card.Present(original with { Traits = new[] { "Attack" }, Fields = new[] { new Ungilded.Data.ActionDetailField("Range", "30 ft") } });
        card.Present(original with { Traits = System.Array.Empty<string>(), Fields = System.Array.Empty<Ungilded.Data.ActionDetailField>(), Description = "" });
        Check("reused cards hide absent traits, fields, rules and cost pips", !card.GetNode<Control>("%ActionTraits").Visible
            && !card.GetNode<Control>("%ActionFields").Visible && !card.GetNode<Label>("%ActionRules").Visible
            && !card.GetNode<Control>("%RulesDivider").Visible && !card.GetNode<Control>("%ActionPips").Visible);
        card.Present(original);
    }

    private static System.Collections.Generic.IEnumerable<T> Descendants<T>(Node parent) where T : Node
    {
        foreach (var child in parent.GetChildren())
        {
            if (child is T match) yield return match;
            foreach (var nested in Descendants<T>(child)) yield return nested;
        }
    }
}
