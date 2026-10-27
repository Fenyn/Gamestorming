using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckBrowseSections(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress;
        progress.ArmorBlueprints.Add("splint-mail");
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution;
            screen.ShowEquipment("player", FreeplayEquipmentSlot.Armor);
            CheckSectionOrder(ui.Left, "%ChoiceState", resolution);
            var armor = ui.Left.GetChildren().OfType<AssemblyChoice>().ToArray();
            var available = armor.Where(row => row.GetNode<Label>("%ChoiceState").Text is "Available" or "Equipped").ToArray();
            Check($"unlocked proficient armor moves ahead of locked armor at {resolution}", available.Any(row => row.Title == "Splint Mail")
                && armor.Take(available.Length).SequenceEqual(available));
            screen.Save(); string save = SpellSave();
            SelectChoice(ui.Left, "Splint Mail");
            Check($"armor preview preserves the save after regrouping at {resolution}", save == SpellSave());
            await OptionCapture("sections_armor");
            Check($"available armor starts above the fold at {resolution}", ui.Left.GetParent<ScrollContainer>().GetGlobalRect()
                .Grow(1).Encloses(available.First().GetGlobalRect()));
            screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor);
            CheckSectionOrder(ui.Left, "%ChoiceState", resolution);
            await OptionCapture("sections_armor_untrained");
            screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon);
            CheckSectionOrder(ui.Left, "%ChoiceState", resolution);
            screen.ShowEquipment("player", FreeplayEquipmentSlot.OffHand);
            CheckSectionOrder(ui.Left, "%ChoiceState", resolution);

            OpenBuildChoices(screen, ui, "player", 1, FreeplayOptions.Class);
            CheckSectionOrder(ui.Left, "%ChoiceState", resolution);
            await OptionCapture("sections_build_feats");
            screen.ShowRoster();
            CheckSectionOrder(ui.Left, "%RowStatus", resolution);
            await OptionCapture("sections_roster");
            screen.ShowBlueprints();
            CheckSectionOrder(ui.Middle, "%ChoiceState", resolution);
            SelectChoice(ui.Left, "Armor");
            CheckSectionOrder(ui.Middle, "%ChoiceState", resolution);
            await OptionCapture("sections_blueprints");

            progress.Unlocked.Remove("diehard"); progress.Points = screen.FeatCost;
            SelectUnlock(screen, ui, "General feats", "Diehard");
            CheckSectionOrder(ui.Middle, "%ChoiceState", resolution);
            var locked = ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Diehard");
            Check($"explicit locked preview stays selected below available feats at {resolution}", locked.ButtonPressed
                && locked.GetNode<Label>("%ChoiceState").Text == "Locked");
            Press(Descendants<Button>(ui.Right).Single(button => button.Text.StartsWith("Unlock /")));
            CheckSectionOrder(ui.Middle, "%ChoiceState", resolution);
            var unlocked = ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Diehard");
            Check($"purchasing a feat moves it into the unlocked section and preserves selection at {resolution}", unlocked.ButtonPressed
                && unlocked.GetNode<Label>("%ChoiceState").Text == "Unlocked" && store.Load().Unlocked.Contains("diehard"));
            await OptionCapture("sections_feat_unlocked");
        }
    }

    private void CheckSectionOrder(Node panel, string stateNode, Vector2I resolution)
    {
        var rows = panel.GetChildren().OfType<Button>().ToArray();
        int Rank(Button row) => row.GetNode<Label>(stateNode).Text switch
        {
            "Locked" => 2,
            "Requires" or "Unavailable" or "Shortfall" => 1,
            _ => 0
        };
        var ranks = rows.Select(Rank).ToArray();
        Check($"available choices precede unavailable and locked choices at {resolution}",
            rows.Length > 0 && ranks.SequenceEqual(ranks.OrderBy(rank => rank)));
        var children = panel.GetChildren().ToArray();
        var headings = children.OfType<Label>().Where(label => label.ThemeTypeVariation == "BrowseSectionHeading").ToArray();
        Check($"each nonempty choice section has one heading at {resolution}", headings.Length == ranks.Distinct().Count()
            && headings.All(heading => children.SkipWhile(child => child != heading).Skip(1).First() is Button));
    }
}
